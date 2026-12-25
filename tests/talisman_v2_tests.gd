extends "res://tests/talisman_tests.gd"
## Adopted 29-item content and three-type boundary/transaction coverage.
func count_papers(p: PartyMemberState, id: String) -> int:
	return p.inventory.get_instance(id).get("units",[]).size()

func strike(sim: BattleSimulation, owner: PartyMemberState, target: PartyMemberState, amount: float, source: Dictionary = {}) -> Dictionary:
	sim.t01.forced_rolls.assign([0.0,0.99,0.99,0.99,0.99])
	return sim.t01.attack_item(owner,target,registry.get_item("base.map_item.t01_0005"),{"value":amount,"damage_type":"钝击"},sim.state.time_usec,source.merged({"kind":"active"}))

func check_catalog_v2(specs: Dictionary) -> void:
	var shop:=MapShop.new()
	check(shop.load_catalog("res://data/shops/qinglanzong_sect.json",loadout).is_empty(),"new shop catalog")
	var exercised_types := {}
	for s: Dictionary in specs.items:
		var item:=registry.get_item(s.id)
		check(item!=null and TalismanRules.subtype(item)==s.talisman_type,"type "+s.name)
		check(item.cooldown_usec==0 and item.spirit_cost==s.spirit_cost,"fee and zero timer "+s.name)
		check(shop.buy_unit_price(s.id)==s.purchase_price and shop.pricing.sell_unit_price(s.id)==s.sell_price,"price "+s.name)
		check(ResourceLoader.exists(item.icon_path),"real asset or placeholder "+s.name)
		check(not ItemTooltip.effect_text(item).contains("60秒使用间隔"),"no stale wording "+s.name)
		if exercised_types.has(s.talisman_type): continue
		exercised_types[s.talisman_type] = true
		var bad:=item.raw_data.duplicate(true)
		bad.combat.talisman_type="unknown"
		check(not T01Definition.runtime_error(bad).is_empty(),"reject bad type "+s.name)
		bad=item.raw_data.duplicate(true);bad.cooldown=1
		check(not T01Definition.runtime_error(bad).is_empty(),"reject item timer "+s.name)

func check_instant_effects() -> void:
	for code in ["chiyanfu","jingtingfu","guanjiafu","fenmaifu","liejiafu","xujiafu","zhixuefu","shumaifu","qingefu","sanlingfu","ningshuangfu","keleifu","fuzhifu","yundianfu","shiyuanfu"]:
		var sim:=fixture([code],"base.cultivation.qi_refining",2)
		var p: PartyMemberState=sim.state.teams[0][0]
		var e: PartyMemberState=sim.state.teams[1][0]
		e.armor=30;p.armor=0;p.armor_capacity_sources["test"]=30
		if code in ["zhixuefu","shumaifu","qingefu"]:
			for status in ["流血","枯脉","毒蚀"]: sim.t01.apply_status(p,status,6,e,0)
		if code=="sanlingfu": sim.t01.apply_status(e,"生机",5,e,0)
		sim.t01.forced_rolls.assign([0.0,0.99,0.99,0.99])
		var fee:=registry.get_item(TAL+code).spirit_cost
		var spirit:=p.spirit
		check(sim.timeline.request("t0"),"cast "+code)
		check(count_papers(p,"t0")==1 and is_equal_approx(p.spirit,spirit-fee),"one paper/fee "+code)
		check(sim.talismans.remaining(p,registry.get_item(TAL+code),0)==2_000_000,"instant lock "+code)
		match code:
			"chiyanfu","jingtingfu","guanjiafu","fenmaifu": check(e.armor<30 or e.hp<e.maximum("hp"),"actual attack "+code)
			"liejiafu": check(e.armor==18,"direct armor loss")
			"xujiafu": check(p.armor==10,"provide armor")
			"zhixuefu": check(sim.t01.layers(p,"流血")==1,"cleanse5 bleed")
			"shumaifu": check(sim.t01.layers(p,"枯脉")==1,"cleanse5 wither")
			"qingefu": check(sim.t01.layers(p,"流血")==3 and sim.t01.layers(p,"枯脉")==3 and sim.t01.layers(p,"毒蚀")==3,"cleanse3 each")
			"ningshuangfu": check(sim.t01.layers(e,"寒霜")==5 and e.frozen_until==0,"frost layers do not freeze immediately")
			"keleifu": check(sim.t01.layers(e,"雷印")==5,"mark5")
			"fuzhifu": check(sim.t01.layers(e,"缠绕")==8,"entangle8")
			"yundianfu": check(sim.t01.layers(p,"雷蕴")==5 and p.thunder_shields.is_empty(),"half thunder threshold")
			"shiyuanfu": check(sim.t01.layers(e,"枯脉")==4 and sim.t01.layers(e,"重伤")==2,"wither and injury")
			"sanlingfu": check(sim.t01.layers(e,"驱散")==3,"dispel3")
	var sim:=fixture(["liejiafu","chiyanfu","xujiafu","zhixuefu"],"base.cultivation.qi_refining",2)
	var p: PartyMemberState=sim.state.teams[0][0]
	var e: PartyMemberState=sim.state.teams[1][0]
	e.armor=20;e.barrier=1
	check(not sim.timeline.request("t0") and count_papers(p,"t0")==2,"shield rejects armor-only without spending")
	check(not sim.timeline.request("t3"),"no debuff rejects cleanse")
	p.spirit=0;check(not sim.timeline.request("t1") and count_papers(p,"t1")==2,"no spirit rejects without paper/lock")
	p.spirit=20;e.definition.food_modifiers={"evasion":1.0}
	check(sim.timeline.request("t1") and p.spirit==15 and count_papers(p,"t1")==1,"miss still pays")
	var only:=fixture(["chiyanfu"],"base.cultivation.qi_refining",3)
	var o: PartyMemberState=only.state.teams[0][0]
	o.inventory.take("keep");only.detach("keep")
	check(only.timeline.request("t0"),"talisman-only board casts")
	step(only,1)
	check(only.state.phase==GameState.Phase.BATTLE,"shared cooldown does not cause false draw")

