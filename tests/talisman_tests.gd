extends "res://tests/equipment_revision_tests.gd"
## Isolated end-to-end content, placement, battle commands and resource checks.
const TAL := "base.map_item.talisman_"
const CODES := ["zhenweifu","huxingfu","bifengfu","qingshenfu","jielingfu"]
const SpecialStatuses = preload("res://scripts/presentation/battle_special_status_view.gd")
var loadout: MapLoadoutState

func equip(member: PartyMemberState, code: String, id: String, cell: Vector2i, count := 1) -> void:
	check(member.inventory.add_item(id,TAL+code,cell),"equip talisman "+id)
	for i in range(1,count):
		var unit: Dictionary=member.inventory._instances[id].units[0].duplicate(true)
		unit.id=id+".unit."+str(i)
		member.inventory._instances[id].units.append(unit)

func fixture(codes: Array, realm := "base.cultivation.qi_refining", count := 1) -> BattleSimulation:
	var owner:=actor();owner.set_cultivation_rank(realm)
	# Use enough status capacity to exercise ten-layer effects on both sides.
	owner.definition.cultivation_layer = 10
	for i in codes.size(): equip(owner,codes[i],"t"+str(i),Vector2i(i,0),count)
	check(owner.inventory.add_item("keep","base.map_item.t01_0005",Vector2i(7,7)),"fixture weapon")
	var enemy:=actor();enemy.id="tal.enemy";enemy.definition.id=enemy.id
	enemy.definition.cultivation_layer = 10
	var sim:=BattleSimulation.new([owner],[enemy],registry)
	for id: String in sim.timeline.timers: sim.timeline.set_mode(id,false)
	check(sim.start(),"battle starts "+sim.configuration_error)
	return sim

func step(sim: BattleSimulation, seconds: float) -> void:
	for i in roundi(seconds*10): sim.advance(.1)

func check_content() -> void:
	for path in ["qingshizhen_sect","qinglanzong_sect"]:
		var shop:=MapShop.new()
		var error:=shop.load_catalog("res://data/shops/"+path+".json",loadout)
		check(error.is_empty(),"shop loads: "+error)
		for code in CODES:
			var id: String=TAL+code
			var item:=registry.get_item(id)
			check(item!=null and item.category=="talisman" and item.quality=="良品" and item.grid_size==Vector2i.ONE,"content identity")
			check(item.cooldown_usec==0 and item.stamina_cost==0 and item.spirit_cost==2 and item.uses_per_unit==1,"content timing/cost")
			check(not loadout.records[id].grant_on_start and item.material_tags.size()==2,"no free grant; materials")
			check(shop.buy_unit_price(id)==15,"base10 buys15")
			check(shop.pricing.sell_unit_price(id)==5,"base10 sells5")
			loadout.cultivation_rank_id="base.cultivation.mortal"
			check(not shop.purchase_realm_allowed(loadout,id),"mortal cannot buy")
			loadout.cultivation_rank_id="base.cultivation.qi_refining"
			check(shop.purchase_realm_allowed(loadout,id),"qi can buy")
			check(ItemTooltip.effect_text(item).contains("持续型") and not ItemTooltip.effect_text(item).contains("60秒使用间隔"),"tooltip and cooldown last")
		check(not shop.product(PREFIX+"luojinzhan").is_empty(),"lamp now sold")
	var raw:=registry.get_item(TAL+"bifengfu").raw_data.duplicate(true)
	raw.effects[0].charges=0
	check(not T01Definition.runtime_error(raw).is_empty(),"invalid charges rejected")
	var raw_dur:=registry.get_item(TAL+"bifengfu").raw_data.duplicate(true)
	raw_dur.effects[0].duration=0
	check(not T01Definition.runtime_error(raw_dur).is_empty(),"invalid duration rejected")
	var mortal:=actor();mortal.set_cultivation_rank("base.cultivation.mortal")
	check(not mortal.can_use_item(registry.get_item(TAL+"bifengfu")),"mortal cannot equip/use")

