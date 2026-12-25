extends SceneTree

const Files = preload("res://scripts/entry/save_file.gd")
const PILL := "base.map_item.t01_0026"
var checks := 0
var failures := 0
var directory := "res://artifacts/battle-return-latency-20261101/"

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func settle() -> void:
	for i in 5: await process_frame

func click(button: Control) -> void:
	var event := InputEventMouseButton.new()
	event.position = button.get_global_rect().get_center()
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)

func test_pending_victory(map, battle, game: GameManager, ui, presentation) -> void:
	var flow = battle.get_node("MapBattleReturn")
	var encounter: String = flow.event_id
	var battle_id: String = flow._battle_id
	var blocker := game.loadout_save_path + ".tmp"
	var stack: Dictionary = game.storage.entries().filter(func(row): return row.item_id == PILL)[0]
	var first: String = stack.units[0].id
	var second: String = stack.units[1].id
	var large: Dictionary = game.storage.entries().filter(func(row): return row.item_id == "base.map_item.qinglan_board_6")[0]
	game.set_adjustment(true)
	var board: InventoryView = ui.ally_panel.bags[0]
	var messages: Array[String] = []
	board.feedback.connect(func(message): messages.append(message))
	board._drop_data(board.visible_art_rect().get_center(), {"kind":"battle_board", "storage_id":large.instance_id, "epoch":game.interaction_epoch})
	check(ui.board_change_dialog.visible and messages.is_empty(), "opening board confirmation does not report a completed move")
	click(ui.board_change_dialog.cancel_button)
	board._drop_data(board.cell_center(Vector2i.ZERO), {"kind":"storage", "storage_id":stack.instance_id, "quantity":2, "epoch":game.interaction_epoch})
	check(game.party[0].inventory.item_at(Vector2i.ZERO) == first and messages.count("已调整位置") == 1, "place two real pills and report the successful move once")
	var old_inventory := game.party[0].inventory
	check(DirAccess.make_dir_absolute(blocker) == OK and game.change_board(large.instance_id), "switch board while its save is blocked")
	await settle()
	check(ui._retry_save_button.is_visible_in_tree() and ui.storage_panel.visible and not game.can_adjust(), "open bag exposes a preparation retry")
	var errors: Array = []
	game.feedback.connect(func(message): errors.append(message))
	click(ui._retry_save_button)
	check(errors.size() == 1 and not game.consumption_save_error.is_empty() and ui._retry_save_button.visible, "unsuccessful click retries and remains available")
	ui.storage_panel.find_child("CloseBattleStorage", true, false).pressed.emit()
	await settle()
	check(not ui.storage_panel.visible and ui._retry_save_button.is_visible_in_tree(), "retry stays reachable with the bag closed")
	check(DirAccess.remove_absolute(blocker) == OK, "restore preparation writes")
	click(ui._retry_save_button)
	check(game.simulation.state.phase == GameState.Phase.PREPARATION and game._pending_consumption.is_empty() and not ui._retry_save_button.visible, "retry saves without starting or leaving")
	check(game.move_item(0, first, Vector2i(1, 0)) and game.party[0].inventory.item_at(Vector2i(1, 0)) == first, "board remains editable after closing bag and retrying")
	var dagger: Dictionary = game.storage.entries().filter(func(row): return row.item_id == "base.map_item.t01_0005")[0]
	check(game.equip(dagger.instance_id, 0, Vector2i(2, 0)), "equip a dagger for the finishing hit")
	var path := game.loadout_save_path
	var before := Files.read(path)
	var before_hash := FileAccess.get_sha256(path)
	var map_growth: Dictionary = map.loadout.growth.duplicate(true)
	var balances: Dictionary = map.player_status.resources.duplicate()
	var expected_growth: Dictionary = game._durable_snapshot.growth.duplicate(true)
	var rewards: Dictionary = game.enemies[0].definition.progression_rewards
	var expected_state := MapLoadoutStore.candidate(map.loadout)
	check(expected_state.error.is_empty(), "build independent expected growth")
	var model: MapLoadoutState = expected_state.state
	CultivationGrowth.award(expected_growth, MapLoadoutState.Achievements.cultivation(model, CultivationGrowth.cents(rewards.cultivation)))
	expected_growth.experience += MapLoadoutState.Achievements.experience(model, int(rewards.experience))
	check(DirAccess.make_dir_absolute(blocker) == OK, "block writes before combat settlement")
	var batches: Array = []
	game.presentation_events.connect(func(batch): batches.append(batch.map(func(e): return e.kind)))
	game.set_speed(1.0)
	game.start_battle()
	game.party[0].hp -= 20
	game.party[0].stamina = game.party[0].maximum("stamina")
	# Keep the save-order fixture independent of the spider's armor and control timing.
	game.simulation.timeline.set_all(game.enemies[0], false)
	game.enemies[0].armor = 0
	game.enemies[0].hp = 1
	game.simulation.t01.forced_rolls.assign([0.1, 0.1, 0.1, 0.1])
	game._process(4.0)
	check(batches.size() == 1 and batches[0].count("pill_used") == 1 and "finished" in batches[0] and game.simulation.state.result == "victory", "one simulation advance uses a pill and wins the encounter: %s" % str(batches))
	if not game.simulation.state.is_finished(): return
	check(old_inventory.get_instance(first).units.size() == 2 and game.party[0].inventory.get_instance(first).units.size() == 1, "retained and live board stacks are independent")
	check(FileAccess.get_sha256(path) == before_hash and not flow._recorded and not flow._progression_recorded and not game.loot_error.is_empty(), "first award, progress and consumption all remain uncommitted")
	ui._show_victory_rewards()
	ui.victory_rewards.accept_button.pressed.emit()
	check(current_scene == battle and not flow._returning and FileAccess.get_sha256(path) == before_hash, "blocked claim changes neither scene nor file")
	check(map.loadout.growth == map_growth and map.player_status.resources == balances and map.event_state.active_id == encounter, "blocked victory keeps hidden resources, ledger and encounter unchanged")
	check(DirAccess.remove_absolute(blocker) == OK, "allow first reward commit")
	ui.victory_rewards.accept_button.pressed.emit()
	while current_scene == battle or presentation.transitioning: await process_frame
	var saved := Files.read(path)
	check(current_scene == map and map.event_state.completed.has(encounter), "winning claim returns to the original completed encounter")
	var receipts: Dictionary = saved.get("battle_rewards", {})
	check(receipts.size() == before.get("battle_rewards", {}).size() + 1 and receipts.has(battle_id), "exactly one new reward receipt for this battle")
	var drops: Array = receipts.get(battle_id, {}).get("drops", [])
	var expected_owned: Dictionary = before.owned_units.duplicate()
	expected_owned.erase(first)
	var original_units: Dictionary = saved.owned_units.duplicate()
	var new_items: Array = []
	for id: String in saved.owned_units:
		if not before.owned_units.has(id):
			new_items.append(saved.owned_units[id])
			original_units.erase(id)
	new_items.sort()
	var expected_drops := drops.duplicate()
	expected_drops.sort()
	check(not drops.is_empty() and new_items == expected_drops and original_units == expected_owned, "only the consumed pill and receipted loot changed ownership")
	check(saved.board_id == "base.board.qinglan_6" and saved.placements.any(func(row): return row.instance_id == second and row.unit_ids == [second]), "new board and remaining stack head survive settlement")
	check(map.loadout.inventory.item_at(Vector2i(1, 0)) == second and map.loadout.snapshot().owned_units == saved.owned_units, "restored map matches the disk inventory")
	check(saved.growth.experience == expected_growth.experience and saved.growth.progress == expected_growth.progress and map.loadout.growth.progress == saved.growth.progress, "one victory worth of experience and cultivation on disk and map")

