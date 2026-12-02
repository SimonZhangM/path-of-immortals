extends "res://tests/storage_capacity_limits_tests.gd"

func settle() -> void:
	for i in 8: await process_frame

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	await settle()
	check(map.startup_error.is_empty(), "isolated actual map starts")
	if DisplayServer.get_name() == "headless":
		capacity_checks(map.loadout)
	else:
		for resolution in [Vector2i(1920,1080), Vector2i(2560,1440)]:
			root.size = resolution
			var ui: MapInventoryScreen = map.inventory_screen
			ui.set_warehouse("")
			ui.show()
			await settle()
			var expected := ui.return_button.get_global_rect()
			var local_position := ui.return_button.position
			await capture("bag", resolution.x)
			ui.set_warehouse(HOME)
			await settle()
			check(ui.return_button.position.distance_to(local_position) < 0.1, "warehouse local footer equals bag")
			check(ui.return_button.get_global_rect().position.distance_to(expected.position) < 0.1, "warehouse screen footer equals bag")
			await capture("warehouse", resolution.x)
			ui.hide()
			map._ensure_task_view()
			map.task_screen.show()
			await settle()
			var task = map.task_screen
			check(absf(task.return_button.position.y - local_position.y) < 0.1, "task footer height equals bag")
			check(absf(task.return_button.get_global_rect().position.y - expected.position.y) < 0.1, "task screen footer height equals bag")
			check(absf(task.return_button.get_rect().get_center().x - task.left_panel.size.x * 0.5) < 0.1, "task button centered in its own wider sidebar")
			check(task.return_button.get_global_rect().size.distance_to(expected.size) < 0.1, "task button size retained")
			await capture("task", resolution.x)
			map.task_screen.hide()
	map.queue_free()
	await settle()
	print("STORAGE DEFAULTS / SIDEBAR: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func capture(label: String, width: int) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://artifacts/sidebar-%s-%d.png" % [label,width])

func capacity_checks(source: MapLoadoutState) -> void:
	check(source.storage_capacity_limit() == 40, "bag default and legacy test override now 40")
	check(JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json")).bag_capacity == 40, "formal new game capacity 40")
	var fresh_registry := ContentRegistry.new()
	check(fresh_registry.load_base_content(), "fresh formal creation registry")
	var created := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"容量测试", "surname":"", "given_name":"", "gender":"male", "root_selection":{"elements":["wood"]}}, fresh_registry)
	check(created.error.is_empty() and created.state.storage_capacity_limit() == 40 and not created.state.is_test_save, "actual formal character factory starts at 40: " + str(created.error))
	check(source.warehouse_capacity_limit(HOME) == 100, "home capacity 100")
	check(source.warehouse_capacity_limit("base.warehouse.qinglanzong.home") == 100, "sect residence capacity 100")
	var state := fixture(source, 50, [SWORD])
	check(state.set_bag_capacity(50).is_empty(), "50 kinds fit exactly")
	var raw := state.snapshot()
	raw.owned_units["warehouse.sword"] = SWORD
	raw.warehouses = {HOME:{"warehouse.sword":SWORD}}
	check(state.restore(raw).is_empty(), "warehouse boundary fixture")
	var before := state.snapshot()
	check(not Transfer.execute(state,HOME,SWORD,true,"").is_empty(), "51st bag kind rejected")
	check(state.snapshot() == before and Transfer.preview(state,HOME,SWORD,true).blocked, "bag rejection atomic and preview agrees")
	check(state.set_bag_capacity(100).is_empty(), "future expansion to 100 supported")
	check(state.restore(state.snapshot()).is_empty() and state.storage_capacity_limit() == 100, "expanded capacity survives reload")
	var legacy := state.snapshot()
	legacy.erase("bag_capacity_version")
	check(state.restore(legacy).is_empty() and state.storage_capacity_limit() == 40, "old default 100 migrates once to 40")
	check(state.snapshot().owned_units == before.owned_units, "migration retains all owned units")
	state = fixture(source, 102)
	raw = state.snapshot()
	raw.bag_capacity = 50
	raw.warehouses = {HOME:{}}
	var ids: Array = raw.owned_units.keys()
	for i in 100: raw.warehouses[HOME][ids[i]] = raw.owned_units[ids[i]]
	check(state.restore(raw).is_empty(), "100 warehouse kinds fixture")
	var extra: String = raw.owned_units[ids[100]]
	before = state.snapshot()
	check(not Transfer.execute(state,HOME,extra,false,"").is_empty(), "101st warehouse kind rejected")
	check(state.snapshot() == before and Transfer.preview(state,HOME,extra,false).blocked, "warehouse rejection atomic and preview agrees")
	check(not Transfer.execute(state,HOME,"",false,"",true).is_empty(), "bulk deposit cannot bypass limit")
	var existing: String = raw.owned_units[ids[0]]
	raw.owned_units["same.kind"] = existing
	check(state.restore(raw).is_empty(), "stack fixture")
	check(Transfer.execute(state,HOME,existing,false,"").is_empty(), "same-kind stack accepted at 100")
	check(MapLoadoutState.warehouse_used_slots(state.warehouses[HOME]) == 100, "stack counts once")
	var removal := Transfer.perform(state,HOME,existing,true,"")
	check(removal.error.is_empty(), "withdraw frees warehouse slot")
	check(Transfer.execute(state,HOME,extra,false,"").is_empty(), "new kind fills freed slot")
	before = state.snapshot()
	check(not Transfer.undo_error(state,removal.receipt).is_empty(), "undo preview prevents 101st warehouse kind")
	check(not Transfer.undo(state,removal.receipt,"").is_empty() and state.snapshot() == before, "undo cannot bypass capacity")
	state = fixture(source, 105)
	legacy = state.snapshot()
	legacy.erase("bag_capacity_version")
	check(state.restore(legacy).is_empty() and state.storage_used_slots() == 105 and state.storage_capacity_limit() == 40, "legacy overfull bag loads without item loss")
	legacy.warehouses = {HOME:legacy.owned_units.duplicate()}
	check(state.restore(legacy).is_empty() and MapLoadoutState.warehouse_used_slots(state.warehouses[HOME]) == 105, "legacy overfull warehouse loads without loss")
	check(state.restore(state.snapshot(), true).is_empty(), "unchanged overfull state allowed")