func check_sustained_v2() -> void:
	var sim:=fixture(["ranrenfu"],"base.cultivation.qi_refining",2)
	var p: PartyMemberState=sim.state.teams[0][0]
	var initial:=p.spirit
	check(sim.timeline.request("t0") and sim.t01.layers(p,"附炎")==5,"pulse at zero")
	var supplied:=5
	for i in 9:
		sim.t01.consume(p,"附炎",100)
		step(sim,3)
		supplied+=sim.t01.layers(p,"附炎")
	check(supplied==50 and p.spirit==initial-2,"ten pulses, once-only fee")
	sim.t01.consume(p,"附炎",100);step(sim,3)
	check(sim.t01.layers(p,"附炎")==0 and not SpecialStatuses.snapshot(p,sim).has("燃刃符"),"no eleventh pulse; expires30")
	sim=fixture(["jielingfu","chiyanfu"])
	p=sim.state.teams[0][0];initial=p.spirit
	check(sim.timeline.request("t0") and p.spirit==initial-2,"discount does not reduce own startup")
	check(sim.timeline.request("t1") and is_equal_approx(p.spirit,initial-5.8),"discount applies to subsequent instant")
	sim=fixture(["guyuanfu"]);p=sim.state.teams[0][0]
	p.definition.innate_armor_capacity=100;p.armor=0
	check(sim.timeline.request("t0"),"activate armor gain")
	var armor: ItemData
	for record: Dictionary in loadout.records.values():
		if record.category=="armor": armor=registry.get_item(record.id);break
	check(sim.t01.restore(p,"armor",4,0,-1,{"item_id":armor.id})==6,"equipment armor plus50")
	check(sim.t01.restore(p,"armor",20,0,-1,{"item_id":armor.id})==26,"extra capped6 per event")
	check(sim.t01.restore(p,"armor",10,0,-1,{"item_id":TAL+"xujiafu"})==10,"instant armor not amplified")
	sim=fixture(["ruiyifu"]);p=sim.state.teams[0][0]
	check(sim.timeline.request("t0"),"activate critical buff")
	var e: PartyMemberState=sim.state.teams[1][0]
	sim.t01.forced_rolls.assign([0.0,0.3])
	var result:=sim.t01.attack_item(p,e,sim._definitions.keep,{"value":10,"damage_type":"钝击"},0,{"kind":"active"})
	check(result.critical,"+40pp changes eligible weapon critical")
	sim.t01.forced_rolls.assign([0.0,0.3])
	result=sim.t01.attack_item(p,e,registry.get_item(TAL+"guanjiafu"),{"value":10,"damage_type":"穿刺"},0,{"kind":"active"})
	check(not result.critical,"piercing talisman is not a critical weapon")