func test_paused_retry(game: GameManager, ui) -> void:
	check(game._durable_loadout.set_bag_capacity(200).is_empty(), "fixture bag has room to remove the sword")
	game._durable_snapshot = game._durable_loadout.snapshot()
	var sword: Dictionary = game.storage.entries().filter(func(row): return row.item_id == "base.map_item.qingshi_short_sword")[0]
	var id: String = sword.instance_id
	var spare: String = sword.units[1].id
	game.set_adjustment(true)
	check(game.equip(id, 0, Vector2i.ZERO), "equip sword before battle")
	game.start_battle()
	game.set_speed(1.0)
	game._process(0.5)
	game.pause_battle()
	var sim := game.simulation
	var at := sim.state.time_usec
	var remaining := sim.timeline.remaining(id)
	var path := game.loadout_save_path
	var blocker := path + ".tmp"
	for keep_open in [true, false]:
		game.set_adjustment(true)
		var before := FileAccess.get_sha256(path)
		check(DirAccess.make_dir_absolute(blocker) == OK and game.unequip(0, id), "pause and remove sword with blocked disk")
		if not keep_open: ui.storage_panel.find_child("CloseBattleStorage", true, false).pressed.emit()
		await settle()
		check(ui._retry_save_button.is_visible_in_tree() and ui.storage_panel.visible == keep_open and not game.can_adjust(), "retry accessible while paused with open/closed bag")
		click(ui._retreat_button)
		check(ui._preparation_exit_error.is_visible_in_tree() and ui._preparation_exit_error.text == game.consumption_save_error and sim.state.retreat_at_usec < 0, "blocked retreat explains the disk error without starting a countdown")
		var errors: Array = []
		var record_error := func(message): errors.append(message)
		game.feedback.connect(record_error)
		if ui._retry_save_button.is_visible_in_tree(): click(ui._retry_save_button)
		game.feedback.disconnect(record_error)
		check(errors.size() == 1 and FileAccess.get_sha256(path) == before and sim._paused_returns.has(id), "failed retry retains disk and paused return")
		check(DirAccess.remove_absolute(blocker) == OK, "release disk blocker")
		if ui._retry_save_button.is_visible_in_tree(): click(ui._retry_save_button)
		await settle()
		var disk := Files.read(path)
		check(game._pending_consumption.is_empty() and game.consumption_save_error.is_empty() and not ui._retry_save_button.visible and not ui._preparation_exit_error.visible and game.can_adjust(), "successful retry clears the error and unlocks editing")
		check(sim.clock.paused and sim.state.time_usec == at and game.adjustment_open == keep_open and ui.storage_panel.visible == keep_open, "retry preserves clock, pause and panel")
		check(disk.owned_units.has(id) and not disk.placements.any(func(row): return id in row.unit_ids), "disk keeps the removed sword in the bag")
		if not game._pending_consumption.is_empty(): game.persist_consumption() # Recover fixture for the second panel state.
		game.set_adjustment(true)
		check(game.equip(id, 0, Vector2i.ZERO) and sim.timeline.remaining(id, true) == 0 and sim.timeline.remaining(id) == remaining, "restored sword keeps its cooldown in the same pause")
		if not sim.timeline.timers.has(id):
			test_split_talismans(game)
			return
		check(game.storage.get_entry(id).units[0].id == spare, "spare stayed in the bag")
	# Replace in both directions from the same merged card. No physical unit may occur twice.
	check(game.equip(id, 0, Vector2i.ZERO) and game.party[0].inventory.item_at(Vector2i.ZERO) == spare and sim.cooling_remaining_usec(spare) == 3_000_000, "the distinct spare has its own entry cooldown")
	var bucket: String = game.storage.entries().filter(func(e): return e.item_id == sword.item_id)[0].instance_id
	check(game.storage.peek_one(bucket).instance_id == id and game.equip(bucket, 0, Vector2i.ZERO) and sim.timeline.remaining(id) == remaining, "same-item replacement returns the original physical unit with its rotation")
	var stored: Array = game.storage.entries().filter(func(e): return e.item_id == sword.item_id)
	var committed := Files.read(path)
	check(stored.size() == 1 and stored[0].units.size() == 1 and stored[0].units[0].id == spare and game.party[0].inventory.item_at(Vector2i.ZERO) == id, "one original on board and one spare in storage after both replacements")
	check(committed.owned_units.has(id) and committed.owned_units.has(spare) and committed.placements.any(func(p): return id in p.unit_ids) and not committed.placements.any(func(p): return spare in p.unit_ids), "working save preserves both physical units and their placement")
	test_split_talismans(game)

