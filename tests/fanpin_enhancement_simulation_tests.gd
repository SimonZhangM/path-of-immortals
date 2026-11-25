extends "res://tests/equipment_expansion_tests.gd"

func configured(id: String, stage: int) -> BattleSimulation:
	var player := actor()
	check(player.inventory.add_item("verified.main",id,Vector2i.ZERO),"equip requested item")
	player.inventory._instances["verified.main"].units[0].enhancement_level=stage
	if id!="base.map_item.t01_0028":
		check(player.inventory.add_item("verified.keep","base.map_item.t01_0005",Vector2i(7,7)),"equip independent keep-alive weapon")
	var enemy := actor()
	enemy.id="verified.enemy"
	enemy.definition.id=enemy.id
	enemy.definition.max_hp=10000
	enemy.hp=10000
	return BattleSimulation.new([player],[enemy],registry)

func run() -> void:
	check(registry.load_base_content(),"production registry")
	var made := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(made.error.is_empty(),"actual recipes load")
	if not made.error.is_empty(): quit(1);return
	loadout=made.state
	registry=loadout.registry
	for stage in 3:
		var sim := configured("base.map_item.t01_0028",stage)
		check(sim.start(),"iron sword starts")
		var starting_hp: float=sim.state.teams[1][0].hp
		sim.t01.forced_rolls.assign([0.0,0.99,0.99])
		advance(sim,[5.5,5.3,5.0][stage]+.1)
		check(sim._definitions["verified.main"].effects[0].value==[9,11,13][stage],"iron sword base damage 9/11/13")
		check(is_equal_approx(starting_hp-sim.state.teams[1][0].hp,[10.8,13.2,15.6][stage]),"iron sword damage follows existing 120% slash-versus-unarmored rule")
		sim=configured("base.map_item.t01_0059",stage)
		check(sim.start(),"spirit robe starts")
		var owner: PartyMemberState=sim.state.teams[0][0]
		check(owner.barrier==0 and owner.armor==0,"capacity grants no free current protection")
		advance(sim,[9.0,8.8,8.5][stage]+.1)
		check(owner.barrier==[3,4,5][stage] and owner.armor==0,"spirit robe actually provides ordinary barrier")
		sim=configured("base.map_item.t01_0088",stage)
		check(sim.start(),"wood bell starts")
		owner=sim.state.teams[0][0]
		advance(sim,[4.0,3.8,3.5][stage]+.1)
		check(sim.t01.layers(owner,"生机")==[3,4,5][stage],"wood bell applies authored layers before first status tick")
		sim=configured("base.map_item.t01_0098",stage)
		check(sim.start(),"dispel tool starts")
		advance(sim,[10.5,10.0,9.5][stage]+.1)
		check(sim.t01.layers(sim.state.teams[1][0],"驱散")==[2,3,4][stage],"dispel applies authored layers")
	print("FANPIN_SIMULATION checks=",checks," failures=",failures)
	quit(1 if failures else 0)
