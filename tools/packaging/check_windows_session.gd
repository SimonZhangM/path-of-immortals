extends SceneTree
## External check only. The release PCK provides all gameplay code and data.
const Session = preload("res://scripts/entry/game_save_session.gd")
const SLOT := "user://manual_save_03.json"
const TOWN := "res://scenes/maps/qingshizhen.tscn"
const HOME := "base.map.quyu.qingshizhen.point.n03"

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var expected := OS.get_environment("CANG_LAN_PACK_TEST_DIR")
	var args := OS.get_cmdline_user_args()
	if expected.is_empty() or not Session.Slots.same_path("user://", expected):
		_fail("Requires an isolated packaging profile")
		return
	if args.size() != 1 or args[0] not in ["create", "resume"]:
		_fail("Expected create or resume")
		return
	var mode := args[0]
	var working := Session.Slots.working_path()
	if FileAccess.file_exists(working) or FileAccess.file_exists(SLOT) != (mode == "resume"):
		_fail("Unexpected starting save files for " + mode)
		return
	root.get_node("GameSettings").apply_values({"background_pause": false, "dialogue_auto": false})
	root.get_node("GameSettings").set_application_focus(true)
	if mode == "create":
		# Use the real final page, including its slot allocation and registration.
		var page = load("res://scenes/entry/character_preparation.tscn").instantiate()
		root.add_child(page)
		current_scene = page
		page.creation_draft.set_manual_name("林溪")
		page.creation_draft.gender = "female"
		page.show_page(4)
		var roots: Array[String] = ["water"]
		page._finish_root_selection(roots)
		await process_frame
		if page.root_panel.enter_button.disabled:
			_fail("Completed draft cannot enter the game")
			return
		page.root_panel.enter_requested.emit()
		while is_instance_valid(page) and current_scene == page and page.creation_busy:
			await process_frame
		if is_instance_valid(page) and current_scene == page:
			var dialog = page.creation_error_dialog
			_fail(dialog.message.text if is_instance_valid(dialog) else "Creation did not start")
			return
	else:
		var menu = load("res://scenes/entry/start_menu.tscn").instantiate()
		root.add_child(menu)
		current_scene = menu
		while menu.entrance.active:
			await process_frame
		if not menu.continue_button.visible or Session.resume_path(MapLoadoutStore.DEFAULT_PATH) != SLOT:
			_fail("Initial save is missing from Continue")
			return
		menu.continue_button.pressed.emit()
		while is_instance_valid(menu):
			await process_frame
	while current_scene == null or root.has_node("GameLoadingOverlay") or current_scene.scene_file_path.ends_with("/session_start.tscn"):
		await process_frame
	var map = current_scene
	if map.scene_file_path != TOWN or map.travel.current_node_id != HOME:
		_fail("Expected the new character at home, got " + map.scene_file_path)
		return
	var saved := Session.Files.read(SLOT)
	var live := Session.Files.read(working)
	if not saved.get("save_info", {}).get("new_character_start", false) or not Session.has_save(SLOT) \
			or not preload("res://scripts/entry/save_catalog.gd").new().paths().has(SLOT) \
			or Session.resume_path(MapLoadoutStore.DEFAULT_PATH) != SLOT:
		_fail("Initial manual save, registration or Continue index is missing")
		return
	if Session.source_slot_path != SLOT or Session.active_path != working or Session.resume_requested \
			or live.get("map_location", {}).get("point_id") != HOME:
		_fail("Map did not adopt the initial save")
		return
	for state: Dictionary in [saved, live, map.loadout.snapshot()]:
		var identity: Dictionary = state.narrative.identity
		if state.is_test_save or state.new_game_version != 1 or identity.full_name != "林溪" \
				or identity.gender != "female" or state.growth.roots != ["water"] \
				or state.bag_capacity != 40 or state.owned_units.size() != 3:
			_fail("Unexpected starter identity, roots or inventory")
			return
	map.deactivate_location()
	map.queue_free()
	# Give the mixer time to retire the map stream before ending this check.
	await root.get_node("MapPresentation").fade_out(false, 0.0)
	await create_timer(0.2).timeout
	print("PACK SESSION OK ", mode, " point=", HOME, " source=", SLOT)
	quit()

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