func check_passives_v2() -> void:
	var sim:=fixture(["xuzhangfu","xuzhangfu","xuzhangfu"],"base.cultivation.qi_refining",2)
	var p: PartyMemberState=sim.state.teams[0][0]
	var e: PartyMemberState=sim.state.teams[1][0]
	p.barrier=20;p.armor=0
	var spirit:=p.spirit
	check(not sim.timeline.request("t0") and not sim.timeline.set_mode("t0",true),"passive cannot manually spend/toggle")
	strike(sim,e,p,100)
	check(p.barrier==20 and count_papers(p,"t0")==1 and count_papers(p,"t1")==1 and count_papers(p,"t2")==2,"shield12+8+0, each stack once")
	check(p.spirit==spirit and p.hp<p.maximum("hp"),"passive no spirit, not retroactive blocking")
	strike(sim,e,p,100)
	check(count_papers(p,"t0")==0 and count_papers(p,"t1")==0 and count_papers(p,"t2")==2,"next event may trigger at same time, no ICD")
	sim=fixture(["huixifu","huixifu","huixifu"],"base.cultivation.qi_refining",2)
	p=sim.state.teams[0][0];e=sim.state.teams[1][0]
	p.stamina=100
	var source: Dictionary={"kind":"active","stamina_cost":9}
	sim.talismans.begin_weapon(p,sim._definitions.keep,e,source)
	sim.talismans.after_attack(p,e,source,{"hit":false,"hp_loss":0.0},0,false)
	check(p.stamina==109 and count_papers(p,"t0")==1 and count_papers(p,"t1")==1 and count_papers(p,"t2")==2,"refund budget6+3+0")
	# Actual paid autonomous action must also reach the event route.
	e.definition.food_modifiers={"evasion":1.0}
	var before:=p.stamina
	sim.t01.activate("keep",0)
	check(p.stamina==before,"real missed weapon payment refunded once")
	sim=fixture(["jifengfu","jifengfu","jifengfu"],"base.cultivation.qi_refining",2)
	p=sim.state.teams[0][0];e=sim.state.teams[1][0]
	var ceiling:=floorf(p.maximum("stamina")*2.0/3.0)
	p.stamina=ceiling-6
	source={"kind":"active"};sim.talismans.begin_weapon(p,sim._definitions.keep,e,source)
	strike(sim,p,e,20,source)
	check(p.stamina==ceiling and count_papers(p,"t0")==1 and count_papers(p,"t1")==1 and count_papers(p,"t2")==2,"hp damage gives4+2+0")
	sim=fixture(["yuzefu","yuzefu"],"base.cultivation.qi_refining",2)
	p=sim.state.teams[0][0];p.hp=400;p.stamina=100;p.spirit=100
	sim.t01.restore(p,"hp",5,0,-1,{"item_id":"base.map_item.t01_0005","owner_id":p.id,"periodic":true})
	check(count_papers(p,"t0")==2,"periodic heal not eligible")
	sim.t01.restore(p,"hp",5,0,-1,{"item_id":"base.map_item.t01_0005","owner_id":p.id})
	check(p.stamina==106 and p.spirit==106 and count_papers(p,"t0")==1 and count_papers(p,"t1")==1,"actual item heal each stack3+3")
	sim=fixture(["tianjinfu","tianjinfu"],"base.cultivation.qi_refining",2)
	p=sim.state.teams[0][0];e=sim.state.teams[1][0]
	sim.t01.apply_status(e,"灼烧",8,p,0)
	source={"kind":"active"};sim.talismans.begin_weapon(p,sim._definitions.keep,e,source)
	strike(sim,p,e,10,source)
	check(sim.t01.layers(e,"灼烧")==10 and count_papers(p,"t0")==1 and count_papers(p,"t1")==2,"burn fills2 then second stack no benefit")
	check(sim.talismans.actions.is_empty(),"completed event ledger released")

