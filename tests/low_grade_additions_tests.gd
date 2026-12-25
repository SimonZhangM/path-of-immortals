extends "res://tests/equipment_revision_tests.gd"
const ADD := "base.map_item.addition_"
var source: Dictionary
var loadout: MapLoadoutState

func single(id: String, stage: int, with_armor := false) -> BattleSimulation:
	var player := actor()
	check(player.inventory.add_item("main",id,Vector2i.ZERO),"equip "+id)
	player.inventory._instances.main.units[0].enhancement_level=stage
	check(player.inventory.add_item("weapon","base.map_item.t01_0005",Vector2i(7,7)),"keep battle active")
	if with_armor: check(player.inventory.add_item("armor","base.map_item.t01_0055",Vector2i(5,5)),"armor capacity")
	var enemy:=actor()
	enemy.id="audit.enemy";enemy.definition.id=enemy.id
	enemy.definition.cultivation_layer = 5 # The source must be able to apply five toxin stacks.
	enemy.definition.food_modifiers={"evasion":1.0}
	var sim:=BattleSimulation.new([player],[enemy],registry)
	check(sim.start(),"single starts: "+sim.configuration_error)
	return sim

func trio(link: Dictionary, stage: int, separated := false) -> BattleSimulation:
	var player:=actor()
	player.definition.cultivation_layer = 10
	for index in 3:
		var id: String=["body","arm","leg"][index]
		var cell: Vector2i=[Vector2i(1,1),Vector2i(0,1),Vector2i(0,2)][index]
		if index==1 and separated: cell=Vector2i(5,5)
		check(player.inventory.add_item(id,link.members[index],cell),"equip trio "+id)
		player.inventory._instances[id].units[0].enhancement_level=stage if index==0 else (stage+index)%3
	var enemy:=actor();enemy.id="link.enemy";enemy.definition.id=enemy.id
	check(enemy.inventory.add_item("enemy.weapon","base.map_item.t01_0005",Vector2i.ZERO),"keep link fixture in battle")
	var sim:=BattleSimulation.new([player],[enemy],registry)
	check(sim.start() and sim.state.phase == GameState.Phase.BATTLE,"trio stays in battle: "+sim.configuration_error)
	return sim

