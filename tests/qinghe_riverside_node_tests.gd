extends "res://tests/character_outings_tests.gd"
const TOWN := "base.map.quyu.qingshizhen"
const BANK := TOWN+".point.n39"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory="res://artifacts/qinghe-riverside-node-20261129/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path=directory+"auto.json"
	Session.index_path=directory+"session.json"
	Session.clear_selection()
	path=Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	await switch_to("qingshizhen",32)
	map.set_process(false)
	check(map.travel.node_positions.size()==37 and map.content.get_node("Routes").get_child_count()==51,"37 nodes and 51 routes")
	check(map.travel.node_positions[BANK].distance_to(Vector2(2220,678))<0.01,"annotated riverside stair position")
	var route: MapRoute=map.content.get_node("Routes/R54_N32_N39")
	check(route.get_node(route.start_point).name=="N32" and route.get_node(route.end_point).name=="N39","new clinic-to-stairs branch")
	check(route.curve.get_point_position(0).distance_to(map.travel.node_positions[TOWN+".point.n32"])<0.01 and route.curve.get_point_position(1).distance_to(map.travel.node_positions[BANK])<0.01,"new curve endpoints match nodes")
	map.travel.exploration_enabled=false
	check(map.travel.shortest_path(TOWN+".point.n32",BANK).size()==1 and map.travel.shortest_path(BANK,TOWN+".point.n32").size()==1,"new branch traversable both directions")
	var fixture:=state.snapshot()
	var saved: Dictionary=fixture.quests[Q.QINGHE]
	saved.accepted_location=Q.data.quests[Q.QINGHE].accepted_location
	saved.outing_started=true
	saved.done=["invite","tree"]
	fixture.quest_tracking.ids=[Q.QINGHE]
	var old_river: Dictionary=saved.duplicate(true)
	old_river.active="river"
	old_river.line=4
	old_river.location={"map_id":TOWN,"point_id":TOWN+".point.n06"}
	var migrated:=Q.normalized(old_river,Q.QINGHE)
	check(Q.valid(Q.QINGHE,migrated) and migrated.location.point_id==BANK and migrated.line==4,"old shallow-water dialogue migrates with cursor")
	check(state.restore(fixture).is_empty(),"ready for riverside fixture")
	check(Q.interaction(state,TOWN,TOWN+".point.n06").get("id","")!=Q.QINGHE,"old bank no longer triggers Qinghe")
	check(QuestTracking.targets(entry(Q.QINGHE))[0].point_id==BANK,"tracked goal targets new bank")
	check(BANK in Q.marker_points(state,TOWN),"new bank has story marker")
	check(map.travel.request_destination(BANK),"walk new branch")
	map.travel.advance(100)
	check(map.travel.current_node_id==BANK and Q.story(state,Q.QINGHE).active=="river","walking reaches river scene")
	image_is(Q.QINGHE,"map-event-z9-3a")
	finish_outing_scene(Q.QINGHE,"river")
	check(Q.story(state,Q.QINGHE).active=="skipping" and map.travel.current_node_id==BANK,"skipping continues without moving")
	image_is(Q.QINGHE,"map-event-z9-3b")
	map._advance_dialogue()
	var historic:=state.snapshot()
	historic.quests[Q.QINGHE].location.point_id=TOWN+".point.n06"
	historic.map_location={"map_id":TOWN,"point_id":TOWN+".point.n06"}
	check(state.restore(historic).is_empty(),"old unfinished skipping save migrates")
	check(Q.story(state,Q.QINGHE).location.point_id==BANK and Q.story(state,Q.QINGHE).line==1 and state.map_location.point_id.ends_with(".n06"),"old cursor preserved without teleport")
	check(MapLoadoutStore.save(state,path).is_empty(),"save migrated scene")
	await switch_to("qingshizhen",39)
	check(Q.story(state,Q.QINGHE).active=="skipping" and Q.story(state,Q.QINGHE).line==1,"disk reload continues at new bank")
	finish_outing_scene(Q.QINGHE,"skipping")
	check(QuestTracking.targets(entry(Q.QINGHE))[0].point_id==TOWN+".point.n32","after river objective returns to clinic")
	Meta.stop()
	map.deactivate_location()
	map.free()
	await settle()
	if DisplayServer.get_name()!="headless":
		root.content_scale_size=Vector2i.ZERO
		root.size=Vector2i(871,540)
		var preview: Node2D=load("res://scenes/maps/qingshizhen_layout.tscn").instantiate()
		root.add_child(preview)
		preview.scale=Vector2.ONE*0.96376
		preview.position=Vector2(380,292)-Vector2(2090.9,650.24)*preview.scale
		await settle()
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(directory+"riverside.png")==OK,"save branch preview")
		preview.queue_free()
		await settle()
	print("Qinghe riverside: %d checks, %d failures; %s"%[checks,failures,directory])
	quit(1 if failures else 0)
