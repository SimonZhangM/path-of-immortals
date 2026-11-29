extends "res://tests/save_actions_tests.gd"
const PREFIX := "base.map.quyu.qingheyuan.point.n"

func place(map, number: int) -> void:
	map.travel.stop_at_current_node()
	map.travel.current_node_id=PREFIX+"%02d"%number
	map.travel.map_position=map.travel.node_positions[map.travel.current_node_id]
	map.travel.paused=false
	map._visit_exploration(map.travel.current_node_id)
	map.player.present(map.travel)

func run() -> void:
	create_timer(50).timeout.connect(func():quit(2))
	directory="res://artifacts/qingheyuan-south-route-20261125/"
	Slots.auto_path=directory+"auto.json"
	Session.index_path=directory+"session.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var map=load("res://scenes/maps/qingheyuan.tscn").instantiate()
	map.inventory_save_path=directory+"route-test-%d.json"%Time.get_ticks_usec()
	map.defer_map_music=true
	map.defer_location_save=true
	map.defer_optional_views=true
	root.add_child(map)
	current_scene=map
	await settle()
	map.set_process(false)
	map._location_active=true
	check(map.startup_error.is_empty(),"actual map starts")
	check(map.travel.node_positions.size()==30,"four additional nodes")
	check(map.content.get_node("Routes").get_child_count()==30,"continuous road plus split junction approaches")
	check(map.event_registry.events.size()==5 and map.exits_by_point.size()==2,"existing interactions and transfers retained")
	var before: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://docs/sources/qingheyuan-south-route-20261125/before-plan.json"))
	for point in before.nodes:
		check(map.travel.node_positions[PREFIX+"%02d"%int(point.number)].is_equal_approx(Vector2(point.position[0],point.position[1])),"existing node stays fixed: "+str(point.number))
	for route: MapRoute in map.content.get_node("Routes").get_children():
		check(route._get_configuration_warnings().is_empty(),"connected curve: "+route.route_id)
	var seen={PREFIX+"01":true}
	var queue: Array=seen.keys()
	while not queue.is_empty():
		var id: String=queue.pop_back()
		for edge in map.travel.adjacency[id]:
			if not seen.has(edge.to):
				seen[edge.to]=true
				queue.append(edge.to)
	check(seen.size()==30,"all nodes connected to old map")
	# Start at an old node and discover the new road one junction at a time.
	place(map,4)
	check(map.exploration.revealed.has(PREFIX+"27"),"old road reveals west junction")
	for number in [27,28,29,30,9]:
		var id:=PREFIX+"%02d"%number
		check(map.travel.request_destination(id),"reachable frontier "+id)
		map.travel.advance(100)
		check(map.travel.current_node_id==id and not map.event_state.is_active(),"walk reaches node without added event "+id)
	for number in [27,28,29,30]:
		check(not map.event_registry.by_point.has(PREFIX+"%02d"%number),"new node is ordinary")
	var path: Array=map.travel.shortest_path(PREFIX+"30",PREFIX+"27")
	check(path.size()==3 and path[0].id.ends_with("r30") and path[1].id.ends_with("r29") and path[2].id.ends_with("r28"),"reverse journey uses all three sections of the new road")
	place(map,30)
	check(map.travel.request_destination(PREFIX+"27"),"reverse travel starts")
	map.travel.advance(100)
	check(map.travel.current_node_id==PREFIX+"27","reverse travel reaches west junction")
	place(map,29)
	map.loadout.set_map_location(map.definition.id,PREFIX+"29")
	check(MapLoadoutStore.save(map.loadout,map.inventory_save_path).is_empty(),"save new-node position")
	var restored:=MapLoadoutStore.candidate(map.loadout)
	check(restored.error.is_empty() and MapLoadoutStore.load_into(restored.state,map.inventory_save_path).is_empty(),"new-node save reloads")
	check(restored.state.map_location.point_id==PREFIX+"29","new-node position preserved")
	for point: MapRoutePoint in map.content.get_node("Points").get_children(): point.present_exploration(true,true)
	for route: MapRoute in map.content.get_node("Routes").get_children(): route.present_exploration(true,false,false,72)
	map.zoom_factor=1.3
	map._fit_map()
	map.content.position=map.map_viewport.size*0.5-Vector2(1400,1050)*map.content.scale
	map._clamp_position()
	await capture("south-route")
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("QINGHEYUAN_SOUTH_ROUTE: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