func test_split_talismans(game: GameManager) -> void:
	var sim := game.simulation
	var paper: Dictionary = game.storage.entries().filter(func(e): return e.item_id == "base.map_item.talisman_chiyanfu")[0]
	var cell := Vector2i(2,0)
	check(game.equip(paper.instance_id, 0, cell, 3), "place three instant talismans in one stack")
	var top: String = game.party[0].inventory.item_at(cell)
	if top.is_empty(): return
	game.toggle_pause()
	check(game.activate_manual(top), "cast once from the original stack")
	game.pause_battle()
	game.set_adjustment(true)
	game.set_item_automatic(top, true)
	check(sim.state.item_runtime[top].activation_count == 1 and game.unequip(0, top, true), "return one sheet from an automatic stack which has fired")
	paper = game.storage.entries().filter(func(e): return e.item_id == paper.item_id)[0]
	var split_id: String = paper.units[0].id
	check(game.equip(paper.instance_id, 0, Vector2i(2,1)), "place the returned sheet in another cell")
	check(not game.is_item_automatic(split_id) and sim.state.item_runtime[split_id].activation_count == 0 and sim.cooling_remaining_usec(split_id) == 0, "split talisman starts manual with zero activations and no entry delay")
	check(game.is_item_automatic(top) and sim.state.item_runtime[top].activation_count == 1, "original talisman stack retains mode and activations")
	var last_unit: String = game.party[0].inventory.get_instance(top).units[0].id
	check(game.unequip(0, top) and game.equip(last_unit, 0, cell), "return the complete remaining stack in the same pause")
	check(game.is_item_automatic(last_unit) and sim.state.item_runtime[last_unit].activation_count == 1, "returning the whole surviving stack keeps its mode and count after its first sheet was spent")