func check_commands() -> void:
	for realm in ["base.cultivation.qi_refining","base.cultivation.foundation"]:
		var sim:=fixture(["bifengfu","huxingfu","chiyanfu","jingtingfu"],realm,2)
		var p: PartyMemberState=sim.state.teams[0][0]
		var spirit:=p.spirit
		check(sim.timeline.request("t0") and p.spirit==spirit-2,"one-time sustained payment")
		check(not sim.timeline.request("t1"),"one sustained slot at all current realms")
		check(sim.timeline.request("t2"),"sustained allows instant")
		check(not sim.timeline.request("t3"),"different instant shares two seconds")
		check(sim.timeline.remaining_at("t3",0)==2_000_000,"shared timer projection")
		check(sim.activation_progress("t3")==0,"instant ring starts empty")
		sim.clock.paused=true;step(sim,2)
		check(sim.state.time_usec==0,"pause freezes shared timer")
		sim.clock.paused=false;step(sim,1.9)
		check(not sim.timeline.request("t3"),"not ready before2")
		step(sim,.1);check(sim.timeline.request("t3"),"ready exactly2")
		check(sim.talismans.block(p,sim.state.time_usec) and not sim.timeline.request("t1"),"one charge still occupies slot")
		check(sim.talismans.block(p,sim.state.time_usec) and sim.timeline.request("t1"),"exhausted sustained allows immediate replacement")
		sim._finish("victory",sim.state.time_usec)
		check(p.temporary_effects.is_empty(),"battle end clears sustained")
	var sim:=fixture([])
	var p: PartyMemberState=sim.state.teams[0][0]
	equip(p,"jielingfu","inserted",Vector2i.ZERO,2)
	sim.attach(p,0,"inserted",true)
	check(sim.timeline.remaining_at("inserted",0,true)==0 and sim._entry_deadline("inserted")==0,"all insertion clocks zero")
	check(sim.timeline.request("inserted"),"inserted talisman usable immediately")
	check(sim.timeline.timers.inserted.cd==0,"next paper has no item cooldown")

func buff(sim: BattleSimulation, member: PartyMemberState, code: String) -> void:
	var item:=registry.get_item(TAL+code)
	sim.talismans.activate(member,item,item.effects[0],sim.state.time_usec,{})

func check_damage_and_cost() -> void:
	var sim:=fixture([])
	var p: PartyMemberState=sim.state.teams[0][0]
	var e: PartyMemberState=sim.state.teams[1][0]
	e.definition.innate_armor_type="轻甲"
	e.armor_type_sources.clear()
	buff(sim,p,"zhenweifu");buff(sim,e,"huxingfu")
	check(sim.t01.adjusted_damage(p,e,100,"法术型","base.element.none",0,{"kind":"active","damage_pct":.2},true)==120,"same-base additive20+20-20")
	e.temporary_effects.clear()
	check(sim.t01.adjusted_damage(p,e,100,"法术型","base.element.none",0,{"kind":"active"},true)==120,"direct bonus")
	for kind in ["dot","reflection"]:
		check(sim.t01.adjusted_damage(p,e,100,"法术型","base.element.none",0,{"kind":kind},false)==100,"exclude "+kind)
	p.temporary_effects.clear();buff(sim,p,"qingshenfu");buff(sim,p,"jielingfu")
	var raw:=registry.get_item("base.map_item.t01_0005").raw_data.duplicate(true)
	for fee in [4.0,2.0,1.0,0.0]:
		raw.stamina_cost=fee;raw.spirit_cost=fee
		var item:=ItemData.new(raw)
		check(sim.t01.costs(p,item,0)==Vector2.ONE*sim.t01.resource_q(p,fee*.75),"discount then precision "+str(fee))
		p.stamina=fee*.75+.0001;p.spirit=fee*.75+.0001
		if fee!=1: check(sim.t01.can_activate(p,item,0),"can pay only discounted fee")
	raw.stamina_cost=1;raw.spirit_cost=1
	check(sim.t01.costs(p,ItemData.new(raw),0,.5)==Vector2(.4,.4),"combined half-fee then25 quantizes once")
	check(sim.t01.costs(p,ItemData.new(raw),0,1,Vector2.ONE)==Vector2(1.5,1.5),"surcharge included before discount")
	p.stamina=100;p.spirit=100
	sim.t01.activate("keep",0)
	check(is_equal_approx(p.stamina,100-sim.t01.costs(p,sim._definitions.keep,0).x) and p.spirit==100,"real payment; no spirit restoration")

