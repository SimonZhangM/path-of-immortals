extends "res://tests/qingheyuan_tests.gd"
## Only annotated geometry, new resources/chests, reserved exits and affected travel.

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qingheyuan-routes-20261119"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/test_session_%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.active_path = ""
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	var map := await boot("qingheyuan")
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	check(map.travel.node_positions.size()==30,"30 marked nodes")
	check(map.content.get_node("Routes").get_child_count()==30,"30 connected routes")
	check(map.event_registry.events.size()==5,"exactly 3 chests and 2 gathering events")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/sources/qingheyuan-route-plan-annotated-20261119.json"))
	for node: Dictionary in plan.nodes:
		var id: String = FIELD + ".point.n%02d" % int(node.number)
		check(map.travel.node_positions[id].is_equal_approx(Vector2(node.position[0],node.position[1])),"marked position " + id)
		var point: MapRoutePoint = map.content.get_node("Points/N%02d" % int(node.number))
		check((point.get_node_or_null("Sign") != null) == (node.kind != "normal"),"sign category " + id)
		if node.kind=="normal":
			place(map,id)
			check(not map._try_start_event(id,"click",true),"ordinary mark has no event " + id)
	var seen := {FIELD+".point.n01":true}
	var queue: Array = seen.keys()
	while not queue.is_empty():
		var id: String = queue.pop_back()
		for edge: Dictionary in map.travel.adjacency[id]:
			if not seen.has(edge.to):
				seen[edge.to]=true
				queue.append(edge.to)
	check(seen.size()==30,"all branches connected")
	for route: MapRoute in map.content.get_node("Routes").get_children():
		check(route.curve.get_point_position(0).is_equal_approx(route.get_node(route.start_point).position) and route.curve.get_point_position(route.curve.point_count-1).is_equal_approx(route.get_node(route.end_point).position),"curve endpoints " + route.route_id)
	for n: int in [14,20]:
		var id: String = FIELD+".point.n%02d" % n
		place(map,id)
		check(not map.exits_by_point.has(id) and not map._try_open_exit(id),"future exit has no fake target")
		check(not map._try_start_event(id,"click",true),"future exit does not start an event")
	check(map.exits_by_point.size()==2,"only town and village transfers enabled")
	place(map,FIELD+".point.n05")
	for point: MapRoutePoint in map.content.get_node("Points").get_children(): point.present_exploration(true,true)
	for route: MapRoute in map.content.get_node("Routes").get_children(): route.present_exploration(true,false,false,72)
	await settle()
	map.zoom_factor = 1.0
	map._fit_map()
	await capture("annotated-route-overview")
	for n: int in [13,21,25]:
		place(map,FIELD+".point.n%02d" % n)
		check(map._try_start_event(map.travel.current_node_id,"arrival",true),"chest opens")
		var event: Dictionary = map.event_state.active_event().duplicate(true)
		check(event.type=="chest" and event.quality=="凡品","ordinary chest pool")
		check(ResourceLoader.exists(event.presentation.illustration,"Texture2D"),"dedicated chest art available")
		map._open_chest()
		var items: Array = MapChestRewards.items(map.loadout,event)
		check(items.size()==2 and items.all(func(id):return map.loadout.records[id].quality=="凡品"),"two valid ordinary rewards")
		map._cancel_chest()
		check(MapChestRewards.claim(map.loadout,event,0,save_path).is_empty(),"claim chest reward")
		check(map.loadout.has_reward(event.reward_id),"chest receipt saved")
	for n: int in [17,26]:
		place(map,FIELD+".point.n%02d" % n)
		check(map._try_start_event(map.travel.current_node_id,"arrival",true),"resource popup opens")
		var event: Dictionary = map.event_state.active_event().duplicate(true)
		var item := "base.material.zhixuecao" if n==17 else "base.material.cutiekuang"
		var method := "base.gathering.quick" if n==17 else "base.gathering.mining_shallow"
		check(event.item_id==item,"requested material bound")
		check(map.gathering_dialog.options.methods[0].id==method,"herb/mining methods matched")
		await capture("herb" if n==17 else "ore")
		map._cancel_gathering()
		var rng := RandomNumberGenerator.new()
		rng.seed=17
		check(MapGatheringRewards.prepare(map.loadout,event,method,save_path,rng).is_empty(),"prepare material reward")
		check(MapGatheringRewards.claim(map.loadout,event,save_path).is_empty(),"claim material reward")
		check(map.loadout.carried_owned().values().has(item),"requested material in inventory")
	place(map,FIELD+".point.n26")
	check(map._save_loadout().is_empty(),"new resource node saved")
	var copy := MapLoadoutStore.candidate(map.loadout)
	check(copy.error.is_empty() and MapLoadoutStore.load_into(copy.state,save_path).is_empty(),"new-node save reloads")
	check(copy.state.map_location.point_id==FIELD+".point.n26","new node survives reload")
	for n: int in [13,21,25]:
		check(copy.state.has_reward("base.map_reward.qingheyuan.chest_n%d" % n),"independent chest receipt survives")
	var raw: Dictionary = map.loadout.snapshot()
	raw.narrative.flags[GATE]=true
	check(map.loadout.restore(raw).is_empty(),"isolated transfer unlock")
	check(MapLoadoutStore.save(map.loadout,save_path).is_empty(),"save transfer fixture")
	var town := await transfer(map,FIELD+".point.n01",TOWN,TOWN+".point.n30")
	if town==null: quit(1); return
	map = await transfer(town,TOWN+".point.n30",FIELD,FIELD+".point.n01")
	if map==null: quit(1); return
	var village := await transfer(map,FIELD+".point.n10",VILLAGE,VILLAGE+".point.n01")
	if village==null: quit(1); return
	village.deactivate_location()
	village.queue_free()
	await settle()
	print("QINGHEYUAN ROUTES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
