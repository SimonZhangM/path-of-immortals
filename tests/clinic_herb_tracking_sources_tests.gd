extends "res://tests/clinic_herb_quest_tests.gd"
## Real maps with isolated extra source fixtures; no player saves or mouse input.

func points() -> Array:
	var result := []
	for anchor in map.quest_tracker_controller.markers.get_children(): result.append(anchor.get_meta("point_id"))
	return result

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory="res://artifacts/clinic-herb-tracking-20261129/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path=directory+"auto.json"
	Session.index_path=directory+"session.json"
	Session.clear_selection()
	path=Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	await switch_to("qingshihewan",15)
	var fixture:=state.snapshot()
	fixture.quests[HerbQuest.ID]=HerbQuest.initial()
	fixture.quests[HerbQuest.ID].accepted_location=HerbQuest.data.accepted_location
	# Reproduce 2/3 with the delivery step already revealed, as in the screenshot.
	fixture.quests[HerbQuest.ID].delivery_revealed=true
	fixture.quest_tracking.ids=[HerbQuest.ID]
	fixture.bag_capacity=1000
	for unit: String in fixture.owned_units.keys():
		if fixture.owned_units[unit]==HerbQuest.data.item_id: fixture.owned_units.erase(unit)
	check(state.restore(fixture).is_empty(),"accepted herb task fixture")
	check(state.add_reward({"id":"base.map_reward.test.herb_tracking.two","item_id":HerbQuest.data.item_id,"quantity":2}).is_empty(),"two carried herbs")
	check(entry().objectives[0].current==2 and entry().objectives.size()==1 and entry().has_locked_next,"legacy revealed delivery hidden while only 2/3 carried")
	var shown: Label=map.quest_tracker_controller.tracker.find_child("CurrentObjectives",true,false)
	check(shown.text=="备齐止血草 2/3","actual tracker shows collection alone")
	var original_point:=RiverQuest.RIVER+".point.n04"
	check(points()==[original_point],"authored and discovered source deduplicated")
	check(MapLoadoutStore.save(state,path).is_empty(),"persist tracked quest")
	await switch_to("xiyuanyaopo",1)
	var controller=map.quest_tracker_controller
	check(points().size()==1 and points()[0]==map.definition.id+".point.n21","new authored blood-herb source marked")
	var sources: Array[String]=[map.definition.id+".point.n21"]
	var originals := {}
	for number: int in [7,12,13]:
		var point_id: String=map.definition.id+".point.n%02d"%number
		var event_id: String=map.event_registry.by_point[point_id]
		originals[event_id]=map.event_registry.events[event_id].duplicate(true)
		map.event_registry.events[event_id].item_id=HerbQuest.data.item_id
		sources.append(point_id)
	controller.refresh()
	check(points().size()==sources.size() and sources.all(func(p): return p in points()),"every new local blood-herb source marked instead of remote exit")
	var depleted: String=map.event_registry.by_point[sources[0]]
	var disabled: String=map.event_registry.by_point[sources[1]]
	map.event_state.completed[depleted]=true
	map._on_encounter_changed(depleted,false)
	map.event_registry.events[disabled].enabled=false
	map._sync_story_locked_signs()
	controller.refresh()
	check(points().size()==sources.size()-2 and sources[0] not in points() and sources[1] not in points(),"only activated matching sources remain")
	check(map.sign_motion.signs[sources[0]].finished and map.sign_motion.signs[sources[1]].finished,"hidden sources have inactive signs")
	map.event_state.completed.erase(depleted)
	map._on_encounter_changed(depleted,false)
	controller.refresh()
	check(points().size()==sources.size()-1 and sources[0] in points(),"reactivation restores source without changing tracked task")
	for point_id: String in sources: map.event_state.completed[map.event_registry.by_point[point_id]]=true
	controller.refresh()
	check(points().is_empty(),"all local sources inactive hides all pointers")
	controller.locate(entry())
	check(map.is_world_map_open(),"exhausted local sources guide to remote region on world map")
	map.set_world_map_open(false)
	for point_id: String in sources: map.event_state.completed.erase(map.event_registry.by_point[point_id])
	map.event_registry.events[disabled].enabled=true
	map._sync_story_locked_signs()
	controller.refresh()
	check(points().size()==sources.size(),"all local sources reactivate")
	check(state.add_reward({"id":"base.map_reward.test.herb_tracking.third","item_id":HerbQuest.data.item_id,"quantity":1}).is_empty(),"supply third herb")
	check(entry().objectives[0].completed and points()==[map.definition.id+".point.n01"],"enough herbs removes sources and guides toward clinic")
	check(not sources.any(func(p): return p in points()),"completed collection does not discover extra sources")
	shown=controller.tracker.find_child("CurrentObjectives",true,false)
	check(shown.text=="将止血草交给苏清禾","actual tracker switches to delivery alone at 3/3")
	var short_again:=state.snapshot()
	for unit: String in short_again.owned_units:
		if short_again.owned_units[unit]==HerbQuest.data.item_id:
			short_again.owned_units.erase(unit)
			break
	check(state.restore(short_again).is_empty(),"consume one herb after reaching 3/3")
	check(HerbQuest.story(state).delivery_revealed and entry().stage_id=="gathering" and entry().objectives.size()==1,"historic reveal does not bypass sequential goal")
	shown=controller.tracker.find_child("CurrentObjectives",true,false)
	check(shown.text=="备齐止血草 2/3" and points().size()==sources.size(),"tracker and markers return to collection together")
	check(MapLoadoutStore.save(state,path).is_empty() and state.restore(JSON.parse_string(FileAccess.get_file_as_string(path))).is_empty(),"reload shortage after historic reveal")
	check(QuestTracking.objectives(entry()).size()==1 and QuestTracking.objectives(entry())[0].id=="herb","reload still hides premature delivery")
	var finished:=state.snapshot()
	finished.quests[HerbQuest.ID].completed=true
	check(state.restore(finished).is_empty() and QuestTracking.objectives(entry()).is_empty(),"completed task remains complete despite consumed delivery herbs")
	for event_id: String in originals: map.event_registry.events[event_id]=originals[event_id]
	map.deactivate_location()
	map.free()
	state=null
	await settle()
	print("Clinic herb tracking sources: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
