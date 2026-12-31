extends "res://tests/save_actions_tests.gd"

const Merchant = preload("res://scripts/quests/merchant_road_quest.gd")

# Inspect authored layouts without booting the HUD, loading a save or starting music.
func run() -> void:
	var session: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
	var world := preload("res://scripts/map/world_map_catalog.gd").new()
	var definitions := preload("res://scripts/map/world_map_catalog.gd").definition_paths()
	var totals := {}
	check(not session.scenes.is_empty(), "registered maps present")
	for map_id: String in session.scenes:
		var location := world.location_for_map(map_id)
		check(not location.is_empty(), "world location " + map_id)
		if location.is_empty(): continue
		var entry: Dictionary = world.locations[location]
		var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(definitions[map_id]))
		check(definition.id==map_id,"distinct layout for "+map_id)
		var layout := (load(definition.layout_scene) as PackedScene).instantiate()
		var region := map_id.get_extension()
		check_layout(layout, region, world._points_by_map.get(map_id, {}))
		var authored := preload("res://scripts/map/world_map_catalog.gd").layout_points(definition.layout_scene)
		var nodes := layout.get_node("Points").get_children()
		check(authored.size() == nodes.size() and nodes.all(func(p): return authored.has(p.point_id)), region + " package matches scene points")
		var events := MapEventRegistry.new()
		check(events.load_files(definition.event_files, authored.keys()).is_empty(), region + " all events bind to authored points")
		if region == "qingshihewan":
			var stone := "base.map.quyu.qingshihewan.point.n34"
			check(events.by_point.get(stone) == "base.map_event.qingshihewan.chest_n34", "unscored chest still registered")
			var north := "base.map.quyu.qingshihewan.point.n01"
			check(events.by_point.get(north) == "base.map_event.qingshihewan.encounter_n01", "hidden north encounter still binds to its authored point")
			authored.erase(stone)
			check(not MapEventRegistry.new().load_files(definition.event_files, authored.keys()).is_empty(), "missing physical point rejected")
		var closed: int = definition.get("exploration", {}).get("excluded_points", []).size()
		var progress_only: Array = definition.get("exploration", {}).get("progress_excluded_points", [])
		var expected_exclusions := [RiverQuest.RIVER+".point.n01", RiverQuest.RIVER+".point.n34"] if region=="qingshihewan" else []
		check(progress_only == expected_exclusions, region + " progress-only exclusions")
		totals[entry.region_id] = totals.get(entry.region_id, 0) + layout.get_node("Points").get_child_count() - closed - progress_only.size()
		layout.free()
	var river := "base.map.quyu.qingshihewan"
	var legacy := world.region_progress("base.world_region.qinglanshanlu", {river:[river+".point.n01",river+".point.n33",river+".point.n34"]})
	check(legacy.visited==1, "hidden river branches never add visits from legacy saves")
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
	var unreachable := points.keys().filter(func(id):return not seen.has(id))
	var isolated := {"qinglanzong":[prefix+"n24"], "qingshizhen":[prefix+"n08"]}
	check(unreachable == isolated.get(region, []),region+" unreachable nodes: "+str(unreachable))
	# The pavilion still has a physical route, but it is closed to exploration.
	if region == "qinglanzong":
		check(layout.get_node("Routes/R20_N12_N28").unopened, "pavilion crossing remains closed")
		seen.erase(prefix+"n28")
	if region == "qingshihewan":
		for suffix in ["n01", "n34"]:
			check(seen.has(prefix+suffix) and not registered.has(prefix+suffix), "hidden point stays on the physical map only: "+suffix)
			seen.erase(prefix+suffix)
	check(seen.size() == registered.size() and seen.keys().all(func(id): return registered.has(id)), region + " exploration membership")
	match region:
		"qinglanzong":
			check(points.size()==32 and edges.size()==34,"sect graph includes the mission hall to cargo route")
			check(travel.adjacency[prefix+"n24"].is_empty(),"observatory retained but isolated")
			var cargo_route := layout.get_node_or_null("Routes/R38_N18_N17") as MapRoute
			check(endpoints.get("r38")==["N18","N17"] and cargo_route!=null and not cargo_route.unopened,"R38 connects the mission hall and cargo station")
			for pair in [["n18","n17"],["n17","n18"]]:
				var direct := travel.shortest_path(prefix+pair[0],prefix+pair[1])
				check(direct.size()==1 and direct[0].id.get_extension()=="r38","direct R38 from "+pair[0])
			check(not endpoints.has("r25") and not endpoints.has("r29") and travel.adjacency[prefix+"n28"].size()==1,"retired northern roads")
			check(endpoints.get("r20")==["N12","N28"] and endpoints.get("r36")==["N22","N34"] and endpoints.get("r37")==["N34","N15"],"stone pavilion and new cloud bridge")
			for pair in [["n15","n22"],["n22","n15"]]:
				var path := travel.shortest_path(prefix+pair[0],prefix+pair[1])
				check(path.size()==2 and path[0].to==prefix+"n34","access via bridge from "+pair[0])
			for old_id in ["n24","n25"]:
				var resumed := MapLoadoutState.normalized_map_location({"map_id":"base.map.quyu.qinglanzong","point_id":prefix+old_id})
				check(resumed.point_id==prefix+"n15","resume from closed observatory "+old_id)
		"wumingjiuci":
			check(points.size()==33 and edges.size()==35 and not points.has(prefix+"n19") and not points.has(prefix+"n21"), "shrine with east offering table and array approach")
			check(endpoints.get("r29")==["N26","N35"] and endpoints.get("r37")==["N35","N27"],"spider stands on the path to the array")
			check(layout.has_node("Points/N26/Sign/LocationIcon") and layout.has_node("Points/N35/Sign/EnemyIcon"),"array and spider have separate signs")
			check(travel.adjacency[prefix+"n34"].size()==1 and layout.has_node("Points/N34/Sign/EventIcon"),"new chest is a signed dead end")
			for pair in [["n01","n15"],["n15","n04"],["n15","n12"],["n14","n03"],["n18","n20"],["n20","n08"],["n06","n34"]]:
				for direction in [0,1]:
					check(travel.shortest_path(prefix+pair[direction],prefix+pair[1-direction]).size()==1, "shrine direct link "+pair[direction]+" to "+pair[1-direction])
			check(layout.has_node("Points/N15/Sign/RestIcon") and layout.has_node("Points/N03/Sign/EnemyIcon"), "rest at the junction and bat in the west wing")
			check(not layout.has_node("Points/N04/Sign") and layout.has_node("Points/N05/Sign/EnemyIcon"), "only the altar carries the spider sign")
		"diecuifeng":
			check(not points.has(prefix+"n35") and points.size()==34 and edges.size()==37, "peak herb spur retired")
			for pair in [["n22","n20"],["n20","n21"],["n21","n23"],["n13","n15"],["n14","n15"],["n29","n30"]]:
				for direction in [0,1]:
					var path := travel.shortest_path(prefix+pair[direction],prefix+pair[1-direction])
					check(path.size()==1, "peak direct link "+pair[direction]+" to "+pair[1-direction])
			check(travel.adjacency[prefix+"n22"].all(func(edge):return edge.to!=prefix+"n21"), "no old N22 to N21 route")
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
			var streets := {
				"r05":["N05","N09"], "r19":["N37","N16"], "r29":["N20","N25"],
				"r49":["N37","N34"], "r52":["N13","N37"], "r53":["N34","N38"],
				"r54":["N32","N39"], "r55":["N07","N09"], "r57":["N36","N02"],
				"r61":["N40","N09"], "r63":["N40","N13"], "r64":["N37","N42"],
				"r71":["N05","N34"],
			}
			for id: String in streets:
				check(endpoints.get(id)==streets[id],"town link "+id)
			var west: Array = travel.adjacency[prefix+"n05"].map(func(edge): return edge.to)
			west.sort()
			check(west==[prefix+"n09",prefix+"n34"] and not endpoints.has("r59"),"west stairs lead to the inn and the market only")
			check(RiverBountyQuest.board().point_id==prefix+"n37","commission board remains on its street")
		"baishacun":
			for number in [23,24]:
				check(not layout.has_node("Points/N%d/Sign"%number),"north path without signs N%d"%number)
			for span in [["r27","N01","N23"],["r28","N23","N24"],["r29","N24","N18"]]:
				check(endpoints.get(span[0])==[span[1],span[2]],"north coast link "+span[0])
			check(not endpoints.has("r03") and travel.adjacency[first].all(func(edge):return edge.to!=prefix+"n20"), "no direct path from entrance to well")
			var junction:=prefix+"n22"
			check(not layout.has_node("Points/N22/Sign"),"dock junction stays a path node")
			var adjacent: Array=travel.adjacency[junction].map(func(edge):return edge.to)
			check(adjacent.size()==3 and [15,16,21].all(func(n):return prefix+"n"+str(n) in adjacent),"three dock approaches")
			check(travel.shortest_path(prefix+"n18",prefix+"n21").size()==1,"reef access")
			for pair in [[15,16],[15,21],[16,21]]:
				var route:=travel.shortest_path(prefix+"n"+str(pair[0]),prefix+"n"+str(pair[1]))
				check(route.size()==2 and route[0].to==junction,"walk via junction "+str(pair))
		"tingchaoyuan":
			check(points.size()==33 and edges.size()==36, "coastal plain route plan")
			var forks: Array = travel.adjacency[prefix+"n20"].map(func(edge): return edge.to)
			forks.sort()
			check(forks==[prefix+"n03",prefix+"n19",prefix+"n21"] and not layout.has_node("Points/N20/Sign"), "central path branches at the three-way junction")
		"qinglanshandao":
			var pass_edges: Array = travel.adjacency[prefix+"n38"]
			check(pass_edges.size()==1 and pass_edges[0].to==prefix+"n18" and not layout.get_node("Routes/R41_N18_N38").unopened, "coastal pass leads only to the guard")
			check(layout.get_node("Routes/R18_N17_N18").unopened, "mountain approach to the guard remains closed")
			var spur: Array = travel.adjacency[prefix+"n37"].map(func(edge): return edge.to)
			var herb: Array = travel.adjacency[prefix+"n36"].map(func(edge): return edge.to)
			herb.sort()
			check(spur == [prefix+"n05"] and not layout.has_node("Points/N37/Sign"), "west waterfall path branches only from the chest")
			check(herb == [prefix+"n14", prefix+"n15"], "herb site joins the two bends, disconnected from N12")
			check(travel.shortest_path(prefix+"n14",prefix+"n15").size() == 2, "no shortcut past the herb site")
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