func check_bad_context(game: GameManager, flow) -> void:
	var events: MapEventState = flow.events
	var event_id: String = flow.event_id
	var point: String = flow.point_id
	var entry: Dictionary = events.registry.events[event_id]
	var original := entry.duplicate(true)
	var snapshot := game._durable_snapshot.duplicate(true)
	var digest := FileAccess.get_sha256(flow.save_path)
	for fault in ["missing", "point", "activity", "phase", "disabled", "pending", "enemy", "training", "index"]:
		match fault:
			"missing": flow.event_id = "base.map_event.missing"
			"point": flow.point_id = "base.map.quyu.wumingjiuci.point.n01"
			"activity": events.active_id = ""
			"phase": events.phase = "dialogue"
			"disabled": entry.enabled = false
			"pending": entry.pending_enemy = true
			"enemy": entry.enemy_id = "base.enemy.chisong_liaozhu"
			"training":
				flow.training = true
				game.free_practice = true
			"index": events.registry.by_point.erase(point)
		flow._record_result()
		check(not flow.reward_error.is_empty() and game.loot_error == flow.reward_error and not flow._recorded, fault + " reports retryable error")
		check(game._durable_snapshot == snapshot and FileAccess.get_sha256(flow.save_path) == digest and not events.completed.has(event_id), fault + " cannot settle the wrong encounter")
		flow.event_id = event_id
		flow.point_id = point
		events.active_id = event_id
		events.phase = "encounter"
		flow.training = false
		game.free_practice = false
		events.registry.by_point[point] = event_id
		entry.clear()
		entry.merge(original)

