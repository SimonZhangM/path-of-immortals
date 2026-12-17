extends "res://tests/cultivation_combat_tests.gd"

const SPELL := "base.spell.earth_07"
const Statuses = preload("res://scripts/presentation/battle_special_status_view.gd")

func run() -> void:
	check(registry.load_base_content(), "registry " + str(registry.errors))
	if not registry.errors.is_empty(): finish(); return
	var catalog := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(), "assets loaded")
	if not catalog.error.is_empty(): finish(); return
	check_weapon(2)
	check_weapon(3)
	check_auto_skip()
	check_windup()
	check_mixed(6)
	check_mixed(7)
	check_spell()
	check_hp(6, "", 0, 3)
	check_hp(7, "", 6, 3)
	check_hp(9, "沉耗", 8, 3)
	check_hp(6, "伤元", 5, 6)
	test_taxed_weapon_union()
	finish()

func check_weapon(stamina: int) -> void:
	var sim := battle(SPELL)
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	var spirit := p.spirit
	var hp := p.hp
	sim.advance(9.999999)
	check(not Statuses.snapshot(e,sim).has("镇脉"), "no early mark")
	sim.advance(.000001)
	check(Statuses.snapshot(e,sim).has("镇脉") and not Statuses.snapshot(p,sim).has("镇脉"), "mark opposing side on ready")
	sim.timeline.set_enabled("spell", false)
	check(not Statuses.snapshot(e,sim).has("镇脉"), "disabled")
	sim.timeline.set_enabled("spell", true)
	sim.drain_events()
	e.stamina = 1
	check(not sim.timeline.request("enemy_weapon"), "cannot pay base")
	check(Statuses.snapshot(e,sim).has("镇脉") and p.spirit==spirit and sim.t01.layers(e,"重伤")==0, "unfunded attempt retains mark")
	check(not sim.drain_events().any(func(x): return x.kind=="cast_tax_applied"), "no false ring")
	e.stamina = stamina
	sim.t01.forced_rolls.assign([1.0])
	check(sim.timeline.request("enemy_weapon"), "funded attempt")
	var events := sim.drain_events()
	var rings := events.filter(func(x): return x.kind=="cast_tax_applied")
	check(rings.size()==1 and rings[0].instance_id=="enemy_weapon" and rings[0].owner_id==e.id and rings[0].side==1, "one ring on affected instance")
	check(not Statuses.snapshot(e,sim).has("镇脉") and sim.t01.layers(e,"重伤")==3 and p.spirit==spirit-5, "interruption or paid miss consumes")
	check(p.hp==hp and e.stamina==(2 if stamina==2 else 0), "no partial payment or hit")
	check(events.any(func(x): return x.kind=="cast_interrupted")==(stamina==2), "only unaffordable surcharge interrupts")
	check(sim.timeline.remaining("spell")==10_000_000 and sim.timeline.remaining("enemy_weapon")==sim.timeline.full_cd("enemy_weapon"), "both timers restart")
	sim.advance(10)
	check(Statuses.snapshot(e,sim).has("镇脉"), "next charge after cooldown")

func check_auto_skip() -> void:
	var sim := battle(SPELL)
	var e: PartyMemberState = sim.state.teams[1][0]
	sim.advance(10)
	sim.drain_events()
	e.stamina = 1
	sim.timeline.set_mode("enemy_weapon", true)
	var attempts := sim.drain_events()
	check(attempts.any(func(x): return x.kind=="item_activation_failed" and x.reason=="insufficient_resources"), "ordinary auto failure")
	check(Statuses.snapshot(e,sim).has("镇脉") and not attempts.any(func(x): return x.kind=="cast_tax_applied"), "failed auto cycle retains mark")
	e.stamina = 3
	sim.advance(6)
	check(e.stamina==0 and not Statuses.snapshot(e,sim).has("镇脉"), "next payable cycle triggers")

