extends SceneTree
const Session = preload("res://scripts/entry/game_save_session.gd")
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Catalog = preload("res://scripts/entry/save_catalog.gd")
const START = preload("res://scenes/entry/start_menu.tscn")
var dir := "res://artifacts/start-menu/resume-%d/" % Time.get_ticks_usec()
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func settle() -> void:
	for frame in 8: await process_frame
func hash_if_exists(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
func write_json(path: String, value: Variant) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(value))
	file.close()
func click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	await settle()
	while root.has_node("EntrySceneCrossfade"): await process_frame
	while root.has_node("GameLoadingOverlay"): await process_frame
func menu(fallback: String) -> Control:
	# This fixture replaces a map directly, bypassing the system menu's fade.
	await root.get_node("MapPresentation").fade_out(false, 0.0)
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		await settle()
	var page = START.instantiate()
	page.continue_fallback_path = fallback
	root.add_child(page)
	current_scene = page
	while page.entrance.active: await process_frame
	await settle()
	return page
func capture(page: Control, label: String) -> void:
	for viewport in [Vector2i(1920,1080), Vector2i(2560,1440)]:
		root.size = viewport
		await settle()
		var factor: float = viewport.x / 2560.0
		check(is_equal_approx(page.continue_button.size.x, 621 * factor)
			and is_equal_approx(page.primary_button.size.x, 621 * factor), "both primary buttons shrink ten percent")
		check(is_equal_approx(page.primary_button.position.y - page.continue_button.get_global_rect().end.y, 17.0175 * factor), "primary gap halved")
		check(is_equal_approx(page.logo.position.y,75 * factor) and is_equal_approx(page.tagline.position.y,517 * factor), "latest title group positioning")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/start-menu/resume-%s-%d.png" % [label,viewport.x])

