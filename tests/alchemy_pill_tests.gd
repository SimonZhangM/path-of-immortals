extends "res://tests/status_onset_tests.gd"

func pill_battle(item_id: String) -> BattleSimulation:
	var p := actor("test.alchemy.player")
	var e := actor("test.alchemy.enemy")
	e.definition.battle_time_limit_seconds = 60
	check(p.inventory.add_item("test.pill",item_id,Vector2i(3,3)),"equip "+item_id)
	var sim := BattleSimulation.new([p],[e],registry)
	check(sim.start(),"start pill battle")
	if item_id=="base.map_item.jinsuidan": check(not sim.timeline.timers["test.pill"].auto,"initial rare pill timer is manual before test overrides")
	sim.timeline.set_all(p,false)
	sim.timeline.set_all(e,false)
	return sim

func run() -> void:
	check(registry.load_base_content(),"registry")
	var made := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(made.error.is_empty(),"formal pills register: "+made.error)
	var sim := pill_battle("base.map_item.qingshangdan")
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	var item := registry.get_item("base.map_item.qingshangdan")
	p.hp = 100
	check(not sim.t01.can_activate(p,item,0),"missing HP alone cannot use clear-injury pill")
	sim.t01.apply_status(p,"重伤",6,e,0)
	sim.advance(1)
	check(sim.t01.can_activate(p,item,0),"injured may use clear-injury pill")
	sim.t01.activate("test.pill",1_000_000)
	check(sim.t01.layers(p,"重伤")==2,"remove only up to four injury layers")
	check(p.hp>100 and p.hp<106,"remaining injury still reduces subsequent healing")
	check(p.inventory.get_instance("test.pill").is_empty(),"consumes one pill")
	var after := p.hp
	sim.t01.apply_status(p,"重伤",1,e,0)
	check(sim.t01.layers(p,"重伤")==3 and p.hp==after,"no injury immunity")
	sim = pill_battle("base.map_item.ningxidan")
	p = sim.state.teams[0][0]
	item = registry.get_item("base.map_item.ningxidan")
	p.spirit = p.maximum("spirit")*2.0/3.0+0.01
	check(not sim.t01.can_activate(p,item,0),"above exact two-thirds threshold blocked")
	p.spirit = p.maximum("spirit")*2.0/3.0
	check(sim.t01.can_activate(p,item,0),"equal two-thirds allowed")
	p.spirit = floorf(p.spirit)
	var spirit := p.spirit
	sim.t01.activate("test.pill",0)
	check(absf(p.spirit-spirit-12)<0.011,"instant spirit may exceed two-thirds: %s to %s" % [spirit,p.spirit])
	sim = pill_battle("base.map_item.jinsuidan")
	p = sim.state.teams[0][0]
	item = registry.get_item("base.map_item.jinsuidan")
	check(item.combat.default_manual and not sim.timeline.timers["test.pill"].auto,"rare pill defaults manual")
	check(not sim.t01.can_activate(p,item,0),"full resources do not consume")
	p.hp -= 30
	p.stamina -= 35
	var hp := p.hp
	var stamina := p.stamina
	check(sim.t01.can_activate(p,item,0),"missing resources allow rare pill")
	sim.t01.activate("test.pill",0)
	check(p.hp==hp+24 and p.stamina==stamina+30,"rare pill immediate dual recovery")
	var raw: Dictionary = item.raw_data.duplicate(true)
	raw.combat.requires_status="生机"
	check(not T01Definition.runtime_error(raw).is_empty(),"buff cannot be required cleanse target")
	check(not T01Definition.valid_effect({"trigger":"on_activate","effect":"cleanse_status","status":"重伤","value":0}),"zero cleanse rejected")
	print("ALCHEMY PILLS: %d checks, %d failures" % [checks,failures.size()])
	quit(1 if not failures.is_empty() else 0)
