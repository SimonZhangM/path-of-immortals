extends "res://tests/save_actions_tests.gd"

const Merchant = preload("res://scripts/quests/merchant_road_quest.gd")

# Inspect authored layouts without booting the HUD, loading a save or starting music.
func run() -> void:
	var session: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
	var world := preload("res://scripts/map/world_map_catalog.gd").new()
	var totals := {}
	check(not session.scenes.is_empty(), "registered maps present")
	for map_id: String in session.scenes:
		var location := world.location_for_map(map_id)
		check(not location.is_empty(), "world location " + map_id)
		if location.is_empty(): continue
		var entry: Dictionary = world.locations[location]
		var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(entry.map_definition))
		var layout := (load(definition.layout_scene) as PackedScene).instantiate()
		var region := map_id.get_extension()
		check_layout(layout, region, world._points_by_map.get(map_id, {}))
		totals[entry.region_id] = totals.get(entry.region_id, 0) + layout.get_node("Points").get_child_count()
		layout.free()
	for region_id: String in totals:
		check(world.region_progress(region_id, {}).total == totals[region_id], "world counts each map once " + region_id)
	print("REGIONAL ROUTES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check_layout(layout: Node, region: String, registered: Dictionary) -> void:
	var points := {}
	var edges: Array[Dictionary] = []
	var endpoints := {}
	var prefix := "base.map.quyu."+region+".point."
	for point: MapRoutePoint in layout.get_node("Points").get_children():
		points[point.point_id]=point.position
	check(points.size() == layout.get_node("Points").get_child_count(), region + " unique node IDs")
	check(points.size() == registered.size() and points.keys().all(func(id): return registered.has(id)), region + " exploration membership")
	for route: MapRoute in layout.get_node("Routes").get_children():
		var a: MapRoutePoint=route.get_node(route.start_point)
		var b: MapRoutePoint=route.get_node(route.end_point)
		var curve:=route.curve
		endpoints[route.route_id.get_extension()]=[str(a.name),str(b.name)]
		edges.append({"id":route.route_id,"from":a.point_id,"to":b.point_id,"curve":curve})
	var travel:=MapTravelState.new()
	var first:=prefix+("n07" if region=="qingshizhen" else "n01")
	var error:=travel.configure(points,edges,first,200,300)
	check(error.is_empty(),region+" travel graph "+error)
	if not error.is_empty(): return
	# One flood fill replaces one shortest-path search per destination.
	var seen: Dictionary={first:true}
	var todo: Array[String]=[first]
	while not todo.is_empty():
		var current: String=todo.pop_back()
		for edge: Dictionary in travel.adjacency[current]:
			if not seen.has(edge.to):
				seen[edge.to]=true
				todo.append(edge.to)
	check(seen.size()==points.size(),region+" unreachable nodes: "+str(points.keys().filter(func(id):return not seen.has(id))))
	match region:
		"xiyuanyaopo":
			for pair in [["n02","n22","r21"],["n14","n16","r15"],["n13","n18","r22"]]:
				for direction in [0,1]:
					var path := travel.shortest_path(prefix+pair[direction],prefix+pair[1-direction])
					check(path.size()==1 and path[0].id.get_extension()==pair[2],"slope direct link from "+pair[direction])
		"qingheyuan":
			for pair in [["n11","n17"],["n17","n11"]]:
				var path := travel.shortest_path(prefix+pair[0],prefix+pair[1])
				check(path.size()==1 and path[0].id.get_extension()=="r31","courtyard to herb patch from "+pair[0])
		"qingshizhen":
			var streets:={"r06":["N05","N13"],"r14":["N09","N13"],"r19":["N37","N16"],"r20":["N37","N24"],"r49":["N37","N34"],"r52":["N13","N37"],"r53":["N34","N38"],"r54":["N32","N39"],"r55":["N07","N09"],"r56":["N07","N08"],"r57":["N36","N02"]}
			for id: String in streets:
				check(endpoints.get(id)==streets[id],"town link "+id)
			check(RiverBountyQuest.board().point_id==prefix+"n37","commission board remains on its street")
		"baishacun":
			var junction:=prefix+"n22"
			check(not layout.has_node("Points/N22/Sign"),"dock junction stays a path node")
			var adjacent: Array=travel.adjacency[junction].map(func(edge):return edge.to)
			check(adjacent.size()==3 and [15,16,21].all(func(n):return prefix+"n"+str(n) in adjacent),"three dock approaches")
			check(travel.shortest_path(prefix+"n18",prefix+"n21").size()==1,"reef access")
			for pair in [[15,16],[15,21],[16,21]]:
				var route:=travel.shortest_path(prefix+"n"+str(pair[0]),prefix+"n"+str(pair[1]))
				check(route.size()==2 and route[0].to==junction,"walk via junction "+str(pair))
		"qinglanshandao":
			var tide: Array = travel.adjacency[prefix+"n32"].map(func(edge): return edge.to)
			var stone: Array = travel.adjacency[prefix+"n33"].map(func(edge): return edge.to)
			tide.sort()
			check(tide == [prefix+"n25", prefix+"n31"], "tide site connects the dock and beach")
			check(stone == [prefix+"n30"], "stone site remains a branch")
		"qingshihewan":
			check_river(layout,travel,prefix)

func check_river(layout: Node, travel: MapTravelState, prefix: String) -> void:
	var exit_neighbors: Array = travel.adjacency[prefix+"east_exit"].map(func(edge): return edge.to)
	exit_neighbors.sort()
	check(exit_neighbors == [prefix+"n15", prefix+"n16"], "rice field exit connects to the bridge and the field trail")
	check(travel.shortest_path(prefix+"n15",prefix+"n16").size()==1, "through traffic avoids the exit confirmation")
	for pair in [["n05","n07","n42"],["n21","n09","n43"]]:
		var crossing: String = prefix+pair[2]
		var path := travel.shortest_path(prefix+pair[0],prefix+pair[1])
		check(path.size()==2 and path[0].to==crossing and travel.adjacency[crossing].size()==3,"river junction "+pair[2])
	for pair in [["n42","n43"],["n43","n42"]]:
		var path := travel.shortest_path(prefix+pair[0],prefix+pair[1])
		check(path.size()==1 and path[0].id.get_extension()=="r49","ridge shortcut from "+pair[0])
	var neighbors: Array=travel.adjacency[prefix+"n41"].map(func(edge):return edge.to)
	neighbors.sort()
	check(neighbors==[prefix+"n16",prefix+"n17",prefix+"n27"],"north road, forest and south road")
	for pair in [["qingshihewan_encounter_n17","n12"],["qingshihewan_encounter_n12","n27"],["qingshihewan_chest_n27","n17"]]:
		var event:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/"+pair[0]+".json"))
		check(event.point_id=="base.map.quyu.qingshihewan.point."+pair[1],"content moved with stable event identity "+pair[0])
	check(layout.has_node("Points/N17/Sign/EventIcon") and layout.has_node("Points/N27/Sign/EnemyIcon"),"chest and encounter signs follow content")
	for scene in ["ambush","rescued"]:
		var old:=Merchant.initial()
		old.merge({"accepted_at":1,"updated_at":1,"accepted_location":RiverQuest.TOWN,"active":scene,"line":1,"location":{"map_id":RiverQuest.RIVER,"point_id":RiverQuest.RIVER+".point.n17"},"stage":"searching" if scene=="ambush" else "rescued"},true)
		check(Merchant.valid(old),"old active scene accepted "+scene)
		var migrated:=Merchant.normalized(old)
		check(migrated.location==Merchant.data.road and migrated.line==1 and old.location.point_id.ends_with("n17"),"old scene relocates without changing dialogue cursor or source "+scene)
