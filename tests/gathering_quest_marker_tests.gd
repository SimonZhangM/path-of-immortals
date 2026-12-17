extends "res://tests/single_task_tracking_tests.gd"
## Actual harvest confirmation and marker refresh, using isolated saves only.
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const SLOPE := "base.map.quyu.xiyuanyaopo"

func marked(point_id: String) -> bool:
	for marker: Node in map.quest_tracker_controller.markers.get_children():
		if marker.get_meta("point_id","")==point_id: return true
	return false

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	output = "res://artifacts/gathering-quest-markers-20261128/run-%d"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(output)
	Slots.auto_path = output+"/auto.json"
	Session.index_path = output+"/index.json"
	Session.clear_selection()
	save_path = Slots.working_path()
	MapEventState.session_completed.clear()
	map = load("res://scenes/maps/xiyuanyaopo.tscn").instantiate()
	map.inventory_save_path = save_path
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	map.set_process(false)
	check(map.startup_error.is_empty(),"actual slope starts")
	if not map.startup_error.is_empty(): quit(1); return
	map.quest_story_controller.set_process(false)
	await settle()
	var raw: Dictionary = map.loadout.snapshot()
	for key: String in raw.quests[MAIN].counts: raw.quests[MAIN].counts[key] = 0
	raw.quests[MAIN].counts.talk = 1
	raw.quests[MAIN].counts.visit = 1
	raw.quests[MAIN].story = QuestStory.initial()
	raw.quests[MAIN].story.done = ["wake","morning","slope","see_kuaiye","see_xilutai"]
	raw.quest_tracking = {"ids":[MAIN],"shown":false}
	check(map.loadout.restore(raw).is_empty(),"restore active collection")
	check(map.quest_tracker_controller.markers.get_child_count()==4,"four initial gathering markers")
	for suffix: String in ["n07","n13"]:
		var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/xiyuanyaopo_gathering_"+suffix+".json"))
		map.travel.current_node_id = event.point_id
		map.player.position = map.travel.node_positions[event.point_id]
		check(map._start_registered_event(event.point_id,"click",true),"open herb node "+suffix)
		map._cancel_gathering()
		check(marked(event.point_id),"cancel before harvesting preserves marker")
		check(map._start_registered_event(event.point_id,"click",true),"reopen herb node")
		var rng := RandomNumberGenerator.new()
		rng.seed = 33
		check(MapGatheringRewards.prepare(map.loadout,event,"base.gathering.quick",save_path,rng).is_empty(),"prepare actual partial harvest")
		var offer: Dictionary = map.loadout.gathering_offers[event.id]
		check(int(offer.quantity)<3,"quick harvest is below task requirement")
		map._show_gathering_result()
		check(marked(event.point_id),"unclaimed result keeps marker")
		var before: Dictionary = map.loadout.snapshot()
		map.inventory_save_path = output
		map._accept_gathering()
		check(map.loadout.snapshot()==before and not map.event_state.completed.has(event.id) and marked(event.point_id),"failed save preserves reward and marker")
		map.inventory_save_path = save_path
		map._accept_gathering()
		check(map.loadout.has_reward(offer.id) and map.event_state.completed.has(event.id),"successful claim exhausts node")
		check(not marked(event.point_id),"exhausted node marker disappears immediately")
		var alternate := SLOPE+".point."+("n12" if suffix=="n07" else "n18")
		check(marked(alternate),"other available node of same herb stays marked")
		check(QuestState.stage(map.loadout.quests)=="gathering","partial collection remains unfinished")
		check(map.loadout.restore(JSON.parse_string(FileAccess.get_file_as_string(save_path))).is_empty(),"reload partial collection")
		check(not marked(event.point_id),"same-session reload respects exhausted node")
		var entry: Dictionary = QuestTracking.entries(map.loadout)[0]
		check(not map.quest_tracker_controller._available_markers(entry).any(func(target: Dictionary): return target.point_id==event.point_id),"locate shares filtered targets")
	check(map.quest_tracker_controller.markers.get_child_count()==2,"only two unharvested alternatives remain")
	# Persisted 30-day gathering respawn makes unfinished targets eligible again on schedule.
	check(map.loadout.advance_days(MapRespawnRules.gathering_days(),"test.marker.respawn").is_empty(),"advance gathering respawn window")
	map._sync_calendar(false)
	map.quest_tracker_controller.refresh()
	check(map.quest_tracker_controller.markers.get_child_count()==4,"respawned unfinished targets become eligible again")
	raw = map.loadout.snapshot()
	raw.quests[MAIN].counts.kuaiye = 3
	check(map.loadout.restore(raw).is_empty(),"finish one material")
	check(map.quest_tracker_controller.markers.get_child_count()==2,"completed material hides both source markers")
	raw.quests[MAIN].counts.xilutai = 3
	check(map.loadout.restore(raw).is_empty(),"finish both materials")
	check(map.quest_tracker_controller.markers.get_child_count()==1 and marked(SLOPE+".point.n01"),"all herbs ready redirects to town exit")
	map.queue_free()
	await settle()
	print("GATHERING QUEST MARKERS: %d checks, %d failures"%[checks,failures])
	print("OUTPUT: "+output)
	quit(1 if failures else 0)