func check_multihit_and_reinsertion() -> void:
	var sim:=fixture(["huixifu"],"base.cultivation.qi_refining",3)
	var p: PartyMemberState=sim.state.teams[0][0]
	var e: PartyMemberState=sim.state.teams[1][0]
	var raw: Dictionary=sim._definitions.keep.raw_data.duplicate(true)
	raw.combat.multi_hit={"count":2,"interval":.2}
	sim._definitions.keep=ItemData.new(raw)
	p.stamina=100;e.definition.food_modifiers={"evasion":1.0}
	sim.t01.activate("keep",0)
	var paid:=p.stamina
	check(paid<100 and count_papers(p,"t0")==3,"first multi-hit miss does not refund early")
	e.definition.food_modifiers={"evasion":-1.0};step(sim,.2)
	check(p.stamina==paid and count_papers(p,"t0")==3 and sim.talismans.actions.is_empty(),"partial-hit action gets no miss refund")
	e.definition.food_modifiers={"evasion":1.0}
	sim.t01.activate("keep",sim.state.time_usec);step(sim,.2)
	check(p.stamina==paid and count_papers(p,"t0")==2,"whole multi-hit miss refunds once")
	sim=fixture(["chiyanfu","chiyanfu"],"base.cultivation.qi_refining",2)
	p=sim.state.teams[0][0]
	check(sim.timeline.request("t0"),"instant starts actor lock")
	var entry:=p.inventory.take("t1");sim.detach("t1")
	p.inventory.put(entry,Vector2i(2,0));sim.attach(p,0,"t1",true)
	check(sim._entry_deadline("t1")==0 and not sim.timeline.request("t1"),"reinsertion zero entry but cannot bypass actor lock")
	step(sim,2)
	check(sim.timeline.request("t1"),"reinserted ready at shared deadline")
	sim=fixture(["xuzhangfu"],"base.cultivation.qi_refining",2)
	p=sim.state.teams[0][0];e=sim.state.teams[1][0]
	p.barrier=20;p.hp=1
	strike(sim,e,p,100)
	check(p.hp==0 and count_papers(p,"t0")==2,"lethal shield break does not consume")

func check_passive_persistence() -> void:
	var state := paper_state()
	if state == null: return
	var shop:=MapShop.new()
	check(shop.load_catalog("res://data/shops/qinglanzong_sect.json",state).is_empty(),"passive shop")
	var path := "res://artifacts/talisman-v2-%d/%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		check(false, "create isolated passive directory")
		return
	var error := shop.purchase(state, TAL+"xuzhangfu", 6, path)
	check(error.is_empty(), "buy passive6: " + error)
	if not error.is_empty(): return
	for i in 3:
		check(state.place(state.drag_data("storage",stored_id(state,TAL+"xuzhangfu"),2),Vector2i(i,0)),"place passive stack")
	check(state.place(state.drag_data("storage",stored_id(state,"base.map_item.t01_0005")),Vector2i(0,1)),"persistent keep")
	check(MapLoadoutStore.save(state,path).is_empty(),"passive save initial")
	var manager:=GameManager.new()
	manager.registry=registry;manager.use_saved_loadout=true;manager.loadout_save_path=path
	manager._durable_loadout=state;manager._durable_snapshot=state.snapshot();manager.storage=state.storage
	var p:=actor();p.inventory=state.inventory;p.board=state.board
	var e:=actor();e.id="passive.enemy";e.definition.id=e.id
	manager.party.append(p);manager.enemies.append(e)
	manager.simulation=BattleSimulation.new([p],[e],registry)
	manager.simulation.timeline.set_mode(p.inventory.item_at(Vector2i(0,1)),false)
	check(manager.simulation.start(),"passive durable battle")
	p.barrier=20
	strike(manager.simulation,e,p,100)
	manager._publish_simulation_events()
	var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	check(saved.owned_units.values().count(TAL+"xuzhangfu")==4,"two automatic papers immediately persisted")
	manager.loadout_save_path=path.path_join("blocked.json")
	strike(manager.simulation,e,p,100)
	manager._publish_simulation_events()
	check(manager.simulation.clock.paused and not manager._pending_consumption.is_empty(),"automatic save failure pauses with pending result")
	manager.loadout_save_path=path
	check(manager.persist_consumption() and manager._pending_consumption.is_empty(),"automatic retry commits same result")
	saved=JSON.parse_string(FileAccess.get_file_as_string(path))
	check(saved.owned_units.values().count(TAL+"xuzhangfu")==2,"retry neither repeats effect nor consumption")
	var surviving_ids: Dictionary = saved.owned_units.duplicate()
	check(e.inventory.add_item("enemy.sword","base.map_item.qingshi_short_sword",Vector2i.ZERO),"equip enemy sword for victory check")
	manager.simulation.attach(e,1,"enemy.sword",false)
	if manager.simulation.clock.paused: manager.toggle_pause()
	p.barrier = 1
	manager.simulation.t01.apply_status(p,"反锋",10,p,manager.simulation.state.time_usec)
	e.hp = 1
	manager.simulation.t01.forced_rolls.assign([0.0,.99])
	manager.simulation.advance(5.5)
	manager._publish_simulation_events()
	check(manager.simulation.state.result == "victory" and e.hp == 0 and p.hp > 0,"counter kills enemy on its shield-breaking attack")
	check(manager.persist_consumption(),"terminal inventory commits")
	var restored: MapLoadoutState = MapLoadoutStore.candidate(loadout).state
	check(MapLoadoutStore.load_into(restored,path).is_empty() and restored.snapshot().owned_units == surviving_ids,"terminal reload preserves both remaining papers by unit ID")
	manager.free()