func check_avoid() -> void:
	var sim:=fixture([])
	var p: PartyMemberState=sim.state.teams[0][0]
	var e: PartyMemberState=sim.state.teams[1][0]
	var item:=sim._definitions.keep as ItemData
	buff(sim,e,"bifengfu")
	e.definition.food_modifiers={"evasion":1.0}
	var attack: Dictionary={"value":20,"damage_type":"钝击"}
	var result:=sim.t01.attack_item(p,e,item,attack,0,{"kind":"active"})
	check(not result.hit and e.temporary_effects[TAL+"bifengfu"].charges==2,"natural miss costs no avoid charge")
	e.definition.food_modifiers={};p.definition.food_modifiers={"accuracy":1.0}
	e.armor=30;e.barrier=20
	var hp:=e.hp
	var src: Dictionary={"kind":"active","components":[{"base":20,"element":"base.element.none","type":"钝击","main":true,"original":20},{"base":10,"element":"base.element.fire","type":"法术型","main":false,"original":10}]}
	for i in 30:
		result=sim.t01.attack_item(p,e,item,attack,0,src.duplicate(true))
		if result.get("talisman_blocked",false): break
	check(result.get("talisman_blocked",false),"mixed attack blocked")
	check(e.hp==hp and e.armor==30 and e.barrier==20 and e.combat_statuses.is_empty(),"block before defenses and onhit")
	check(e.temporary_effects[TAL+"bifengfu"].charges==1,"whole mixed attack uses one charge")
	result=sim.t01.damage(p,e,20,"钝击","base.element.none",0,{"kind":"followup","adjusted":true},false,{})
	check(result.get("talisman_blocked",false) and not e.temporary_effects.has(TAL+"bifengfu"),"independent inherited followup uses next charge")
	buff(sim,e,"bifengfu")
	result=sim.t01.damage(p,e,5,"法术型","base.element.fire",0,{"kind":"dot"},false,{})
	check(result.effective>0 and e.temporary_effects[TAL+"bifengfu"].charges==2,"DOT unaffected by avoid")
	var before:=e.combat_statuses.duplicate(true)
	for i in 40:
		sim.cultivation._counter_attack(p,e,10,"metal",{"damage":10,"statuses":[{"status":"破甲","target":"enemy","gate":"hit","count":2}]},0)
		if int(e.temporary_effects.get(TAL+"bifengfu",{}).get("charges",0))<2: break
	check(e.combat_statuses==before,"counter blocked without attached status")
	# Base bifengfu expires at 10.0s even with remaining charges and frees the sustained slot.
	var exp_sim:=fixture(["bifengfu","huxingfu"])
	var ep: PartyMemberState=exp_sim.state.teams[0][0]
	check(exp_sim.timeline.request("t0"),"timed base bifengfu activates")
	step(exp_sim,9.9)
	check(TalismanRules.active(ep.temporary_effects[TAL+"bifengfu"],exp_sim.state.time_usec) and not exp_sim.timeline.request("t1"),"base bifengfu still active at 9.9s")
	step(exp_sim,.1)
	check(not TalismanRules.active(ep.temporary_effects[TAL+"bifengfu"],exp_sim.state.time_usec) and not exp_sim.talismans.block(ep,exp_sim.state.time_usec),"base bifengfu expires at 10.0s")
	check(exp_sim.timeline.request("t1"),"expired bifengfu frees sustained slot")

func check_lamp() -> void:
	var sim:=fixture(["chiyanfu","jingtingfu","chiyanfu"])
	var p: PartyMemberState=sim.state.teams[0][0]
	check(p.inventory.add_item("lamp",PREFIX+"luojinzhan",Vector2i(3,0)),"lamp")
	sim.attach(p,0,"lamp",true)
	step(sim,9) # Existing artifact keeps its 3-second entry and 6-second initial interval.
	var spirit:=p.spirit
	check(sim.timeline.request("t0") and p.spirit==spirit-7,"talisman5 plus lamp2")
	step(sim,2)
	check(sim.timeline.request("t1") and p.spirit==spirit-17,"lamp keeps own six-second interval")
	step(sim,4)
	check(sim.timeline.request("t2") and p.spirit==spirit-24,"lamp can trigger again after6")

func paper_state() -> MapLoadoutState:
	var candidate := MapLoadoutStore.candidate(loadout)
	check(candidate.error.is_empty(), "talisman inventory")
	if not candidate.error.is_empty(): return null
	var state: MapLoadoutState = candidate.state
	state.cultivation_rank_id = "base.cultivation.qi_refining"
	state.growth = CultivationGrowth.initial(1)
	state.spirit_stones = 10000
	# The starter bag cannot equip these grade-three talismans.
	var error := state.select_board("base.map_item.qinglan_board_2")
	check(error.is_empty(), "equip the owned qi-refining board: " + error)
	return state if error.is_empty() else null

func stored_id(state: MapLoadoutState, item_id: String) -> String:
	for entry: Dictionary in state.storage.entries():
		if entry.item_id == item_id: return entry.instance_id
	return ""

