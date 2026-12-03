extends "res://tests/map_transfer_loading_tests.gd"
const Factory = preload("res://scripts/entry/new_game_state.gd")

func run() -> void:
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"quick_save": true, "background_pause": false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0, true)
	var directory := "user://handoff-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Session.Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "index.json"
	Session.clear_selection()
	save_path = Session.Slots.working_path()
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "load registry")
	var details := {"full_name": "何青", "gender": "female", "root_selection": {"elements": ["wood", "water"]}}
	var created := Factory.create(details, registry)
	check(created.error.is_empty(), "formal new character")
	var raw: Dictionary = created.state.snapshot()
	check(raw.calendar.elapsed_days == 0 and WorldCalendar.date_text(raw.calendar).ends_with("正月初一"), "formal calendar starts on day one")
	# Set only the prerequisites for testing the first road and an earned recovery tick.
	raw.map_location = {"map_id": TOWN, "point_id": TOWN + ".point.n04"}
	raw.quests[MAIN].counts = {"talk": 1, "visit": 1, "kuaiye": 0, "xilutai": 0, "deliver": 0}
	raw.quests[MAIN].story = QuestStory.initial()
	raw.quests[MAIN].story.done = ["wake", "morning", "slope", "see_kuaiye", "see_xilutai"]
	raw.achievements.counters.kills = 200
	raw.growth.resources.hp -= 500
	check(Session.Files.write(save_path, raw) == OK, "seed departure")
	map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = save_path
	map.staged_startup = true
	map.defer_optional_views = true
	map.defer_map_music = true
	root.add_child(map)
	await map.initialize_staged()
	current_scene = map
	map.set_process(false)
	place(TOWN + ".point.n04")
	check(map.startup_error.is_empty() and map.calendar_readout.caption.text.ends_with("正月初一"), "town HUD day one")
	check(map.achievement_controller.claim(map, "base.achievement.vitality.1").is_empty() and map._save_loadout().is_empty(), "persist earned recovery before the partial second")
	var quick := Session.Slots.quick_path()
	check(map.Checkpoints.quick_save_now(map.loadout, save_path).is_empty(), "seed visible departure")
	var old_work := FileAccess.get_sha256(save_path)
	var old_quick := FileAccess.get_sha256(quick)
	# The previous visit can still mark a slope herb depleted after its deadline
	# elapsed in town. Only a committed visit should publish its refreshed sign.
	var herb := "base.map_event.xiyuanyaopo.gathering_n07"
	map.event_state.completed[herb] = true
	map.achievement_controller.advance(map, 0.4)
	check(map.loadout.achievements.recovery_usec == 400000 and Session.Files.read(save_path).achievements.recovery_usec == 0, "fraction lives in authoritative map before transfer")
	check(map._try_open_exit(map.travel.current_node_id), "open first departure")
	check(DirAccess.make_dir_absolute(save_path + ".tmp") == OK, "block only working save")
	await map._complete_exit()
	check(current_scene == map and map.exit_dialog.visible and map.can_process() and not map.is_queued_for_deletion(), "work failure leaves source playable and retryable")
	check(FileAccess.get_sha256(save_path) == old_work and FileAccess.get_sha256(quick) == old_quick and map.loadout.achievements.recovery_usec == 400000 and map.calendar_readout.caption.text.ends_with("正月初一"), "failed departure preserves both files, day one and partial recovery")
	check(map.event_state.completed.has(herb) and MapEventState.session_completed.has(herb), "failed staging keeps source session's sign records")
	check(DirAccess.remove_absolute(save_path + ".tmp") == OK, "unblock work")
	await map._complete_exit()
	map = current_scene
	map.set_process(false)
	check(map.definition.id == SLOPE and map.calendar_readout.caption.text.ends_with("正月初二") and map.loadout.calendar.elapsed_days == 1, "first successful crossing reaches day two")
	check(not map.event_state.completed.has(herb) and not MapEventState.session_completed.has(herb), "commit publishes refreshed destination signs")
	for path: String in [save_path, quick]:
		var disk := Session.Files.read(path)
		check(disk.map_location == map.loadout.map_location and WorldCalendar.normalized(disk.calendar) == map.loadout.calendar and disk.achievements.recovery_usec == 400000, "arrival and exact partial recovery saved in " + path)
	var hp: int = map.loadout.growth.resources.hp
	map.achievement_controller.advance(map, 0.3)
	check(map.loadout.growth.resources.hp == hp and map.loadout.achievements.recovery_usec == 700000, "no premature recovery after handoff")
	map.achievement_controller.advance(map, 0.3)
	check(map.loadout.growth.resources.hp > hp and map.loadout.achievements.recovery_usec == 0, "one full eligible second recovers HP")
	old_quick = FileAccess.get_sha256(quick)
	root.get_node("GameSettings").apply_values({"quick_save": false})
	place(SLOPE + ".point.n01")
	check(map._try_open_exit(map.travel.current_node_id), "open return with automatic quick disabled")
	check(DirAccess.make_dir_absolute(save_path + ".tmp") == OK, "block work on return")
	await map._complete_exit()
	check(current_scene == map and map.exit_dialog.visible and map.loadout.calendar.elapsed_days == 1 and FileAccess.get_sha256(quick) == old_quick, "disabled quick still requires working commit")
	check(DirAccess.remove_absolute(save_path + ".tmp") == OK, "unblock return")
	await map._complete_exit()
	map = current_scene
	check(map.definition.id == TOWN and map.calendar_readout.caption.text.ends_with("正月初三") and WorldCalendar.normalized(Session.Files.read(save_path).calendar) == map.loadout.calendar and FileAccess.get_sha256(quick) == old_quick, "disabled quick advances only working state on successful return")
	# Reload the visible quick through the game's actual resume router.
	map.deactivate_location()
	map.queue_free()
	await settle()
	check(Session.begin_resume(quick), "resume from persisted day two quick")
	var router = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(router)
	current_scene = router
	var deadline := Time.get_ticks_msec() + 20000
	while is_instance_valid(router) and Time.get_ticks_msec() < deadline: await process_frame
	map = current_scene
	check(map.definition.id == SLOPE and map.calendar_readout.caption.text.ends_with("正月初二") and Session.Files.read(save_path).calendar.elapsed_days == 1, "resume restores slope day two without a travel charge")
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("MAP ARRIVAL HANDOFF: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
