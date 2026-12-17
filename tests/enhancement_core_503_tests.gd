extends SceneTree
## Core regression for 5-03: EquipmentEnhancement, Model, Transaction, Panel, Effect, Picker, Badge.

const Model = preload("res://scripts/map/map_enhancement_model.gd")
const Transaction = preload("res://scripts/map/map_enhancement_transaction.gd")
const EnhancePanel = preload("res://scripts/map/map_enhancement_panel.gd")
const Effect = preload("res://scripts/map/map_enhancement_effect.gd")
const Picker = preload("res://scripts/map/map_enhancement_picker.gd")
const Badge = preload("res://scripts/ui/enhancement_badge.gd")

const SWORD := "base.map_item.qingshi_short_sword"
const TALISMAN := "base.map_item.talisman_bifengfu"

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func settle(frames := 3) -> void:
	for _i in frames:
		await process_frame

func _new_state() -> MapLoadoutState:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "fixture registry loads")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "fixture loadout created")
	return created.state

func run() -> void:
	create_timer(40).timeout.connect(func():
		push_error("TIMEOUT: enhancement_core_503_tests")
		quit(2))
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)

	var state := _new_state()
	_test_a1_a2_core_and_model(state)
	_test_a3_transaction(state)
	await _test_a4_a5_a6_ui_and_b1(state)

	await settle()
	print("ENHANCEMENT_CORE_503: %d checks; %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_a1_a2_core_and_model(state: MapLoadoutState) -> void:
	check(EquipmentEnhancement.validation_error(state.records).is_empty(), "A1: live enhancement recipes pass validation")
	check(EquipmentEnhancement.level({"units": ["not_a_dict"]}) == 0, "A1: level tolerates non-Dictionary unit")
	var partial := EquipmentEnhancement.record({"id": SWORD, "effects": []}, 1)
	check(int(partial.get("enhancement_level", 0)) == 1, "A1: record tolerates partial base missing effects/rules")

	var model := Model.new()
	check(Model.bag_units(null).is_empty(), "A2: bag_units tolerates null state")
	check(Model.count_material(null, "base.material.jingtiekuang") == 0, "A2: count_material tolerates null state")
	check(Model.batch_units(null, {}).is_empty(), "A2: batch_units tolerates null state")
	check(model.material_candidates(null, {}).is_empty(), "A2: material_candidates tolerates null state")

	var neg_preview := model.preview({"id": SWORD, "enhancement_level": -1})
	check(not neg_preview.confirmed and neg_preview.fee == null, "A2: negative level never wraps to final stage")

	var max_weapon: Dictionary = state.records[SWORD].duplicate(true)
	max_weapon.enhancement_level = 2
	var max_preview := model.preview(max_weapon)
	check(max_preview.material_id == "" and max_preview.material_count == null and not max_preview.confirmed, "B1: maxed weapon clears material_id and material_count")
	check(model.material_candidates(state, max_weapon).is_empty(), "B1: maxed weapon has no material candidates")

func _test_a3_transaction(state: MapLoadoutState) -> void:
	check(Transaction.execute(null, "x", [], "m", 0, "") == "当前不能强化。", "A3: execute rejects null state")

	var mat_id: String = EquipmentEnhancement.recipe(SWORD).material_options[0].material_id
	var snap := state.snapshot()
	snap.spirit_stones = 300
	for i in 4:
		snap.owned_units["e503.sw.%d" % i] = SWORD
	for i in 12:
		snap.owned_units["e503.mat.%d" % i] = mat_id
	snap.owned_units["e503.sw.aux1"] = SWORD
	snap.unit_enhancements["e503.sw.aux1"] = 1
	check(state.restore(snap, true).is_empty(), "A3: seeded weapon fixture")

	# Unwritable save path rolls back without deducting stones or units.
	var before_stones := state.spirit_stones
	var bad_save := Transaction.execute(state, "e503.sw.0", ["e503.sw.1", "e503.sw.2"], mat_id, 0, "user://bad<path>?503.json")
	check(not bad_save.is_empty(), "A3: unwritable path fails cleanly")
	check(state.spirit_stones == before_stones, "A3: failed save preserves stones")
	check(int(state.unit_enhancements.get("e503.sw.0", 0)) == 0, "A3: failed save preserves level")

	# 0 -> 1 succeeds and does NOT yet record enhanced_kinds.
	var save_path := "user://enhance_core_503.json"
	check(Transaction.execute(state, "e503.sw.0", ["e503.sw.1", "e503.sw.2"], mat_id, 0, save_path).is_empty(), "A3: stage 0->1 commits")
	check(int(state.unit_enhancements.get("e503.sw.0", 0)) == 1, "A3: main upgraded to +1")
	check(not state.achievements.sets.get("enhanced_kinds", {}).has(SWORD), "A3: enhanced_kinds not recorded at +1")

	# 1 -> 2 commits and records enhanced_kinds; reloaded state matches.
	check(Transaction.execute(state, "e503.sw.0", ["e503.sw.aux1"], mat_id, 1, save_path).is_empty(), "A3: stage 1->2 commits")
	check(int(state.unit_enhancements.get("e503.sw.0", 0)) == 2, "A3: main upgraded to +2")
	check(state.achievements.sets.get("enhanced_kinds", {}).has(SWORD), "A3: enhanced_kinds recorded at +2")
	var reloaded := _new_state()
	check(MapLoadoutStore.load_into(reloaded, save_path).is_empty(), "A3: saved state reloads")
	check(int(reloaded.unit_enhancements.get("e503.sw.0", 0)) == 2 and reloaded.spirit_stones == state.spirit_stones, "A3: reloaded level and stones match")

	# Deduction mismatch invariant on duplicate storage unit IDs aborts without deducting stones.
	var mstate := _new_state()
	var msnap := mstate.snapshot()
	msnap.spirit_stones = 200
	for i in 3:
		msnap.owned_units["mm.sw.%d" % i] = SWORD
	for i in 4:
		msnap.owned_units["mm.mat.%d" % i] = mat_id
	check(mstate.restore(msnap, true).is_empty(), "A3: mismatch fixture restored")
	for key: String in mstate.storage._entries:
		var entry: Dictionary = mstate.storage._entries[key]
		if entry.item_id == mat_id and entry.units.size() > 1:
			var dup_id: String = entry.units[0].id
			for u: Dictionary in entry.units:
				u["id"] = dup_id
	var mm_err := Transaction.execute(mstate, "mm.sw.0", ["mm.sw.1", "mm.sw.2"], mat_id, 0, "user://enhance_core_503_mm.json")
	check(mm_err == "材料或辅材扣除异常，未扣款。", "A3: duplicate material IDs abort safely (%s)" % mm_err)
	check(mstate.spirit_stones == 200, "A3: mismatch abort preserves stones")

func _test_a4_a5_a6_ui_and_b1(state: MapLoadoutState) -> void:
	# A4: Detached Effect.play() emits revealed & finished cleanly without tree crash.
	var fx := Effect.new()
	var fx_flags := {"revealed": false, "finished": false}
	fx.revealed.connect(func(): fx_flags.revealed = true)
	fx.finished.connect(func(): fx_flags.finished = true)
	fx.play([Rect2(0, 0, 10, 10)], Rect2(0, 0, 0, 0))
	check(fx_flags.revealed and fx_flags.finished and not fx.running, "A4: detached Effect.play completes safely")
	fx.free()

	# A4 + B1: Panel guards, maxed weapon display, ESC echo guard, and _exit_tree cleanup.
	var panel := EnhancePanel.new()
	root.add_child(panel)
	await settle(2)

	var missing_tex := panel._trimmed("res://assets/does_not_exist_503.webp")
	check(missing_tex != null and missing_tex.atlas == null, "A4: panel _trimmed tolerates missing texture")

	panel.configure(null, "blacksmith")
	panel._confirm_selection({})
	check(panel.main_record.is_empty(), "A4: _confirm_selection tolerates null state and empty record")

	panel.configure(state, "blacksmith")
	var maxed := Model.bag_units(state, false, "blacksmith").filter(func(row): return row.unit_id == "e503.sw.0")
	check(maxed.size() == 1 and int(maxed[0].enhancement_level) == 2, "B1: maxed weapon found in bag")
	panel.open_picker(0)
	check(panel.picker.visible, "A4: picker opened")

	# ESC echo must NOT close picker; non-echo ESC closes picker cleanly.
	var esc_echo := InputEventKey.new()
	esc_echo.pressed = true
	esc_echo.echo = true
	esc_echo.keycode = KEY_ESCAPE
	check(panel.handle_modal_input(esc_echo) and panel.picker.visible, "A4: ESC echo consumed without closing picker")
	var esc_press := InputEventKey.new()
	esc_press.pressed = true
	esc_press.echo = false
	esc_press.keycode = KEY_ESCAPE
	check(panel.handle_modal_input(esc_press) and not panel.picker.visible, "A4: non-echo ESC closes picker")

	panel.open_picker(0)
	panel._confirm_selection(maxed[0])
	check(panel.material_name.text == "无需材料", "B1: maxed ordinary weapon displays 无需材料 (%s)" % panel.material_name.text)
	check(panel.material_quantity.text == "需求— / —", "B1: maxed ordinary weapon displays 需求— / — (%s)" % panel.material_quantity.text)
	check(panel.material_button.disabled and panel.start_label.text == "已完成强化", "B1: maxed ordinary weapon locks controls cleanly")

	root.remove_child(panel)
	panel.free()

	# A5: Picker category reset and partial record resilience.
	var picker := Picker.new()
	picker.category = "weapon"
	picker.set_categories(Model.SECT_CATEGORIES)
	check(picker.category == "all", "A5: set_categories resets stale category not in new service")
	var partial_rows: Array[Dictionary] = [{"id": "partial.0", "name": "残缺样例"}]
	picker.present(partial_rows, "测试", false)
	check(picker.buttons.size() == 1, "A5: picker tolerates partial candidate missing category/unit_id")
	picker.free()

	# A6: EnhancementBadge guards.
	check(Badge.create(0, 20.0) == null and Badge.create(1, 0.0) == null and Badge.create(3, 20.0) == null, "A6: Badge.create rejects invalid level or non-positive edge")
	var valid_badge := Badge.create(2, 20.0)
	check(valid_badge != null and valid_badge.texture != null, "A6: Badge.create builds valid level 2 badge")
	if valid_badge != null: valid_badge.free()
	Badge.add_to(null, 1)
	check(true, "A6: Badge.add_to tolerates null parent")
