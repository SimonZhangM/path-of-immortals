extends "res://tests/equipment_expansion_tests.gd"

const MIRROR := "base.map_item.t01_0094"
const JADE := PREFIX+"xubobi"

func fixture(item_id: String, stage: int, duplicate := false) -> BattleSimulation:
	var p := actor()
	if duplicate: check(p.inventory.add_item("weak",item_id,Vector2i.ZERO),"lower grade copy")
	check(p.inventory.add_item("main",item_id,Vector2i.RIGHT),"equip "+item_id)
	p.inventory._instances["main"].units[0].enhancement_level=stage
	var enemy := actor()
	enemy.id="test.enemy"
	enemy.definition.id=enemy.id
	var sim := BattleSimulation.new([p],[enemy],registry)
	sim.time_limit_usec=60_000_000
	check(sim.start(),"battle starts")
	return sim

func hit(sim: BattleSimulation, amount: float, kind := "active") -> float:
	var p: PartyMemberState=sim.state.teams[0][0]
	var enemy: PartyMemberState=sim.state.teams[1][0]
	return sim.t01.damage(enemy,p,amount,"穿刺","base.element.none",sim.state.time_usec,
		{"kind":kind,"adjusted":true},kind=="active",{}).hp_loss

func test_mirror_assist() -> void:
	for amount in [10,11]:
		var sim := fixture(MIRROR,0)
		var e: PartyMemberState = sim.state.teams[1][0]
		var p: PartyMemberState = sim.state.teams[0][0]
		p.armor_type_sources = {"test":"轻甲"}
		p.hp = p.maximum("hp")/2.0+4
		p.armor = 0
		for ready in [true,false]:
			var result := sim.t01.damage(e,p,amount,"法术型","base.element.none",0,{"replay_flat_support":{"value":3}},true,{})
			var events := sim.drain_events()
			var support := events.filter(func(ev): return ev.kind=="replay_support" and ev.label=="攻击强化")
			var assists := events.filter(func(ev): return ev.kind=="replay_assist" and ev.metric=="damage_assist")
			check(result.hp_loss==(amount-10 if ready else amount),"mirror actual HP loss")
			check(support.size()==1 and support[0].quantified!=ready,"support participation survives mirror")
			if ready: check(assists.is_empty(),"no invented assist after threshold absorption")
			else: check(assists.size()==1 and assists[0].value==3,"spent mirror permits exact assist")

	# With 20% reduction the target takes 8. Without it the mirror would
	# trigger at a margin of 9, but not at a margin of 20.
	for margin in [9,20]:
		var sim := fixture(MIRROR,0)
		var p: PartyMemberState = sim.state.teams[0][0]
		p.hp = p.maximum("hp")/2.0+margin
		p.armor = 0
		p.armor_type_sources = {"test":"轻甲"}
		p.temporary_effects.ward = {"element":"base.element.fire","until":100,"reduction":.2}
		var result := sim.t01.damage(sim.state.teams[1][0],p,10,"法术型","base.element.fire",0,{"kind":"active"},true,{})
		var assists := sim.drain_events().filter(func(ev): return ev.kind=="replay_assist")
		check(result.hp_loss==8 and sim.state.item_runtime.main.activation_count==0,"unspent mirror")
		check(assists.is_empty() if margin==9 else assists.size()==1 and assists[0].value==2,"check threshold without the reduction")

func test_followup_recharge() -> void:
	for barrier in [1.0,3.0]:
		var sim := fixture(JADE,0)
		var e: PartyMemberState = sim.state.teams[1][0]
		var p: PartyMemberState = sim.state.teams[0][0]
		advance(sim,12.1)
		p.barrier = barrier
		var sword := registry.get_item("base.map_item.qingshi_short_sword")
		sim.t01.apply_status(p,"失衡",1,e,sim.state.time_usec)
		sim.t01.forced_rolls.assign([0.0,.99,0.0,0.0])
		sim.t01.attack_item(e,p,sword,sword.effects[0],sim.state.time_usec,{"kind":"active","item_id":sword.id})
		check(p.barrier==6 and sim.state.item_runtime.main.activation_count==2,"recharge once after first hit or chase breaks barrier")

func test_replacement_clock() -> void:
	for item in [MIRROR, JADE]:
		for change in ["freeze", "disable", "disrupt", "advance", "delay"]:
			var sim := fixture(item, 0)
			var p: PartyMemberState = sim.state.teams[0][0]
			p.hp = 200
			if item == MIRROR: check(hit(sim, 5) == 0, "mirror spent")
			else: sim.cultivation.spend_barrier(p, p.barrier)
			sim.advance(1.0, true)
			match change:
				"advance", "delay":
					check(sim.timeline.change_cd("main", -2_000_000 if change == "advance" else 2_000_000, 1_000_000), "change cooldown")
				_:
					var disabled: bool = change == "disable"
					check(sim.timeline.apply_control(p, change, "items" if disabled else "all",
						3_000_000 if disabled else 4_000_000, "test", 1_000_000), "control for replacement")
			sim.advance(4.0, true)
			var remaining := sim.timeline.remaining("main")
			sim.detach("main")
			p.inventory.take("main")
			check(p.inventory.add_item("new", item, Vector2i.ZERO), "equip other unit")
			sim.attach(p, 0, "new", true)
			check(sim.timeline.remaining("new", true) == 3_000_000, "new unit enters normally")
			check(sim.timeline.remaining("new") + 3_000_000 == remaining, "shared remaining time " + change)
			sim.advance(remaining / 1e6 - 0.01, true)
			if item == MIRROR: check(hit(sim, 1) == 1, "no early protection " + change)
			else: check(p.barrier == 0, "no early recharge " + change)
			sim.advance(0.01, true)
			if item == MIRROR: check(hit(sim, 1) == 0, "recharged on deadline " + change)
			else: check(p.barrier == 6, "released on deadline " + change)

