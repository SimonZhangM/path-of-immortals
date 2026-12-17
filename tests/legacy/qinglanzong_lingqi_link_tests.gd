extends "res://tests/qingheyuan_tests.gd"

const SECT := "base.map.quyu.qinglanzong"
const LINK := SECT+".route.r31"

func run() -> void:
	output="res://artifacts/sect-lingqi-link-20261122"
	DirAccess.make_dir_recursive_absolute(output)
	save_path=output+"/session.json"
	MapLoadoutStore.GameSaveSession.index_path=output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(1920,1080)
	var map := await boot("qinglanzong",SECT+".point.n09")
	if not map.startup_error.is_empty(): quit(1); return
	var routes: Node=map.content.get_node("Routes")
	check(map.travel.node_positions.size()==29 and routes.get_child_count()==31,"new edge without adding or removing nodes")
	var link: MapRoute=routes.get_node("R31_N10_N11")
	check(link.route_id==LINK,"new route has stable unused ID")
	check(link.curve.get_point_position(0)==Vector2(1418,1174) and link.curve.get_point_position(link.curve.point_count-1)==Vector2(1663,1120),"red line endpoints connect existing markers")
	var edges: Array[Dictionary]=[]
	var previous_edges: Array[Dictionary]=[]
	for route: MapRoute in routes.get_children():
		var a: MapRoutePoint=route.get_node(route.start_point)
		var b: MapRoutePoint=route.get_node(route.end_point)
		var edge := {"id":route.route_id,"from":a.point_id,"to":b.point_id,"curve":route.curve}
		edges.append(edge)
		if route.route_id!=LINK: previous_edges.append(edge)
	var travel := MapTravelState.new()
	check(travel.configure(map.travel.node_positions,edges,SECT+".point.n10",100,180).is_empty(),"runtime curves configure navigation")
	var previous := MapTravelState.new()
	check(previous.configure(map.travel.node_positions,previous_edges,SECT+".point.n10",100,180).is_empty(),"original graph retained")
	var old_path := previous.shortest_path(SECT+".point.n10",SECT+".point.n11")
	check(old_path.size()==2 and old_path[0].to==SECT+".point.n09","old route detoured through lower fork")
	check(link.curve.get_baked_length()<float(old_path[0].length)+float(old_path[1].length),"new route is shorter than old detour")
	for pair in [["n10","n11"],["n11","n10"]]:
		var start: String=SECT+".point."+pair[0]
		var finish: String=SECT+".point."+pair[1]
		var path := travel.shortest_path(start,finish)
		check(path.size()==1 and path[0].id==LINK,"direct shortest path "+pair[0]+" to "+pair[1])
		travel.current_node_id=start
		travel.map_position=travel.node_positions[start]
		check(travel.request_destination(finish),"request new path "+pair[0])
		for tick in 100:
			travel.advance(0.125)
			if travel.mode=="idle": break
		check(travel.mode=="idle" and travel.current_node_id==finish and travel.map_position.is_equal_approx(travel.node_positions[finish]),"walk arrives at opposite endpoint "+pair[1])
	# Static screenshot of the same gameplay route and exploration styling.
	for point: MapRoutePoint in map.content.get_node("Points").get_children(): point.present_exploration(true,true)
	for route: MapRoute in routes.get_children(): route.present_exploration(true,false,false,72)
	map.content.scale=Vector2.ONE*0.96
	map.content.position=map.map_viewport.size*0.5-Vector2(1550,1120)*map.content.scale
	map._clamp_position()
	await capture("lingqi-link-1920")
	var start_screen := link.to_global(link.curve.get_point_position(0))
	var end_screen := link.to_global(link.curve.get_point_position(link.curve.point_count-1))
	FileAccess.open(output+"/validation.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"route":LINK,"length":link.curve.get_baked_length(),"screen_endpoints":[[start_screen.x,start_screen.y],[end_screen.x,end_screen.y]],"mouse_checks":false},"\t"))
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
