extends "res://tests/cultivation_combat_tests.gd"

const SPELL := "base.spell.earth_06"
const Statuses = preload("res://scripts/presentation/battle_special_status_view.gd")

func run() -> void:
	check(registry.load_base_content(), "registry " + str(registry.errors))
	if not registry.errors.is_empty(): finish(); return
	var catalog := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(),"assets loaded")
	if not catalog.error.is_empty(): finish(); return
	check_rotation()
	check_dodge()
	check_two_reserves()
	for choice: String in ["","崩击","震伤"]: check_blunt(choice)
	test_fatigue_damage()
	finish()

func check_rotation() -> void:
	var sim := battle(SPELL)
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	var initial := p.spirit
	sim.advance(9.999999)
	check(p.mountain_strike.is_empty() and p.spirit==initial,"no early reserve")
	sim.advance(.000001)
	check(Statuses.snapshot(p,sim).has("破岳") and p.spirit==initial-4 and sim.timeline.remaining("spell")==10_000_000,"store and restart")
	var stamina := p.stamina
	sim.t01.forced_rolls.assign([1.0])
	check(sim.timeline.request("weapon") and not p.mountain_strike.is_empty() and p.stamina==stamina-2,"miss retains buff but pays weapon")
	sim.advance(6)
	var hp := e.hp
	sim.t01.forced_rolls.assign([0.0,.99])
	check(sim.timeline.request("weapon") and p.mountain_strike.is_empty() and p.spirit==initial-4,"first hit spends only reserve")
	check(is_equal_approx(hp-e.hp,10.8),"normal sword gets guaranteed critical")
	check(not Statuses.snapshot(p,sim).has("破岳") and sim.timeline.remaining("spell")==4_000_000,"consumption keeps remaining CD")
	sim.advance(16)
	check(p.spirit==initial-8 and sim.timeline.remaining("spell")==0 and sim.state.item_runtime.spell.activation_count==2,"wait with one charge")
	sim.drain_events()
	sim.t01.forced_rolls.assign([0.0])
	check(sim.timeline.request("weapon") and not p.mountain_strike.is_empty() and p.spirit==initial-12,"immediate refill")
	var casts:=sim.drain_events().filter(func(x):return x.kind=="item_activated" and x.item_id==SPELL)
	check(casts.size()==1 and casts[0].at_usec==32_000_000 and sim.timeline.remaining("spell")==10_000_000,"one refill on hit tick")
	sim.advance(10)
	p.spirit=0
	hp=e.hp
	sim.t01.forced_rolls.assign([0.0,.99])
	check(sim.timeline.request("weapon") and p.mountain_strike.is_empty() and is_equal_approx(hp-e.hp,10.8),"paid strike works at zero spirit")
	p.spirit=4
	sim.timeline.wake(sim.state.time_usec)
	check(not p.mountain_strike.is_empty() and p.spirit==0,"pay on recovery")
	sim._finish("victory",sim.state.time_usec)
	check(p.mountain_strike.is_empty(),"reset on fight end")

func check_dodge() -> void:
	var sim := battle(SPELL)
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	add_spell(sim,e,"base.spell.wind_05","dodge",Vector2i.ZERO)
	sim.advance(10)
	sim.t01.forced_rolls.assign([0.0])
	check(sim.timeline.request("weapon") and sim.state.item_runtime.dodge.activation_count==1 and not p.mountain_strike.is_empty(),"successful dodge keeps strike")
	sim.advance(6)
	check(sim.timeline.request("weapon") and p.mountain_strike.is_empty(),"next landed hit consumes strike")

func check_two_reserves() -> void:
	var sim := battle(SPELL)
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	p.inventory.locked=false
	check(p.inventory.add_item("guard","base.spell.earth_05",Vector2i(1,0)),"equip both")
	sim.attach(p,0,"guard",false)
	add_spell(sim,e,"base.spell.earth_05","enemy_guard",Vector2i.ZERO)
	sim.advance(10)
	var icons := Statuses.snapshot(p,sim)
	check(icons.has("守岳") and icons.has("破岳"),"independent status slots")
	var hp := e.hp
	sim.t01.forced_rolls.assign([0.0,.99])
	check(sim.timeline.request("weapon") and is_equal_approx(hp-e.hp,7.2),"defender neutralizes the forced critical")
	check(e.mountain_guard.is_empty() and p.mountain_strike.is_empty() and not p.mountain_guard.is_empty(),"only relevant charges are spent")
	sim.t01.forced_rolls.assign([0.0,.99])
	check(sim.timeline.request("enemy_weapon") and p.mountain_guard.is_empty(),"own guard can still be used")

func check_blunt(choice:String) -> void:
	var sim := battle(SPELL,choice)
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	sim.advance(10)
	sim.t01.forced_rolls.assign([0.0])
	var item:=registry.get_item("base.map_item.qingshi_short_sword")
	var attack:={"value":100.0,"damage_type":"钝击"}
	var expected:=sim.t01.adjusted_damage(p,e,100.0,"钝击",item.element,sim.state.time_usec,{"damage_pct":.2},true,1.75 if choice=="崩击" else 1.5)
	var hit:=sim.t01.attack_item(p,e,item,attack,sim.state.time_usec,{"kind":"active"})
	check(hit.critical and is_equal_approx(hit.hp_loss,expected),"blunt "+choice+" "+str(hit.hp_loss)+" vs "+str(expected))
	check(sim.t01.layers(e,"重伤")==(3 if choice=="震伤" else 0),"injury "+choice)
