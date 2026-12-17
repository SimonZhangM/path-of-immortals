extends "res://tests/cultivation_combat_tests.gd"

const SPELL := "base.spell.earth_08"
const Statuses = preload("res://scripts/presentation/battle_special_status_view.gd")

func run() -> void:
	check(registry.load_base_content(), "registry " + str(registry.errors))
	if not registry.errors.is_empty(): finish(); return
	var catalog := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(), "load assets")
	if not catalog.error.is_empty(): finish(); return
	for sample in [["", 18.4, 38.4, 0], ["", 65, 70, 0], ["借力", 18.4, 47.6, 0], ["借力", 65, 95, 0], ["镇敌", 9.9, 29.9, 0], ["镇敌", 10, 30, 1], ["镇敌", 29.9, 49.9, 2], ["镇敌", 80, 70, 5]]:
		check_counter(sample[0],sample[1],sample[2],sample[3])
	check_counter("镇敌",32,52,0,true)
	check_gates()
	check_mixed_attack()
	check_thunder()
	finish()

func check_mixed_attack() -> void:
	var sim := battle()
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	add_spell(sim,e,SPELL,"enemy_spell",Vector2i.ZERO)
	sim.advance(10)
	e.armor=80
	p.weapon_enchantment={"ratio":.5}
	sim.t01.forced_rolls.assign([.15,.15,.15])
	sim.drain_events()
	check(sim.timeline.request("weapon"), "attack from the left")
	var events := sim.drain_events()
	var parts := events.filter(func(ev): return ev.kind=="damage" and ev.armor_absorbed>0)
	var launches := events.filter(func(ev): return ev.kind=="spell_launch" and ev.side==1)
	var pending := sim.queue._heap.filter(func(ev): return ev.kind=="spell_arrival")
	check(parts.size()==2 and launches.size()==1, "one counter for physical and enchanted damage")
	check(pending.size()==1 and is_equal_approx(pending[0].payload.source.spell.damage,20+80-e.armor), "combined armor loss")

func check_counter(choice: String, loss: float, damage: float, layers: int, miss := false) -> void:
	var sim := battle(SPELL,choice)
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	var art := sim.cultivation
	var spirit := p.spirit
	var hp := e.hp
	var tag := "%s / %s / %s" % [choice,loss,miss]
	art.armor_counter(p,e,loss-1,0)
	check(p.stored_armor_loss == minf(50,sim.t01.q(loss-1)) and p.spirit == spirit, "charge "+tag)
	sim.advance(10)
	check(Statuses.snapshot(p,sim).has("蓄震") and art.pending_impacts==0, "ready waits "+tag)
	sim.drain_events()
	art.armor_counter(p,e,1,sim.state.time_usec)
	check(not Statuses.snapshot(p,sim).has("蓄震") and p.spirit==spirit-6, "clear and pay "+tag)
	check(art.pending_impacts==1 and sim.timeline.remaining("spell")==10000000, "one cast "+tag)
	var pending := sim.queue._heap.filter(func(ev): return ev.kind=="spell_arrival")
	check(pending.size()==1 and is_equal_approx(pending[0].payload.source.spell.damage,damage), "frozen damage "+tag)
	art.armor_counter(p,e,3.5,sim.state.time_usec)
	sim.t01.forced_rolls.assign([1.0 if miss else 0.0])
	sim.advance(.599999,true)
	check(e.hp==hp and sim.t01.layers(e,"疲惫")==0 and sim.t01.layers(e,"重伤")==0, "no early contact "+tag)
	sim.advance(.000001,true)
	check(art.pending_impacts==0 and p.stored_armor_loss==3.5, "next charge survives "+tag)
	check((e.hp==hp)==miss and sim.t01.layers(e,"疲惫")==layers and sim.t01.layers(e,"重伤")==layers, "hit/status "+tag+" got "+str([e.hp,sim.t01.layers(e,"疲惫"),sim.t01.layers(e,"重伤")]))
	var events := sim.drain_events()
	check(events.filter(func(ev): return ev.kind=="spell_launch").size()==1, "launch "+tag)
	check(events.filter(func(ev): return ev.kind=="spell_impact").size()==(0 if miss else 1), "impact "+tag)

func check_gates() -> void:
	var sim := battle(SPELL)
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	sim.timeline.set_enabled("spell",false)
	sim.cultivation.armor_counter(p,e,10,0)
	check(p.stored_armor_loss==0,"disabled")
	sim.timeline.set_enabled("spell",true)
	sim.advance(10)
	p.spirit=5
	p.armor=4
	sim.t01.forced_rolls.assign([.15,.15,.15,.15])
	check(sim.timeline.request("enemy_weapon"),"enemy hit")
	check(p.stored_armor_loss==4 and p.spirit==5 and sim.cultivation.pending_impacts==0,"unpaid retains actual loss")
	p.spirit=12
	sim.advance(5.5)
	check(sim.timeline.request("enemy_weapon"),"unarmored hit")
	check(p.stored_armor_loss==4 and p.spirit==12 and sim.cultivation.pending_impacts==0,"no armor loss cannot trigger")
	sim.advance(5.5)
	p.armor=1
	p.hp=1
	check(sim.timeline.request("enemy_weapon"),"lethal hit")
	check(p.hp==0 and sim.cultivation.pending_impacts==0,"dead defender cannot counter")

func check_thunder() -> void:
	var sim := battle("base.spell.thunder_07","连锁")
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	sim.advance(10)
	var spell := sim.cultivation.trigger("spell",sim.state.time_usec)
	sim.cultivation.counter_attack(p,e,spell.damage,"thunder",spell,sim.state.time_usec)
	var pending := sim.queue._heap.filter(func(ev): return ev.kind=="spell_arrival")
	check(pending.size()==1 and pending[0].payload.source.spell.damage==24, "雷返式 damage")
	sim.t01.forced_rolls.assign([0.0])
	sim.advance(.4)
	check(sim.cultivation.pending_impacts==0 and sim.t01.layers(e,"连环")==4, "雷返式 timing and status")
