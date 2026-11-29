extends "res://tests/qingheyuan_tests.gd"
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const SECT := "base.map.quyu.qinglanzong"
const PUPPET := SECT + ".point.n31"
const REST := SECT + ".point.n32"

func objective(map: Control) -> Dictionary:
	var rows := QuestTracking.objectives(Departure.display_entry(map.loadout, {}))
	check(rows.size() == 1, "one current objective")
	return rows[0]

func finish_story(map: Control) -> void:
	for i in 20:
		if Departure.story(map.loadout).active.is_empty(): return
		map._advance_dialogue()
	check(false, "dialogue must finish")

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglan-trial-rest-20261123"
	save_path = output + "/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)
	var map := await boot("qinglanzong", PUPPET)
	current_scene = map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	check(map.travel.node_positions.has(REST) and map.content.get_node("Routes").has_node("R34_N31_N32"), "trial rest node and connecting route are registered")
	check(map.content.get_node("Points/N32").position == Vector2(685, 2187) and map.travel.node_positions[REST].distance_to(Vector2(685, 2187)) < 0.01, "rest node matches blue circle")
	var edge: MapRoute = map.content.get_node("Routes/R34_N31_N32")
	check(edge.get_node(edge.start_point).point_id == PUPPET and edge.get_node(edge.end_point).point_id == REST, "red route joins puppet and rest")
	check(edge.curve.get_point_position(0).distance_to(map.travel.node_positions[PUPPET]) < 0.01 and edge.curve.get_point_position(edge.curve.point_count-1).distance_to(map.travel.node_positions[REST]) < 0.01, "curve endpoints snap to nodes")
	var raw: Dictionary = map.loadout.snapshot()
	var saved := Departure.initial()
	saved.accepted_location = Departure.data.accepted_location
	saved.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro"]
	saved.token_received = true
	raw.quests[Departure.ID] = saved
	raw.quest_tracking.ids = [Departure.ID]
	raw.quest_tracking.shown = true
	check(map.loadout.restore(raw).is_empty(), "pre-trial fixture restores")
	place(map, PUPPET)
	check(objective(map).targets[0].point_id == PUPPET, "before timeout targets puppet")
	# Record the same authoritative timeout hook used by MapBattleReturn.
	Departure.record_timeout(map.loadout, Departure.data.battle.id)
	check(Departure.needs_trial_rest(map.loadout), "timeout sets pending rest")
	check(MapLoadoutStore.save(map.loadout, save_path).is_empty(), "pending rest saved")
	map.qinglan_departure_controller.try_arrival(PUPPET)
	finish_story(map)
	check(objective(map).targets[0].point_id == REST and objective(map).text.contains("休息一次"), "timeout guidance targets rest node")
	check(Departure.display_entry(map.loadout, {}).stage_id == "trial_rest", "rest stage description selected")
	check(Departure.marker_points(map.loadout, SECT) == [REST], "only rest node has current trial marker")
	await capture("01-timeout-target-rest")
	# The new branch is reachable through real pathfinding and discovery.
	check(map.travel.request_destination(REST), "rest node reachable")
	map.travel.advance(10.0)
	await settle()
	check(map.travel.current_node_id == REST and Departure.needs_trial_rest(map.loadout), "arrival alone does not count")
	check(map.event_state.phase == "rest" and map.rest_dialog.visible, "first arrival opens configured rest service")
	map._cancel_rest()
	check(map._try_start_event(REST, "click", true), "rest service can reopen deliberately")
	check(Departure.needs_trial_rest(map.loadout), "opening without completing rest keeps target")
	map._cancel_rest()
	map.deactivate_location()
	map.queue_free()
	await settle()
	map = await boot("qinglanzong")
	current_scene = map
	map.activate_location()
	await settle()
	check(map.travel.current_node_id == REST and Departure.needs_trial_rest(map.loadout), "rest guidance survives disk reload")
	# These parameters exist only in this test; the other task owns production rest config.
	var event := {"id":"base.map_event.qinglanzong.rest_n32","point_id":REST,"recovery_percent":1,"duration_days":1}
	var other := event.duplicate(true)
	other.point_id = SECT + ".point.n22"
	Departure.record_rest(map.loadout, other)
	check(Departure.needs_trial_rest(map.loadout), "another site's event cannot satisfy targeted rest")
	map.player_status.resources.hp = map.player_status.maxima.hp * 0.4
	var before: Dictionary = map.loadout.snapshot()
	var before_resources: Dictionary = map.player_status.resources.duplicate(true)
	var result := MapTimeActions.rest(map.loadout, map.player_status, event, output + "/missing/failure.json")
	check(not result.error.is_empty() and map.loadout.snapshot() == before and map.player_status.resources == before_resources, "failed save never completes rest or changes resources")
	result = MapTimeActions.rest(map.loadout, map.player_status, event, save_path)
	check(result.error.is_empty(), "one actual rest transaction succeeds")
	check(map.player_status.resources.hp < map.player_status.maxima.hp and not Departure.needs_trial_rest(map.loadout), "one partial rest suffices without full recovery")
	check(objective(map).targets[0].point_id == PUPPET and Departure.marker_points(map.loadout, SECT) == [PUPPET], "objective and marker switch back to puppet")
	check(not bool(disk().quests[Departure.ID].trial_needs_rest), "rest completion commits in same save")
	await capture("02-rest-target-puppet")
	place(map, PUPPET)
	Departure.record_timeout(map.loadout, Departure.data.battle.id)
	check(Departure.needs_trial_rest(map.loadout), "another timeout requests a new rest")
	map.qinglan_departure_controller.try_arrival(PUPPET)
	finish_story(map)
	Departure.record_victory(map.loadout, Departure.data.battle.id, 40_000_000)
	check(not Departure.needs_trial_rest(map.loadout) and objective(map).id == "registration", "actual success clears stale rest guidance")
	var legacy := saved.duplicate(true)
	legacy.erase("trial_needs_rest")
	check(Departure.valid(legacy) and not Departure.normalized(legacy).trial_needs_rest, "old saves default to no pending rest")
	legacy.trial_needs_rest = "yes"
	check(not Departure.valid(legacy), "invalid persisted type rejected")
	print("QINGLAN TRIAL REST: %d checks; %d failures" % [checks, failures])
	map.deactivate_location()
	map.queue_free()
	quit(1 if failures else 0)
