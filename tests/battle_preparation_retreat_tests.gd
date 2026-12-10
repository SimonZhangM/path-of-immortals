extends SceneTree

const MAP := "base.map.quyu.diecuifeng"
const ENCOUNTER_POINT := MAP + ".point.n07"
const Slots = MapLoadoutStore.SaveSlots
const Files = preload("res://scripts/entry/save_file.gd")
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func click(button: Control) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var directory := "user://test-preparation-retreat-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory + "auto.json"
	MapLoadoutStore.GameSaveSession.index_path = directory + "index.json"
	var path := Slots.working_path()
	var map = load("res://scenes/maps/diecuifeng.tscn").instantiate()
	map.inventory_save_path = path
	map.arrival_point_id = MAP + ".point.n05"
	root.add_child(map)
	current_scene = map
	for frame in 5: await process_frame
	check(map.startup_error.is_empty(), "map starts")
	var small_limits: Dictionary = map.player_status.maxima.duplicate()
	check(map.loadout.select_board("base.map_item.qinglan_board_6").is_empty(), "equip the higher capacity board on the map")
	for key: String in small_limits:
		map.player_status.set_resource(key, map.player_status.maxima[key])
		check(map.player_status.resources[key] > small_limits[key], "start above ordinary bag capacity: " + key)
	check(MapLoadoutStore.save(map.loadout, path).is_empty(), "save real high-board resources before entering")
	map.travel.exploration_enabled = false
	check(map.travel.request_destination(ENCOUNTER_POINT), "adjacent encounter is reachable")
	map.travel.advance(1000)
	check(map.encounter_dialog.visible, "encounter reached by travel")
	if not map.encounter_dialog.visible:
		quit(1)
		return
	var event_id: String = map.event_state.active_id
	var approach: String = map.travel.last_arrival.from
	var receipts: Dictionary = map.loadout.battle_rewards.duplicate(true)
	var cooldowns: Dictionary = map.loadout.encounter_cooldowns.duplicate()
	map._confirm_encounter()
	var presentation := root.get_node("MapPresentation")
	while current_scene == map or presentation.transitioning: await process_frame
	var battle := current_scene
	var game: GameManager = battle.get_node("GameManager")
	var ui = battle.get_node("MainUI")
	var flow = battle.get_node("MapBattleReturn")
	var state := game.simulation.state
	check(state.phase == GameState.Phase.PREPARATION and not ui._retreat_button.disabled, "preparation enables retreat")
	check(flow.retreat_point_id == approach, "return targets the actual approach")
	var quick_before := FileAccess.get_sha256(Slots.quick_path())
	check(Files.read(Slots.quick_path()).save_info.checkpoint_reason == "before_battle", "pre-battle checkpoint exists")
	var playtime = root.get_node("SavePlaytime")
	playtime.set_process(false)
	playtime._process(0.0)
	game.set_adjustment(true)
	var bag: Dictionary = game.storage.entries().filter(func(row): return row.item_id == "base.map_item.bag_board")[0]
	var big: Dictionary = game.storage.entries().filter(func(row): return row.item_id == "base.map_item.qinglan_board_6")[0]
	var before_shrink := FileAccess.get_sha256(path)
	check(DirAccess.make_dir_absolute(path + ".tmp") == OK and game.change_board(bag.instance_id), "shrink while preparation writes are blocked")
	check(game.can_retry_inventory_save() and FileAccess.get_sha256(path) == before_shrink, "blocked layout leaves old board and resources on disk")
	check(DirAccess.remove_absolute(path + ".tmp") == OK and game.persist_consumption(), "commit the pending smaller board")
	var small_save := Files.read(path)
	check(small_save.board_id == "base.board.bag", "smaller board is on disk")
	for key: String in small_limits:
		check(game.party[0].get(key) == small_limits[key] and small_save.growth.resources[key] == CultivationGrowth.cents(small_limits[key]), "shrunk resources commit together with the board: " + key)
	check(game.change_board(big.instance_id), "regrow in preparation")
	var regrown := Files.read(path)
	for key: String in small_limits:
		check(regrown.growth.resources[key] == CultivationGrowth.cents(small_limits[key]), "regrowing does not refill " + key)
	check(game.change_board(bag.instance_id), "leave with ordinary bag")
	var started := []
	game.battle_started.connect(func(): started.append(true))
	var loadout := game._durable_snapshot.duplicate(true)
	flow.save_path = path.path_join("missing.json")
	click(ui._retreat_button)
	check(current_scene == battle and ui._preparation_exit_error.is_visible_in_tree(), "save failure stays in preparation with a visible error")
	check(map.event_state.active_id == event_id and not ui._retreat_button.disabled, "failed departure can be retried")
	check(FileAccess.get_sha256(Slots.quick_path()) == quick_before and Checkpoints.pending_quick.is_empty(), "failed landing does not queue a return checkpoint")
	flow.save_path = path
	check(DirAccess.make_dir_absolute(Slots.quick_path() + ".tmp") == OK, "block only the quick slot on return")
	click(ui._retreat_button)
	check(presentation.transitioning and not ui._retreat_dialog.visible and not ui._countdown.visible, "one click returns directly without a result or countdown")
	while current_scene == battle or presentation.transitioning: await process_frame
	check(started.is_empty() and state.result.is_empty() and state.time_usec == 0 and state.retreat_at_usec < 0, "no battle or retreat timer started")
	check(current_scene == map and map.travel.current_node_id == approach and not map.travel.paused, "original map resumed at previous node")
	check(not map.event_state.is_active() and not map.event_state.completed.has(event_id), "encounter closed and enemy still alive")
	var landing := Files.read(path)
	check(landing.board_id == "base.board.bag" and landing.map_location.point_id == approach, "working slot has the smaller board and correct landing")
	for key: String in small_limits:
		check(map.player_status.resources[key] == small_limits[key], "returned map shows reduced %s: %s (expected %s)" % [key, map.player_status.resources[key], small_limits[key]])
		check(landing.growth.resources[key] == CultivationGrowth.cents(map.player_status.resources[key]), "landing file matches the map: " + key)
	check(FileAccess.get_sha256(Slots.quick_path()) == quick_before and Checkpoints.pending_quick.get("save_info", {}).get("checkpoint_reason") == "battle_return", "old quick survives and completed battle return is queued")
	check(DirAccess.remove_absolute(Slots.quick_path() + ".tmp") == OK, "unblock only the quick slot")
	playtime._process(5.1)
	var quick := Files.read(Slots.quick_path())
	check(Checkpoints.pending_quick.is_empty() and quick.save_info.checkpoint_reason == "battle_return", "map-safe playtime tick writes the pending battle return")
	check(quick.growth.resources == landing.growth.resources and quick.board_id == landing.board_id and quick.map_location == landing.map_location, "retried quick matches working resources, board and landing")
	check(MapLoadoutStore.load_into(map.loadout, path).is_empty(), "returned save loads")
	var saved: Dictionary = map.loadout.snapshot()
	check(saved.map_location.point_id == approach and map.loadout.map_previous_location.is_empty(), "saved at the retreat point")
	check(map.loadout.battle_rewards == receipts and map.loadout.encounter_cooldowns == cooldowns, "no victory receipt or respawn cooldown")
	check(saved.owned_units == loadout.owned_units and saved.placements == loadout.placements, "inventory and board preserved")
	check(saved.growth.get("experience",0) == loadout.growth.get("experience",0) and saved.growth.progress == loadout.growth.progress, "no battle rewards")
	map.travel.exploration_enabled = false
	check(map.travel.request_destination(ENCOUNTER_POINT), "return route stays open")
	map.travel.advance(1000)
	check(map.encounter_dialog.visible and map.event_state.active_id == event_id, "same enemy can be challenged immediately")
	map.deactivate_location()
	map.queue_free()
	for frame in 5: await process_frame
	presentation.music.stop()
	MapLoadoutStore.SaveMetadata.stop()
	print("PREPARATION RETREAT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
