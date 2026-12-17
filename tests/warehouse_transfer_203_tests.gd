extends "res://tests/warehouse_inventory_tests.gd"

const SECT_WAREHOUSE := "base.warehouse.qinglanzong.home"
const SidebarScript := preload("res://scripts/map/map_warehouse_sidebar.gd")

func visible_categories(ui: MapInventoryScreen) -> Array:
	return ui._categories.keys().filter(func(key): return ui._categories[key].visible)

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(2560, 1440)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO

	_test_stale_and_disambiguated_keys_transfer()
	_test_cross_warehouse_undo_isolation()
	await _test_dual_pane_filters_and_history_badge()

	print("WAREHOUSE TRANSFER 2-03: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_stale_and_disambiguated_keys_transfer() -> void:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "base content loads")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "loadout state creates")
	var state: MapLoadoutState = created.state
	var snap := state.snapshot()
	snap.owned_units = {
		"bag.board": BAG,
		"sw.u1": SWORD,
		"sw.u2": SWORD
	}
	snap.placements = []
	snap.warehouses = {}
	snap.unit_enhancements = {}
	check(state.restore(snap).is_empty(), "two +0 swords restored")

	# Reproduce stale stable key "sw.u1" holding sw.u2 (+0) AND disambiguated key "sw.u1#2" holding sw.u1 (+1).
	var taken := state.storage.take_one("sw.u1")
	check(taken.get("instance_id") == "sw.u1", "took sw.u1 leaving stable key sw.u1 -> [sw.u2]")
	state.unit_enhancements["sw.u1"] = 1
	taken.units[0]["enhancement_level"] = 1
	state.storage.put(taken)
	var sword_stacks := state.storage.entries().filter(func(e: Dictionary): return e.item_id == SWORD)
	check(sword_stacks.size() == 2, "two sword stacks coexist in storage")
	var plus_key := ""
	for e: Dictionary in state.storage.entries():
		if EquipmentEnhancement.level(e) == 1:
			plus_key = e.instance_id
	check(plus_key != "sw.u1" and not plus_key.is_empty(), "enhanced stack got disambiguated storage key: " + plus_key)

	# A1: selection_record & preview read exact live tier for both stale key ("sw.u1" -> +0) and "#2" key (+1).
	var sel_zero := state.selection_record("sw.u1")
	var sel_plus := state.selection_record(plus_key)
	check(sel_zero.get("id") == SWORD and int(sel_zero.get("enhancement_level", -1)) == 0, "stale key sw.u1 resolves to actual +0 unit sw.u2")
	check(sel_plus.get("id") == SWORD and int(sel_plus.get("enhancement_level", -1)) == 1, "disambiguated key resolves to actual +1 unit sw.u1")
	var prev_plus := Transfer.preview(state, WAREHOUSE, plus_key, false)
	check(prev_plus.available == 1 and not prev_plus.blocked, "preview allows depositing disambiguated +1 card")

	# A1 + A2: depositing disambiguated +1 card moves ONLY sw.u1 (+1) and builds canonical receipt BEFORE restore.
	var journal := Transfer.new()
	check(journal.transfer(state, WAREHOUSE, plus_key, false, "", false, 1).is_empty(), "transfer deposits +1 sword via disambiguated key")
	check(state.warehouses.get(WAREHOUSE, {}) == {"sw.u1": SWORD}, "only +1 unit sw.u1 moved to warehouse")
	var rem_swords := state.storage.entries().filter(func(e: Dictionary): return e.item_id == SWORD)
	check(rem_swords.size() == 1 and rem_swords[0].units.size() == 1 and rem_swords[0].units[0].id == "sw.u2", "+0 unit sw.u2 remains untouched in bag")
	check(journal.history.size() == 1 and journal.history[0].item_id == SWORD and int(journal.history[0].get("enhancement_level", -1)) == 1, "receipt stores canonical item_id and enhancement_level=1")

	# A2: sidebar history renders enhanced thumbnail badge cleanly without crashing on disambiguated storage_id.
	var sidebar := SidebarScript.new()
	root.add_child(sidebar)
	sidebar.present(state, WAREHOUSE, "", false, {"weapon": "武器"}, journal.view_history(state))
	var row := sidebar.history_rows.get_child(0)
	check(row.tooltip_text.contains("强化+1"), "history tooltip labels enhancement stage")
	check(row.find_child("EnhancementBadge", true, false) != null or row.get_child(0).get_child_count() > 0, "history thumbnail renders cleanly")
	sidebar.free()

	# Undo restores exact sw.u1 (+1) cleanly back to bag without disturbing sw.u2 (+0).
	check(journal.revert(state, int(journal.history[0].operation_id), "", WAREHOUSE).is_empty(), "undo returns +1 sword cleanly")
	check(state.warehouses.is_empty() and state.storage.quantities_by_item().get(SWORD, 0) == 2 and int(state.unit_enhancements.get("sw.u1", 0)) == 1, "undo preserves both units and enhancement stage")

func _test_cross_warehouse_undo_isolation() -> void:
	var registry := ContentRegistry.new()
	registry.load_base_content()
	var state: MapLoadoutState = MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag")).state
	set_warehouse_fixture(state, 3)
	var journal := Transfer.new()
	check(journal.transfer(state, WAREHOUSE, FIRE_SAND, false, "", false, 2).is_empty(), "deposit to qingshizhen warehouse")
	var op_id: int = int(journal.history[0].operation_id)
	# A3: revert with mismatched expected_warehouse_id is rejected without mutating state or history.
	var err := journal.revert(state, op_id, "", SECT_WAREHOUSE)
	check(not err.is_empty() and journal.history.size() == 1, "cross-warehouse revert rejected cleanly")
	check(state.warehouses.get(WAREHOUSE, {}).size() == 2, "rejected cross-warehouse revert leaves warehouse intact")
	# Matching expected_warehouse_id succeeds.
	check(journal.revert(state, op_id, "", WAREHOUSE).is_empty() and journal.history.is_empty(), "matching-warehouse revert succeeds")
	# A3: undo_error handles unknown item_id defensively without crashing.
	var bad_receipt := {"warehouse_id": WAREHOUSE, "item_id": "base.map_item.missing", "withdraw": true, "all_items": false, "units": {"ghost": "base.map_item.missing"}}
	check(not Transfer.undo_error(state, bad_receipt).is_empty(), "malformed receipt rejected safely")

func _test_dual_pane_filters_and_history_badge() -> void:
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "map initializes for dual-pane filter check")
	var ui: MapInventoryScreen = map.inventory_screen
	var state: MapLoadoutState = map.loadout
	check(state.restore(state.snapshot()).is_empty(), "normalize fixture")
	var original := state.snapshot()
	ui.set_warehouse(WAREHOUSE)
	ui.show()
	await settle()
	var pane := ui.warehouse_pane
	var categories := visible_categories(ui)
	check(visible_categories(pane) == categories and categories.size() == 13, "empty warehouse and bag share identical 13 merged categories")
	var empty_height := pane._category_filters.size.y
	ui.catalog.replace_entries([])
	await settle()
	check(visible_categories(ui) == categories and is_equal_approx(ui._category_filters.size.y, empty_height), "empty bag uses same category row height")
	ui.catalog.replace_entries(state.storage_records())
	var record: Dictionary = state.storage_records().filter(func(entry): return entry.name == "火砂")[0]
	check(state.transfer_warehouse(WAREHOUSE, record.id, false).is_empty(), "one item fixture deposited")
	await settle()
	check(visible_categories(pane) == categories and is_equal_approx(pane._category_filters.size.y, empty_height), "one item preserves warehouse categories and row height")

	# B1 migrated checks: search keyboard I does not close warehouse; level + quality + search compose and reset cleanly.
	for panel: MapInventoryScreen in [ui, pane]:
		var fixtures: Array = []
		for index in 3:
			var sample := record.duplicate(true)
			sample.id = "test.search.%d" % index
			sample.storage_id = "test.search.storage.%d" % index
			sample.name = "灵草%d" % index
			sample.enhancement_level = index
			fixtures.append(sample)
		check(panel.catalog.replace_entries(fixtures).is_empty(), "level fixture with unique storage_id accepted")
		await settle()
		await click(panel.search_box.get_global_rect().get_center())
		var key := InputEventKey.new()
		key.keycode = KEY_I
		key.unicode = 105
		key.pressed = true
		Input.parse_input_event(key)
		await settle()
		check(ui.visible and panel.search_box.text == "i" and panel.catalog.search_text == "i", "search keyboard I does not close warehouse")
		panel.search_box.text = "灵草"
		panel.search_box.text_changed.emit("灵草")
		check(panel.catalog.visible_entries().size() == 3, "search matches names")
		panel.level_sort.get_popup().index_pressed.emit(2)
		await settle()
		check(panel.catalog.enhancement_filter == 1 and panel.catalog.visible_entries().size() == 1, "level dropdown filters exact enhancement")
		panel.quality_picker.get_popup().index_pressed.emit(1)
		await settle()
		check(panel.catalog.visible_entries().size() == 1, "quality combines with level and search")
		panel.catalog.reset_filters()
		await settle()
		check(panel.search_box.text.is_empty() and panel.level_sort.selected == 0 and panel.catalog.visible_entries().size() == 3, "reset clears search and level filters")
		panel.catalog.replace_entries(state.warehouse_records(WAREHOUSE) if panel == pane else state.storage_records())

	check(state.transfer_warehouse(WAREHOUSE, record.id, true).is_empty(), "restore visual fixture")
	await settle()
	check(state.snapshot() == original, "dual-pane filters preserve authoritative state")
	map.queue_free()
	await settle()