func check_persistence() -> void:
	var state := paper_state()
	if state == null: return
	var shop:=MapShop.new()
	var error:=shop.load_catalog("res://data/shops/qingshizhen_sect.json",state)
	check(error.is_empty(),"purchase catalog: "+error)
	if not error.is_empty(): return
	var path := "res://artifacts/talisman-%d/%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		check(false, "create isolated purchase directory")
		return
	error = shop.purchase(state,TAL+"bifengfu",12,path)
	check(error.is_empty(),"buy12 saves atomically: " + error)
	if not error.is_empty(): return
	check(state.spirit_stones==9820,"actual purchase debits180")
	var stored := stored_id(state, TAL+"bifengfu")
	check(not state.place(state.drag_data("storage",stored,11),Vector2i.ZERO),"11 per stack rejected")
	check(state.place(state.drag_data("storage",stored,4),Vector2i.ZERO),"place4 from12")
	stored=stored_id(state, TAL+"bifengfu")
	check(state.place(state.drag_data("storage",stored,3),Vector2i(1,0)),"separate same-name stack3")
	check(state.inventory.get_instances().size()==2 and state.storage.quantities_by_item().get(TAL+"bifengfu")==5,"split no duplication")
	check(state.place(state.drag_data("storage",stored_id(state,"base.map_item.t01_0005")),Vector2i(0,1)),"persistent weapon")
	check(MapLoadoutStore.save(state,path).is_empty(),"save two stacks")
	var restored: MapLoadoutState=MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(restored,path).is_empty(),"restore separate stacks")
	check(restored.inventory.get_instances().size()==3,"all placements restored")
	var manager:=GameManager.new()
	manager.registry=registry;manager.use_saved_loadout=true;manager.loadout_save_path=path
	manager._durable_loadout=restored;manager._durable_snapshot=restored.snapshot()
	manager.storage=restored.storage
	var owner:=actor();owner.inventory=restored.inventory;owner.board=restored.board
	var enemy:=actor();enemy.id="save.enemy";enemy.definition.id=enemy.id
	manager.party.append(owner)
	manager.simulation=BattleSimulation.new([owner],[enemy],registry)
	var weapon_id: String=owner.inventory.item_at(Vector2i(0,1))
	manager.simulation.timeline.set_mode(weapon_id,false)
	check(manager.simulation.start(),"durable battle start")
	var id: String=owner.inventory.item_at(Vector2i.ZERO)
	check(manager.activate_manual(id),"actual manager manual command")
	var snapshot: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	check(snapshot.owned_units.values().count(TAL+"bifengfu")==11,"manual use persisted immediately")
	manager.loadout_save_path=path.path_join("blocked.json")
	step(manager.simulation,60)
	manager.simulation.talismans.block(owner,60_000_000);manager.simulation.talismans.block(owner,60_000_000)
	check(manager.activate_manual(id) and manager.simulation.clock.paused and not manager._pending_consumption.is_empty(),"save failure pauses without refund/double consume")
	manager.loadout_save_path=path
	check(manager.persist_consumption() and manager._pending_consumption.is_empty(),"retry persists same consumption")
	check(MapLoadoutStore.load_into(restored,path).is_empty(),"reload consumed save")
	check(restored.snapshot().owned_units.values().count(TAL+"bifengfu")==10,"reload exactly2 spent")
	manager.free()

func check_injury_wait() -> void:
	for shared in [false, true]:
		for auto in [false, true]:
			var p := actor()
			var e := actor()
			e.id = "tal.enemy"
			e.definition.id = e.id
			e.hp = 45 if shared else 1
			p.spirit = 15 if shared else 5
			if shared: equip(p, "chiyanfu", "first", Vector2i.ZERO)
			equip(p, "jingtingfu" if shared else "chiyanfu", "last", Vector2i.RIGHT)
			var sim := BattleSimulation.new([p], [e], registry)
			check(sim.start(), "last talisman battle")
			sim.t01.forced_rolls.assign([0.01, 0.01])
			if shared:
				check(sim.timeline.request("first") and p.spirit == 10, "shared interval starts")
			sim.advance(0.1, true)
			sim.t01.apply_status(p, "重伤", 1, e, sim.state.time_usec)
			if shared and auto: sim.timeline.set_mode("last", true)
			sim.advance(1.0, true)
			if not shared and auto: sim.timeline.set_mode("last", true)
			sim.advance(0.9, true)
			check(not sim.state.is_finished() and not sim.timeline.request("last"), "wait without bypassing injury fee")
			check(p.spirit == (10 if shared else 5) and not p.inventory.get_instance("last").is_empty(), "no early payment")
			sim.advance(0.1, true)
			if not auto: check(sim.timeline.request("last"), "manual after decay")
			sim.advance(0.1, true)
			check(sim.state.result == "victory" and sim.state.finished_at_usec == 2_100_000, "injury decay permits last hit")
			check(p.spirit == 0 and p.inventory.get_instance("last").is_empty(), "pay and consume exactly once")

func run() -> void:
	create_timer(50).timeout.connect(func():quit(2))
	check(registry.load_base_content(),"base registry")
	var loaded:=MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(),"catalog "+loaded.error)
	if not loaded.error.is_empty(): quit(1);return
	loadout=loaded.state;registry=loadout.registry
	check_injury_wait()
	check_content()
	check_commands()
	check_damage_and_cost()
	check_avoid()
	check_lamp()
	check_persistence()
	print("TALISMANS: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