func run() -> void:
	check(registry.load_base_content(),"registry")
	var loaded := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(),"catalog "+loaded.error)
	if not loaded.error.is_empty(): quit(1);return
	registry=loaded.state.registry
	test_replacement_clock()
	test_mirror_assist()
	test_followup_recharge()
	var model := preload("res://scripts/map/map_enhancement_model.gd").new()
	for level in 3:
		var sim := fixture(MIRROR,level,true)
		var p: PartyMemberState=sim.state.teams[0][0]
		var power := 10+4*level
		check(p.maximum("armor")==5+2*level,"only highest armor capacity")
		loaded.state.inventory = p.inventory
		check(loaded.state.buff_bonus_totals().armor == p.maximum("armor"),"sidebar uses the strongest mirror only")
		check(model.cooldown_at(loaded.state.records[MIRROR],level)==10-level,"mirror preview")
		p.hp=p.maximum("hp")/2.0+7
		p.armor=3
		check(hit(sim,8)==5,"threshold is checked after armor")
		check(hit(sim,2,"dot")==2,"periodic damage ignores charge")
		check(hit(sim,3)==0 and hit(sim,4)==4,"one hit spends all stored protection")
		advance(sim,9.9-level)
		check(hit(sim,1)==1,"cannot use early")
		advance(sim,0.1)
		check(hit(sim,power+2)==2,"exact cooldown and absorption")
		sim=fixture(JADE,level,true)
		p=sim.state.teams[0][0]
		var shield := 6+level*2
		loaded.state.inventory = p.inventory
		check(loaded.state.buff_bonus_totals().shield == 10+4*level,"sidebar includes the strongest jade, excluding base and refill")
		check(model.cooldown_at(loaded.state.records[JADE],level)==12-2*level,"jade preview")
		check(p.barrier==shield and T01CombatRules.barrier_capacity(p)==30+4*level,"one opening grant and highest capacity")
		sim.cultivation.spend_barrier(p,shield)
		advance(sim,11.9-2*level)
		check(p.barrier==0,"no premature shield")
		advance(sim,0.1)
		check(p.barrier==shield,"restore when ready and empty")
		advance(sim,12-2*level)
		check(p.barrier==shield and sim.state.item_runtime.main.activation_count+sim.state.item_runtime.weak.activation_count==2,"hold while nonempty")
		var weapon := registry.get_item("base.map_item.t01_0005")
		sim.t01.forced_rolls=[0.0,0.9]
		var attack := sim.t01.attack_item(sim.state.teams[1][0],p,weapon,{"value":40,"damage_type":"穿刺"},
			sim.state.time_usec,{"kind":"active","item_id":weapon.id})
		check(attack.hp_loss>0 and is_equal_approx(attack.effective-attack.hp_loss,shield),"new barrier cannot absorb the breaking hit")
		check(p.barrier==shield and sim.state.item_runtime.main.activation_count+sim.state.item_runtime.weak.activation_count==3,"release held shield")
	var battle_sim := fixture(MIRROR,0)
	var target: PartyMemberState=battle_sim.state.teams[0][0]
	target.hp=target.maximum("hp")/2.0+8
	var parts := []
	for value in [6,8]:
		parts.append({"value":value,"type":"穿刺","element":"base.element.water" if value==6 else "base.element.none","source":{"kind":"active","adjusted":true}})
	var losses := battle_sim.t01.settle_components(battle_sim.state.teams[1][0],target,parts,{"special":false,"allowance":0},0,true)
	check(losses.hp_loss==4 and battle_sim.state.item_runtime.main.activation_count==1,"one budget across mixed components")
	battle_sim.detach("main")
	target.inventory.take("main")
	check(target.inventory.add_item("swap",MIRROR,Vector2i.ZERO),"replace mirror")
	battle_sim.attach(target,0,"swap",true)
	advance(battle_sim,4)
	target.hp=20
	check(hit(battle_sim,2)==2,"replacement cannot refresh charge")
	advance(battle_sim,6)
	target.hp=3
	check(hit(battle_sim,15)==3 and target.hp==0,"absorption precedes lethal clamp")
	var rested := fixture(MIRROR,2)
	var actor_with_mirror: PartyMemberState=rested.state.teams[0][0]
	actor_with_mirror.hp=35
	advance(rested,25)
	check(hit(rested,1)==0 and hit(rested,3)==3,"long wait cannot bank a second charge or carry unused absorption")
	var practice := battle("tiaoyuanchi",2,true)
	check(practice.start(),"training starts")
	var trainee: PartyMemberState=practice.state.teams[0][0]
	practice.detach("test.keep")
	trainee.inventory.take("test.keep")
	check(trainee.inventory.add_item("practice.weapon","base.map_item.t01_0005",Vector2i.RIGHT),"right neighbor")
	practice.attach(trainee,0,"practice.weapon",false)
	var cost := practice.t01.costs(trainee,practice._definitions["practice.weapon"],0)
	check(practice.equipment.training_extra("practice.weapon",cost,0)==Vector2(3,0),"ruler pays 3 extra at second upgrade")
	trainee.stamina=cost.x
	check(practice.equipment.training_extra("practice.weapon",cost,0)==Vector2.ZERO,"no surcharge when only base cost is available")
	print("ARTIFACT RESERVES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
