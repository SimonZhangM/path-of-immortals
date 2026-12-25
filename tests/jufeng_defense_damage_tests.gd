extends "res://tests/cultivation_combat_tests.gd"

const SWORD_RAIN := "base.spell.metal_02"

func cast_once(choice: String, armor: float, barrier: float, special := "", miss := false, hp := 1000.0) -> Dictionary:
	var sim := battle(SWORD_RAIN, choice)
	var target: PartyMemberState = sim.state.teams[1][0]
	sim.advance(float(sim.timeline.full_cd("spell")) / 1_000_000)
	target.hp = hp
	target.armor = armor
	target.barrier = barrier
	match special:
		"剑幕": target.sword_screen = {"value": 100.0, "absorption": 0.4, "counter": 0.0}
		"雷盾": target.thunder_shields.assign([100.0])
		"薄雷盾": target.thunder_shields.assign([1.0])
	sim.t01.forced_rolls.assign([1.0 if miss else 0.0])
	sim.drain_events()
	check(sim.timeline.request("spell"), "剑雨可从阵盘施放 " + choice)
	sim.advance(0.499999)
	check(target.hp == hp and target.armor == armor and target.barrier == barrier and sim.t01.forced_rolls.size() == 1, "剑雨触及前未判定或扣盾甲")
	sim.advance(0.000001)
	var extra: Dictionary = {}
	var attacks := 0
	var falls := 0
	var charged := 0.0
	var absorbed := 0.0
	for event: Dictionary in sim.drain_events():
		if event.kind == "attack_started": attacks += 1
		if event.kind == "fallen": falls += 1
		if event.kind == "item_activated" and event.item_id == SWORD_RAIN: charged += event.spirit_cost
		if event.kind == "damage" and event.target_id == target.id: absorbed += event.shield_absorbed
		if event.kind == "damage" and event.get("defense_only", false): extra = event
	check(attacks == 1 and charged == 4.0, "只发动一次，按原费用支付")
	return {"hp": target.hp, "armor": target.armor, "barrier": target.barrier, "extra": extra, "falls": falls, "absorbed": absorbed}

func verify_case(label: String, armor: float, barrier: float, special: String, expected_shield: float, expected_armor: float, miss := false, hp := 1000.0) -> void:
	var original := cast_once("", armor, barrier, special, miss, hp)
	var focused := cast_once("聚锋", armor, barrier, special, miss, hp)
	var extra: Dictionary = focused.extra
	check(is_equal_approx(original.hp, focused.hp), label + " 本体伤血一致")
	check(is_equal_approx(original.armor - focused.armor, expected_armor), label + " 实际扣甲")
	check(is_equal_approx(extra.get("shield_absorbed", 0.0), expected_shield), label + " 实际吸盾")
	check(is_equal_approx(extra.get("armor_absorbed", 0.0), expected_armor) and extra.get("value", 0.0) == 0.0, label + " 战报仅记录实际盾甲")
	# End-of-battle cleanup clears shields, so check the absorbed amounts on lethal hits too.
	check(is_equal_approx(focused.absorbed - original.absorbed, expected_shield), label + " 当次实际吸盾差额")
	if original.falls == 0:
		check(is_equal_approx(original.barrier - focused.barrier, expected_shield if special.is_empty() else 0.0), label + " 普通灵盾优先级")
	check(original.falls == focused.falls, label + " 倒下只结算一次")

func verify_break_interrupt() -> void:
	var sim := battle(SWORD_RAIN, "聚锋")
	var caster: PartyMemberState = sim.state.teams[0][0]
	var defender: PartyMemberState = sim.state.teams[1][0]
	sim.advance(6)
	caster.hp = 1
	defender.sword_screen = {"value": 12.0, "absorption": 0.4, "counter": 40.0}
	defender.armor = 16
	var hp_before := defender.hp
	sim.t01.forced_rolls.assign([0.0, 0.0])
	check(sim.timeline.request("spell"), "带聚锋的一轮攻击")
	sim.advance(0.5)
	check(defender.sword_screen.is_empty() and caster.hp == 0, "追加额度可击破剑幕并触发返剑")
	var interrupted := 0
	for event in sim.drain_events():
		if event.at_usec != 6_500_000 or event.get("target_id") != defender.id: continue
		if event.kind == "shield_interrupted":
			interrupted += 1
			check(event.resource == "sword_screen" and event.value == 12 and event.instance_id == "spell", "中断只记剑幕实吸 12 点")
		check(event.kind not in ["damage", "armor_only", "armor_reduced"] and event.get("armor_absorbed", 0) == 0, "返剑击倒施术者后无穿盾扣甲")
	check(interrupted == 1 and defender.hp == hp_before, "返剑中断一次且守方未失血")
	check(sim.state.result == "defeat" and defender.armor == 0, "败局清除当前护甲")

func run() -> void:
	var loaded := registry.load_base_content()
	check(loaded, "基础内容注册 " + str(registry.errors) + " " + registry.library.error)
	if not loaded: finish(); return
	var catalog := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(), catalog.error)
	if not catalog.error.is_empty(): finish(); return
	verify_case("裸血", 0, 0, "", 0, 0)
	verify_case("单盾", 0, 100, "", 3.6, 0)
	verify_case("单甲", 100, 0, "", 0, 12)
	verify_case("普通盾甲", 100, 100, "", 3.6, 8.4)
	var baseline := cast_once("", 100, 100)
	verify_case("仅余少量盾甲", 100.0 - float(baseline.armor) + 2.0, 100.0 - float(baseline.barrier) + 1.0, "", 1.0, 2.0)
	verify_case("薄盾被本体打破", 100, 1, "", 0, 12)
	verify_case("剑幕优先", 100, 100, "剑幕", 4.8, 7.2)
	verify_case("雷盾优先", 100, 100, "雷盾", 7.2, 4.8)
	verify_case("同轮破雷盾", 100, 100, "薄雷盾", 0, 12)
	verify_case("闪避", 100, 100, "", 0, 0, true)
	verify_case("本体致死", 0, 100, "", 3.6, 0, false, 1.0)
	var control := cast_once("骤雨", 100, 100)
	check(control.extra.is_empty(), "另一强化没有追加段")
	verify_break_interrupt()
	finish()
