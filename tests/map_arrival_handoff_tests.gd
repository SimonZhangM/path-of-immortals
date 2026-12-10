extends "res://tests/map_transfer_loading_tests.gd"
const Factory = preload("res://scripts/entry/new_game_state.gd")
const PreviewFiles = preload("res://scripts/entry/save_preview_files.gd")
var frozen_signs: Array = []
var herb_marked_in_preview := false

func observe_preview(viewport: Node) -> void:
	viewport.child_entered_tree.connect(func(art: Node):
		art.ready.connect(record_frozen_map.bind(art), CONNECT_ONE_SHOT)
	, CONNECT_ONE_SHOT)

func record_frozen_map(art: Node) -> void:
	frozen_signs.append([art.get_node("Points/N05/Sign").is_visible_in_tree(),
		art.get_node("Points/N16/Sign").is_visible_in_tree()])
	var marker := (SLOPE + ".point.n07").replace(".", "_")
	herb_marked_in_preview = art.has_node("QuestTargetMarkers/" + marker)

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
	var loaded := registry.load_base_content()
	check(loaded, "load registry: " + "; ".join(registry.errors))
	if not loaded:
		quit(1)
		return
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
	# Both chests have been opened. Only N05 reopens on the arrival day.
	raw.map_visited = raw.get("map_visited", {})
	raw.map_visited[SLOPE] = [SLOPE + ".point.n05", SLOPE + ".point.n07", SLOPE + ".point.n16"]
	raw.granted_rewards = raw.get("granted_rewards", {})
	raw.chest_cooldowns = {}
	for point: String in ["n05", "n16"]:
		var reward := "base.map_reward.xiyuanyaopo.chest_" + point
		var days := 1 if point == "n05" else 2
		raw.granted_rewards[reward] = {"item_id": MapGatheringRewards.SPIRIT_STONE_ID, "quantity": 1}
		raw.chest_cooldowns[reward] = {"cycle": 1, "remaining_days": days, "delay_days": 40,
			"ready_day": WorldCalendar.current_day(raw.calendar) + days}
	var herb := "base.map_event.xiyuanyaopo.gathering_n07"
	var harvest := "base.map_reward.xiyuanyaopo.gathering_n07.1"
	raw.gathering_offers = {herb: {"id": harvest, "item_id": "base.material.kuaiye", "quantity": 1,
		"method_id": "base.gathering.quick", "days": 1, "ready_day": WorldCalendar.current_day(raw.calendar) + 1}}
	raw.granted_rewards[harvest] = {"item_id": "base.material.kuaiye", "quantity": 1}
	raw.quest_tracking = {"ids": [MAIN], "shown": true}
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
	var capture := root.get_node("SavePreviewCapture")
	var rendered := DisplayServer.get_name() != "headless"
	if rendered:
		while capture.pending > 0: await process_frame
		capture.child_entered_tree.connect(observe_preview)
	var old_preview := PreviewFiles.find(quick)
	# The herb is still depleted on departure. Only a committed arrival may
	# publish its refreshed sign to the shared session.
	map.event_state.completed[herb] = true
	map.achievement_controller.advance(map, 0.4)
	check(map.loadout.achievements.recovery_usec == 400000 and Session.Files.read(save_path).achievements.recovery_usec == 0, "fraction lives in authoritative map before transfer")
	check(map._try_open_exit(map.travel.current_node_id), "open first departure")
	check(DirAccess.make_dir_absolute(save_path + ".tmp") == OK, "block only working save")
	await map._complete_exit()
	check(current_scene == map and map.exit_dialog.visible and map.can_process() and not map.is_queued_for_deletion(), "work failure leaves source playable and retryable")
	check(FileAccess.get_sha256(save_path) == old_work and FileAccess.get_sha256(quick) == old_quick and map.loadout.achievements.recovery_usec == 400000 and map.calendar_readout.caption.text.ends_with("正月初一"), "failed departure preserves both files, day one and partial recovery")
	check(map.event_state.completed.has(herb) and MapEventState.session_completed.has(herb), "failed staging keeps source session's sign records")
	if rendered:
		check(frozen_signs.is_empty() and not old_preview.is_empty() and PreviewFiles.find(quick) == old_preview, "failed arrival retains departure preview without a new capture")
	check(DirAccess.remove_absolute(save_path + ".tmp") == OK, "unblock work")
	await map._complete_exit()
	map = current_scene
	map.set_process(false)
	check(map.definition.id == SLOPE and map.calendar_readout.caption.text.ends_with("正月初二") and map.loadout.calendar.elapsed_days == 1, "first successful crossing reaches day two")
	check(not map.event_state.completed.has(herb) and not MapEventState.session_completed.has(herb), "commit publishes refreshed destination signs")
	if rendered:
		capture.child_entered_tree.disconnect(observe_preview)
		while capture.pending > 0: await process_frame
		check(frozen_signs == [[true, false]], "arrival preview shows reopened N05 and keeps waiting N16 hidden: " + str(frozen_signs))
		check(herb_marked_in_preview, "arrival preview includes the tracked herb that reopens on arrival")
		check(map.content.get_node("Points/N05/Sign").is_visible_in_tree() and not map.content.get_node("Points/N16/Sign").is_visible_in_tree(), "revealed map shows the same arrival-day chest signs")
		var arrival_preview := PreviewFiles.find(quick)
		check(not arrival_preview.is_empty() and arrival_preview == PreviewFiles.image_path(quick, FileAccess.get_sha256(quick)) and PreviewFiles.find(quick + ".bak") == old_preview, "arrival WebP matches new quick and backup keeps departure WebP")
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
