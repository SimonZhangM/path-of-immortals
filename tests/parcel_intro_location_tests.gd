extends "res://tests/mountain_side_quests_tests.gd"
const TOWN := "base.map.quyu.qingshizhen"
const NEW := TOWN+".point.n06"
const STREET := TOWN+".point.n08"
const OLD := TOWN+".point.n10"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory="user://parcel-intro-location/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path=directory+"auto.json"
	Session.index_path=directory+"session.json"
	Session.clear_selection()
	path=Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	seed_quest_save(path,RiverQuest.TOWN,10)
	await switch_to("qingshizhen",10)
	check(Q.configuration_error().is_empty(),"quest data valid")
	check(not map.travel.adjacency[NEW].is_empty() and NEW not in map.definition.exploration.excluded_points,"father on an open town street")
	check(not Q.available(state,Q.PARCEL),"existing prerequisite remains locked")
	var fixture:=state.snapshot()
	fixture.quests[QinglanDepartureQuest.ID].accepted_location=QinglanDepartureQuest.data.accepted_location
	fixture.quests[QinglanDepartureQuest.ID].done=["mother","pharmacy","clinic","outpost"]
	fixture.quests[QinglanDepartureQuest.ID].token_received=true
	check(state.restore(fixture).is_empty(),"open mountain prerequisite")
	check(Q.interaction(state,TOWN,OLD).get("id","")!=Q.PARCEL,"old well no longer starts opening")
	check(Q.interaction(state,TOWN,NEW)=={"id":Q.PARCEL,"scene":"intro"},"new node offers opening")
	var markers := Q.marker_points(state,TOWN)
	check(NEW in markers and OLD not in markers and STREET not in markers,"opening marker at N06 only")
	arrive(6)
	check(Q.story(state,Q.PARCEL).active=="intro" and map.dialogue.visible,"actual arrival displays father dialogue")
	map._advance_dialogue()
	check(Q.story(state,Q.PARCEL).line==1,"dialogue advances normally")
	var old_save:=state.snapshot()
	old_save.quests[Q.PARCEL].location={"map_id":TOWN,"point_id":OLD}
	old_save.quests[Q.PARCEL].accepted_location="青石镇·水井边"
	old_save.map_location={"map_id":TOWN,"point_id":OLD}
	check(state.restore(old_save).is_empty(),"old unfinished opening accepted")
	check(Q.story(state,Q.PARCEL).location.point_id==NEW and Q.story(state,Q.PARCEL).line==1,"legacy cursor preserved at new destination")
	check(state.map_location.point_id==OLD,"legacy load does not teleport player")
	check(Q.story(state,Q.PARCEL).accepted_location=="青石镇·水井边","historical acceptance label preserved")
	var street_save := old_save.duplicate(true)
	street_save.quests[Q.PARCEL].location.point_id=STREET
	street_save.quests[Q.PARCEL].accepted_location="青石镇·北街路旁"
	street_save.map_location.point_id=STREET
	street_save.map_visited[TOWN]=[STREET,NEW]
	check(state.restore(street_save).is_empty(),"old street opening accepted")
	check(state.map_location.point_id==NEW and state.map_visited[TOWN]==[NEW],"hilltop migration deduplicates visits")
	check(Q.story(state,Q.PARCEL).location.point_id==NEW and Q.story(state,Q.PARCEL).line==1,"N08 opening cursor moves to N06")
	check(MapLoadoutStore.save(state,path).is_empty(),"persist migrated opening")
	await switch_to("qingshizhen",6)
	check(Q.story(state,Q.PARCEL).active=="intro" and Q.story(state,Q.PARCEL).line==1,"disk reload resumes cursor at new node")
	finish_side(Q.PARCEL)
	check("intro" in Q.story(state,Q.PARCEL).done,"opening completes")
	check(Q.interaction(state,TOWN,NEW).get("id","")!=Q.PARCEL,"completed opening does not repeat")
	var returning:=state.snapshot()
	returning.quests[Q.PARCEL].done=["intro","meet"]
	check(state.restore(returning).is_empty(),"legacy accepted task can continue")
	check(Q.interaction(state,TOWN,NEW)=={"id":Q.PARCEL,"scene":"parcel"},"return for parcel at N06")
	markers=Q.marker_points(state,TOWN)
	check(NEW in markers and OLD not in markers and STREET not in markers,"later objective points to N06")
	for step: String in ["parcel","after"]:
		var historic:=Q.initial()
		historic.accepted_location="青石镇·水井边"
		historic.active=step
		historic.line=1
		historic.location={"map_id":TOWN,"point_id":OLD}
		historic.done=["intro","meet"] if step=="parcel" else ["intro","meet","parcel","deliver"]
		historic.transfers=[] if step=="parcel" else ["parcel","deliver"]
		var migrated:=Q.normalized(historic,Q.PARCEL)
		check(Q.valid(Q.PARCEL,migrated),"legacy father scene stays valid "+step)
		check(migrated.location.point_id==NEW and migrated.line==1 and migrated.done==historic.done,"legacy father scene preserves progress "+step)
		historic.location.point_id=STREET
		migrated=Q.normalized(historic,Q.PARCEL)
		check(Q.valid(Q.PARCEL,migrated) and migrated.location.point_id==NEW and migrated.line==1 and migrated.done==historic.done and migrated.transfers==historic.transfers,"N08 father scene preserves progress and transfers "+step)
		if step=="after":
			var delivered := state.snapshot()
			delivered.quests[Q.PARCEL] = migrated
			check(state.restore(delivered).is_empty(),"resume at the original second line")
			var coins := state.spirit_stones
			check(Q.command(state,path,Q.PARCEL,"advance").is_empty() and Q.story(state,Q.PARCEL).line==2,"continue to the question about the shoes")
			check(MapLoadoutStore.load_into(state,path).is_empty() and "那双鞋" in Q.current_event(state,Q.PARCEL).lines[2],"new follow-up restores from disk")
			for i in 3: check(Q.command(state,path,Q.PARCEL,"advance").is_empty(),"finish optional visit")
			check("after" in Q.story(state,Q.PARCEL).done and not Q.scene_ready(state,Q.PARCEL,"after") and state.spirit_stones==coins,"one visit without another reward")
	var invalid:=old_save.duplicate(true)
	invalid.quests[Q.PARCEL].location.point_id=TOWN+".point.n09"
	check(not state.restore(invalid).is_empty(),"unrelated legacy location still rejected")
	Meta.stop()
	map.deactivate_location()
	map.free()
	await settle()
	print("Parcel intro location: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
