extends SceneTree
const SaveFile = preload("res://scripts/entry/save_file.gd")
var checks := 0
var failures: Array = []
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); push_error(message)
func wait_ms(ms: int) -> void:
	var deadline := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < deadline: await process_frame
func run() -> void:
	create_timer(45).timeout.connect(func(): push_error("Diagnostics integration timeout"); quit(2))
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"auto_save":false,"quick_save":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "Content loaded")
	var made := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"林澈","surname":"林","given_name":"澈","gender":"male","root_selection":{"elements":["water"]}},registry)
	check(made.error.is_empty(), "Isolated new state")
	var state: MapLoadoutState = made.state
	state.spirit_stones = 321
	state.set_map_location("base.map.quyu.qingshizhen","base.map.quyu.qingshizhen.point.n31")
	var fixture := "user://manual_save_03.json"
	var snapshot := state.snapshot()
	snapshot.save_info = {"save_kind":"manual"}
	check(SaveFile.write(fixture,snapshot) == OK, "Snapshot written")
	var old_hash := FileAccess.get_sha256(fixture)
	MapLoadoutStore.GameSaveSession.clear_selection()
	var router = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	router.inventory_save_path = fixture
	root.add_child(router)
	current_scene = router
	while is_instance_valid(router) or root.has_node("GameLoadingOverlay"): await process_frame
	var map = current_scene
	check(map.startup_error.is_empty(), "Actual startup succeeds")
	check(map.travel.current_node_id == "base.map.quyu.qingshizhen.point.n31", "Saved location preserved")
	check(map.loadout.spirit_stones == 321, "Resources preserved")
	map.set_inventory_open(true)
	check(map.is_inventory_open(), "Inventory still opens")
	map.set_inventory_open(false)
	check(not map.is_inventory_open(), "Inventory still closes")
	map.set_task_open(true)
	check(map.is_task_open() == map._shortcut_available("map_tasks"), "Task panel follows its existing unlock gate")
	map.set_task_open(false)
	await wait_ms(1100)
	var live = root.get_node("RuntimeDiagnostics").session
	var context: Dictionary = live.snapshot().context
	check(context.map == "base.map.quyu.qingshizhen", "Live map context captured")
	check(context.node == "base.map.quyu.qingshizhen.point.n31", "Live node context captured")
	root.get_node("GameSettings").apply_values({"background_pause":true})
	root.get_node("GameSettings").set_application_focus(false)
	await wait_ms(1100)
	check(paused, "Focus loss still pauses game")
	check(live.snapshot().context.tree_paused, "Paused scene state recorded")
	check(Time.get_ticks_msec()-int(live.snapshot().last_pulse_ms)<1200, "Diagnostic pulse survives tree pause")
	root.get_node("GameSettings").set_application_focus(true)
	check(not paused, "Focus restoration resumes game")
	var manager := GameManager.new()
	root.add_child(manager)
	check(manager.startup_error.is_empty(), "Battle manager initialized")
	manager.start_battle()
	await wait_ms(1100)
	check(live.snapshot().context.has("battle"), "Battle context sampled")
	check(live.snapshot().context.battle.has("seed"), "Battle seed recorded")
	check(live.snapshot().context.battle.simulation_usec>0, "Simulation time captured")
	check(manager.request_retreat(), "Battle retreat still works")
	var retreat_deadline := Time.get_ticks_msec() + 7000
	while not manager.simulation.state.is_finished() and Time.get_ticks_msec() < retreat_deadline: await process_frame
	check(manager.simulation.state.is_finished(), "Retreat reaches its actual settlement tick")
	manager.queue_free()
	await process_frame
	var records: Array = live.snapshot().recent
	for kind in ["session.load", "map.resource_load", "map.initialize_staged", "loadout.read", "loadout.write", "ui.inventory", "ui.task"]:
		check(records.any(func(r): return r.kind == "operation.begin" and r.fields.get("operation_kind") == kind), "Boundary recorded: " + kind)
	check(records.any(func(r): return r.kind == "battle.started"), "Battle start recorded")
	check(records.any(func(r): return r.kind == "battle.finished"), "Battle result recorded")
	check(live.snapshot().active_operations.is_empty(), "No leaked operation spans")
	check(FileAccess.get_sha256(fixture) == old_hash, "Manual snapshot unmodified")
	map.deactivate_location()
	map.queue_free()
	current_scene = null
	for frame in 4: await process_frame
	print("DIAGNOSTICS_INTEGRATION: ",checks," checks, ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