func check_windup() -> void:
	var sim := battle(SPELL)
	var e: PartyMemberState = sim.state.teams[1][0]
	sim.advance(10)
	var at := sim.state.time_usec
	sim.settlement_interval_usec = 500_000
	# A non-round deadline exercises the gap between ordinary batches.
	sim.timeline.change_cd("enemy_weapon", 810_000, at)
	e.stamina = 1
	sim.timeline.set_mode("enemy_weapon", true)
	check(sim.timeline.tax_windups.is_empty(), "no wind-up on an unfunded attack")
	e.stamina = 3
	sim.timeline.wake(at)
	var cue: Dictionary = sim.timeline.tax_windups.get("spell", {})
	check(cue.get("at_usec")==at+410_000 and cue.get("due")==at+810_000 and cue.get("target_id")==e.id, "12 frames before real cooldown")
	sim.timeline.set_mode("enemy_weapon", false)
	check(sim.timeline.tax_windups.is_empty() and Statuses.snapshot(e,sim).has("镇脉"), "manual switch withdraws cue only")
	sim.timeline.set_mode("enemy_weapon", true)
	sim.timeline.set_enabled("spell", false)
	check(sim.timeline.tax_windups.is_empty(), "disable cancels cue")
	sim.timeline.set_enabled("spell", true)
	sim.drain_events()
	sim.clock.set_speed(2)
	sim.advance(.404999)
	check(e.stamina==3 and Statuses.snapshot(e,sim).has("镇脉"), "no charge before contact")
	sim.advance(.000001)
	var acts := sim.drain_events().filter(func(x): return x.kind=="item_activated" and x.item_id==SPELL)
	check(acts.size()==1 and acts[0].at_usec==at+810_000 and acts[0].target_id==e.id, "one impact at exact off-batch deadline")
	check(e.stamina==0 and sim.timeline.tax_windups.is_empty() and not Statuses.snapshot(e,sim).has("镇脉"), "actual payment closes wind-up")

func check_mixed(hp: int) -> void:
	var sim := battle(SPELL)
	var e: PartyMemberState = sim.state.teams[1][0]
	# Isolated mixed-cost fixture. Leave the live item and shared registry untouched.
	var item := ItemData.new(sim._definitions.enemy_weapon.raw_data)
	item.combat.hp_cost = 4
	item.spirit_cost = 3
	sim._definitions.enemy_weapon = item
	sim.advance(10)
	e.hp = hp
	e.stamina = 3
	e.spirit = 4.5
	check(sim.timeline.request("enemy_weapon"), "mixed original price affordable")
	if hp==6:
		check(e.hp==6 and e.stamina==3 and e.spirit==4.5, "one lethal surcharge cancels all three")
	else:
		check(e.hp==1 and e.stamina==0 and e.spirit==0, "all three taxed independently")

func check_spell() -> void:
	var sim := battle(SPELL)
	var e: PartyMemberState = sim.state.teams[1][0]
	add_spell(sim,e,"base.spell.fire_01","flame",Vector2i.ZERO)
	sim.advance(10)
	var fee: float = sim._definitions.flame.spirit_cost
	e.spirit = fee - 1
	check(not sim.timeline.request("flame") and Statuses.snapshot(e,sim).has("镇脉"), "unfunded spell keeps mark")
	e.spirit = fee * 1.5
	var st := e.stamina
	check(sim.timeline.request("flame") and e.spirit==0 and st==e.stamina, "spell pays only spirit at exact threshold")
	check(sim.drain_events().any(func(x): return x.kind=="cast_tax_applied" and x.instance_id=="flame"), "spell ring")

func check_hp(hp: int, choice: String, paid: int, layers: int) -> void:
	var sim := battle(SPELL, choice)
	var e: PartyMemberState = sim.state.teams[1][0]
	e.inventory.locked = false
	check(e.inventory.add_item("flask","base.map_item.expansion_lixuehu",Vector2i.ZERO), "hp-only item")
	sim.attach(e,1,"flask",false)
	sim.timeline.set_mode("flask",false)
	sim.advance(10)
	e.spirit -= 20
	var spirit := e.spirit
	var stamina := e.stamina
	e.hp = 4
	check(not sim.timeline.request("flask") and Statuses.snapshot(e,sim).has("镇脉"), "lethal base price preserves mark")
	e.hp = hp
	sim.drain_events()
	check(sim.timeline.request("flask"), "base price payable")
	check(e.hp==hp-paid and e.stamina==stamina and e.spirit==spirit+(10 if paid else 0), "hp fee / no lethal or partial payment "+choice)
	var charges := sim.drain_events().filter(func(x): return x.kind=="resource_cost" and x.has("hp_cost"))
	check(charges.size()==0 if paid==0 else charges.size()==1 and charges[0].hp_cost==paid, "hp charged exactly once")
	check(sim.t01.layers(e,"重伤")==layers and not Statuses.snapshot(e,sim).has("镇脉"), "hp consumes mark with correct injury")