func wait_for_failed_load(page: Control) -> void:
	while page._navigating or root.has_node("GameLoadingOverlay"): await process_frame
	check(current_scene == page and page.error_label.visible, "failed load returns to the same menu and explains the error")

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.get_node("GameSettings").apply_values({"background_pause":false,"auto_save":false,"quick_save":false})
	root.get_node("SavePlaytime").set_process(false)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	DirAccess.make_dir_recursive_absolute(dir)
	var protected_paths := [MapLoadoutStore.DEFAULT_PATH, Session.INDEX_PATH, Session.PREVIEW_PATH]
	var fingerprints := {}
	for path: String in protected_paths: fingerprints[path] = hash_if_exists(path)
	Session.index_path = dir + "last.json"
	Session.clear_selection()
	var page = await menu("")
	check(not page.continue_button.visible, "first launch hides Continue")
	await capture(page,"first")
	await click(page.continue_button)
	check(current_scene == page and Session.active_path.is_empty(), "hidden Continue cannot launch a new game save")
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "content loads for independent fixtures")
	var created := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "fixture state configured")
	if not created.error.is_empty(): quit(1); return
	var model: MapLoadoutState = created.state
	var a := dir + "manual_save_03.json"
	var b := dir + "auto.json"
	Slots.auto_path = b
	model.spirit_stones = 101
	var snapshot := model.snapshot()
	snapshot.save_info = {"save_kind":"manual"}
	write_json(a, snapshot)
	model.spirit_stones = 202
	snapshot = model.snapshot()
	snapshot.save_info = {"save_kind":"auto","saved_at_unix":100}
	write_json(b, snapshot)
	check(Session.resume_path(b) == b and not FileAccess.file_exists(Session.index_path), "legacy automatic save recognized read-only without bookmark")
	check(Session.remember(b) == OK and Session.remember(a) == OK, "last-used bookmark updates B then A")
	check(Session.resume_path(b) == b and Session.resume_path("") == a, "shared checkpoint wins while the manual bookmark is available without checkpoints")
	page = await menu(b)
	check(page.continue_button.visible, "returning player sees Continue")
	await capture(page,"returning")
	await click(page.continue_button)
	await settle()
	var map = current_scene
	check(map != null and map.get("startup_error") == "", "Continue successfully starts existing map")
	if map == null or map.get("loadout") == null:
		quit(1)
		return
	map.set_process(false)
	check(map.inventory_save_path == Slots.working_path(), "visible checkpoint is adopted into the working session")
	check(map.loadout.spirit_stones == 202, "Continue loads the shared checkpoint")
	check(Session.resume_path(b) == b and not Session.resume_requested, "working session is excluded from Continue")
	map.queue_free()
	await settle()
	Session.clear_selection()
	var catalog := Catalog.new()
	catalog.legacy_path = b
	catalog.manual_directory = dir
	catalog.index_path = dir + "slots.json"
	check(catalog.register(a) == OK, "register manual for menu selection")
	page = await menu(b)
	page.save_catalog_override = catalog
	page._request_menu(&"load")
	var browser = page.save_browser
	browser.select(2)
	await click(browser.load_button)
	check(current_scene.get("loadout") != null and current_scene.loadout.spirit_stones == 101 and current_scene.inventory_save_path == Slots.working_path(), "player-selected manual loads independently of Continue")
	Session.clear_selection()
	page = await menu(b)
	var bookmark := hash_if_exists(Session.index_path)
	await click(page.primary_button)
	check(current_scene.scene_file_path == "res://scenes/entry/character_preparation.tscn"
		and current_scene.current_page == 1, "Begin Journey enters preparation page one")
	var preparation = current_scene
	for target in [2,3,4]:
		if target == 4:
			preparation.creation_draft.set_manual_name("杨辰")
			preparation.identity_form.name_input.text = "杨辰"
			preparation.identity_form._select_gender(0)
		await click(preparation.primary_button)
		while preparation.page_transition.active: await process_frame
		await settle()
		check(preparation.current_page == target, "preparation proceeds through page %d" % target)
	await click(preparation.root_panel.random_button)
	while preparation.root_selection_spin.active: await process_frame
	check(preparation.creation_draft.full_name == "杨辰"
		and not preparation.creation_draft.root_selection.is_empty(), "four-page name and root flow works")
	check(Session.active_path.is_empty() and hash_if_exists(Session.index_path) == bookmark, "new journey leaves previous save and resume bookmark intact")
	write_json(Session.index_path, {"version":1,"path":dir+"missing.json"})
	page = await menu(b)
	check(page.continue_button.visible and Session.resume_path(b) == b, "missing bookmark preserves valid automatic checkpoint")
	write_json(dir+"broken.json", {"version":2})
	write_json(Session.index_path, {"version":1,"path":dir+"broken.json"})
	check(Session.resume_path(b) == b and Session.resume_path("").is_empty(), "bad bookmark excluded with and without a readable checkpoint")
	page.save_catalog_override = catalog
	page._request_menu(&"load")
	browser = page.save_browser
	browser.select(2)
	DirAccess.rename_absolute(a,dir+"a-away.json")
	browser.load_button.pressed.emit()
	check(browser.visible and browser.message.visible and not page._navigating, "missing before click is rejected inside the browser")
	DirAccess.rename_absolute(dir+"a-away.json", a)
	browser.refresh()
	browser.select(2)
	browser.load_button.pressed.emit()
	check(page._navigating and root.has_node("GameLoadingOverlay"), "valid selection reaches the loading frame")
	DirAccess.rename_absolute(a,dir+"a-away.json")
	await wait_for_failed_load(page)
	check(page.continue_button.visible and page.error_label.text.contains("所选"), "lost manual leaves Continue available and identifies the selected slot")
	snapshot.save_info = {"save_kind":"quick","saved_at_unix_ms":200000}
	write_json(Slots.quick_path(), snapshot)
	check(Session.resume_path(b) == Slots.quick_path(), "newer quick slot is first choice")
	page.continue_button.pressed.emit()
	DirAccess.rename_absolute(Slots.quick_path(),dir+"quick-away.json")
	await wait_for_failed_load(page)
	check(page.continue_button.visible and page.error_label.text.contains("继续修行") and Session.resume_path(b)==b, "lost quick slot retains retry to the automatic checkpoint")
	await click(page.continue_button)
	check(current_scene.get("loadout") != null and current_scene.loadout.spirit_stones == 202, "retry enters the remaining automatic checkpoint")
	page = await menu(b)
	DirAccess.rename_absolute(b,dir+"b-away.json")
	await click(page.continue_button)
	check(current_scene == page and not page.continue_button.visible and page.error_label.text == "暂无可继续的存档。", "no readable candidate hides Continue and shows the empty message")
	check(not FileAccess.file_exists(a), "missing save is not recreated")
	Session.resume_requested = true
	var vanished := dir + "vanished-during-load.json"
	check(not MapLoadoutStore.load_into(model,vanished).is_empty()
		and not FileAccess.file_exists(vanished), "store also refuses to create a missing resume target")
	Session.clear_selection()
	Session.index_path = Session.INDEX_PATH
	DirAccess.rename_absolute(dir+"b-away.json", b)
	check(Session.remember(b) == OK and hash_if_exists(Session.INDEX_PATH) == fingerprints[Session.INDEX_PATH], "project fixture sessions cannot update real resume bookmark")
	for path: String in protected_paths:
		check(hash_if_exists(path) == fingerprints[path], "actual player save, preview save and bookmark untouched")
	Session.clear_selection()
	preload("res://scripts/entry/entry_music.gd").finish_for(self, 0.0)
	if is_instance_valid(current_scene): current_scene.queue_free()
	await settle()
	await create_timer(0.25).timeout
	check(not root.has_node("EntryMusic") and not root.get_node("MapPresentation").music.has_stream_playback(), "fixture releases menu and map playback before quit")
	print("START_MENU_RESUME: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
