extends "res://tests/qingheyuan_tests.gd"

const SECT := "base.map.quyu.qinglanzong"
const RESIDENCE := SECT+".point.n33"
const ENTRANCE := SECT+".point.n03"
const LINK := SECT+".route.r35"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output="res://artifacts/qinglanzong-residence-node-20261123"
	DirAccess.make_dir_recursive_absolute(output)
	save_path=output+"/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path=output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(1920,1080)
	var map:=await boot("qinglanzong",ENTRANCE)
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	var routes: Node=map.content.get_node("Routes")
	var point: MapRoutePoint=map.content.get_node("Points/N33")
	var link: MapRoute=routes.get_node("R35_N03_N33")
	check(map.travel.node_positions.size()==31 and routes.get_child_count()==33,"one residence node and route added")
	check(point.position==Vector2(710,1982) and point.location_note=="我的住所","residence at annotated doorway")
	check(point.get_node("Sign/RestIcon").texture.atlas.resource_path=="res://assets/map-icon-zijia.webp","reuse town home sign")
	check(map.sign_tooltip.location_name(point.get_node("Sign"))=="我的住所","existing tooltip reads personal residence name")
	check(link.route_id==LINK and link.get_node(link.start_point).point_id==ENTRANCE and link.get_node(link.end_point).point_id==RESIDENCE,"new link connects dormitory entrance to residence")
	check(QinglanDepartureQuest.data.locations.residence.point_id==ENTRANCE,"existing settlement story retains its arrival node")
	check(map.event_registry.by_point.get(RESIDENCE)=="base.map_event.qinglanzong.home_rest","approved home service registered")
	var edges: Array[Dictionary]=[]
	for route: MapRoute in routes.get_children():
		var a: MapRoutePoint=route.get_node(route.start_point)
		var b: MapRoutePoint=route.get_node(route.end_point)
		edges.append({"id":route.route_id,"from":a.point_id,"to":b.point_id,"curve":route.curve})
	var travel:=MapTravelState.new()
	check(travel.configure(map.travel.node_positions,edges,ENTRANCE,100,180).is_empty(),"runtime graph accepts all curve endpoints")
	check(travel.adjacency[RESIDENCE].size()==1,"new residence is a single branch")
	for pair in [[ENTRANCE,RESIDENCE],[RESIDENCE,ENTRANCE]]:
		var path:=travel.shortest_path(pair[0],pair[1])
		check(path.size()==1 and path[0].id==LINK,"direct route in each direction")
		travel.current_node_id=pair[0]
		travel.map_position=travel.node_positions[pair[0]]
		check(travel.request_destination(pair[1]),"request residence route")
		for tick in 100:
			travel.advance(0.125)
			if travel.mode=="idle": break
		check(travel.current_node_id==pair[1] and travel.map_position.is_equal_approx(travel.node_positions[pair[1]]),"arrives at requested endpoint")
	check(not travel.shortest_path(SECT+".point.n01",RESIDENCE).is_empty(),"residence reachable from region entrance")
	place(map,RESIDENCE)
	check(map._save_loadout().is_empty(),"new location saves in isolated file")
	var candidate:=MapLoadoutStore.candidate(map.loadout)
	check(candidate.error.is_empty(),"reload candidate configured")
	if not candidate.error.is_empty(): quit(1); return
	check(MapLoadoutStore.load_into(candidate.state,save_path).is_empty() and candidate.state.map_location.get("point_id")==RESIDENCE,"new location survives save reload")
	for p: MapRoutePoint in map.content.get_node("Points").get_children(): p.present_exploration(true,true)
	for route: MapRoute in routes.get_children(): route.present_exploration(true,false,false,72)
	map.content.scale=Vector2.ONE*1.05
	map.content.position=map.map_viewport.size*0.5-Vector2(930,1980)*map.content.scale
	map._clamp_position()
	await capture("residence-route-1080")
	FileAccess.open(output+"/validation.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"point":RESIDENCE,"route":LINK,"mouse_checks":false},"\t"))
	print("QINGLAN RESIDENCE: %d checks; %d failures" % [checks,failures])
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
