extends "res://tests/save_actions_tests.gd"

const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")

func press_f3() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_F3
	key.physical_keycode = KEY_F3
	key.pressed = true
	root.push_input(key, true)

func run() -> void:
	create_timer(60).timeout.connect(func(): quit(2))
	var settings := root.get_node("GameSettings")
	settings.apply_values({"background_pause":false, "auto_save":false, "quick_save":true})
	settings.set_application_focus(true)
	AudioServer.set_bus_mute(0, true)
	directory = "res://artifacts/save-browser-rollback/%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "last.json"
	var catalog := Catalog.new()
	catalog.legacy_path = Slots.auto_path
	catalog.manual_directory = directory
	catalog.index_path = directory + "slots.json"
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "load base content")
	var made := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"方观岳", "gender":"male", "root_selection":{"elements":["water"]}}, registry)
	check(made.error.is_empty(), "create isolated character")
	var map_id := "base.map.quyu.xiyuanyaopo"
	made.state.set_map_location(map_id, map_id + ".point.n08")
	made.state.spirit_stones = 31
	var snapshot := Meta.stamp(made.state.snapshot(), "")
	snapshot.save_info.save_kind = "quick"
	check(Files.write(Slots.quick_path(), snapshot) == OK, "create quick target")
	var start = preload("res://scenes/entry/start_menu.tscn").instantiate()
	start.continue_fallback_path = Slots.auto_path
	root.add_child(start)
	current_scene = start
	while start.entrance.active: await process_frame
	start.continue_button.pressed.emit()
	while is_instance_valid(start) or root.has_node("GameLoadingOverlay"): await process_frame
	await settle()
	var map = current_scene
	var working := Slots.working_path()
	check(map.staged_startup and map.can_save_timed_checkpoint() and Session.active_path == working and Meta.active_path == working, "enter the adopted working session via the real router")
	var controller = load("res://tests/fixtures/failing_save_router.gd").new()
	controller.map = map
	controller.catalog_override = catalog
	map.add_child(controller)
	map.save_browser_controller = controller
	var manual: String = catalog.next_manual_slot().path
	map.loadout.spirit_stones = 42
	check(Ops.store_manual(catalog, map.loadout, working, manual).is_empty(), "create distinct manual target")
	var manual_hash := FileAccess.get_sha256(manual)
	var quick_hash := FileAccess.get_sha256(Slots.quick_path())
	map.loadout.spirit_stones = 53
	var start_ms := Meta.started_ms
	var working_hash := FileAccess.get_sha256(working)
	check(DirAccess.make_dir_absolute(working + ".tmp") == OK, "block outgoing working save")
	press_f3()
	check(controller.attempts == 0 and not root.has_node("GameLoadingOverlay") and map.status_header._save_notice.text.contains("无法保存行囊"), "F3 reports working-write failure before routing")
	check(FileAccess.get_sha256(working) == working_hash and FileAccess.get_sha256(Slots.quick_path()) == quick_hash and Meta.started_ms == start_ms and Session.active_path == working, "early failure preserves files and clock")
	check(DirAccess.remove_absolute(working + ".tmp") == OK, "unblock same working path")
	check(DirAccess.make_dir_absolute(Slots.quick_path() + ".tmp") == OK, "block pending checkpoint write")
	Checkpoints.after_action(map.loadout, working, "trade_sell")
	var queued := Checkpoints.pending_quick.duplicate(true)
	check(queued.get("spirit_stones") == 53 and Checkpoints.pending_source == working, "queue original session checkpoint")
	var playtime := root.get_node("SavePlaytime")
	for via_browser in [false, true]:
		if via_browser:
			map._open_system_menu()
			map.system_menu_controller.menu.action_requested.emit("saves")
			controller.browser.select(2)
			check(controller.browser.entries[controller.browser.selected_index].path == manual, "list selects manual 03")
			controller.browser.load_button.pressed.emit()
		else:
			press_f3()
		check(root.has_node("GameLoadingOverlay") and not map._location_active, "load takes input before drawing")
		check(Session.resume_requested and Session.active_path == (manual if via_browser else Slots.quick_path()), "correct target staged during loading")
		var frozen := Meta.current_playtime_ms(working)
		var schedule = playtime.schedule
		var retry_seconds := Checkpoints.retry_seconds
		settings.set_application_focus(false)
		OS.delay_msec(12)
		if not via_browser: settings.set_application_focus(true)
		OS.delay_msec(8)
		playtime._process(0.1)
		check(frozen >= 0 and Meta.current_playtime_ms(working) == frozen, "loading excludes both background and focused waiting time")
		check(playtime.schedule == schedule and Checkpoints.retry_seconds == retry_seconds, "loading holds the existing checkpoint schedule and retry delay")
		while root.has_node("GameLoadingOverlay"): await process_frame
		check(current_scene == map and map._location_active and controller.attempts == (2 if via_browser else 1), "scene switch returned an error and restored this map")
		check(Session.active_path == working and not Session.resume_requested and Meta.active_path == working and Meta.started_ms == start_ms, "failed switch preserves original session identity and clock")
		check(Checkpoints.pending_quick == queued and Checkpoints.pending_source == working, "failed switch preserves exact outstanding checkpoint")
		if via_browser:
			check(map.is_save_browser_open() and not controller.browser.busy and controller.browser.message.text.contains("读取页面打开失败"), "list unlocks with error")
			check(Meta.current_playtime_ms(working) == frozen, "rollback in background remains frozen")
			settings.set_application_focus(true)
		else:
			check(map.can_save_timed_checkpoint() and map.status_header._save_notice.text.contains("读取页面打开失败"), "F3 returns focus and error to original map")
		var resumed := Meta.current_playtime_ms(working)
		OS.delay_msec(8)
		check(resumed >= 0 and Meta.current_playtime_ms(working) >= resumed + 8, "foreground time advances again")
		check(Meta.flush() == OK and Files.read(working).save_info.playtime_ms >= resumed + 8 and Files.read(working).spirit_stones == map.loadout.spirit_stones, "outgoing progress and resumed time are persisted")
		check(FileAccess.get_sha256(Slots.quick_path()) == quick_hash and FileAccess.get_sha256(manual) == manual_hash, "both load targets remain byte-identical")
		if not via_browser:
			check(DirAccess.remove_absolute(Slots.quick_path() + ".tmp") == OK, "unblock queued quick save")
			playtime._process(5.1)
			check(Checkpoints.pending_quick.is_empty() and Files.read(Slots.quick_path()) == JSON.parse_string(JSON.stringify(queued)), "safe map retries the original checkpoint")
			quick_hash = FileAccess.get_sha256(Slots.quick_path())
			check(DirAccess.make_dir_absolute(Slots.quick_path() + ".tmp") == OK, "block second checkpoint")
			map.loadout.spirit_stones = 64
			Checkpoints.after_action(map.loadout, working, "trade_buy")
			queued = Checkpoints.pending_quick.duplicate(true)
			check(queued.get("spirit_stones") == 64, "queue distinct checkpoint before the list load")
	check(DirAccess.remove_absolute(Slots.quick_path() + ".tmp") == OK, "unblock queued quick save")
	controller.reject = false
	controller.browser.load_button.pressed.emit()
	while is_instance_valid(map) or root.has_node("GameLoadingOverlay"): await process_frame
	await settle()
	check(current_scene.staged_startup and current_scene.loadout.spirit_stones == 42 and Meta.active_path == working and Session.active_path == working and FileAccess.get_sha256(manual) == manual_hash, "retry loads the manual target through the real router")
	playtime._process(5.1)
	check(Checkpoints.pending_quick.is_empty() and FileAccess.get_sha256(Slots.quick_path()) == quick_hash, "successful handoff cancels the old session's second pending checkpoint")
	print("SAVE_BROWSER_LOAD_ROLLBACK: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
