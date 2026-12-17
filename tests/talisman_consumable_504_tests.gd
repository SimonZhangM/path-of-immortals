extends SceneTree
## Core regression for 5-04: TalismanRules guards, ConsumableDescription guards, and 4 expansion armor icd previews.

const ConsumableDesc = preload("res://scripts/ui/consumable_description.gd")
const EnhanceModel = preload("res://scripts/map/map_enhancement_model.gd")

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
	create_timer(30).timeout.connect(func():
		push_error("TIMEOUT: talisman_consumable_504_tests")
		quit(2))
	AudioServer.set_bus_mute(0, true)

	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "fixture registry loads")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "fixture loadout created")
	var state: MapLoadoutState = created.state

	_test_a1_talisman_rules_guards(state)
	_test_a2_consumable_description_guards(state)
	_test_b2_armor_icd_preview(state)

	print("TALISMAN_CONSUMABLE_504: %d checks; %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_a1_talisman_rules_guards(state: MapLoadoutState) -> void:
	check(TalismanRules.subtype(null) == "", "A1: subtype tolerates null item")
	check(TalismanRules.bonus(null, "damage_bonus", 0) == 0.0, "A1: bonus tolerates null member")

	var detached := TalismanRules.new(null)
	check(detached.sim == null, "A1: detached TalismanRules has null sim")
	check(detached.remaining(null, null, 0) == 0, "A1: remaining tolerates null args")
	check(detached.sustained_limit(null, 0) == 0, "A1: sustained_limit tolerates null member")
	check(not detached.can_use(null, null, 0), "A1: can_use rejects null sim/member/item")
	check(not detached.block(null, 0), "A1: block tolerates null target")
	check(detached.armor_gain(null, 5.0, {}, 0) == 5.0, "A1: armor_gain tolerates null sim/member")
	detached.activate(null, null, {}, 0, {})
	detached.reduce_armor(null, 3.0, 0, {})
	detached.pulse({}, 0)
	detached.begin_weapon(null, null, null, {})
	detached.after_attack(null, null, {}, {}, 0, false)
	detached.healed(null, 0, {})
	detached.dispatch(null, "weapon_action_fully_missed", 0, {})
	check(true, "A1: all TalismanRules entrypoints tolerate null/detached state cleanly")

	# All 29 authored talismans across stages 0/1/2 validate cleanly and bifengfu matches exact rules.
	var talisman_count := 0
	for id: String in state.records:
		var rec: Dictionary = state.records[id]
		if rec.get("category") != "talisman": continue
		talisman_count += 1
		for stage in 3:
			var item := state.registry.get_item(id, stage)
			check(item != null and not item.effects.is_empty() and TalismanRules.valid_effect(item.effects[0]), "A1: valid talisman %s s%d" % [id, stage])
	check(talisman_count == 29, "A1: all 29 authored talismans validated")

	var bf0 := state.registry.get_item("base.map_item.talisman_bifengfu", 0)
	var bf1 := state.registry.get_item("base.map_item.talisman_bifengfu", 1)
	var bf2 := state.registry.get_item("base.map_item.talisman_bifengfu", 2)
	check(bf0.effects[0].duration == 10 and bf0.effects[0].charges == 2, "A1: bifengfu stage 0 is 10s/2 charges")
	check(bf1.effects[0].duration == 20 and bf1.effects[0].charges == 2, "A1: bifengfu stage 1 is 20s/2 charges")
	check(bf2.effects[0].duration == 20 and bf2.effects[0].charges == 3, "A1: bifengfu stage 2 is 20s/3 charges")

func _test_a2_consumable_description_guards(state: MapLoadoutState) -> void:
	check(ConsumableDesc.describe(null) == "", "A2: describe tolerates null item")
	var weird := ItemData.new({
		"id": "test.consumable.weird",
		"name": "异样丹",
		"type": "pill",
		"category": "pill",
		"tags": [],
		"cooldown": 2,
		"size": [1, 1],
		"rule_version": 1,
		"effects": [
			{"effect": "apply_status", "gate": "unknown_gate", "status": "灼烧", "value": 1, "target": "enemy"},
			{"effect": "restore_instant", "resource": "unknown_res", "value": 3},
			{"effect": "resistance", "element": "base.element.unknown", "value": 0.1, "duration": 4},
		],
		"combat": {"activation_threshold": {"resource": "unknown_res", "numerator": 1, "denominator": 2}},
	})
	var text := ConsumableDesc.describe(weird)
	check(not text.is_empty() and text.contains("消耗："), "A2: describe tolerates unknown gate/resource/element without crashing")

	# All live pills and throwables format cleanly with non-empty text.
	var live_count := 0
	for id: String in state.records:
		var rec: Dictionary = state.records[id]
		if rec.get("category") not in ["pill", "throwable"]: continue
		var item := state.registry.get_item(id)
		var out := ConsumableDesc.describe(item)
		check(not out.is_empty() and out.contains("冷却："), "A2: live consumable formats cleanly: " + id)
		live_count += 1
	check(live_count == 33, "A2: all 19 pills + 14 throwables formatted (%d)" % live_count)

func _test_b2_armor_icd_preview(state: MapLoadoutState) -> void:
	var model := EnhanceModel.new()
	var specs := {
		"base.map_item.expansion_yaoluohuwan": ["3秒", "2.5秒", "2秒"],
		"base.map_item.expansion_cangfenglinyi": ["7秒", "6.5秒", "6秒"],
		"base.map_item.expansion_tingyuxiu": ["4秒", "3.5秒", "3秒"],
		"base.map_item.expansion_huichaoruanjia": ["5秒", "4.5秒", "4秒"],
	}
	for id: String in specs:
		var expected: Array = specs[id]
		for stage in 3:
			var rec: Dictionary = state.records[id].duplicate(true)
			rec.enhancement_level = stage
			var preview := model.preview(rec)
			var icd_rows: Array = preview.rows.filter(func(r): return r.key == "equipment_rules.icd")
			check(icd_rows.size() == 1, "B2: %s stage %d exposes 触发间隔 row" % [id, stage])
			if icd_rows.size() == 1:
				var row: Dictionary = icd_rows[0]
				var want_after: String = expected[stage + 1] if stage < 2 else "已满阶"
				check(row.label == "触发间隔" and row.before == expected[stage] and row.after == want_after,
					"B2: %s s%d icd preview %s->%s (got %s->%s)" % [id, stage, expected[stage], want_after, row.before, row.after])
