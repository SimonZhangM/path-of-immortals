extends SceneTree

const MAP := "base.map.quyu.diecuifeng"
var map

func _initialize() -> void:
	run.call_deferred()

func arrive(node: String, wins: int) -> void:
	var point := MAP + ".point." + node
	map.travel.current_node_id = point
	map.travel.mode = "idle"
	map.travel.node_arrived.emit(point)
	assert(map.encounter_dialog.visible and map.event_state.active_event().enemy_id == "base.enemy.xiwenlingyuan")
	var expected := "暂未开放\n威压要求：胜利%d/3次，且高一等级。" % wins
	assert(map.encounter_dialog.intimidate_button.disabled and map.encounter_dialog.intimidate_button.tooltip_text == expected)

func settle_battle() -> void:
	var event: Dictionary = map.event_state.active_event()
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = map.inventory_save_path
	game.player_snapshot = map.player_status.battle_snapshot()
	game.enemy_id = event.enemy_id
	root.add_child(game)
	game.set_process(false)
	assert(game.startup_error.is_empty())
	var flow = load("res://scripts/map/map_battle_return.gd").new()
	flow.manager = game
	flow.player_status = map.player_status
	flow.events = map.event_state
	flow.event_id = event.id
	flow.save_path = map.inventory_save_path
	game.add_child(flow)
	game.start_battle()
	assert(not flow._award_victory().is_empty())
	game.simulation._finish("victory", 0)
	flow._record_result()
	assert(flow.reward_error.is_empty() and flow._recorded)
	var settled := game._durable_snapshot.duplicate(true)
	assert(flow._award_victory().is_empty() and game._durable_snapshot == settled)
	assert(map.resume_after_battle(settled).is_empty())
	assert(MapLoadoutStore.load_into(map.loadout, map.inventory_save_path).is_empty())
	game.free()

func run() -> void:
	create_timer(40).timeout.connect(func(): quit(2))
	map = load("res://scenes/maps/diecuifeng.tscn").instantiate()
	map.inventory_save_path = "user://test-intimidation-settlement-%d.json" % Time.get_ticks_usec()
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	map.set_process(false)
	for frame in 4: await process_frame
	assert(map.startup_error.is_empty())
	var growth := CultivationGrowth.initial(1)
	growth.layer = 3
	growth.progress = CultivationGrowth.target(growth) - 1
	var snapshot: Dictionary = map.loadout.snapshot()
	snapshot.growth = growth
	assert(map.loadout.restore(snapshot).is_empty())
	map.player_status.apply_growth(map.loadout.growth)
	assert(MapLoadoutStore.save(map.loadout, map.inventory_save_path).is_empty())
	arrive("n07", 0)
	settle_battle()
	assert(map.loadout.growth.layer == 4)
	arrive("n22", 0)
	settle_battle()
	arrive("n24", 1)
	var path: String = map.inventory_save_path
	map.free()
	MapLoadoutStore.SaveMetadata.stop()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for frame in 4: await process_frame
	print("INTIMIDATION SETTLEMENT: promotion win excluded, next win persisted once, third site shows 1/3")
	quit()
