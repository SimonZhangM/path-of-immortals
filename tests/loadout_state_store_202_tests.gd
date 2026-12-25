extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func _fresh_state() -> MapLoadoutState:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "base content loads")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "loadout state creates cleanly: " + created.error)
	return created.state

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	var out_dir := "user://loadout-202-test-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(out_dir)

	_test_formation_mixed_enhancement_and_lock()
	_test_legacy_formation_non_equippable_skip()
	_test_board_switch_and_legacy_bag_grant(out_dir)
	_test_key_item_and_capacity_boundaries()
	_test_json_roundtrip_and_large_stones(out_dir)
	_test_store_backup_and_tmp_cleanup(out_dir)

	print("LOADOUT STATE STORE 2-02: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_formation_mixed_enhancement_and_lock() -> void:
	var state := _fresh_state()
	# Set Qi Refining so talismans and high-tier items are usable.
	var snap := state.snapshot()
	snap.growth = CultivationGrowth.initial(1)
	snap.growth.resources = {"hp": 10000, "stamina": 10000, "spirit": 10000}
	var talisman_id := "base.map_item.talisman_bifengfu"
	# A 良品 stack requires at least a 凡品 board even after reaching 炼气.
	snap.board_id = "base.board.qinglan_2"
	check(EquipmentEnhancement.available(talisman_id, 1), "bifengfu stage 1 confirmed")
	snap.owned_units["t202.u1"] = talisman_id
	snap.owned_units["t202.u2"] = talisman_id
	snap.owned_units["t202.u3"] = talisman_id
	snap.placements = []
	check(state.restore(snap).is_empty(), "fixture restores with 3 unenhanced talismans")

	# Put all 3 unenhanced talismans on board in one stack and save a formation.
	var stack_entry := {}
	for e: Dictionary in state.storage.entries():
		if e.item_id == talisman_id and EquipmentEnhancement.level(e) == 0:
			stack_entry = e
			break
	check(not stack_entry.is_empty() and stack_entry.units.size() >= 3, "3 +0 talismans stacked in storage")
	var drag := state.drag_data("storage", stack_entry.instance_id, 3)
	check(state.place(drag, Vector2i.ZERO), "place 3 +0 talismans on board")
	check(state.save_formation("符阵", state.formation_icons[0]).is_empty(), "save formation with 3-unit talisman stack")
	var form_id: String = state.formations[0].id
	var saved_units: Array = state.formations[0].layout.placements[0].unit_ids.duplicate()
	check(saved_units.size() == 3, "formation recorded all 3 unit_ids")

	# Take back to storage and upgrade ONLY the first unit to +1 (simulating partial batch enhancement).
	var board_id: String = state.inventory.get_instances()[0].instance_id
	check(state.take_back(state.drag_data("board", board_id)), "return talisman stack to storage")
	var upgraded := state.snapshot()
	upgraded.unit_enhancements[saved_units[0]] = 1
	check(state.restore(upgraded).is_empty(), "upgrade first talisman unit to +1")

	# A2: locked inventory must reject apply_formation without mutation.
	state.inventory.locked = true
	var before_lock := state.snapshot()
	check(not state.apply_formation(form_id).is_empty(), "apply_formation rejects locked inventory")
	check(state.snapshot() == before_lock, "locked apply_formation leaves state untouched")
	state.inventory.locked = false

	# A1 / B1 Scheme A: applying formation places only units matching first carried unit's stage (+1),
	# leaving the two +0 units cleanly in storage with zero mixing or loss.
	check(state.apply_formation(form_id).is_empty(), "apply_formation succeeds on split-enhancement stack")
	var placed: Array = state.inventory.get_instances()
	check(placed.size() == 1 and placed[0].units.size() == 1 and placed[0].units[0].id == saved_units[0] and int(placed[0].units[0].enhancement_level) == 1, "only +1 unit equipped on board")
	var remaining_talis := state.storage.entries().filter(func(e: Dictionary): return e.item_id == talisman_id)
	var rem_total := 0
	for e: Dictionary in remaining_talis:
		check(EquipmentEnhancement.level(e) == 0, "remaining storage talismans stay strictly +0")
		rem_total += e.units.size()
	check(rem_total >= 2, "both +0 talismans remain safely in storage without loss")

	# Taking +1 unit back keeps +1 and +0 strictly separate in SharedStorage.
	check(state.take_back(state.drag_data("board", placed[0].instance_id)), "take back +1 talisman")
	var after_stacks := state.storage.entries().filter(func(e: Dictionary): return e.item_id == talisman_id)
	var stack_levels := after_stacks.map(func(e: Dictionary): return EquipmentEnhancement.level(e))
	stack_levels.sort()
	check(stack_levels == [0, 1], "storage keeps +0 and +1 talisman stacks strictly separated")

	# A1: _validate_layout strict check rejects mixed-enhancement stacks; return_unusable=true recovers gracefully.
	var mixed_layout := {"version": 1, "board_id": state.board.id, "placements": [{"instance_id": saved_units[0], "item_id": talisman_id, "cell": [0, 0], "unit_ids": saved_units}]}
	var strict_res := state._validate_layout(mixed_layout, null, false)
	check(not strict_res.error.is_empty(), "strict _validate_layout rejects mixed enhancement levels in one stack")
	var recover_res := state._validate_layout(mixed_layout, null, true)
	check(recover_res.error.is_empty(), "legacy restore recovers mixed stack without failing load")
	var rec_board: Array = recover_res.inventory.get_instances()
	check(rec_board.size() == 1 and rec_board[0].units.size() == 1 and rec_board[0].units[0].id == saved_units[0], "recovered board keeps only matching-level unit")
	var rec_total: int = int(rec_board[0].units.size()) + int(recover_res.storage.quantities_by_item().get(talisman_id, 0))
	check(rec_total == int(state.storage.quantities_by_item().get(talisman_id, 0)), "mixed-stack recovery loses zero units")

func _test_legacy_formation_non_equippable_skip() -> void:
	var state := _fresh_state()
	var snap := state.snapshot()
	snap.owned_units["t202.net"] = "base.map_item.fishing_net"
	var sword_unit := ""
	for uid: String in snap.owned_units:
		if snap.owned_units[uid] == "base.map_item.qingshi_short_sword":
			sword_unit = uid
			break
	check(not sword_unit.is_empty(), "starter sword present")
	snap.formations = [{
		"id": "legacy_with_net",
		"name": "旧阵",
		"icon": state.formation_icons[0],
		"layout": {
			"placements": [
				{"instance_id": "t202.net", "item_id": "base.map_item.fishing_net", "cell": [0, 0], "unit_ids": ["t202.net"]},
				{"instance_id": sword_unit, "item_id": "base.map_item.qingshi_short_sword", "cell": [1, 0], "unit_ids": [sword_unit]}
			]
		}
	}]
	check(state.restore(snap).is_empty(), "restore with legacy formation containing fishing_net succeeds")
	check(state.formations[0].layout.placements.size() == 1 and state.formations[0].layout.placements[0].item_id == "base.map_item.qingshi_short_sword", "non-equippable key item stripped from formation layout")
	check(state.apply_formation("legacy_with_net").is_empty(), "apply_formation succeeds on cleaned legacy formation")
	check(state.inventory.get_instances().size() == 1 and state.inventory.get_instances()[0].item_id == "base.map_item.qingshi_short_sword", "valid sword equipped")
	check(state.storage.quantities_by_item().get("base.map_item.fishing_net", 0) == 1, "fishing_net remains safely in storage")

func _test_board_switch_and_legacy_bag_grant(out_dir: String) -> void:
	var state := _fresh_state()
	# Legacy save missing starter.bag.v1 grants bag_board idempotently (replaces archived board_bag_visual_tests check).
	var legacy := state.snapshot()
	legacy.content_grants.erase("starter.bag.v1")
	legacy.owned_units.erase("owned.base.map_item.bag_board.0")
	check(state.restore(legacy).is_empty(), "legacy save restores and grants starter bag")
	check(state._owned.values().count("base.map_item.bag_board") == 1, "exactly one bag_board granted")
	var once := state.snapshot()
	check(state.restore(once).is_empty() and state.snapshot() == once, "bag_board grant is idempotent")

	# Raise rank to equip qinglan_board_6 (6x6), place item at outer cell (5,5), switch back to 3x3 bag -> zero loss.
	var high := state.snapshot()
	high.growth = CultivationGrowth.initial(5)
	high.growth.resources = {"hp": 10000, "stamina": 10000, "spirit": 10000}
	check(state.restore(high).is_empty(), "high realm restores")
	check(state.select_board("base.map_item.qinglan_board_6").is_empty(), "select 6x6 spirit board")
	var outer_id := ""
	for entry: Dictionary in state.storage.entries():
		var item := state.registry.get_item(entry.item_id)
		if item.category == "weapon" and item.grid_size == Vector2i.ONE:
			outer_id = entry.instance_id
			break
	check(not outer_id.is_empty() and state.place(state.drag_data("storage", outer_id), Vector2i(5, 5)), "place 1x1 weapon at (5,5)")
	var owned_before: Dictionary = state.snapshot().owned_units
	check(state.select_board("base.map_item.bag_board").is_empty(), "switch back to 3x3 bag")
	check(state.inventory.grid_size == Vector2i(3, 3) and state.board.resource_bonus("hp") == 5 and state.board.resource_bonus("stamina") == 5, "bag 3x3 layout and bonuses preserved")
	check(not state.storage.get_entry(outer_id).is_empty() and state.snapshot().owned_units == owned_before, "out-of-bounds item returned to storage without loss")

	var save_path := out_dir + "bag-switch.json"
	check(MapLoadoutStore.save(state, save_path).is_empty(), "board selection saves cleanly")
	var reloaded := _fresh_state()
	check(MapLoadoutStore.load_into(reloaded, save_path).is_empty() and reloaded.board.id == "base.board.bag", "board selection survives save/load")

func _test_key_item_and_capacity_boundaries() -> void:
	var state := _fresh_state()
	var snap := state.snapshot()
	snap.growth = CultivationGrowth.initial(0)
	snap.growth.resources = {"hp": 10000, "stamina": 10000, "spirit": 0}
	snap.owned_units["k.jade"] = "base.map_item.warm_jade"
	snap.owned_units["k.stone"] = "base.map_item.training_guide_stone"
	snap.owned_units["k.net"] = "base.map_item.fishing_net"
	snap.bag_capacity = 1
	check(state.restore(snap).is_empty(), "mortal key items + tight bag capacity restore")

	# At mortal realm (order 0), warm_jade and training_guide_stone are key items that can equip on board
	# yet cannot be deposited in warehouse; fishing_net is blocked from both board and warehouse.
	check(state.is_key_item("base.map_item.warm_jade") and state.is_key_item("base.map_item.training_guide_stone"), "starter key artifacts recognized as key_item at mortal realm")
	check(not state.warehouse_deposit_error("base.map_item.warm_jade").is_empty(), "warm_jade blocked from warehouse")
	check(not state.warehouse_deposit_error("base.map_item.training_guide_stone").is_empty(), "training_guide_stone blocked from warehouse at mortal realm")
	check(not state.warehouse_deposit_error("base.map_item.fishing_net").is_empty(), "fishing_net blocked from warehouse")
	check(state.place(state.drag_data("storage", "k.jade"), Vector2i(0, 0)), "warm_jade allowed on board")
	check(state.place(state.drag_data("storage", "k.stone"), Vector2i(1, 0)), "training_guide_stone allowed on board")
	check(state.drag_data("storage", "k.net").is_empty(), "fishing_net blocked from board drag")

	# Overcapacity only blocks running, never blocks taking items back from board.
	check(state.storage_over_capacity() and state.storage_blocks_running(), "overcapacity sets storage_blocks_running")
	check(state.take_back(state.drag_data("board", "k.jade")), "take_back succeeds while overcapacity")

	# Key items do not count toward bag capacity slots.
	var used_with_keys := state.storage_used_slots()
	var net_only := state.snapshot()
	net_only.owned_units = {"k.net": "base.map_item.fishing_net", "k.jade": "base.map_item.warm_jade"}
	net_only.placements = []
	check(state.restore(net_only).is_empty(), "key-only bag restores")
	check(state.storage_used_slots() == 0 and used_with_keys > 0, "key items consume 0 storage capacity slots")

	# At Qi Refining (order 1), training_guide_stone unlocks key protection cleanly.
	var unlocked := state.snapshot()
	unlocked.growth = CultivationGrowth.initial(1)
	unlocked.growth.resources = {"hp": 10000, "stamina": 10000, "spirit": 10000}
	check(state.restore(unlocked).is_empty(), "realm 1 restores cleanly")
	check(not state.is_key_item("base.map_item.training_guide_stone") and state.warehouse_deposit_error("base.map_item.training_guide_stone").is_empty(), "training_guide_stone unlocks key protection at Qi Refining")

func _test_json_roundtrip_and_large_stones(out_dir: String) -> void:
	var state := _fresh_state()
	var snap := state.snapshot()
	var huge_stones := MapLoadoutState.JSON_SAFE_STONES + 12345
	snap.spirit_stones = huge_stones
	check(state.restore(snap).is_empty() and state.spirit_stones == huge_stones, "in-memory huge stones accepted")
	var path := out_dir + "large-stones.json"
	check(MapLoadoutStore.save(state, path).is_empty(), "large stones save cleanly")
	var raw_text := FileAccess.get_file_as_string(path)
	check(raw_text.contains("\"%d\"" % huge_stones), "stones > JSON_SAFE_STONES encoded as decimal string")
	var reloaded := _fresh_state()
	check(MapLoadoutStore.load_into(reloaded, path).is_empty() and reloaded.spirit_stones == huge_stones, "huge stones round-trip exact without float precision loss")
	check(typeof(reloaded.bag_capacity) == TYPE_INT and typeof(reloaded.purchase_serial) == TYPE_INT, "JSON floats normalized back to int on restore")

func _test_store_backup_and_tmp_cleanup(out_dir: String) -> void:
	var state := _fresh_state()
	var path := out_dir + "atomic-save.json"
	check(MapLoadoutStore.save(state, path).is_empty(), "first save succeeds")
	state.spirit_stones += 77
	check(MapLoadoutStore.save(state, path).is_empty(), "second save creates .bak")
	check(FileAccess.file_exists(path) and FileAccess.file_exists(path + ".bak"), "primary and .bak exist")
	check(not FileAccess.file_exists(path + ".tmp"), "no stray .tmp after successful save")

	# Simulate interrupted rename: primary missing, .bak intact -> load_into recovers from .bak.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(not FileAccess.file_exists(path), "primary removed")
	var recovered := _fresh_state()
	check(MapLoadoutStore.load_into(recovered, path).is_empty(), "load_into recovers cleanly from .bak when primary missing")
	check(FileAccess.file_exists(path), "recovery republishes primary save")

	# Locked MapLoadoutBoard guard check (A3).
	var board_ui := MapLoadoutBoard.new()
	board_ui.configure(state)
	root.add_child(board_ui)
	board_ui.size = Vector2(600, 600)
	state.inventory.locked = true
	board_ui._begin_drag({"kind": "map_loadout", "owner": state.get_instance_id(), "revision": state.revision, "source": "board", "id": "none", "quantity": 1})
	check(not board_ui._drag_active, "MapLoadoutBoard._begin_drag ignores locked board")
	board_ui.free()
