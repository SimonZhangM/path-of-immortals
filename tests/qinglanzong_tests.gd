extends "res://tests/qingheyuan_tests.gd"
## Isolated map registration, main route, gate round-trip, save and static rendering.
const SECT := "base.map.quyu.qinglanzong"
const ROAD := "base.map.quyu.qinglanshandao"
const SECT_LOCATION := "base.world_location.qinglanzong"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglanzong-routes-20261120"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/test_session_%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/session.json"
	MapLoadoutStore.GameSaveSession.active_path = ""
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	var road := await boot("qinglanshandao",ROAD+".point.n22")
	if not road.startup_error.is_empty(): quit(1); return
	var gate_fixture: Dictionary = road.loadout.snapshot()
	gate_fixture.quests[QinglanDepartureQuest.ID].accepted_location = QinglanDepartureQuest.data.accepted_location
	gate_fixture.quests[QinglanDepartureQuest.ID].done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion"]
	gate_fixture.quests[QinglanDepartureQuest.ID].token_received = true
	check(road.loadout.restore(gate_fixture).is_empty(), "map-only fixture has already completed gate report")
	road.activate_location()
	check(road.event_registry.events.size() == 15, "existing mountain road events preserved")
	check(road.content.get_node("Points/N22").has_node("Sign/LocationIcon"), "gate has exit sign")
	check(road.exits_by_point.has(ROAD+".point.n01"), "original mountain return exit preserved")
	var sect := await transfer(road,ROAD+".point.n22",SECT,SECT+".point.n01")
	if sect == null: quit(1); return
	check(sect.travel.node_positions.size()==29 and sect.content.get_node("Routes").get_child_count()==31, "29 user-marked points and 31 route segments")
	for old_id in range(1,17):
		check(sect.travel.node_positions.has(SECT+".point.n%02d"%old_id), "old saved point ID retained %02d"%old_id)
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/sources/qinglanzong-route-plan-annotated-20261120.json"))
	for row: Dictionary in plan.nodes:
		var point: MapRoutePoint = sect.content.get_node("Points/N%02d"%int(row.number))
		check(point.location_note==row.name and point.position.is_equal_approx(Vector2(row.position[0],row.position[1])), "marked location "+row.annotation)
		var signed_location := not row.annotation.begins_with("check-") and row.annotation != "6"
		check(point.has_node("Sign") == (int(row.number) == 1 or signed_location), "approved location signs only "+row.annotation)
	check(sect.event_registry.events.size()==1 and sect.event_registry.events.values()[0].type=="location_view", "only approved Changqing location view, no unconfirmed services")
	check(sect._source_size() == Vector2(3339,2508), "actual user map dimensions")
	check(sect.definition.music == ["res://assets/bgm-qinglanzong-1.mp3"], "sect soundtrack")
	check(sect.status_header.map_title.visible and sect.status_header.map_title.texture.atlas.resource_path=="res://assets/map-title-qinglanzong-complete.webp", "approved sect plaque displayed")
	check((load("res://assets/map-quyu-qinglanzong.webp") as Texture2D).get_image().has_mipmaps(), "map imported with mipmaps")
	for route: MapRoute in sect.content.get_node("Routes").get_children():
		check(route.curve.get_point_position(0).is_equal_approx(route.get_node(route.start_point).position) and route.curve.get_point_position(route.curve.point_count-1).is_equal_approx(route.get_node(route.end_point).position), "route endpoints " + route.route_id)
	sect.travel.exploration_enabled = false
	for point_id: String in sect.travel.node_positions:
		if point_id==SECT+".point.n01": continue
		check(not sect.travel.shortest_path(SECT+".point.n01",point_id).is_empty() and not sect.travel.shortest_path(point_id,SECT+".point.n01").is_empty(), "bidirectional reachability "+point_id)
	check(sect.travel.request_destination(SECT+".point.n16"), "main road destination reachable")
	for i in 80:
		sect.travel.advance(10.0)
		if sect.travel.current_node_id==SECT+".point.n16": break
	check(sect.travel.current_node_id==SECT+".point.n16", "walk reaches upper forecourt")
	sect.travel.exploration_enabled = true
	place(sect,SECT+".point.n06")
	check(sect._save_loadout().is_empty(), "sect state saved")
	var catalog := preload("res://scripts/entry/save_catalog.gd").new()
	var row: Dictionary = catalog.describe(save_path,1)
	check(row.location=="青岚宗" and row.picture=="res://assets/map-worldmap-qinglanzong.webp", "save entry uses approved sect preview")
	var created := MapLoadoutStore.candidate(sect.loadout)
	check(created.error.is_empty(), "reload candidate valid")
	var restored: MapLoadoutState = created.state
	check(MapLoadoutStore.load_into(restored,save_path).is_empty(), "saved sect state loads")
	check(restored.map_location.get("map_id")==SECT and restored.map_location.get("point_id")==SECT+".point.n06", "saved sect location restored")
	var sessions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
	check(sessions.scenes[SECT]=="res://scenes/maps/qinglanzong.tscn", "resume scene registered")
	var navigation := preload("res://scripts/quests/quest_navigation.gd").new()
	check(navigation.exit_toward(SECT,ROAD).point_id==SECT+".point.n01", "navigation knows sect return")
	check(navigation.exit_toward(ROAD,SECT).point_id==ROAD+".point.n22", "navigation knows sect gate")
	for point: MapRoutePoint in sect.content.get_node("Points").get_children(): point.present_exploration(true,true)
	for route: MapRoute in sect.content.get_node("Routes").get_children(): route.present_exploration(true,false,false,72)
	await render_route_overview(plan)
	var town_definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/qingshizhen.json"))
	check(is_equal_approx(float(sect.definition.player_display_scale_multiplier)/3339.0,float(town_definition.get("player_display_scale_multiplier",1.0))/float(town_definition.source_size[0])), "same width-fit player size as Qingshizhen")
	for dimensions: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = dimensions
		sect.zoom_factor = 1.0
		sect._fit_map()
		await settle()
		var drawn := Rect2(sect.content.position,Vector2(3339,2508)*sect.content.scale)
		check(drawn.position.x<=0.1 and drawn.position.y<=0.1 and drawn.end.x>=sect.map_viewport.size.x-0.1 and drawn.end.y>=sect.map_viewport.size.y-0.1, "map covers viewport " + str(dimensions.x))
		await capture("map-"+str(dimensions.x))
	var view = load("res://scripts/map/map_world_map.gd").new()
	root.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.present(ROAD,{})
	check(not view.landmark_markers[SECT_LOCATION].visible, "unvisited sect remains hidden")
	view.present(SECT,{ROAD:[ROAD+".point.n22"],SECT:[SECT+".point.n01"]})
	check(view.landmark_markers[SECT_LOCATION].visible, "visited sect marker appears")
	check(view.player_world_position==Vector2(2737,1510), "marker at user red point")
	check(view.catalog._points_by_map[SECT].size()==29, "29 sect points included in exploration total")
	check(view.sidebar.location_title.visible and view.sidebar.location_title.texture.atlas.resource_path=="res://assets/map-worldmap-title-qinglanzong.webp", "approved gold title displayed")
	check(view.sidebar.phrase.text=="青岚入云 · 松瀑环殿", "sect sidebar phrase")
	for dimensions: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=dimensions
		await settle()
		check(view.sidebar.description.get_line_count()<=4, "sect description fits " + str(dimensions.x))
		await capture("world-"+str(dimensions.x))
	view.queue_free()
	await settle()
	road = await transfer(sect,SECT+".point.n01",ROAD,ROAD+".point.n22")
	if road == null: quit(1); return
	road.deactivate_location()
	road.queue_free()
	await settle()
	print("QINGLANZONG: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func render_route_overview(plan: Dictionary) -> void:
	if DisplayServer.get_name()=="headless": return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(2003,1505)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var layout: Node2D = load("res://scenes/maps/qinglanzong_layout.tscn").instantiate()
	layout.scale = Vector2(2003.0/3339.0,1505.0/2508.0)
	viewport.add_child(layout)
	for row: Dictionary in plan.nodes:
		var label := Label.new()
		label.text = "出口" if row.kind=="exit" else (row.annotation if not row.annotation.begins_with("check-") else "✓")
		label.position = Vector2(row.position[0]-18,row.position[1]-68)
		label.add_theme_font_size_override("font_size",38)
		label.add_theme_color_override("font_color",Color.WHITE)
		label.add_theme_color_override("font_outline_color",Color("572c15"))
		label.add_theme_constant_override("outline_size",12)
		layout.add_child(label)
	await settle()
	await RenderingServer.frame_post_draw
	check(viewport.get_texture().get_image().save_png(output+"/route-overview.png")==OK,"render actual route curves and user labels")
	viewport.queue_free()
