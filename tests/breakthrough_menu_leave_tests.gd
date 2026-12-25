extends "res://tests/breakthrough_audio_tests.gd"

# Each action runs in its own process so the quit case can use the real SceneTree.quit.
func run() -> void:
	var action := OS.get_environment("BREAKTHROUGH_LEAVE_ACTION")
	if action.is_empty(): action = "quit" if DisplayServer.get_name()=="headless" else "main_menu"
	var terminal := OS.get_environment("BREAKTHROUGH_LEAVE_TERMINAL") == "1"
	if action not in ["main_menu", "quit"]: quit(2); return
	if not await prepare_audio_fixture("user://breakthrough-leave"): quit(1); return
	current_scene = map
	path = Slots.working_path()
	map.inventory_save_path = path
	var flow: RefCounted = map.breakthrough_session
	flow.runtime.save_path = path
	root.get_node("GameSettings").apply_values({"quick_save":true})
	check(flow.start(), "start eligible mortal in the open Baisha breakthrough panel")
	check(Files.write(Slots.quick_path(), state.snapshot()) == OK, "seed previous 01")
	Meta.start(path)
	var old_work := FileAccess.get_sha256(path)
	var old_quick := FileAccess.get_sha256(Slots.quick_path())
	var old_serial := int(state.growth.breakthrough_serial)
	if terminal: state.growth.breakthrough_attempt.progress = 19999
	check(DirAccess.make_dir_absolute(path + ".tmp") == OK, "block only the current working file")
	flow.advance(3.27)
	var expected: Dictionary = {}
	if terminal:
		check(flow.phase == "paused" and flow.runtime._pending_result != null and state.growth.realm == 0, "terminal save failed before publishing promotion")
		if flow.runtime._pending_result == null: quit(1); return
		expected = flow.runtime._pending_result.snapshot()
	else:
		check(flow.phase == "running" and flow.runtime.elapsed_usec() == 3000000 and flow.runtime.presentation_usec() == 3270000, "0.27 second is still waiting in the running simulator")
	await click(map.status_header.settings_button)
	check(map.is_system_menu_open() and map.is_breakthrough_open(), "gear opens system menu over the breakthrough")
	if not map.is_system_menu_open(): quit(1); return
	var menu: Control = map.system_menu_controller.menu
	await click(menu.buttons[action])
	check(not menu.busy and menu.message.text.contains("保存失败") and Meta.active_path == path and map._location_active, "blocked leave keeps active map and retryable menu")
	check(FileAccess.get_sha256(path) == old_work and FileAccess.get_sha256(Slots.quick_path()) == old_quick, "failed leave preserves working file and 01")
	if terminal:
		check(flow.runtime._pending_result != null and state.growth.breakthrough_serial == old_serial, "blocked retry retains unpublished terminal candidate")
	else:
		check(flow.runtime.elapsed_usec() == 3270000 and flow.phase == "paused", "blocked pause keeps the settled tail in memory")
		expected = state.snapshot()
	check(DirAccess.remove_absolute(path + ".tmp") == OK, "unblock the same working path")
	# The signal returns before teardown even when the real quit has already been requested.
	menu.buttons[action].pressed.emit()
	var saved := Files.read(path)
	var attempt: Dictionary = saved.growth.breakthrough_attempt
	var restored := MapLoadoutStore.candidate(state)
	check(restored.error.is_empty() and MapLoadoutStore.load_into(restored.state,path).is_empty(), "fresh model can load the committed working file")
	if terminal:
		check(attempt.phase == "succeeded" and saved.growth.breakthrough_serial == old_serial + 1, "quit or return committed one promotion before leaving")
		check(saved.growth == JSON.parse_string(JSON.stringify(expected.growth)) and saved.calendar == JSON.parse_string(JSON.stringify(expected.calendar)), "committed resources, calendar, elapsed time and receipt match the original candidate")
		var quick := Files.read(Slots.quick_path())
		check(quick.get("save_info",{}).get("checkpoint_reason") == "breakthrough_complete" and quick.growth == saved.growth, "retry produced the matching completion checkpoint")
	else:
		check(attempt.phase == "paused" and int(attempt.elapsed_usec) == 3270000, "working file is paused and includes exactly 3.27 seconds")
		check(saved.growth.resources == JSON.parse_string(JSON.stringify(expected.growth.resources)) and saved.growth.breakthrough_attempt.progress == expected.growth.breakthrough_attempt.progress and saved.calendar == JSON.parse_string(JSON.stringify(expected.calendar)), "retry retains the settled payment and calendar without replay")
		check(FileAccess.get_sha256(Slots.quick_path()) == old_quick, "ordinary pause keeps the previous 01")
	if action == "main_menu":
		while is_instance_valid(map) or root.has_node("MenuBlackTransition"): await process_frame
		check(current_scene.scene_file_path == "res://scenes/entry/start_menu.tscn", "real return reaches the main menu")
		current_scene.queue_free()
		await settle()
		await create_timer(0.3).timeout
	check(Meta.active_path.is_empty(), "original session stopped after saving")
	print("BREAKTHROUGH LEAVE ",action," terminal=",terminal,": ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
