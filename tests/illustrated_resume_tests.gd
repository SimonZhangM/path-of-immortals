extends SceneTree
const Session = preload("res://scripts/entry/game_save_session.gd")
const Files = preload("res://scripts/entry/save_file.gd")
const Catalog = preload("res://scripts/entry/save_catalog.gd")
const Loading = preload("res://scripts/entry/loading_screen.gd")
const Meta = preload("res://scripts/entry/save_metadata.gd")
const OUT := "res://artifacts/illustrated-resume-20261128/"
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func settle() -> void:
	for frame in 4: await process_frame
func click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	await process_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
func verify_loading(label: String) -> void:
	var overlay = root.get_node_or_null("GameLoadingOverlay")
	check(overlay != null and overlay.illustrated and overlay.loading_view != null, label + " illustrated cover immediately visible")
	if overlay == null: return
	var view = overlay.loading_view
	check(view.config.backgrounds.has(view.background.texture.resource_path), label + " configured background")
	check(view.caption.text == "加载中" and not view.tip_label.text.is_empty(), label + " status and tip")
	check(view.canvas.has_node("LoadingCaptionShade") and view.caption.get_theme_font_size("font_size") == 43, label + " latest caption style")
	check(is_equal_approx(view.dots.get_rect().get_center().x, view.caption.get_rect().get_center().x), label + " middle dot aligned")
	var identity: int = overlay.get_instance_id()
	var previous := 0.0
	var peak := 0.0
	var captured := false
	var monotonic := true
	var one_cover := true
	var presentation = root.get_node("MapPresentation")
	var source = presentation.music if label == "map-read" else root.get_node_or_null("EntryMusic")
	check(is_instance_valid(source) and source.playing, label + " source still playing on loading entry")
	var initial_gain: float = source.music_gain if is_instance_valid(source) else 0.0
	var continuous := true
	while is_instance_valid(overlay):
		if overlay.progress < 1.0:
			continuous = continuous and is_instance_valid(source) and source.playing and is_equal_approx(source.music_gain, initial_gain)
		monotonic = monotonic and overlay.progress >= previous
		previous = overlay.progress
		peak = maxf(peak, previous)
		one_cover = one_cover and root.get_node("GameLoadingOverlay").get_instance_id() == identity
		if not captured:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(OUT + label + ".jpg", 0.93)
			captured = true
		await process_frame
	check(monotonic, label + " progress monotonic")
	check(one_cover, label + " reuses one cover")
	check(continuous, label + " source music remains at original gain until complete")
	if label != "invalid": check(peak == 1.0, label + " completes to 100 percent")
	await settle()
func clear_scene() -> void:
	Meta.stop()
	if is_instance_valid(current_scene):
		if current_scene.has_method("deactivate_location"): current_scene.deactivate_location()
		current_scene.queue_free()
		current_scene = null
	await settle()
	Session.clear_selection()
func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	var settings = root.get_node("GameSettings")
	settings.apply_values({"background_pause": false, "background_mute": false, "volume_master": 1.0, "volume_music": 1.0})
	settings.set_application_focus(true)
	settings._base_gain.volume_master = 0.000001
	settings.apply_values({"volume_master": 1.0})
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	Session.index_path = OUT + "session-index.json"
	Session.Slots.auto_path = OUT + "auto.json"
	preload("res://scripts/entry/start_menu_background_cycle.gd").state_path = OUT + "start.cfg"
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "fixture content loads")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "fixture state valid")
	if not created.error.is_empty(): quit(1); return
	created.state.spirit_stones = 4321
	created.state.set_map_location("base.map.quyu.qingshizhen", "base.map.quyu.qingshizhen.point.n31")
	var snapshot: Dictionary = created.state.snapshot()
	snapshot.save_info = {"save_kind": "manual"}
	var path := OUT + "manual.json"
	check(Files.write(path, snapshot) == OK, "fixture written")
	var original_hash := FileAccess.get_sha256(path)
	var catalog := Catalog.new()
	catalog.index_path = OUT + "slots.json"
	catalog.legacy_path = Session.Slots.auto_path
	catalog.manual_directory = OUT
	catalog.last_path = path
	check(catalog.register(path) == OK, "fixture registered")
	for route in ["menu-read", "map-read", "continue", "invalid"]:
		if route == "map-read":
			var map = current_scene
			map.loadout.spirit_stones = 9999
			var controller = load("res://scripts/map/map_save_browser_controller.gd").new()
			controller.map = map
			controller.catalog_override = catalog
			map.add_child(controller)
			map.save_browser_controller = controller
			controller.open()
			await settle()
			var browser = controller.browser
			for index in browser.entries.size():
				if browser.entries[index].path == path: browser.select(index); break
			await settle()
			await click(browser.load_button)
		else:
			await clear_scene()
			await root.get_node("MapPresentation").fade_out(false, 0.0)
			if route == "invalid":
				path = OUT + "invalid.json"
				Files.write(path, snapshot)
				original_hash = FileAccess.get_sha256(path)
				catalog.last_path = path
			Session.remember(path)
			var page = load("res://scenes/entry/start_menu.tscn").instantiate()
			page.continue_fallback_path = path
			page.save_catalog_override = catalog
			root.add_child(page)
			current_scene = page
			while page.entrance.active: await process_frame
			if route == "continue":
				await click(page.continue_button)
			else:
				page._open_saves()
				await settle()
				for index in page.save_browser.entries.size():
					if page.save_browser.entries[index].path == path: page.save_browser.select(index); break
				await settle()
				await click(page.save_browser.load_button)
		# Simulate the accepted snapshot disappearing before the router reads it.
		if route == "invalid":
			var preserved := OUT + "missing-preserved.json"
			if FileAccess.file_exists(preserved): DirAccess.remove_absolute(preserved)
			if FileAccess.file_exists(path + ".bak"): DirAccess.remove_absolute(path + ".bak")
			check(DirAccess.rename_absolute(path, preserved) == OK, "missing-save fixture staged")
		await verify_loading(route)
		check(FileAccess.get_sha256(OUT + "missing-preserved.json" if route == "invalid" else path) == original_hash, route + " source snapshot unchanged")
		if route == "invalid":
			check(current_scene.scene_file_path.ends_with("start_menu.tscn") and current_scene.error_label.visible, "failure returns to menu")
			check(not FileAccess.file_exists(path), "missing save never replaced with a new character")
			check(root.get_node("EntryMusic").playing and not root.get_node("MapPresentation").music.playing, "failure returns with only menu music")
		else:
			check(current_scene.get("loadout") != null and current_scene.startup_error.is_empty(), route + " restores valid map")
			check(current_scene.loadout.spirit_stones == 4321 and current_scene.travel.current_node_id.ends_with(".n31"), route + " selected currency and position restored")
	await clear_scene()
	Files.write(OUT + "result.json", {"checks": checks, "failures": failures})
	print("ILLUSTRATED_RESUME: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