func check_links() -> void:
	for link: Dictionary in source.links:
		for stage in 3:
			var sim:=trio(link,stage)
			var player: PartyMemberState=sim.state.teams[0][0]
			var body: ItemData=sim._definitions.body
			var bonus:=sim.t01.link_bonus(player)
			var spirit:=body.armor_type=="灵甲"
			check(bonus["barrier_capacity" if spirit else "capacity"]==link.reward.capacity,"confirmed capacity including mixed enhancements")
			player.armor=0;player.barrier=0;player.stamina=40
			var before_spirit:=player.spirit
			sim.t01.activate("body",0)
			check(is_equal_approx(player.barrier if spirit else player.armor,body.effects[0].value+link.reward.recovery),"actual linked protection")
			check(player.spirit==before_spirit-body.spirit_cost,"link pays no extra spirit")
			if link.lineage=="base.lineage.travel":
				check(player.stamina==43,"travel gives 3 stamina")
				player.armor=player.maximum("armor")
				sim.t01.activate("body",0)
				check(player.stamina==46,"travel still restores stamina at full armor")
			if link.lineage=="base.lineage.qingteng":
				check(sim.t01.layers(player,"生机")==1,"wood periodic status exactly once")
				player.armor=player.maximum("armor")
				sim.t01.activate("body",0)
				check(sim.t01.layers(player,"生机")==2,"wood status still works at full armor")
			if link.lineage=="base.lineage.chitong":
				check(sim.state.item_runtime.body.reactive_ready == 9_000_000,"reactive cooldown starts at nine seconds")
				sim.t01.on_attacked(player,8_999_999)
				check(sim.t01.layers(player,"附炎")==0,"reactive status waits initial cooldown")
				var fee_before:=player.spirit
				sim.t01.on_attacked(player,9_000_000)
				check(sim.t01.layers(player,"附炎")==4,"body 2+1 and arm 1, bonus only on body")
				sim.t01.on_attacked(player,9_000_000)
				check(sim.t01.layers(player,"附炎")==4 and player.spirit==fee_before,"no duplicate reactive bonus or fee")
			var excluded:=T01CombatRules.inventory_link_bonus(player.inventory,registry,"arm")
			check(excluded.capacity==0 and excluded.barrier_capacity==0 and excluded.periodic_status.is_empty() and excluded.reactive_status.is_empty(),"removal removes every reward")
			var arm: ItemData=registry.get_item(link.members[1])
			var raw:=arm.raw_data.duplicate(true)
			raw.quality="下品";raw.combat.quality="下品"
			registry._items[arm.id]=ItemData.new(raw)
			var mixed:=T01CombatRules.inventory_link_bonus(player.inventory,registry)
			check(mixed.capacity==0 and mixed.barrier_capacity==0 and mixed.recovery.is_empty() and mixed.barrier_recovery.is_empty() and mixed.stamina_recovery.is_empty() and mixed.periodic_status.is_empty() and mixed.reactive_status.is_empty(),"all new rewards reject cross quality")
			registry._items[arm.id]=arm
		var remote:=trio(link,0,true)
		var owner: PartyMemberState=remote.state.teams[0][0]
		check(remote.t01.link_bonus(owner).capacity==0 and remote.t01.link_bonus(owner).barrier_capacity==0,"all sets require adjacent parts")
		if link.lineage=="base.lineage.chitong":
			remote.t01.on_attacked(owner,9_000_000)
			check(remote.t01.layers(owner,"附炎")==3,"unlinked body 2 and arm 1 retain base effects")
		if link.lineage=="base.lineage.qingteng":
			remote.t01.activate("body",0)
			check(remote.t01.layers(owner,"生机")==0,"unlinked body grants no periodic status")

func check_resources() -> void:
	for stage in 3:
		for id: String in ["base.map_item.t01_0083","base.map_item.t01_0095"]:
			var armor:=id.ends_with("0095")
			var sim:=single(id,stage,armor)
			var player: PartyMemberState=sim.state.teams[0][0]
			if armor: player.armor=player.maximum("armor")
			var before:=player.spirit
			for i in 81: sim.advance(.1)
			check(player.spirit==before and sim.state.item_runtime.main.activation_count==0,"full recovery never spends spirit")
			check(sim.timeline.timers.main.cd<=0,"full recovery preserves readiness")
			if armor: player.armor-=1
			else: player.hp-=1
			player.spirit=0
			check(not sim._can_activate("main"),"recovery rejects insufficient spirit")
			player.spirit=before
			check(sim._can_activate("main"),"ready recovery accepts a deficit")
			sim.timeline.wake(sim.state.time_usec)
			check(player.spirit==before-2,"actual recovery pays once")
			check(player.armor==player.maximum("armor") if armor else player.hp==player.maximum("hp"),"recovery caps at full value")
		var sim:=single(ADD+"qingaiyaonang",stage)
		var player: PartyMemberState=sim.state.teams[0][0]
		var before:=player.stamina
		for i in 181: sim.advance(.1)
		# One dagger has its own cost; only the pouch activation count is relevant.
		check(sim.state.item_runtime.main.activation_count==0 and sim.timeline.timers.main.cd<=0,"no toxin keeps pouch ready")
		var enemy: PartyMemberState=sim.state.teams[1][0]
		check(sim.t01.apply_status(player,"毒蚀",5,enemy,sim.state.time_usec),"apply toxin fixture")
		player.stamina=0
		check(not sim._can_activate("main"),"pouch needs stamina")
		player.stamina=20
		var spirit_before:=player.spirit
		sim.t01.activate("main",sim.state.time_usec)
		check(sim.t01.layers(player,"毒蚀")==5-[1,2,3][stage],"pouch removes only approved layers")
		check(player.stamina==20-[2,3,4][stage] and player.spirit==spirit_before,"pouch stamina cost and no spirit")
		check(not player.inventory.get_instance("main").is_empty(),"pouch reusable")
		for code: String in ["yinquanhuxiu","yinquanhulv"]:
			sim=single(ADD+code,stage);player=sim.state.teams[0][0]
			player.barrier=sim.t01.barrier_capacity(player)
			before=player.spirit
			for i in 101: sim.advance(.1)
			check(player.spirit==before and sim.state.item_runtime.main.activation_count==0,"full spirit armor does not spend")
			player.barrier-=1
			check(sim._can_activate("main"),"spirit armor reuses readiness")
			sim.t01.activate("main",sim.state.time_usec)
			check(player.spirit==before and player.barrier==sim.t01.barrier_capacity(player),"free spirit armor and clamp")