func run() -> void:
	var outcome := OS.get_environment("BATTLE_RETURN_CASE")
	if outcome.is_empty(): outcome = "victory"
	create_timer(60).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	DirAccess.make_dir_recursive_absolute(directory)
	var map = load("res://scenes/maps/wumingjiuci.tscn").instantiate()
	map.inventory_save_path = directory+"save-%d.json" % Time.get_ticks_usec()
	map.defer_optional_views = true
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	await settle()
	check(map.startup_error.is_empty(),"map startup")
	if outcome == "paused_retry":
		check(map.loadout.set_bag_capacity(200).is_empty(), "reserve space for spare equipment before entering battle")
		for item_id: String in ["base.map_item.qingshi_short_sword","base.map_item.talisman_chiyanfu"]:
			check(map.loadout.add_reward({"id":"base.map_reward.test."+item_id, "item_id":item_id, "quantity":3 if item_id.contains("talisman") else 1}).is_empty(), "grant paused inventory fixture " + item_id)
		check(MapLoadoutStore.save(map.loadout, map.inventory_save_path).is_empty(), "save duplicated physical units before the encounter")
	if outcome in ["victory", "victory_pending"]:
		check(map.loadout.add_reward({"id":"base.map_reward.return_pills","item_id":PILL,"quantity":1}).is_empty() and MapLoadoutStore.save(map.loadout, map.inventory_save_path).is_empty(), "seed second pill for map encounter")
	map._ensure_inventory_view()
	map._ensure_technique_view()
	var inventory = map.inventory_screen
	var technique = map.technique_screen
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/wumingjiuci_encounter_n04.json"))
	map.travel.current_node_id = event.point_id
	map.travel.mode = "idle"
	check(map._try_start_event(event.point_id,"click",true),"encounter opens")
	map._confirm_encounter()
	var presentation := root.get_node("MapPresentation")
	while current_scene==map or presentation.transitioning: await process_frame
	var battle := current_scene
	check(is_instance_valid(map) and not map.visible and not map.can_process() and not map._location_active,"original map retained hidden and paused")
	var camera: Vector2 = map.content.position
	var calendar: Dictionary = map.loadout.calendar.duplicate(true)
	var position: Vector2 = map.travel.map_position
	await settle()
	check(map.loadout.calendar==calendar and map.travel.map_position==position,"hidden map does not advance travel or date")
	if outcome=="abandon":
		var replacement := Control.new()
		root.add_child(replacement)
		current_scene = replacement
		battle.queue_free()
		await settle()
		check(not is_instance_valid(map),"scene replacement frees retained map")
		presentation.music.stop()
		replacement.queue_free()
		print("BATTLE_RETURN_ABANDON: %d checks, %d failures" % [checks,failures])
		quit(1 if failures else 0)
		return
	var game: GameManager = battle.get_node("GameManager")
	var ui = battle.get_node("MainUI")
	game.set_process(false)
	if outcome == "paused_retry":
		await test_paused_retry(game, ui)
		map.deactivate_location()
		battle.queue_free()
		map.queue_free()
		await settle()
		presentation.music.stop()
		print("BATTLE_PAUSED_RETRY: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	if outcome == "victory_pending":
		await test_pending_victory(map, battle, game, ui, presentation)
		map.deactivate_location()
		map.queue_free()
		await settle()
		presentation.music.stop()
		print("BATTLE_RETURN_PENDING: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	var remaining_id := ""
	if outcome == "victory":
		var stack: Dictionary = game.storage.entries().filter(func(row): return row.item_id == PILL)[0]
		remaining_id = stack.units[1].id
		check(game.equip(stack.instance_id, 0, Vector2i.ZERO, 2), "equip a two-pill stack on the original board")
	game.start_battle()
	if outcome == "victory":
		game.set_speed(1.0)
		game.party[0].hp -= 20
		game._process(0.5)
		check(game._durable_snapshot.placements.any(func(row): return row.instance_id == remaining_id and row.unit_ids == [remaining_id]), "committed head differs from the live timer ID")
	game.party[0].hp = 0 if outcome=="defeat" else 17
	var map_growth: Dictionary = map.loadout.growth.duplicate(true)
	var balances: Dictionary = map.player_status.resources.duplicate()
	game.simulation._finish(outcome,1000000)
	if outcome == "victory": check_bad_context(game, battle.get_node("MapBattleReturn"))
	game._process(0)
	ui._refresh()
	await settle()
	if outcome=="victory":
		ui.victory_banner.reset()
		ui._show_victory_rewards()
	await settle()
	check(game.loot_error.is_empty() and (ui.victory_rewards.visible if outcome=="victory" else ui._retreat_dialog.visible),"result dialog ready")
	var expected: Dictionary = game._durable_snapshot.duplicate(true)
	var flow = battle.get_node("MapBattleReturn")
	var landing_point: String = event.point_id if outcome == "victory" or flow.retreat_point_id.is_empty() else flow.retreat_point_id
	if outcome=="victory":
		game._durable_snapshot.growth = {"invalid":true}
		ui.victory_rewards.accept_button.pressed.emit()
		check(ui.victory_rewards.accept_button.disabled and ui._exit_button.disabled, "claim is busy while the real map handler runs")
		while ui._exit_button.disabled: await process_frame
		check(not ui.victory_rewards.accept_button.disabled and not ui.victory_rewards.review_button.disabled and not ui.victory_rewards.error_label.text.is_empty(), "callback error reopens both victory actions")
		check(current_scene==battle and not flow._returning and not map.visible,"failed restore does not switch scene")
		game._durable_snapshot = expected.duplicate(true)
		# Nothing else is pending: the next write is the landing transaction itself.
		var path := game.loadout_save_path
		var awarded := Files.read(path)
		var awarded_hash := FileAccess.get_sha256(path)
		check(awarded.battle_rewards.has(flow._battle_id) and flow._recorded and game._pending_consumption.is_empty(), "victory rewards already committed before landing")
		check(DirAccess.make_dir_absolute(path + ".tmp") == OK, "block only the landing write")
		ui.victory_rewards.accept_button.pressed.emit()
		while ui.victory_rewards.accept_button.disabled: await process_frame
		check(ui.victory_rewards.error_label.text.contains("无法保存行囊") and current_scene == battle and FileAccess.get_sha256(path) == awarded_hash, "failed landing leaves receipted work file intact and claim available")
		check(DirAccess.remove_absolute(path + ".tmp") == OK, "allow landing write")
	else:
		var path := game.loadout_save_path
		var digest := FileAccess.get_sha256(path)
		var blocker := path + ".tmp"
		check(DirAccess.make_dir_absolute(blocker) == OK, "block non-victory landing")
		check(not (await flow.return_to_map()).is_empty() and not flow._returning, "failed landing stays on battlefield")
		check(map.loadout.growth == map_growth and map.player_status.resources == balances, "hidden map waits for committed landing")
		check(map.event_state.active_id == event.id and not flow._recorded and FileAccess.get_sha256(path) == digest, "blocked landing leaves encounter and file intact")
		check(DirAccess.remove_absolute(blocker) == OK, "restore landing path")
		game.party[0].hp = 9 # Retry uses the captured final balance, not this later value.
	# The manager test covers real same-batch pill use. Exercise the result and
	# replay buttons here with a pending write and the actual map return handler.
	if outcome in ["victory", "defeat"]:
		var unit := game.storage.take_one(game.storage.entries()[0].instance_id)
		var blocker := game.loadout_save_path + ".tmp"
		check(DirAccess.make_dir_absolute(blocker) == OK and not game.persist_consumption(), "hold an inventory write at the result screen")
		check(not (await flow.return_to_map()).is_empty() and not flow._returning, "map handler also blocks an unsaved result")
		if outcome == "victory":
			ui.victory_rewards.accept_button.pressed.emit()
			check(ui.victory_rewards.error_label.text == game.consumption_save_error and not ui.victory_rewards.accept_button.disabled, "victory dialog shows retryable save error")
		else:
			ui._exit_button.pressed.emit()
			check(ui._review_note.is_visible_in_tree() and ui._review_note.text == game.consumption_save_error, "defeat dialog shows save error")
		game.request_battle_review()
		check(ui.replay_active, "can review the finished battle while save is pending")
		ui._battle_button.pressed.emit()
		check(current_scene == battle and not map.visible and not ui._exit_button.disabled, "replay exit stays on battlefield and remains retryable")
		var notice: Label = ui.victory_rewards.error_label if outcome == "victory" else ui._preparation_exit_error
		check(notice.is_visible_in_tree() and notice.text == game.consumption_save_error, "replay exit shows the save error")
		check(DirAccess.remove_absolute(blocker) == OK, "unblock result screen retry")
		expected.owned_units.erase(unit.instance_id)
	var landed := {}
	if outcome == "victory":
		# Only the retained map loses a catalog entry. The battle still saves a valid landing.
		var pill_record: Dictionary = map.loadout.records[PILL]
		map.loadout.records.erase(PILL)
		check((await flow.return_to_map()) == "持有单位引用未知物品。" and current_scene == battle and not flow._returning, "retained map rejects the committed landing and permits retry")
		map.loadout.records[PILL] = pill_record
		landed = Files.read(game.loadout_save_path)
		check(landed.map_location.point_id == landing_point, "landing is on disk before the retained map recovers")
		var scene_path: String = flow.map_scene_path
		flow.retained_map = null
		flow.map_scene_path = "res://scenes/maps/qingshihewan_layout.tscn"
		check(not (await flow.return_to_map()).is_empty() and current_scene == battle and not flow._returning, "unusable fallback map allows a retry")
		check(Files.read(game.loadout_save_path) == landed, "fallback failure never repeats settlement")
		flow.map_scene_path = scene_path
		flow.retained_map = map
	var started := Time.get_ticks_usec()
	var previous := started
	var maximum_gap := 0.0
	var transition_ms := -1.0
	if outcome=="victory": ui.victory_rewards.accept_button.pressed.emit()
	elif ui.replay_active: ui._battle_button.pressed.emit()
	else: game.request_battle_exit()
	while current_scene==battle or presentation.transitioning:
		await process_frame
		var now := Time.get_ticks_usec()
		maximum_gap = maxf(maximum_gap,(now-previous)/1000.0)
		previous = now
		if presentation.transitioning and transition_ms<0: transition_ms=(now-started)/1000.0
	var elapsed_ms := (Time.get_ticks_usec()-started)/1000.0
	var destination := current_scene
	check(destination==map,"return reuses original map instance")
	check(destination.inventory_screen==inventory and destination.technique_screen==technique,"existing views retained")
	check(destination.content.position==camera,"camera preserved")
	check(destination.can_process() and destination._location_active and not destination.travel.paused,"map resumed")
	check(destination.scene_file_path.ends_with("wumingjiuci.tscn") and destination.startup_error.is_empty(),"returns to original map")
	check(destination.travel.current_node_id == landing_point,"arrival follows result and retreat approach")
	check(destination.loadout.snapshot().owned_units==expected.owned_units,"all awarded units preserved exactly once")
	check(destination.loadout.battle_rewards==expected.get("battle_rewards",{}),"reward receipt preserved")
	check(destination.loadout.encounter_cooldowns==expected.get("encounter_cooldowns",{}),"respawn deadline preserved")
	if outcome=="victory":
		var retried := Files.read(destination.inventory_save_path)
		for key: String in ["battle_rewards", "owned_units", "growth", "encounter_cooldowns", "quests"]:
			check(retried[key] == landed[key] and retried[key] == JSON.parse_string(JSON.stringify(expected[key])), "retried landing preserves committed " + key)
		for snapshot: Dictionary in [landed, retried]:
			var ledger: Dictionary = snapshot.achievements
			check(ledger.receipts == expected.achievements.receipts and ledger.sets == expected.achievements.sets, "battle receipts and species match the original award")
			check(ledger.counters.kills == expected.achievements.counters.kills and ledger.counters.flawless_kills == expected.achievements.counters.flawless_kills, "kills and flawless kills still count once")
		check(destination.loadout.growth==expected.growth,"resources and growth preserved")
		check(destination.loadout.inventory.item_at(Vector2i.ZERO) == remaining_id, "map return restores the partially consumed original-board stack")
	check(is_equal_approx(destination.player_status.resources.hp,1 if outcome=="defeat" else 17),"defeat one HP or surviving HP preserved")
	check(not destination.event_state.is_active() and not destination.encounter_dialog.visible,"encounter closed without retrigger")
	check(destination.event_state.completed.has(event.id)==(outcome=="victory"),"completion matches result")
	print("RETURN_TIMING: "+JSON.stringify({"fade_start_ms":transition_ms,"max_frame_gap_ms":maximum_gap,"total_ms":elapsed_ms,"inventory_built":destination.inventory_screen!=null,"technique_built":destination.technique_screen!=null}))
	await settle()
	check(not is_instance_valid(battle),"battle released")
	destination._ensure_inventory_view()
	check(destination.inventory_screen!=null,"inventory still opens on demand")
	destination._ensure_event_views()
	check(destination.encounter_dialog!=null,"encounter views still open on demand")
	destination.deactivate_location()
	destination.queue_free()
	await settle()
	presentation.music.stop()
	print("BATTLE_RETURN_LATENCY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
