extends SceneTree

const OUTPUT := "res://artifacts/town-street-rewards-20261129/"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	root.get_node("SavePlaytime").set_process(false)
	preload("res://scripts/entry/game_save_session.gd").index_path = OUTPUT+"session.json"
	AudioServer.set_bus_mute(0,true)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_location_save = true
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	map.set_process(false)
	for i in 5: await process_frame
	check(map.startup_error.is_empty(),"actual town loads: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	var layout: Node2D = map.content
	check(layout.get_node("Points").get_child_count()==37,"37 town nodes")
	check(layout.get_node("Routes").get_child_count()==51,"51 town routes")
	var expected := {"N13":Vector2(1132.873,842.257),"N37":Vector2(1032.125,947.45),"N38":Vector2(393.558,784.475)}
	for node: String in expected:
		check(layout.get_node("Points/"+node).position.distance_to(expected[node])<0.01,"annotated node "+node)
	var links := {}
	var graph := {}
	for point: Node in layout.get_node("Points").get_children(): graph[str(point.name)] = []
	for route: MapRoute in layout.get_node("Routes").get_children():
		var start: Node2D = route.get_node(route.start_point)
		var end: Node2D = route.get_node(route.end_point)
		check(route.curve.get_point_position(0).distance_to(start.position)<0.01 and route.curve.get_point_position(route.curve.point_count-1).distance_to(end.position)<0.01,"curve endpoints "+route.route_id)
		links[route.route_id.get_slice(".",5)] = [str(start.name),str(end.name)]
		graph[str(start.name)].append(str(end.name))
		graph[str(end.name)].append(str(start.name))
	var changed := {"r06":["N05","N13"],"r14":["N09","N13"],"r19":["N37","N16"],"r20":["N37","N24"],"r49":["N37","N34"],"r52":["N13","N37"],"r53":["N34","N38"]}
	for id: String in changed: check(links.get(id)==changed[id],"street connection "+id)
	var seen := {"N13":true}
	var pending := ["N13"]
	while not pending.is_empty():
		var here: String = pending.pop_front()
		for other: String in graph[here]:
			if not seen.has(other):
				seen[other] = true
				pending.append(other)
	check(seen.size()==37,"entire town connected")
	check(RiverBountyQuest.enabled() and RiverBountyQuest.configuration_error().is_empty(),"commission enabled and valid")
	check(RiverBountyQuest.board().point_id.ends_with(".n37"),"commission starts left of purple-clothed resident")
	for node: String in ["n13","n37","n38"]:
		var saved: Dictionary = map.loadout.snapshot()
		saved.map_location = {"map_id":"base.map.quyu.qingshizhen","point_id":"base.map.quyu.qingshizhen.point."+node}
		check(map.loadout.restore(saved).is_empty(),"map location remains saveable "+node)
	map.deactivate_location()
	map.queue_free()
	for i in 5: await process_frame
	if DisplayServer.get_name()!="headless":
		root.content_scale_size = Vector2i.ZERO
		root.size = Vector2i(939,565)
		var preview: Node2D = load("res://scenes/maps/qingshizhen_layout.tscn").instantiate()
		root.add_child(preview)
		preview.scale = Vector2.ONE*0.6749493373
		preview.position = Vector2(-230.6319055,-246.4807946)
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OUTPUT+"town-street.png")==OK,"save annotated-area render")
		preview.queue_free()
		for i in 3: await process_frame
	print("TOWN STREET: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