func check_shield_break_counter() -> void:
	for lethal in [false, true]:
		var sim := fixture(["xuzhangfu"], "base.cultivation.qi_refining", 2)
		var defender: PartyMemberState = sim.state.teams[0][0]
		var attacker: PartyMemberState = sim.state.teams[1][0]
		check(attacker.inventory.add_item("sword", "base.map_item.qingshi_short_sword", Vector2i.ZERO), "equip attacking sword")
		sim.attach(attacker, 1, "sword", false)
		sim.cultivation.add_barrier(defender, 1, "fixture")
		sim.t01.apply_status(defender, "反锋", 10, defender, 0)
		attacker.hp = 1 if lethal else 100
		sim.t01.forced_rolls.assign([0.0, .99])
		sim.advance(5.5)
		var events := sim.drain_events()
		check(events.any(func(e): return e.kind == "shield_broken" and e.target_id == defender.id) and defender.hp > 0, "incoming attack breaks the defender's shield")
		check((sim.state.result == "victory") == lethal and attacker.hp < (1 if lethal else 100), "counter resolves before the passive shield")
		var doses := events.filter(func(e): return e.kind == "pill_used" and e.item_id == TAL+"xuzhangfu")
		check(count_papers(defender, "t0") == (2 if lethal else 1) and doses.size() == int(not lethal), "only a continuing fight spends a shield paper and emits its save event")
		check(defender.barrier == (0 if lethal else 12), "shield survives only in the continuing encounter")

func check_passive_eligibility() -> void:
	for condition in ["freeze", "disable", "paralyze", "mortal"]:
		var realm := "base.cultivation.mortal" if condition == "mortal" else "base.cultivation.qi_refining"
		var sim := fixture(["xuzhangfu"], realm, 2)
		var defender: PartyMemberState = sim.state.teams[0][0]
		var attacker: PartyMemberState = sim.state.teams[1][0]
		if condition == "paralyze":
			sim.t01.paralyze(defender, 0)
		elif condition != "mortal":
			check(sim.timeline.apply_control(defender, condition, "items", 1_000_000, attacker.id, 0), "apply " + condition)
		sim.cultivation.add_barrier(defender, 1, "fixture")
		strike(sim, attacker, defender, 20)
		check(defender.barrier == 0 and defender.hp > 0 and count_papers(defender, "t0") == 2, "ineligible shield passive keeps its paper: " + condition)

