extends SceneTree
const MAP := "base.map.quyu.baishacun"
const OUT := "res://artifacts/baishacun-dock-junction-20261129/"
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",message)
func settle() -> void:
	for i in 6: await process_frame
func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	MapLoadoutStore.GameSaveSession.index_path=OUT+"index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	var map=load("res://scenes/maps/baishacun.tscn").instantiate()
	map.inventory_save_path=""
	map.defer_map_music=true
	root.add_child(map)
	await settle()
	check(map.startup_error.is_empty(),"actual village startup: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	map.set_process(false)
	var positions: Dictionary=map.travel.node_positions
	check(positions.size()==22 and map.content.get_node("Routes").get_child_count()==26,"22 nodes / 26 routes")
	var junction: String=MAP+".point.n22"
	check(positions[junction].distance_to(Vector2(2091.3,582.96))<0.01,"red dot coordinate")
	check(not map.event_registry.by_point.has(junction),"ordinary node with no added event")
	check(not map.content.get_node("Points/N22").has_node("Sign"),"ordinary marker without extra sign")
	var edges: Array[Dictionary]=[]
	for route: MapRoute in map.content.get_node("Routes").get_children():
		var start: String=route.get_node(route.start_point).point_id
		var end: String=route.get_node(route.end_point).point_id
		edges.append({"id":route.route_id,"from":start,"to":end,"curve":route.curve})
		check(route.curve.get_point_position(0).distance_to(positions[start])<0.01 and route.curve.get_point_position(route.curve.point_count-1).distance_to(positions[end])<0.01,"aligned curve "+route.name)
	var travel:=MapTravelState.new()
	check(travel.configure(positions,edges,MAP+".point.n01",200,300).is_empty(),"detached travel topology")
	var neighbors: Array=travel.adjacency[junction].map(func(edge): return edge.to)
	check(neighbors.size()==3 and [15,16,21].all(func(n):return MAP+".point.n"+str(n) in neighbors),"junction joins all three marked points")
	check(not travel.adjacency[MAP+".point.n15"].any(func(edge):return edge.to==MAP+".point.n16"),"old lower direct edge removed")
	check(travel.adjacency[MAP+".point.n18"].any(func(edge):return edge.to==MAP+".point.n21"),"existing quest reef access retained")
	for id: String in positions:
		check(id==MAP+".point.n01" or not travel.shortest_path(MAP+".point.n01",id).is_empty(),"exit reaches "+id)
	if DisplayServer.get_name()=="headless":
		for pair in [[15,16],[16,15],[15,21],[21,15],[16,21],[21,16]]:
			var from_id: String=MAP+".point.n"+str(pair[0])
			var to_id: String=MAP+".point.n"+str(pair[1])
			check(travel.configure(positions,edges,from_id,200,300).is_empty(),"reset walk")
			var arrivals: Array[String]=[]
			var callback:=func(id: String): arrivals.append(id)
			travel.node_arrived.connect(callback)
			check(travel.request_destination(to_id),"route request")
			travel.advance(20.0)
			check(arrivals==[junction,to_id] and travel.current_node_id==to_id and travel.mode=="idle","walk via junction "+str(pair))
			travel.node_arrived.disconnect(callback)
	else:
		for point: MapRoutePoint in map.content.get_node("Points").get_children(): point.present_exploration(true,true)
		for route: MapRoute in map.content.get_node("Routes").get_children(): route.present_exploration(true,false,false,72)
		map.zoom_factor=2.0
		map._fit_map()
		map.content.position=map.map_viewport.size*0.5-Vector2(2080,570)*map.content.scale
		map._clamp_position()
		await settle()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT+"junction.png")
	MapLoadoutStore.SaveMetadata.stop()
	map.queue_free()
	await settle()
	print("BAISHACUN DOCK JUNCTION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
