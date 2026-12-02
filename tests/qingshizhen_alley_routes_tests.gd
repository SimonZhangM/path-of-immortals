extends "res://tests/mountain_side_quests_tests.gd"

const TOWN := "base.map.quyu.qingshizhen"
const PREFIX := TOWN + ".point.n"

func place(number: int) -> void:
	map.travel.stop_at_current_node()
	map.travel.current_node_id = PREFIX + "%02d" % number
	map.travel.map_position = map.travel.node_positions[map.travel.current_node_id]
	map.travel.paused = false
	map._visit_exploration(map.travel.current_node_id)
	map.player.present(map.travel)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/qingshizhen-alley-routes-20261125/run-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name() != "headless"
	await switch_to("qingshizhen",7)
	map.set_process(false)
	check(map.travel.node_positions.size() == 37, "37 visible map nodes after additions and exit relocation")
	check(map.content.get_node("Routes").get_child_count() == 51, "51 routes")
	check(map.travel.node_positions[PREFIX+"02"].is_equal_approx(Vector2(1702,135)), "formal exit sits at mountain gate")
	check(not Vector2(1697.044016,202.221984) in map.travel.node_positions.values(), "old exit position removed")
	for route: MapRoute in map.content.get_node("Routes").get_children():
		check(route._get_configuration_warnings().is_empty(), "valid route " + route.route_id)
		check(route.curve.get_point_position(0).is_equal_approx(route.get_node(route.start_point).position) and route.curve.get_point_position(route.curve.point_count-1).is_equal_approx(route.get_node(route.end_point).position), "curve endpoints " + route.route_id)
	var seen := {PREFIX+"07":true}
	var pending: Array = seen.keys()
	while not pending.is_empty():
		var point: String = pending.pop_back()
		for edge: Dictionary in map.travel.adjacency[point]:
			if not seen.has(edge.to):
				seen[edge.to] = true
				pending.append(edge.to)
	check(seen.size() == 37, "all branches connected")
	check(map.exits_by_point.size() == 4 and not map.exits_by_point.has(PREFIX+"36"), "reserved exit not enabled")
	check(not map._try_open_exit(PREFIX+"36") and not map._try_open_exit(PREFIX+"35"), "reserved and ordinary nodes do not transfer")
	var icon: Sprite2D = map.content.get_node("Points/N36/Sign/LocationIcon")
	check(icon.texture is AtlasTexture and icon.texture.atlas.resource_path == "res://assets/map-icon-likai-zuo.webp", "reserved sign arrow points left")
	for pair: Array in [[7,35],[35,2],[35,36],[36,7],[13,34],[34,13]]:
		place(pair[0])
		check(map.travel.request_destination(PREFIX+"%02d"%pair[1]), "new route path found " + str(pair))
		map.travel.advance(100)
		check(map.travel.current_node_id == PREFIX+"%02d"%pair[1], "new route walked " + str(pair))
		if map.is_exit_open(): map._cancel_exit()
	var base := state.snapshot()
	var def: Dictionary = Q.data.quests[Q.NAME]
	check(def.people.size() == 3, "three related people")
	for person: Dictionary in def.people:
		check(person.id != "base.npc.guchengyue", "Gu removed from related people")
	check(Q.configuration_error().is_empty(), "story configuration valid")
	# Old active dialogues resume at the new site without moving the player or replaying payment.
	for key: String in ["intro","confront","snacks"]:
		var scene: Dictionary = def.scenes[key]
		var fixture := base.duplicate(true)
		var saved := Q.initial()
		saved.active = key
		saved.line = 1
		saved.accepted_location = def.accepted_location
		saved.location = scene.legacy_locations[0].duplicate(true)
		saved.done = {"intro":[],"confront":["intro","help"],"snacks":["intro","help","confront"]}[key]
		if key == "snacks":
			saved.transfers = ["confront","snacks"]
			saved.sponsored_transfers = ["snacks"]
			saved.line = scene.transfer.line + 1
		fixture.quests[Q.NAME] = saved
		fixture.map_location = saved.location.duplicate(true)
		check(state.restore(fixture).is_empty(), "legacy dialogue accepted " + key)
		check(Q.story(state,Q.NAME).location == scene.location and Q.story(state,Q.NAME).line == saved.line, "migrate location only " + key)
		check(state.map_location == fixture.map_location and state.spirit_stones == fixture.spirit_stones, "keep player position and money " + key)
		check(Q.interaction(state,TOWN,scene.location.point_id).get("scene") == key, "new node resumes old dialogue " + key)
		check(Q.interaction(state,TOWN,saved.location.point_id).is_empty(), "old site does not resume " + key)
		check(MapLoadoutStore.save(state,path).is_empty() and MapLoadoutStore.load_into(state,path).is_empty(), "migrated dialogue survives file save " + key)
		check(Q.story(state,Q.NAME).sponsored_transfers == saved.sponsored_transfers, "payer record preserved " + key)
		fixture.quests[Q.NAME].location = {"map_id":TOWN,"point_id":PREFIX+"10"}
		check(not state.restore(fixture).is_empty(), "reject unrelated location " + key)
	check(state.restore(base).is_empty(), "restore clean route fixture")
	state.quests[Q.NAME].accepted_location = def.accepted_location
	check(Q.interaction(state,TOWN,PREFIX+"09").is_empty(), "old market does not start first stage")
	arrive(34)
	check(Q.story(state,Q.NAME).active == "intro", "arrival in new alley starts stage one")
	finish_side(Q.NAME)
	arrive(1)
	check(Q.story(state,Q.NAME).active == "help", "stage two stays at sect shop")
	finish_side(Q.NAME)
	arrive(34)
	check(Q.story(state,Q.NAME).active == "confront", "stage three returns to same alley")
	finish_side(Q.NAME)
	arrive(13)
	check(Q.story(state,Q.NAME).active.is_empty(), "old snack node no longer starts fourth stage")
	arrive(9)
	check(Q.story(state,Q.NAME).active == "snacks", "red-box market starts fourth stage")
	finish_side(Q.NAME)
	check(Q.completed(state,Q.NAME), "relocated story completes")
	for n: int in [2,34,35,36]:
		place(n)
		state.set_map_location(TOWN,PREFIX+"%02d"%n)
		check(MapLoadoutStore.save(state,path).is_empty() and MapLoadoutStore.load_into(state,path).is_empty(), "save new or relocated node " + str(n))
		check(state.map_location.point_id == PREFIX+"%02d"%n, "node stable after reload " + str(n))
	if map.is_exit_open(): map._cancel_exit()
	map.player.hide()
	for point: MapRoutePoint in map.content.get_node("Points").get_children(): point.present_exploration(true,true)
	for route: MapRoute in map.content.get_node("Routes").get_children(): route.present_exploration(true,false,false,72)
	for focus: Dictionary in [{"name":"alley","at":Vector2(1050,850)},{"name":"north","at":Vector2(1550,310)}]:
		map.zoom_factor = 1.8
		map._fit_map()
		map.content.position = map.map_viewport.size*0.5-focus.at*map.content.scale
		map._clamp_position()
		await shot(focus.name)
	Meta.stop()
	map.deactivate_location()
	map.free()
	await settle()
	print("QINGSHIZHEN ALLEY ROUTES: %d checks, %d failures; %s" % [checks,failures,directory])
	quit(1 if failures else 0)
