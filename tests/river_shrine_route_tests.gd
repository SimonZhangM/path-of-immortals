extends "res://tests/river_quest_tests.gd"
## Only the uphill R02 crossing during the escape should interrupt travel.

const FORK := RiverQuest.RIVER+".point.n03"
const GATE := RiverQuest.RIVER+".point.n02"
const BLUE_DOT := Vector2(674,439)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/river-shrine-route-20261217/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,RiverQuest.RIVER,3)
	await switch_to("qingshihewan",3)
	if not map.startup_error.is_empty(): quit(1); return
	check(not RiverQuest.washed_path_available(state),"no crossing dialogue before main two")
	var fixture := state.snapshot()
	for goal: Dictionary in QuestState.definition.objectives:
		fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[RiverQuest.ID].done = ["traces","injured"]
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	check(state.restore(fixture).is_empty(),"ready to discover the shrine")
	arrive(3)
	finish_scene("detour")
	check(not RiverQuest.command(state,path,"begin","washed_path").is_empty(),"standing at the fork cannot start the route scene")
	var reverse := RiverQuest.washed_path_trip()
	reverse.from = GATE
	reverse.to = FORK
	check(not RiverQuest.command(state,path,"begin_route","washed_path",reverse).is_empty(),"return direction rejected")
	check(map.travel.request_destination(GATE),"walk toward shrine")
	map.travel.advance(100.0/map.travel.walk_speed)
	check(not map.event_state.is_active() and not map.travel.paused,"first steps do not interrupt travel")
	map.inventory_save_path = directory+"missing/failed.json"
	map.travel.advance(100)
	check(map.river_story_controller.retry_begin=="washed_path" and map.travel.paused,"failed save pauses on the bend")
	map.inventory_save_path = path
	map._advance_dialogue()
	var bend: Vector2 = map.travel.map_position
	check(bend.distance_to(BLUE_DOT)<4 and map.travel.current_node_id==FORK and map.travel.mode=="walk","blue dot on the existing curve")
	check(map.dialogue.visible and not map.is_exit_open() and RiverQuest.story(state).active=="washed_path","dialogue before transfer")
	check(GATE not in state.map_visited[RiverQuest.RIVER],"entrance not recorded early")
	map._advance_dialogue()
	check(RiverQuest.story(state).line==1 and map.event_state.current_line().contains("大雨"),"saved rain line")
	await shot("washed-path")
	await switch_to("qingshihewan",3)
	check(map.travel.paused and map.travel.map_position.distance_to(bend)<0.1 and map.player.position.distance_to(bend)<0.1,"reload at the same spot")
	check(map.dialogue.visible and RiverQuest.story(state).line==1,"resume the same line")
	finish_scene("washed_path")
	check(map.travel.map_position.distance_to(bend)<0.1 and not map.travel.paused and not map.is_exit_open(),"finish without jumping to the gate")
	map.travel.advance(100)
	check(map.travel.current_node_id==GATE and map.is_exit_open() and not RiverQuest.done(state,"entrance"),"continue to normal exit confirmation")
	map._cancel_exit()
	check(map.travel.request_destination(FORK),"walk back after cancelling")
	map.travel.advance(100)
	check(map.travel.current_node_id==FORK and not map.event_state.is_active(),"no downhill repeat")
	check(map.travel.request_destination(GATE),"approach again")
	map.travel.advance(100)
	check(map.is_exit_open() and RiverQuest.story(state).done.count("washed_path")==1,"no repeat on second approach")
	Meta.stop()
	map.deactivate_location()
	map.free()
	print("RIVER_SHRINE_ROUTE: %d checks, %d failures, %s"%[checks,failures,directory])
	quit(1 if failures else 0)
