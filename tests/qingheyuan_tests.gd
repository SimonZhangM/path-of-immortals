extends "res://tests/world_map_discovery_tests.gd"
## New transit map, existing story gate, save/resume, and static world art.
const FIELD := "base.map.quyu.qingheyuan"
const VILLAGE := "base.map.quyu.baishacun"
const FIELD_LOCATION := "base.world_location.qingheyuan"
const GATE := "base.story.qingshihewan.cultivator_rescued"

func find_map(map_id: String) -> Control:
	for child in root.get_children():
		if child.has_method("_try_open_exit") and child.definition.id == map_id:
			return child
	return null

func place(map: Control, point_id: String) -> void:
	map.travel.stop_at_current_node()
	map.travel.current_node_id = point_id
	map.travel.map_position = map.travel.node_positions[point_id]
	map.travel.paused = false
	map.loadout.set_map_location(map.definition.id, point_id)
	map._visit_exploration(point_id)
	map.player.present(map.travel)

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await settle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output + "/" + label + ".png") == OK, "saved " + label)

func transfer(map: Control, point: String, expected_map: String, expected_point: String) -> Control:
	place(map, point)
	check(map._try_open_exit(point), "exit opens " + point)
	check(not map.exit_dialog.confirm_button.disabled, "exit permitted " + point)
	await map._complete_exit()
	await settle()
	var next := find_map(expected_map)
	check(next != null, "actual transfer to " + expected_map)
	if next != null:
		next.set_process(false)
		check(next.startup_error.is_empty(), "destination starts " + expected_map)
		check(next.travel.current_node_id == expected_point, "correct arrival node " + expected_point)
		check(not next.is_exit_open(), "arrival does not bounce back")
	return next

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qingheyuan-20261119"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/test_session_%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/session.json"
	MapLoadoutStore.GameSaveSession.active_path = ""
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920, 1080)
	var town := await boot("qingshizhen", TOWN + ".point.n30")
	if not town.startup_error.is_empty(): quit(1); return
	town.activate_location()
	var gate_exit: Dictionary = town.exits_by_point[TOWN + ".point.n30"]
	var raw: Dictionary = town.loadout.snapshot()
	raw.narrative.flags[GATE] = false
	check(town.loadout.restore(raw).is_empty(), "isolated locked state")
	check(not town._exit_lock_hint(gate_exit).is_empty(), "original river quest gate remains")
	check(gate_exit.scene == "res://scenes/maps/qingheyuan.tscn", "town exit now goes through fields")
	raw.narrative.flags[GATE] = true
	check(town.loadout.restore(raw).is_empty(), "isolated unlocked state")
	check(MapLoadoutStore.save(town.loadout,save_path).is_empty(), "isolated state saved")
	var field := await transfer(town, TOWN + ".point.n30", FIELD, FIELD + ".point.n01")
	if field == null: quit(1); return
	check(field.travel.node_positions.size() == 30 and field.content.get_node("Routes").get_child_count() == 30, "30 marked road points, 30 segments")
	check(field.event_registry.events.size() == 5, "three chests, herb and mine")
	check(Vector2(field.definition.source_size[0],field.definition.source_size[1]) == Vector2(2885,1649), "map uses actual adopted dimensions")
	check(field.status_header.map_title.visible, "complete region plaque displayed")
	check(field.status_header.map_title.texture.atlas.resource_path == "res://assets/map-title-qingheyuan-complete.webp", "new plaque bound")
	for route: MapRoute in field.content.get_node("Routes").get_children():
		check(route.curve.get_point_position(0).is_equal_approx(route.get_node(route.start_point).position) and route.curve.get_point_position(route.curve.point_count-1).is_equal_approx(route.get_node(route.end_point).position), "curve attached " + route.route_id)
	for name: String in ["map-qingheyuan", "map-worldmap-qingheyuan", "map-worldmap-title-qingheyuan", "map-title-qingheyuan-complete"]:
		var texture := load("res://assets/" + name + ".webp") as Texture2D
		check(texture != null and texture.get_image().has_mipmaps(), "loaded with mipmaps " + name)
	field.travel.exploration_enabled = false
	check(field.travel.request_destination(FIELD + ".point.n10"), "main road traversable")
	for i in 40:
		field.travel.advance(10.0)
		if field.travel.current_node_id == FIELD + ".point.n10": break
	check(field.travel.current_node_id == FIELD + ".point.n10", "walk reaches village road along curves")
	if field.is_exit_open(): field._cancel_exit()
	field.travel.exploration_enabled = true
	place(field, FIELD + ".point.n05")
	check(field._save_loadout().is_empty(), "field position saved")
	var catalog := preload("res://scripts/entry/save_catalog.gd").new()
	var row: Dictionary = catalog.describe(save_path, 1)
	check(row.location == "青禾原" and row.picture == "res://assets/map-worldmap-qingheyuan.webp", "save row uses field name and preview")
	var navigation := preload("res://scripts/quests/quest_navigation.gd").new()
	check(navigation.exit_toward(FIELD,VILLAGE).point_id == FIELD+".point.n10", "tracked homecoming points to village road")
	check(navigation.exit_toward(FIELD,TOWN).point_id == FIELD+".point.n01", "return tasks point to town road")
	var view = load("res://scripts/map/map_world_map.gd").new()
	root.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.present(TOWN,{})
	check(not view.landmark_markers[FIELD_LOCATION].visible, "unvisited field stays undiscovered")
	view.present(FIELD, {TOWN:[TOWN+".point.n30"],FIELD:[FIELD+".point.n01"],VILLAGE:[VILLAGE+".point.n01"]})
	check(view.player_world_position == Vector2(2426,1928), "world marker matches red annotation")
	check(view.catalog._points_by_map[FIELD].size() == 30, "field participates in exploration")
	check(view.sidebar.location_title.texture.atlas.resource_path == "res://assets/map-worldmap-title-qingheyuan.webp", "world title art")
	check(view.sidebar.picture.texture.resource_path == "res://assets/map-worldmap-qingheyuan.webp", "world preview art")
	check(view.sidebar.phrase.text == "禾风拂野 · 阡陌连村", "field phrase")
	check(view.sidebar.description.text.contains("青石镇与白沙村"), "description ties both settlements")
	for dimensions: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = dimensions
		await settle()
		check(view.sidebar.description.get_line_count() <= 4, "description fits sidebar")
		await capture("world-" + str(dimensions.x))
	view.queue_free()
	await settle()
	root.size = Vector2i(1920,1080)
	for point: MapRoutePoint in field.content.get_node("Points").get_children(): point.present_exploration(true,true)
	for route: MapRoute in field.content.get_node("Routes").get_children(): route.present_exploration(true,false,false,72)
	field.zoom_factor = 1.0
	field._fit_map()
	await capture("route-overview")
	# Read saved state through the same store used for game startup.
	var created := MapLoadoutStore.candidate(field.loadout)
	check(created.error.is_empty(), "reload state configured: " + str(created.error))
	var restored: MapLoadoutState = created.state
	check(MapLoadoutStore.load_into(restored,save_path).is_empty(), "saved field state loads")
	check(restored.map_location.get("map_id") == FIELD and restored.map_location.get("point_id") == FIELD+".point.n05", "field position survives reload")
	var village := await transfer(field, FIELD+".point.n10", VILLAGE, VILLAGE+".point.n01")
	if village == null: quit(1); return
	field = await transfer(village,VILLAGE+".point.n01",FIELD,FIELD+".point.n10")
	if field == null: quit(1); return
	town = await transfer(field,FIELD+".point.n01",TOWN,TOWN+".point.n30")
	if town == null: quit(1); return
	town.deactivate_location()
	town.queue_free()
	await settle()
	print("QINGHEYUAN: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