func check_manual_ui() -> void:
	var sim:=fixture(["chiyanfu","jifengfu"],"base.cultivation.qi_refining",3)
	var manager:=GameManager.new();manager.registry=registry;manager.simulation=sim
	manager.party.append(sim.state.teams[0][0]);manager.enemies.append(sim.state.teams[1][0])
	var view:=InventoryView.new();view.size=Vector2(495,495);view.bind_game(manager)
	root.add_child(view)
	var messages: Array[String] = []
	view.feedback.connect(func(message): messages.append(message))
	var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_LEFT;click.pressed=true;click.double_click=true
	click.position=view.board_layout.footprint_rect(Vector2i.ZERO,Vector2i.ONE,view.size).get_center()
	view._gui_input(click)
	check(count_papers(manager.party[0],"t0")==2,"actual board double-click consumes one")
	view._gui_input(click)
	check(count_papers(manager.party[0],"t0")==2 and not messages.is_empty() and messages.back().contains("间隔"),"second double-click explains shared CD")
	click.position=view.board_layout.footprint_rect(Vector2i(1,0),Vector2i.ONE,view.size).get_center()
	view._gui_input(click)
	check(count_papers(manager.party[0],"t1")==3 and not messages.is_empty() and messages.back().contains("被动"),"passive double-click explains its trigger without spending")
	manager.set_all_automatic(true)
	click.position=view.board_layout.footprint_rect(Vector2i.ZERO,Vector2i.ONE,view.size).get_center()
	view._gui_input(click)
	check(not messages.is_empty() and messages.back().contains("自动") and count_papers(manager.party[0],"t0")==2, "automatic talisman explains its mode without spending on double-click")
	step(sim, 2)
	check(count_papers(manager.party[0],"t0")==1 and not sim.timeline.timers.t1.auto, "automatic instant talisman waits for its interval and passive stays event-driven")
	check(manager.set_item_automatic("t0",false), "switch remaining paper back to manual")
	step(sim,2)
	check(count_papers(manager.party[0],"t0")==1, "ready manual paper waits for input")
	view._gui_input(click)
	check(count_papers(manager.party[0],"t0")==0, "manual double-click uses the final paper")
	view.free();manager.free()

func run() -> void:
	var specs := preload("res://tests/fixtures/test_inputs.gd").manifest("res://docs/sources/talisman-preflight-20261126.json", "items")
	if specs.is_empty():
		quit(1)
		return
	create_timer(50).timeout.connect(func():quit(2))
	check(registry.load_base_content(),"base registry")
	var loaded:=MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(),"catalog "+loaded.error)
	if not loaded.error.is_empty(): quit(1);return
	loadout=loaded.state;registry=loadout.registry
	check_record_units()
	check_catalog_v2(specs);check_instant_effects();check_sustained_v2();check_passives_v2()
	check_multihit_and_reinsertion();check_passive_persistence();check_manual_ui()
	check_shield_break_counter()
	check_passive_eligibility()
	print("TALISMAN V2: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func check_record_units() -> void:
	var expected := {"bifengfu":"可抵挡2次攻击", "ranrenfu":"每3秒施加5层附炎，共10次", "guyuanfu":"提高50%，每次最多增加6点"}
	for code: String in expected:
		var sim := fixture([code])
		var owner: PartyMemberState = sim.state.teams[0][0]
		check(sim.timeline.request("t0"), "cast sustained " + code)
		if code == "bifengfu": sim.cultivation.dispel_one(owner, [TAL+code], 0)
		var log := BattleLog.new()
		log.bind(sim.state.teams)
		var text := log.consume(sim.drain_events(), registry)
		check(text.contains(expected[code]), "sustained effect units " + code)
		if code == "bifengfu":
			check(text.contains("驱散避锋符") and not text.contains("避锋符1层") and not text.contains(TAL), "dispel uses whole buff name")
	var passive := fixture(["yuzefu"])
	var p: PartyMemberState = passive.state.teams[0][0]
	p.stamina = 0
	p.spirit = 0
	passive.talismans.dispatch(p, registry.get_item(TAL+"yuzefu").effects[0].event, 0, {})
	passive.drain_events()
	var metrics: Dictionary = passive.replay.item("t0").metrics
	check(metrics.get("trigger") == 1 and metrics.get("rotation", 0) == 0 and metrics.get("spirit_restored") == 3 and metrics.get("stamina_restored") == 3, "passive paper triggers once and restores both resources")