func run() -> void:
	source = preload("res://tests/fixtures/test_inputs.gd").manifest("res://docs/sources/low-grade-additions-20261118.json", "items")
	if source.is_empty():
		quit(1)
		return
	create_timer(50).timeout.connect(func():quit(2))
	check(registry.load_base_content(),"base content")
	var loaded:=MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(),"catalog "+loaded.error)
	if not loaded.error.is_empty(): quit(1);return
	loadout=loaded.state;registry=loadout.registry
	for row: Dictionary in source.items:
		var id: String=ADD+row.code
		var item:=registry.get_item(id)
		check(item!=null and item.material_tags.size()==2,"registered with materials")
		check(ResourceLoader.load(item.icon_path) is Texture2D,"new artwork imports")
		check(not loadout.records[id].grant_on_start,"not automatically granted")
		var shop:=MapShop.new()
		check(shop.load_catalog("res://data/shops/qingshizhen_"+row.shop+".json",loadout).is_empty(),"shop valid")
		check(not shop.product(id).is_empty(),"included in shop pool")
		loadout.cultivation_rank_id="base.cultivation.mortal"
		check(shop.purchase_realm_allowed(loadout,id)==(row.use_realm==0),"mortal purchase gate")
		loadout.cultivation_rank_id="base.cultivation.qi_refining"
		check(shop.purchase_realm_allowed(loadout,id),"qi purchase allowed")
		for stage in 3:
			var version:=EquipmentEnhancement.item(item,stage)
			check(version.cooldown_usec==item.cooldown_usec-stage*500000,"three stage cooldown")
			check(version.stamina_cost==row.stamina[stage] and version.spirit_cost==row.spirit[stage],"three stage costs")
			if row.category=="armor":
				var protection: int = [4,5,6][stage] if row.code=="qingtengjia" else row.protection[stage]
				check(version.effects[0].value==protection,"three stage protection")
				check((version.barrier_capacity if row.armor_type=="灵甲" else version.armor_capacity)==row.capacity[stage],"three stage capacity")
			else: check(version.combat.equipment_rules.power==row.cleanse[stage],"three stage cleanse")
	var pearl:=registry.get_item("base.map_item.t01_0021")
	check(pearl.quality=="凡品" and pearl.combat.required_use_realm_order==1,"pearl reclassified")
	var mortal:=actor();mortal.set_cultivation_rank("base.cultivation.mortal")
	check(not mortal.can_use_item(pearl),"mortal cannot use pearl")
	check(EquipmentEnhancement.recipe(pearl.id).stages[0].fee==4 and EquipmentEnhancement.recipe(pearl.id).stages[1].fee==8,"pearl fanpin enhancement")
	var invalid:=registry.get_item(ADD+"qingtengjia").raw_data.duplicate(true)
	invalid.combat.link_reward.periodic_status={"生机":-1}
	check(not T01Definition.runtime_error(invalid).is_empty(),"invalid link numbers rejected before simulation")
	invalid.combat.link_reward.periodic_status={"未知":1}
	check(not T01Definition.runtime_error(invalid).is_empty(),"unknown link status rejected")
	check_links()
	check_resources()
	print("LOW GRADE ADDITIONS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
