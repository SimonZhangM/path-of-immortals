extends SceneTree
const MAP := "base.map.quyu.qingshizhen"
const OUT := "res://artifacts/town-north-links-20261130/"
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path = OUT+"index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	AudioServer.set_bus_mute(0,true)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	for i in 6: await process_frame
	check(map.startup_error.is_empty(),"town starts: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	map.set_process(false)
	var positions: Dictionary = map.travel.node_positions
	check(positions.size()==37 and map.content.get_node("Routes").get_child_count()==51,"37 nodes, 51 routes")
	var edges: Array[Dictionary] = []
	for route: MapRoute in map.content.get_node("Routes").get_children():
		var start: String = route.get_node(route.start_point).point_id
		var end: String = route.get_node(route.end_point).point_id
		edges.append({"id":route.route_id,"from":start,"to":end,"curve":route.curve})
		check(route.curve.get_point_position(0).distance_to(positions[start])<0.01 and route.curve.get_point_position(route.curve.point_count-1).distance_to(positions[end])<0.01,"curve endpoints: "+route.name)
	var travel := MapTravelState.new()
	check(travel.configure(positions,edges,MAP+".point.n07",200,300).is_empty(),"valid travel graph")
	for id: String in positions:
		check(id==MAP+".point.n07" or not travel.shortest_path(MAP+".point.n07",id).is_empty(),"connected: "+id)
	for pair in [[7,9,55],[9,7,55],[7,8,56],[8,7,56],[36,2,57],[2,36,57]]:
		var start := MAP+".point.n%02d"%pair[0]
		var end := MAP+".point.n%02d"%pair[1]
		check(travel.configure(positions,edges,start,200,300).is_empty(),"configure walk")
		var path := travel.shortest_path(start,end)
		check(path.size()==1 and path[0].id==MAP+".route.r%d"%pair[2],"direct new route used")
		check(travel.request_destination(end),"walk request")
		travel.advance(30)
		check(travel.current_node_id==end and travel.mode=="idle" and travel.map_position.distance_to(positions[end])<0.01,"arrive on marked endpoint")
	check(map.content.has_node("Routes/R54_N32_N39"),"existing riverside branch preserved")
	MapLoadoutStore.SaveMetadata.stop()
	map.queue_free()
	for i in 6: await process_frame
	if DisplayServer.get_name()!="headless":
		root.content_scale_size = Vector2i.ZERO
		root.size = Vector2i(1170,520)
		var layout: Node2D = load("res://scenes/maps/qingshizhen_layout.tscn").instantiate()
		root.add_child(layout)
		layout.scale = Vector2.ONE*1.93
		layout.position = Vector2(274,342)-Vector2(1555,199)*1.93
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OUT+"routes.png")==OK,"save marked area preview")
		layout.queue_free()
		for i in 4: await process_frame
	print("TOWN NORTH LINKS: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
