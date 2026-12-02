extends "res://tests/map_shop_tests.gd"

const OUT := "res://artifacts/herb-nodes-20261128/"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/sources/herb-nodes-20261128/placements.json"))
	var totals := {"diecuifeng":[34,36], "qinglanshandao":[35,35], "xiyuanyaopo":[20,19], "qingheyuan":[30,30], "qingshizhen":[36,47]}
	for area: String in totals:
		MapEventState.session_completed.clear()
		var map: Node = load("res://scenes/maps/"+area+".tscn").instantiate()
		map.inventory_save_path = ""
		map.defer_map_music = true
		root.add_child(map)
		map.set_process(false)
		await settle()
		check(map.startup_error.is_empty(), area+" startup "+map.startup_error)
		if not map.startup_error.is_empty(): quit(1); return
		check(map.content.get_node("Points").get_child_count()==totals[area][0], area+" point count")
		check(map.content.get_node("Routes").get_child_count()==totals[area][1], area+" route count")
		for route: MapRoute in map.content.get_node("Routes").get_children():
			check(route.get_node(route.start_point).position.distance_to(route.curve.get_point_position(0))<0.01 and route.get_node(route.end_point).position.distance_to(route.curve.get_point_position(route.curve.point_count-1))<0.01, area+" endpoints "+route.route_id)
		for row: Dictionary in plan.placements:
			if row.area!=area: continue
			var point: String = "base.map.quyu."+area+".point."+row.node.to_lower()
			var event: Dictionary = map.event_registry.events[map.event_registry.by_point[point]]
			check(event.type=="gathering" and event.item_id==row.item_id, row.name+" event/material")
			check(map.content.get_node("Points/"+row.node+"/Sign").texture!=null, row.name+" gathering sign")
			var origin: String = map.travel.adjacency[point][0].to
			map._visit_exploration(origin)
			map._visit_exploration(point)
			check(not map.travel.shortest_path(origin,point).is_empty() and not map.travel.shortest_path(point,origin).is_empty(), row.name+" bidirectional path")
			check(map.event_state.try_start(point,point,true,"arrival") and map.event_state.phase=="gathering", row.name+" arrival gathering")
			map.event_state.close_gathering()
			var state: MapLoadoutState = map.loadout
			var before := count(state,row.item_id)
			var day := WorldCalendar.current_day(state.calendar)
			var rng := RandomNumberGenerator.new()
			rng.seed = 28
			var save: String = OUT+area+row.node+".json"
			check(MapGatheringRewards.prepare(state,event,"base.gathering.quick",save,rng).is_empty(), row.name+" gathering prepare")
			var offer := MapGatheringRewards.pending(state,event)
			check(offer.get("item_id")==row.item_id and int(offer.get("quantity",0))>=1 and WorldCalendar.current_day(state.calendar)==day+1, row.name+" correct yield and shared time")
			check(MapGatheringRewards.claim(state,event,save).is_empty(), row.name+" claim")
			check(count(state,row.item_id)==before+int(offer.quantity), row.name+" inventory deposit")
		if area=="diecuifeng":
			var path: Array = map.travel.shortest_path("base.map.quyu.diecuifeng.point.n02","base.map.quyu.diecuifeng.point.n03")
			check(path.size()==2 and path[0].id.ends_with("r02") and path[1].id.ends_with("r36"), "flower inserted into original road")
		if area=="xiyuanyaopo":
			var path: Array = map.travel.shortest_path("base.map.quyu.xiyuanyaopo.point.n17","base.map.quyu.xiyuanyaopo.point.n18")
			check(path.size()==2 and path[0].id.ends_with("r17") and path[1].id.ends_with("r19"), "fruit inserted into original road")
		map.deactivate_location()
		map.queue_free()
		await settle()
	print("HERB NODES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
