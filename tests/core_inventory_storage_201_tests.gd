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

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "base content loads cleanly")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "map item catalog registers cleanly: " + created.error)
	if not created.error.is_empty():
		quit(1)
		return
	var state: MapLoadoutState = created.state

	_test_registry_and_item_data(registry)
	_test_board_layout(registry)
	_test_shared_storage()
	_test_inventory_state(registry)
	_test_equipment_enhancement(state)

	print("CORE INVENTORY STORAGE 2-01: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_registry_and_item_data(registry: ContentRegistry) -> void:
	var raw_base := {
		"id": "test.item.sample_armor",
		"name": "测试甲",
		"type": "armor",
		"category": "armor",
		"quality": "凡品",
		"tags": [],
		"effects": [],
		"cooldown": 0,
		"size": [2, 2],
		"icon": "",
		"defense": 1
	}
	for bad_size in [null, [], [1], [0, 2], [2.5, 2], [5, 2], ["2", 2]]:
		var copy := raw_base.duplicate(true)
		copy["size"] = bad_size
		check(not ContentRegistry.new().register_item(copy), "invalid footprint rejected: " + str(bad_size))
	var passive_cd := raw_base.duplicate(true)
	passive_cd["cooldown"] = 3
	check(not ContentRegistry.new().register_item(passive_cd), "passive item with nonzero cooldown rejected")

	var isolated := ContentRegistry.new()
	check(isolated.register_item(raw_base), "valid item registers")
	check(not isolated.register_item(raw_base), "duplicate item id rejected")

	var bad_element := raw_base.duplicate(true)
	bad_element["id"] = "test.item.bad_elem"
	bad_element["element"] = "base.element.unknown"
	check(not isolated.register_item(bad_element), "unknown item element rejected")

	# Top-level raw_data key_item & allow_key_equipment guards (A4).
	var key_raw := raw_base.duplicate(true)
	key_raw["id"] = "test.item.top_key"
	key_raw["key_item"] = true
	var key_item := ItemData.new(key_raw)
	check(key_item.is_key_item(), "top-level raw_data.key_item recognized")
	check(not key_item.key_equipment_allowed(), "top-level key_item blocked from board by default")
	key_raw["allow_key_equipment"] = true
	var allowed_key_item := ItemData.new(key_raw)
	check(allowed_key_item.is_key_item() and allowed_key_item.key_equipment_allowed(), "top-level allow_key_equipment permits placement")

	# Board registration accepts arbitrary >=2 grid lines and rejects crossing/single lines.
	var board_reg := ContentRegistry.new()
	var small_board := {"id": "test.board.small", "name": "小盘", "texture": "", "source_size": [400, 400], "x_lines": [50, 350], "y_lines": [50, 350]}
	check(board_reg.register_board(small_board), "1x1 board with 2 grid lines registers")
	var bad_board := {"id": "test.board.bad", "name": "错盘", "texture": "", "source_size": [400, 400], "x_lines": [50], "y_lines": [50, 350]}
	check(not board_reg.register_board(bad_board), "board with <2 grid lines rejected")
	check(not board_reg.errors.is_empty() and "five" not in board_reg.errors[0], "board validation message not hardcoded to five lines")
	check(registry.get_board("base.board.bag") != null, "starter bag board exists")

func _test_board_layout(registry: ContentRegistry) -> void:
	var tested := 0
	for id: String in registry._boards:
		var layout := registry.get_board(id)
		check(layout != null, "board layout present: " + id)
		tested += 1
		for view_size in [Vector2(548, 548), Vector2(255, 255), Vector2(720, 540)]:
			for y in layout.grid_size.y:
				for x in layout.grid_size.x:
					var cell := Vector2i(x, y)
					var rect := layout.footprint_rect(cell, Vector2i.ONE, view_size)
					check(layout.cell_at(rect.get_center(), view_size) == cell, "cell roundtrip %s %s" % [id, str(cell)])
			check(layout.cell_at(Vector2.ZERO, view_size) == Vector2i(-100, -100), "border excluded: " + id)
			var full := layout.footprint_rect(Vector2i.ZERO, layout.grid_size, view_size)
			check(layout.cell_at(full.end + Vector2(0.5, 0.5), view_size) == Vector2i(-100, -100), "outer edge excluded: " + id)
	check(tested >= 20, "all production boards geometry-tested")

	var raw := {"id": "test.board.wide", "name": "宽图", "texture": "", "source_size": [2000, 1000], "x_lines": [400, 650, 1000, 1200, 1700], "y_lines": [100, 300, 500, 700, 900]}
	check(BoardLayout.validate(raw), "non-square nonuniform board valid")
	var wide := BoardLayout.new(raw)
	var rect := wide.footprint_rect(Vector2i(1, 2), Vector2i(2, 1), Vector2(600, 600))
	check(rect.position.is_equal_approx(Vector2(195, 300)) and rect.size.is_equal_approx(Vector2(165, 60)), "letterbox scale geometry exact")
	check(wide.cell_at(Vector2(100, 100), Vector2.ZERO) == Vector2i(-100, -100), "zero view_size returns sentinel")
	raw["x_lines"][2] = 600
	check(not BoardLayout.validate(raw), "crossing grid lines rejected")

func _test_shared_storage() -> void:
	var stash := SharedStorage.new()
	var sword_id := "base.map_item.qingshi_short_sword"
	# Reject malformed/empty entries (A1).
	stash.put({})
	stash.put({"instance_id": "empty_stack", "item_id": sword_id, "units": []})
	stash.put({"instance_id": "no_item", "item_id": "", "units": [{"id": "no_item", "uses_left": 0}]})
	check(stash.entries().is_empty(), "empty/malformed puts rejected")

	# Two +0 units merge into one stack; taking u1 preserves stable card key "u1" with remaining u2.
	stash.put({"instance_id": "u1", "item_id": sword_id, "units": [{"id": "u1", "uses_left": 0, "enhancement_level": 0}]})
	stash.put({"instance_id": "u2", "item_id": sword_id, "units": [{"id": "u2", "uses_left": 0, "enhancement_level": 0}]})
	check(stash.entries().size() == 1 and stash.quantities_by_item().get(sword_id, 0) == 2, "same item and level merge")

	var taken := stash.take_one("u1")
	check(taken.get("instance_id") == "u1" and taken.units.size() == 1, "take_one returns u1")
	var rem := stash.get_entry("u1")
	check(not rem.is_empty() and rem.units.size() == 1 and rem.units[0].id == "u2", "remaining stack keeps stable card key u1 holding u2")
	check(stash.peek_one("u1").get("instance_id") == "u2", "peek_one exposes remaining physical unit u2")

	# Putting u1 back at +1 must NOT overwrite _entries["u1"] (holding u2 at +0) (A1 data-loss fix).
	taken.units[0]["enhancement_level"] = 1
	stash.put(taken)
	check(stash.entries().size() == 2 and stash.quantities_by_item().get(sword_id, 0) == 2, "returning enhanced u1 preserves remaining +0 stack")
	var levels := stash.entries().map(func(e: Dictionary): return EquipmentEnhancement.level(e))
	levels.sort()
	check(levels == [0, 1], "both +0 (u2) and +1 (u1) stacks coexist without overwrite")

	# Even with forced duplicate instance_id key collision, put() allocates a unique key instead of overwriting.
	stash.put({"instance_id": "u1", "item_id": sword_id, "units": [{"id": "u1", "uses_left": 0, "enhancement_level": 2}]})
	check(stash.entries().size() == 3 and stash.quantities_by_item().get(sword_id, 0) == 3, "key collision allocates unique key instead of overwriting")

	# take_units slices atomically in one revision bump and preserves stable key for remainder.
	var batch := SharedStorage.new()
	var pill_id := "base.map_item.t01_0019"
	batch.put({"instance_id": "p1", "item_id": pill_id, "units": [
		{"id": "p1", "uses_left": 1, "enhancement_level": 0},
		{"id": "p2", "uses_left": 1, "enhancement_level": 0},
		{"id": "p3", "uses_left": 1, "enhancement_level": 0}
	]})
	var rev_before := batch.revision
	var two := batch.take_units("p1", 2)
	check(two.units.size() == 2 and two.units[0].id == "p1" and two.units[1].id == "p2", "take_units returns requested slice")
	check(batch.revision == rev_before + 1, "take_units bumps revision once")
	check(batch.peek_one("p1").get("instance_id") == "p3", "take_units leaves p3 at stable key p1")

	# first_in_stack prepends returned unit ahead of spares.
	batch.put({"instance_id": "p_ret", "item_id": pill_id, "units": [{"id": "p_ret", "uses_left": 1, "enhancement_level": 0}]}, true)
	var front := batch.peek_one("p1")
	check(front.get("instance_id") == "p_ret", "first_in_stack places returned unit at stack head")

func _test_inventory_state(registry: ContentRegistry) -> void:
	var sword_id := "base.map_item.qingshi_short_sword"
	var armor_id := "base.map_item.coarse_cloth_armor"
	var bag := InventoryState.new(registry, Vector2i(4, 4))

	check(bag.add_item("s1", sword_id, Vector2i.ZERO), "add sword at (0,0)")
	var sword_size := registry.get_item(sword_id).grid_size
	var armor_size := registry.get_item(armor_id).grid_size
	check(bag.add_item("a1", armor_id, Vector2i(2, 0)), "add armor at (2,0)")
	check(bag.occupied_cells() == sword_size.x * sword_size.y + armor_size.x * armor_size.y, "occupied_cells accurate")
	check(bag.item_at(Vector2i.ZERO) == "s1", "item_at resolves footprint")
	check(not bag.add_item("s1", sword_id, Vector2i(0, 2)), "duplicate instance id rejected")
	check(not bag.move_item("s1", Vector2i(-1, 0)) and not bag.move_item("s1", Vector2i(4, 0)), "out-of-bounds move rejected")
	check(not bag.move_item("s1", Vector2i(2, 1)), "partial non-matching overlap move rejected")
	check(bag.move_item("s1", Vector2i(0, 1)), "valid move succeeds")

	# Exact footprint board-to-board swap.
	check(bag.add_item("s2", sword_id, Vector2i(1, 1)), "add second sword for swap")
	check(bag.swap_target("s1", Vector2i(1, 1)) == "s2", "swap_target finds matching footprint")
	check(bag.move_item("s1", Vector2i(1, 1)), "board swap succeeds")
	check(bag.get_instance("s1").cell == Vector2i(1, 1) and bag.get_instance("s2").cell == Vector2i(0, 1), "swapped positions exchanged")

	# Lock immutability & read isolation.
	bag.locked = true
	check(not bag.move_item("s1", Vector2i.ZERO) and not bag.add_item("s3", sword_id, Vector2i.ZERO) and bag.take("s1").is_empty(), "locked board immutable")
	bag.locked = false
	var snap := bag.get_instance("s1")
	snap["cell"] = Vector2i(3, 3)
	check(bag.get_instance("s1").cell == Vector2i(1, 1), "get_instance returns isolated copy")

	# Null item & empty-units / empty-id safety (A2).
	check(bag.matching_stack("base.item.nonexistent") == "", "matching_stack handles unknown item_id without crash")
	check(bag.put({"instance_id": "bad", "item_id": "base.item.nonexistent", "units": [{"id": "bad", "uses_left": 1}]}, Vector2i(3, 3)) == "", "put rejects unknown item_id without crash")
	check(bag.put({"instance_id": "empty_u", "item_id": sword_id, "units": []}, Vector2i(3, 3)) == "", "put rejects empty units")
	check(bag.replacement_target({"instance_id": "", "item_id": sword_id, "units": [{"id": "x", "uses_left": 0}]}, Vector2i(1, 1)) == "", "replacement_target rejects empty instance_id")
	check(bag.replacement_target({"instance_id": "empty_r", "item_id": sword_id, "units": []}, Vector2i(1, 1)) == "", "replacement_target rejects empty units")
	check(bag.returnable_count("nonexistent") == 0, "returnable_count handles missing id")

	# Non-consumable use_consumable guard (A3).
	check(not bag.use_consumable("s1"), "use_consumable rejects non-consumable with uses_left==0")
	check(int(bag.get_instance("s1").units[0].uses_left) == 0, "non-consumable uses_left never goes negative")

	# Allowlist blocks all non-equippable categories including future categories (A3).
	check(not bag.equipment_allowed(null), "equipment_allowed rejects null")
	for forbidden_cat in ["plant", "beast", "mineral", "board", "food", "book", "key", "misc", "pill_recipe", "exotic", "bait", "artifact_recipe", "talisman_recipe", "bait_recipe", "blueprint", "material"]:
		var fake := ItemData.new({
			"id": "test.forbid." + forbidden_cat, "name": "禁装", "type": forbidden_cat, "category": forbidden_cat,
			"quality": "凡品", "tags": [], "effects": [], "cooldown": 0, "size": [1, 1]
		})
		check(not bag.equipment_allowed(fake), "equipment_allowed blocks category: " + forbidden_cat)

	# Consumable enhancement_level stack separation & multi-use take_returnable protection (A2/A3).
	var pill_reg := ContentRegistry.new()
	var multi_pill := {
		"id": "test.pill.multi", "name": "复次丹", "type": "pill", "category": "pill", "quality": "凡品",
		"tags": [], "cooldown": 2, "size": [1, 1], "uses_per_unit": 2,
		"effects": [{"trigger": "on_activate", "effect": "restore_over_time", "resource": "hp", "value": 5, "duration": 3}]
	}
	check(pill_reg.register_item(multi_pill), "synthetic multi-use pill registers")
	var pbag := InventoryState.new(pill_reg, Vector2i(3, 3))
	check(pbag.put({"instance_id": "m1", "item_id": "test.pill.multi", "units": [
		{"id": "m1", "uses_left": 2, "enhancement_level": 0},
		{"id": "m2", "uses_left": 2, "enhancement_level": 0}
	]}, Vector2i.ZERO) == "m1", "put two +0 pills")
	check(pbag.matching_stack("test.pill.multi", 0) == "m1", "matching_stack finds +0 stack")
	check(pbag.matching_stack("test.pill.multi", 1) == "", "matching_stack does not merge +1 into +0")
	check(not pbag.use_consumable("m1"), "first use opens bottle (uses_left 2->1)")
	check(pbag.returnable_count("m1") == 1, "only unopened tail bottle is returnable")
	var ret := pbag.take_returnable("m1")
	check(ret.units.size() == 1 and ret.units[0].id == "m2", "take_returnable leaves opened m1 and returns unopened m2")
	check(pbag.take_returnable("m1").is_empty(), "opened bottle alone cannot be returned")
	check(pbag.use_consumable("m1") and pbag.get_instance("m1").is_empty(), "second use consumes opened bottle and clears slot")

func _test_equipment_enhancement(state: MapLoadoutState) -> void:
	# Find a confirmed enhanceable item and a non-enhanceable item.
	var confirmed_id := ""
	for id: String in EquipmentEnhancement.config().get("recipes", {}):
		if EquipmentEnhancement.available(id, 1) and state.records.has(id):
			confirmed_id = id
			break
	check(not confirmed_id.is_empty(), "found confirmed enhanceable equipment")
	if not confirmed_id.is_empty():
		var base: Dictionary = state.records[confirmed_id]
		var s1 := EquipmentEnhancement.record(base, 1)
		check(int(s1.get("enhancement_level", -1)) == 1, "valid confirmed stage sets enhancement_level=1")
		var s_neg := EquipmentEnhancement.record(base, -1)
		var s_high := EquipmentEnhancement.record(base, 99)
		check(int(s_neg.get("enhancement_level", -1)) == 0, "negative stage clamps enhancement_level to 0")
		check(int(s_high.get("enhancement_level", -1)) == 0, "out-of-range stage clamps enhancement_level to 0")

	var herb_id := "base.map_item.bag_board"
	if state.records.has(herb_id):
		var unenh := EquipmentEnhancement.record(state.records[herb_id], 1)
		check(int(unenh.get("enhancement_level", -1)) == 0, "unenhanceable item clamps enhancement_level to 0")
