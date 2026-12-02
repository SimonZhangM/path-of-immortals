extends "res://tests/world_map_discovery_tests.gd"
const ROAD := "base.map.quyu.qinglanshandao"

func run() -> void:
	output = "res://artifacts/qinglan-story-sites-20261119"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/isolated-session.json"
	MapLoadoutStore.GameSaveSession.index_path = output + "/isolated-index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)
	var map := await boot("qinglanshandao")
	check(map.travel.node_positions.size() == 36, "36 nodes load")
	check(map.content.get_node("Routes").get_child_count() == 37, "37 routes load")
	check(map.event_registry.events.size() == 18, "existing events preserved")
	check((map.travel.node_positions[ROAD+".point.n25"] as Vector2).is_equal_approx(Vector2(2375,1100)), "dock point moved to blue mark")
	check((map.travel.node_positions[ROAD+".point.n32"] as Vector2).is_equal_approx(Vector2(2430,1240)), "green tide observation point")
	check((map.travel.node_positions[ROAD+".point.n33"] as Vector2).is_equal_approx(Vector2(2398,1532)), "black stone observation point")
	for pair in [[32,25],[33,30],[31,32],[32,31]]:
		var target := ROAD+".point.n%02d" % pair[1]
		var edges: Array = map.travel.adjacency[ROAD+".point.n%02d" % pair[0]]
		check(edges.filter(func(edge): return edge.to == target).size() == 1, "one direct edge %s" % str(pair))
	check(map.travel.adjacency[ROAD+".point.n32"].size() == 2, "tide observation links dock and beach")
	check(map.travel.adjacency[ROAD+".point.n33"].size() == 1, "stone observation remains a branch")
	var seen := {ROAD+".point.n01":true}
	var pending: Array = seen.keys()
	while not pending.is_empty():
		var point: String = pending.pop_back()
		for edge: Dictionary in map.travel.adjacency[point]:
			if not seen.has(edge.to):
				seen[edge.to] = true
				pending.append(edge.to)
	check(seen.size() == map.travel.node_positions.size(), "all nodes reachable")
	for route: MapRoute in map.content.get_node("Routes").get_children():
		check(route.curve.get_point_position(0).is_equal_approx(route.get_node(route.start_point).position) and route.curve.get_point_position(route.curve.point_count-1).is_equal_approx(route.get_node(route.end_point).position), "curve endpoints " + route.name)
	map.queue_free()
	await settle()
	if DisplayServer.get_name() != "headless":
		var layout = load("res://scenes/maps/qinglanshandao_layout.tscn").instantiate()
		root.add_child(layout)
		layout.scale = Vector2(1.2, 1.2)
		layout.position = Vector2(-1750, -940)
		for point: MapRoutePoint in layout.get_node("Points").get_children(): point.present_exploration(true,true)
		for route: MapRoute in layout.get_node("Routes").get_children(): route.present_exploration(true,false,false,72)
		await settle()
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output+"/coast-routes.png") == OK, "coast static render")
		layout.queue_free()
	print("QINGLAN_STORY_SITES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
