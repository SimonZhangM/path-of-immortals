extends "res://tests/cultivation_combat_tests.gd"

const SPELL := "base.spell.earth_05"

func run() -> void:
	check(registry.load_base_content(), "registry " + str(registry.errors))
	if not registry.errors.is_empty(): finish(); return
	var catalog := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(),"assets loaded")
	if not catalog.error.is_empty(): finish(); return
	for choice: String in ["", "镇身", "蓄岳"]:
		check_rotation(choice)
	check_spell_contact()
	check_waiting_guard()
	finish()

func check_waiting_guard() -> void:
	var sim := battle(SPELL)
	var p: PartyMemberState = sim.state.teams[0][0]
	var enemy: PartyMemberState = sim.state.teams[1][0]
	sim.timeline.set_enabled("spell",false)
	sim.advance(8)
	check(p.mountain_guard.is_empty() and sim.state.item_runtime.spell.activation_count==0,"disabled guard waits")
	sim.timeline.set_enabled("spell",true)
	check(not p.mountain_guard.is_empty(),"enabled ready guard stores immediately")
	sim.advance(8)
	p.spirit=0
	var hp := p.hp
	sim.t01.forced_rolls.assign([0.0,.99])
	var src := {"kind":"active","components":[
		{"base":10.0,"main":true,"element":"base.element.none","type":"斩击"},
		{"base":10.0,"main":false,"element":"base.element.none","type":"穿刺"}]}
	sim.t01.attack_item(enemy,p,registry.get_item("base.map_item.qingshi_short_sword"),{"damage_type":"斩击","value":10.0},sim.state.time_usec,src)
	check(is_equal_approx(hp-p.hp,19.0),"one stored guard covers both direct components")
	check(p.mountain_guard.is_empty() and sim.timeline.remaining("spell")==0,"no free refill after a prepaid hit")
	p.spirit=3
	sim.timeline.wake(sim.state.time_usec)
	check(not p.mountain_guard.is_empty() and sim.timeline.remaining("spell")==8_000_000,"refill when waiting payment becomes available")
	p.reset_resources()
	check(p.mountain_guard.is_empty(),"resource reset removes reserve")

func check_rotation(choice: String) -> void:
	var sim := battle(SPELL,choice)
	var p: PartyMemberState = sim.state.teams[0][0]
	var initial := p.spirit
	sim.advance(7.999999)
	check(p.mountain_guard.is_empty() and p.spirit == initial,"no guard before CD")
	sim.advance(.000001)
	check(not p.mountain_guard.is_empty() and p.spirit == initial-3 and sim.timeline.remaining("spell")==8_000_000,"guard and new CD on first payment")
	sim.t01.apply_status(p,"坚韧",10,p,8_000_000)
	sim.t01.forced_rolls.assign([0.0,.01])
	check(sim.timeline.request("enemy_weapon"),"critical fixture")
	check(sim.t01.layers(p,"坚韧") == (14 if choice=="蓄岳" else 10),"bypass tenacity and grant only after impact")
	check(is_equal_approx(p.maximum("hp")-p.hp,7.2),"crit becomes ordinary "+choice+" "+str(p.maximum("hp")-p.hp))
	check(p.mountain_guard.is_empty() and p.spirit == initial-3,"early consumption does not double charge")
	sim.advance(7.999999)
	check(p.mountain_guard.is_empty(),"no early reload")
	sim.advance(.000001)
	check(not p.mountain_guard.is_empty() and p.spirit==initial-6,"reload at next CD")
	sim.advance(10)
	check(p.spirit==initial-6 and sim.timeline.remaining("spell")==0 and sim.state.item_runtime.spell.activation_count==2,"one reserve and one waiting cast")
	sim.drain_events()
	var hp := p.hp
	var layers := sim.t01.layers(p,"坚韧")
	sim.t01.forced_rolls.assign([0.0,.99])
	check(sim.timeline.request("enemy_weapon"),"ordinary fixture")
	check(is_equal_approx(hp-p.hp,4.8 if choice=="镇身" else 6.0),"ordinary reduction "+choice+" "+str(hp-p.hp))
	check(sim.t01.layers(p,"坚韧")==layers+(4 if choice=="蓄岳" else 0),"tenacity on spent charge")
	check(not p.mountain_guard.is_empty() and p.spirit==initial-9 and sim.timeline.remaining("spell")==8_000_000,"waiting guard immediately reloads")
	var casts := sim.drain_events().filter(func(event): return event.kind=="item_activated" and event.item_id==SPELL)
	check(casts.size()==1 and casts[0].at_usec==26_000_000,"one same-tick presentation")

func check_spell_contact() -> void:
	var sim := battle(SPELL)
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	add_spell(sim,e,"base.spell.fire_01","enemy_spell",Vector2i.ZERO)
	sim.advance(8)
	sim.t01.forced_rolls.assign([1.0])
	check(sim.timeline.request("enemy_weapon") and not p.mountain_guard.is_empty(),"miss preserves guard")
	for kind in ["derived","periodic"]:
		sim.t01.damage(e,p,2.0,"法术型","base.element.fire",8_000_000,{"kind":kind},false,{"special":false})
		check(not p.mountain_guard.is_empty(),kind+" leaves guard intact")
	var hp := p.hp
	p.spirit=0
	sim.t01.forced_rolls.assign([0.0])
	check(sim.timeline.request("enemy_spell"),"launch direct spell")
	sim.advance(.399999)
	check(not p.mountain_guard.is_empty() and p.hp==hp,"projectile does not spend guard early")
	sim.advance(.000001)
	# No armor adds 20 percentage points to spell damage. Guard subtracts 20 on the same base.
	check(p.mountain_guard.is_empty() and is_equal_approx(hp-p.hp,12.0),"direct spell spends guard even at zero spirit "+str(hp-p.hp))
	sim.advance(7.6)
	check(p.mountain_guard.is_empty() and sim.timeline.remaining("spell")==0,"wait for payment")
	p.spirit=3
	sim.timeline.wake(sim.state.time_usec)
	check(not p.mountain_guard.is_empty() and p.spirit==0,"resource recovery charges exactly once")
	sim._finish("victory",sim.state.time_usec)
	check(p.mountain_guard.is_empty(),"combat end clears guard")
