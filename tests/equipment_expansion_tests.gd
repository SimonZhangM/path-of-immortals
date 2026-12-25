extends SceneTree
var checks := 0
var failures := 0
var registry := ContentRegistry.new()
var loadout: MapLoadoutState
const PREFIX := "base.map_item.expansion_"
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok: failures+=1;push_error(label)
func actor() -> PartyMemberState:
	var raw := registry.get_character("base.character.chen_yu").duplicate(true)
	raw.max_hp=500;raw.max_stamina=300;raw.max_spirit=300;raw.cultivation_rank="base.cultivation.qi_refining"
	var p := PartyMemberState.new(raw,registry)
	p.inventory=InventoryState.new(registry,Vector2i(8,8))
	return p
func battle(code: String, level := 0, training := false) -> BattleSimulation:
	var p := actor()
	check(p.inventory.add_item("test.main",PREFIX+code,Vector2i.ZERO),"equip "+code)
	p.inventory._instances["test.main"].units[0].enhancement_level=level
	check(p.inventory.add_item("test.keep","base.map_item.t01_0005",Vector2i(7,7)),"equip keep")
	if training: return CultivationTraining.new(p,registry)
	var enemy := actor();enemy.id="test.enemy";enemy.definition.id=enemy.id;enemy.definition.max_hp=10000;enemy.hp=10000
	return BattleSimulation.new([p],[enemy],registry)
func advance(sim: BattleSimulation, seconds: float) -> void:
	for i in ceili(seconds*10): sim.advance(.1)
func run() -> void:
	check(registry.load_base_content(),"base registry "+str(registry.errors))
	var result := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(result.error.is_empty(),"catalog "+result.error)
	if not result.error.is_empty(): quit(1);return
	loadout=result.state;registry=loadout.registry
	var manifest: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/equipment/expansion_manifest.json"))
	var full := OS.get_environment("POI_CATALOG_FULL") == "1"
	var simulated := {}
	check(manifest.items.size()==51,"51 registered items")
	for row: Dictionary in manifest.items:
		var item := registry.get_item(row.id)
		check(item!=null,"registered "+row.id)
		check(EquipmentEnhancement.available(row.id,1) and EquipmentEnhancement.available(row.id,2),"enhancement "+row.name)
		for stage in 3:
			var effective := EquipmentEnhancement.item(item,stage)
			check(EquipmentMechanics.validation_error(effective.combat).is_empty(),"valid effective "+row.name)
			# All stage descriptions belong to functional_description_tests.
			# Exercise one actual battle per rule set and stage, including training.
			var signature := str([effective.category, row.review_no.to_int()>=46, stage, effective.combat.get("equipment_rules",{})])
			if not full and simulated.has(signature): continue
			simulated[signature] = true
			var sim := battle(row.id.trim_prefix(PREFIX),stage,row.review_no.to_int()>=46)
			check(sim.start(),"starts "+row.name+" "+str(stage)+" "+sim.configuration_error)
			check(sim._definitions["test.main"].combat.get("equipment_rules",{})==effective.combat.get("equipment_rules",{}),"effective stage rules "+row.name)
			advance(sim,15)
			var p: PartyMemberState=sim.state.teams[0][0]
			check(p.hp>=0 and p.stamina>=0 and p.spirit>=0,"nonnegative "+row.name)
	var sim := battle("baoguandun")
	var p: PartyMemberState=sim.state.teams[0][0]
	p.definition.innate_armor_capacity=20
	check(sim.start(),"opening start")
	check(p.armor==16,"opening armor sixteen")
	advance(sim,5.1);check(p.armor==19,"periodic armor adds three")
	var capped_sim := battle("baoguandun")
	check(capped_sim.start(),"opening cap start")
	check(capped_sim.state.teams[0][0].armor==8,"opening armor respects armor capacity cap")
	sim=battle("yinlingfayi");check(sim.start(),"spirit armor starts")
	p=sim.state.teams[0][0];advance(sim,6.1)
	check(p.barrier==14 and p.armor==0,"spirit robe grants opening shield and restores a second cycle")
	sim=battle("lixuehu");check(sim.start(),"blood exchange starts")
	p=sim.state.teams[0][0];p.spirit=0
	var before_hp := p.hp
	advance(sim,8.1)
	check(p.hp==before_hp-4 and p.spirit==10,"atomic blood exchange actual hp=%s spirit=%s"%[p.hp,p.spirit])
	sim=battle("jingyangyu");check(sim.start(),"training item in combat start")
	p=sim.state.teams[0][0];p.spirit=0;advance(sim,9.1)
	check(p.spirit==0,"training item inactive in battle")
	sim=battle("tiaoyuanchi",0,true)
	p=sim.state.teams[0][0]
	sim.detach("test.keep")
	p.inventory.take("test.keep")
	check(p.inventory.add_item("practice.weapon","base.map_item.t01_0005",Vector2i(1,0)),"adjacent practice weapon")
	sim.attach(p,0,"practice.weapon",false)
	check(sim.start(),"practice starts")
	var normal := sim.t01.costs(p,sim._definitions["practice.weapon"],0)
	check(sim.equipment.training_extra("practice.weapon",normal,0)==Vector2(1,0),"right neighbor adds one")
	advance(sim,4)
	var payments: Array=sim.take_payments()
	check(not payments.is_empty() and payments[0].element=="none","weapon does not train books")
	check(payments[0].stamina==sim._definitions["practice.weapon"].stamina_cost+1,"only authorized extra trains")
	mechanic_boundaries()
	test_flight_deadlines()
	test_paused_flight()
	test_event_intervals()
	test_shared_event_interval()
	training_boundaries()
	commerce()
	print("EQUIPMENT EXPANSION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func test_hit_cycle() -> void:
	for stage in 3:
		var sim := battle("sandieqiang",stage)
		check(sim.start(),"third hit fixture "+str(stage))
		sim.timeline.set_mode("test.keep",false)
		var target: PartyMemberState = sim.state.teams[1][0]
		var normal := 0.0
		var progress := [1,1,2,2,0,1]
		for i in progress.size():
			var before := target.hp
			var miss := i in [1,3]
			sim.t01.forced_rolls.assign([1.0] if miss else [0.5,0.5])
			if i==2:
				sim.t01.activate_commanded_weapon("test.main",0,Vector2.ZERO,{"instance_id":"test.spell","spell":{"element":"base.element.metal"}})
			else:
				sim.t01.activate("test.main",0)
			var dealt := before-target.hp
			var label := "stage %d swing %d" % [stage,i+1]
			check(sim.item_rules.unit("test.main").get("hit_counter",0)==progress[i],"hit count "+label)
			if i==0: normal=dealt
			if miss:
				check(dealt==0,"miss "+label)
			elif i==4:
				var base_damage: float = sim._definitions["test.main"].effects[0].value
				check(is_equal_approx(dealt,normal+0.5*base_damage),"third hit bonus "+label)
			else:
				check(normal>0 and is_equal_approx(dealt,normal),"normal hit "+label)

func test_hammer_charge() -> void:
	for stage in 3:
		var sim := battle("mingguchui",stage)
		check(sim.start(),"hammer fixture "+str(stage))
		var owner: PartyMemberState = sim.state.teams[0][0]
		var target: PartyMemberState = sim.state.teams[1][0]
		var history := sim.item_rules.unit("test.main")
		check(sim.timeline.apply_control(owner, "root", "weapons", 1_000_000, "test", 0), "root uncharged hammer")
		sim.equipment.dispatch(owner, "spell", 0, {})
		sim.timeline.clear_control(owner, "weapons", ["root"], 0)
		check(not history.get("charge", false), "root skips spell charge without catch-up")
		var base_damage: float = sim._definitions["test.main"].effects[0].value
		for cast in 2:
			sim.equipment.dispatch(owner,"spell",0,{})
		sim.timeline.apply_control(owner, "root", "weapons", 1_000_000, "test", 0)
		sim.timeline.clear_control(owner, "weapons", ["root"], 0)
		check(history.get("charge", false), "root preserves earlier charge")
		sim.t01.forced_rolls=[1.0]
		sim.t01.activate("test.main",0)
		check(history.get("charge",false),"miss preserves charge")
		target.temporary_effects["avoid"]={"talisman":true,"kind":"avoid_attack","charges":1,"until":0}
		sim.t01.forced_rolls=[0.5,0.5]
		sim.t01.activate("test.main",0)
		check(not target.temporary_effects.has("avoid") and history.get("charge",false),"blocked swing preserves charge")
		var hp := target.hp
		sim.t01.forced_rolls=[0.5,0.5]
		sim.t01.activate("test.main",0)
		var charged := hp-target.hp
		check(not history.get("charge",false),"hit consumes charge")
		hp=target.hp
		sim.t01.forced_rolls=[0.5,0.5]
		sim.t01.activate("test.main",0)
		var normal := hp-target.hp
		check(normal>0 and is_equal_approx(charged-normal,0.4*base_damage),"nonstacking charge boosts one hit by 40%")

func test_bow_misses() -> void:
	const ID := "test.main"
	for stage in 3:
		var sim := battle("huixiangong",stage)
		check(sim.start(),"bow stage "+str(stage))
		sim.timeline.set_mode("test.keep",false)
		sim.timeline.set_mode(ID,false)
		var full := 7_000_000-500_000*stage
		advance(sim,full/1e6)
		for miss in range(1,5):
			sim.t01.forced_rolls=[1.0]
			check(sim.timeline.request(ID),"manual bow shot "+str(miss))
			var expected := maxi(0,full-3_000_000*miss)
			check(sim.timeline.remaining(ID)==expected,"stacked miss "+str(miss)+" stage "+str(stage))
			advance(sim,expected/1e6)
			if miss == 1:
				sim.state.teams[1][0].temporary_effects["avoid"] = {"talisman":true, "kind":"avoid_attack", "charges":1, "until":0}
				sim.t01.forced_rolls.assign([.01])
				check(sim.timeline.request(ID) and sim.timeline.remaining(ID) == full, "blocked arrow uses full cooldown")
				check(sim.item_rules.unit(ID).consecutive_misses == 1, "block neither advances nor breaks streak")
				advance(sim,full/1e6)
		sim.t01.forced_rolls=[0.5,0.5]
		check(sim.timeline.request(ID) and sim.timeline.remaining(ID)==full,"hit restores normal cooldown")
		advance(sim,full/1e6)
		sim.t01.forced_rolls=[1.0]
		check(sim.timeline.request(ID) and sim.timeline.remaining(ID)==full-3_000_000,"fresh streak after hit")
		var at := sim.state.time_usec
		check(sim.timeline.change_cd(ID,-500_000,at) and sim.timeline.remaining(ID)==full-3_500_000,"external advance")
		check(sim.timeline.change_cd(ID,500_000,at) and sim.timeline.remaining(ID)==full-3_000_000,"external delay")
		check(sim.timeline.set_speed(ID,"test",.5,at),"external haste")
		advance(sim,1)
		check(sim.timeline.remaining(ID)==full-4_500_000,"haste applies to shortened cycle")
		check(sim.timeline.set_speed(ID,"test",-.5,sim.state.time_usec),"external slow")
		advance(sim,1)
		check(sim.timeline.remaining(ID)==full-5_000_000,"slow applies to shortened cycle")
	var auto := battle("huixiangong",2)
	check(auto.start(),"automatic bow")
	auto.timeline.set_mode("test.keep",false)
	auto.t01.forced_rolls=[1.0,1.0,1.0,0.5,0.5]
	advance(auto,9)
	check(auto.state.item_runtime[ID].activation_count==4 and auto.timeline.remaining(ID)==6_000_000,"zero cooldown fires again at the same instant until a hit")

func mechanic_boundaries() -> void:
	for code in ["yaoluohuwan","tingyuxiu","huichaoruanjia","chenglikou","xukexia","cangfenglinyi"]:
		var sim := battle(code)
		var p: PartyMemberState=sim.state.teams[0][0]
		if code=="xukexia": p.definition.innate_armor_capacity=30
		check(sim.start(),"event fixture "+code)
		var q := EquipmentMechanics.config(sim._definitions["test.main"])
		var details := {"amount":10,"stamina":4}
		sim.equipment.dispatch(p,q.event,0,details)
		check(p.armor==0 and p.barrier==0,"initial ICD "+code)
		advance(sim,8.1);p.stamina=20
		var stamina := p.stamina
		var spirit := p.spirit
		sim.equipment.dispatch(p,q.event,8100000,details)
		check(p.get(q.action)> (stamina if q.action=="stamina" else 0),"event benefit "+code)
		var previous: float=p.get(q.action)
		sim.equipment.dispatch(p,q.event,8100000,details)
		check(p.get(q.action)==previous,"shared ICD no repeated benefit "+code)
		check(p.spirit==spirit-sim._definitions["test.main"].spirit_cost,"event pays once "+code)
	var sim := battle("huichaoruanjia")
	check(sim.start(),"healing fixture")
	var p: PartyMemberState=sim.state.teams[0][0]
	advance(sim,4.1);p.hp=100
	sim.t01.restore(p,"hp",10,4100000)
	check(p.barrier==0,"direct heal blocked inside 5s initial ICD")
	advance(sim,1.0);p.hp=100
	sim.t01.restore(p,"hp",10,5100000,-1,{"periodic":true})
	check(p.barrier==0,"periodic heal never converts")
	sim.t01.restore(p,"hp",10,5100000)
	check(p.barrier==4,"direct heal converts with cap")
	sim=battle("huijidun");check(sim.start(),"counter fixture")
	p=sim.state.teams[0][0];var enemy: PartyMemberState=sim.state.teams[1][0]
	advance(sim,8.1);var stamina:=p.stamina
	sim.t01.forced_rolls=[0.0,0.9,0.0]
	var weapon: ItemData=sim._definitions["test.keep"]
	sim.t01.attack_item(enemy,p,weapon,{"value":1,"damage_type":"穿刺"},8100000,{"kind":"active","item_id":weapon.id})
	check(p.stamina==stamina-2 and not sim.state.item_runtime["test.main"].prepared,"counter after hit pays once and restarts")
	test_hit_cycle()
	test_hammer_charge()
	var src: Dictionary={}
	sim=battle("liangyifenren");check(sim.start(),"split fixture")
	sim.equipment.modify_attack("test.main",{"damage_type":"斩击"},src,sim.state.teams[1][0],0)
	check(src.components.size()==2 and src.components[0].base==8 and src.components[1].base==8,"water then fire half amounts")
	test_bow_misses()
	test_direct_reductions()
	sim=battle("xubobi");check(sim.start(),"shield capacity fixture")
	p=sim.state.teams[0][0];sim.cultivation.add_barrier(p,100,"test")
	check(p.barrier==30 and p.has_defense_item("barrier"),"capacity bonus and UI eligibility")
	sim.detach("test.main")
	check(p.barrier==20 and sim.cultivation.barrier_from(p,"test")==20,"removal clamps shield and origins")
	sim=battle("futingbo");check(sim.start(),"flight fixture")
	p=sim.state.teams[0][0];enemy=sim.state.teams[1][0]
	sim.equipment.delay_attack("test.main",{"value":10,"damage_type":"法术型"},{"kind":"active"},enemy,0)
	sim.timeline.apply_control(p,"freeze","all",2000000,enemy.id,0)
	sim._wake_items(0);advance(sim,2.5)
	check(sim.equipment.flights.size()==1,"freeze pauses projectile")
	advance(sim,.6);check(sim.equipment.flights.is_empty(),"projectile resumes after freeze")
	sim.equipment.delay_attack("test.main",{"value":10,"damage_type":"法术型"},{"kind":"active"},enemy,sim.state.time_usec)
	sim.timeline.apply_control(p,"disable","items",2000000,enemy.id,sim.state.time_usec)
	sim._wake_items(sim.state.time_usec)
	check(sim.equipment.flights.is_empty(),"disable cancels projectile")
	for raw in [{"op":"listener"},{"op":"delayed_attack","delay":-1},{"op":"attack_bonus","condition":"every_n","ratio":1,"count":0},{"op":"missing","resource":"bad"}]:
		check(not EquipmentMechanics.validation_error({"equipment_rules":raw}).is_empty(),"reject malformed capability")

func training_boundaries() -> void:
	for spec: Array in [["ningxipan",Vector2i(0,1),Vector2i.ZERO,Vector2(0,1)],["hexigui",Vector2i(1,0),Vector2i.ZERO,Vector2(1,1)],["liuzhenzhan",Vector2i.ZERO,Vector2i(0,1),Vector2(0,2)]]:
		var p := actor()
		var spell := registry.get_item("base.spell.metal_01")
		check(p.knowledge.record_achievement(registry.library,spell.combat.book_id,1,1),"learn practice spell")
		check(p.inventory.add_item("support",PREFIX+spec[0],spec[1]),"support placement")
		check(p.inventory.add_item("practice",spell.id,spec[2]),"practice placement")
		var sim := CultivationTraining.new(p,registry)
		check(sim.start(),"direction training "+spec[0])
		var normal := sim.t01.costs(p,spell,0)
		check(sim.equipment.training_extra("practice",normal,0)==spec[3],"correct directional target "+spec[0])
		p.spirit=normal.y
		check(sim.equipment.training_extra("practice",normal,0)==Vector2.ZERO,"insufficient combined cost falls back "+spec[0])
		p.spirit=p.maximum("spirit");advance(sim,5)
		var payments := sim.take_payments()
		check(not payments.is_empty() and payments[0].element=="metal" and payments[0].spirit==normal.y+spec[3].y,"spell pays once with original learning source "+spec[0])
	var sim := battle("xingxiling",0,true)
	check(sim.start(),"practice count fixture")
	var p: PartyMemberState=sim.state.teams[0][0];p.stamina=20
	for i in 3: sim.equipment.completed("test.keep",0,Vector2(1,0))
	check(p.stamina==20,"three practices do not restore")
	sim.equipment.completed("test.keep",0,Vector2(1,0))
	check(p.stamina==23,"fourth practice restores once")
	sim.equipment.completed("test.main",0,Vector2(0,1))
	check(sim.equipment.shared[sim.equipment.group_key("test.main")].count==0,"restoration never counts as practice")

func commerce() -> void:
	var model=preload("res://scripts/map/map_enhancement_model.gd")
	check(model.matches(loadout.records[PREFIX+"yinlingfayi"],loadout.records["base.map_item.t01_0057"]),"same quality body armor across classes")
	check(not model.matches(loadout.records[PREFIX+"yinlingfayi"],loadout.records[PREFIX+"xuanshajin"]),"headgear cannot reinforce body armor")
	check(not model.matches(loadout.records[PREFIX+"yinlingfayi"],loadout.records[PREFIX+"xingyunhutui"]),"leg gear cannot reinforce body armor")
	var available := 0
	var purchased := {}
	var path := "res://artifacts/equipment-expansion-20261116/shop-save.json"
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	for shop_name in ["qingshizhen_blacksmith","qingshizhen_sect","qinglanzong_sect","qingshizhen_shop"]:
		var shop := MapShop.new()
		check(shop.load_catalog("res://data/shops/"+shop_name+".json",loadout).is_empty(),"shop config "+shop_name)
		if shop_name in ["qingshizhen_sect","qinglanzong_sect"]:
			check(shop.product(PREFIX+"luojinzhan").get("required_purchase_realm","")=="base.cultivation.qi_refining","talisman listener released in "+shop_name)
		for rank_id in ["base.cultivation.mortal","base.cultivation.qi_refining"]:
			var state: MapLoadoutState=MapLoadoutStore.candidate(loadout).state
			state.cultivation_rank_id=rank_id;state.shop_stocks={}
			var stock := shop._current_stock(state)
			check(stock==shop._current_stock(state),"deterministic monthly shelf "+shop_name)
			check(stock.items.all(func(id):return shop.purchase_realm_allowed(state,id)),"gated items never occupy shelf slots")
			state.shop_stocks[shop.definition.id]=stock
			check(shop.ensure_stock(state,"").is_empty() and state.shop_stocks[shop.definition.id]==stock,"same month stable")
			WorldCalendar.advance(state.calendar,30,"test.month")
			check(shop.ensure_stock(state,"").is_empty() and state.shop_stocks[shop.definition.id].month==stock.month+1,"next month restocks "+shop_name)
		if shop_name=="qinglanzong_sect": continue
		for row: Dictionary in shop.products():
			if not row.item_id.begins_with(PREFIX): continue
			available+=1
			var group := str([shop_name,row.category,row.get("required_purchase_realm","")])
			if OS.get_environment("POI_CATALOG_FULL") != "1" and purchased.has(group): continue
			purchased[group] = true
			var state: MapLoadoutState=MapLoadoutStore.candidate(loadout).state
			state.cultivation_rank_id="base.cultivation.qi_refining"
			state.spirit_stones=10000
			state.shop_stocks[shop.definition.id]={"month":MapShop.Stock.month(state.calendar),"items":[row.item_id],"sold":[],"material_purchases":{}}
			var price := shop.buy_unit_price(row.item_id)
			check(shop.purchase(state,row.item_id,1,path).is_empty(),"actual purchase "+row.item_id)
			check(state.spirit_stones==10000-price and shop.available_quantity(state,row.item_id)==0,"debit and monthly sold "+row.item_id)
			var restored: MapLoadoutState=MapLoadoutStore.candidate(loadout).state
			check(MapLoadoutStore.load_into(restored,path).is_empty() and restored.spirit_stones==state.spirit_stones and restored.shop_stocks==state.shop_stocks,"purchase survives reload "+row.item_id)
			if row.has("required_purchase_realm"):
				state.cultivation_rank_id="base.cultivation.mortal"
				check(not shop.purchase_realm_allowed(state,row.item_id),"mortal purchase gate "+row.item_id)
	check(available==51,"all 51 expansion items released in town shops")

func test_direct_reductions() -> void:
	for code in ["xuanshajin", "chenshahuyao"]:
		for stage in 3:
			var sim := battle(code, stage)
			check(sim.start(), "reduction fixture " + code)
			var p: PartyMemberState = sim.state.teams[0][0]
			var rate := (8 + stage) / 100.0
			for attack in ["斩击", "穿刺", "钝击", "法术型"]:
				var matches: bool = (attack == "法术型") == (code == "xuanshajin")
				var direct := sim.equipment.incoming(p, attack, {"kind":"active", "unarmored_before":true})
				var armored := sim.equipment.incoming(p, attack, {"kind":"active", "unarmored_before":false})
				check(is_equal_approx(direct, -rate if matches else 0.0), "direct " + code + attack)
				check(is_equal_approx(armored, -rate if matches and attack == "法术型" else 0.0), "armored " + code + attack)
				check(sim.equipment.incoming(p, attack, {"kind":"dot"}) == 0, "no dot " + code + attack)

func test_paused_flight() -> void:
	for mode in ["same", "twice", "freeze", "remove", "other"]:
		var p := actor()
		var e := actor()
		e.id = "flight.enemy"
		e.definition.id = e.id
		e.hp = 1
		p.spirit = 5
		check(p.inventory.add_item("pot", PREFIX + "futingbo", Vector2i.ZERO), "add pot")
		var sim := BattleSimulation.new([p], [e], registry)
		var manager := GameManager.new()
		manager.registry = registry
		manager.use_saved_loadout = false
		manager.party.assign([p])
		manager.simulation = sim
		sim.t01.forced_rolls.assign([0.01, 0.99])
		check(sim.start(), "launch before pause")
		sim.advance(8.25, true)
		check(p.spirit == 0 and sim.equipment.flights.size() == 1, "one prepaid strike")
		if mode == "freeze": sim.t01.freeze(p, 500_000, sim.state.time_usec)
		manager.toggle_pause()
		check(manager.set_adjustment(true), "pause to adjust")
		if mode == "other":
			check(p.inventory.add_item("other", PREFIX + "futingbo", Vector2i(3, 0)), "spare")
			manager.storage.put(p.inventory.take("other"))
			check(manager.equip("other", 0, Vector2i.ZERO), "replace with different pot")
		else:
			for step in (2 if mode == "twice" else 1):
				check(manager.unequip(0, "pot"), "take original pot")
				if mode != "remove": check(manager.equip("pot", 0, Vector2i(step + 1, 0)), "return original")
		manager.toggle_pause()
		var cancelled: bool = mode in ["remove", "other"]
		check(sim.equipment.flights.size() == (0 if cancelled else 1), "pending strike " + mode)
		sim.advance(2.0, true)
		var attacks := sim.drain_events().filter(func(event): return event.kind == "attack_started")
		check(attacks.size() == (0 if cancelled else 1) and p.spirit == 0, "no duplicate strike or refund")
		check(sim.state.result == ("draw" if cancelled else "victory"), "last strike " + mode)
		if not cancelled:
			check(sim.state.finished_at_usec == (9_500_000 if mode == "freeze" else 9_000_000), "remaining flight time")
		manager.free()

func test_shared_event_interval() -> void:
	var sim := battle("cangfenglinyi")
	var p: PartyMemberState = sim.state.teams[0][0]
	sim.timeline.set_mode("test.keep", false)
	check(sim.start(), "shared listener")
	sim.advance(1.0, true)
	sim.timeline.apply_control(p, "freeze", "all", 4_000_000, "test", 1_000_000)
	sim.advance(1.0, true)
	sim.detach("test.main")
	p.inventory.take("test.main")
	check(p.inventory.add_item("replacement", PREFIX + "cangfenglinyi", Vector2i.ZERO), "same-name replacement")
	sim.attach(p, 0, "replacement", true)
	sim.advance(8.99, true)
	sim.equipment.dispatch(p, "weapon_hit", sim.state.time_usec, {})
	check(p.armor == 0, "entry cannot skip the frozen interval")
	sim.advance(0.01, true)
	sim.equipment.dispatch(p, "weapon_hit", sim.state.time_usec, {})
	check(p.armor == 6, "entry cannot restart the shared interval")

func test_event_intervals() -> void:
	for control in ["freeze", "disable", "disrupt", "cleanse"]:
		var sim := battle("yaoluohuwan")
		var p: PartyMemberState = sim.state.teams[0][0]
		sim.timeline.set_mode("test.keep", false)
		check(sim.start(), "event interval")
		sim.advance(2.0, true)
		var disabled: bool = control in ["disable", "cleanse"]
		check(sim.timeline.apply_control(p, "disable" if disabled else control,
			"items" if disabled else "all", 1_000_000, "test", 2_000_000), "apply " + control)
		sim.advance(0.5, true)
		if control == "cleanse": sim.timeline.clear_control(p, "items", ["disable"], 2_500_000)
		sim.advance(0.5, true)
		sim.equipment.dispatch(p, "pill", 3_000_000, {})
		check(p.armor == 0, "controlled interval not ready " + control)
		sim.advance({"freeze":1.0, "disable":3.0, "disrupt":0.25, "cleanse":2.5}[control], true)
		sim.equipment.dispatch(p, "pill", sim.state.time_usec, {})
		check(p.armor == 3, "first opportunity after " + control)
		sim.advance(1.0, true)
		sim.timeline.apply_control(p, "freeze", "all", 4_000_000, "test", sim.state.time_usec)
		sim.advance(4.0, true)
		p.armor = 0
		sim.equipment.dispatch(p, "pill", sim.state.time_usec, {})
		check(p.armor == 0, "second interval also pauses")
		sim.advance(2.0, true)
		sim.equipment.dispatch(p, "pill", sim.state.time_usec, {})
		check(p.armor == 3, "second interval resumes")

func test_flight_deadlines() -> void:
	for mode in ["wake", "freeze", "remove", "training"]:
		var p := actor()
		check(p.inventory.add_item("pot", PREFIX+"futingbo", Vector2i.ZERO), "equip delayed attack")
		var sim: BattleSimulation
		if mode == "training":
			check(p.inventory.add_item("stone", "base.map_item.training_guide_stone", Vector2i(2,0)), "equip guide stone")
			sim = CultivationTraining.new(p, registry)
		else:
			var target := actor()
			target.id = "test.target"
			sim = BattleSimulation.new([p], [target], registry)
		check(sim.start(), "flight start "+mode)
		var initial := p.spirit
		sim.advance(7.95)
		p.definition.cultivation_layer = 4
		if mode=="remove": check(sim.t01.apply_status(p,"附炎",4,p,sim.state.time_usec),"seed launch stacks")
		sim.advance(.3)
		if mode=="remove": check(sim.t01.layers(p,"附炎")==0,"pot spends stacks before detachment")
		if mode=="freeze": check(sim.t01.apply_status(p,"附炎",4,p,sim.state.time_usec),"seed mid-flight stacks")
		check(sim.equipment.flights.size() == 1 and p.spirit == initial-5, "pay once at launch "+mode)
		match mode:
			"wake":
				for i in 3: sim._wake_items(sim.state.time_usec)
			"freeze":
				sim.timeline.apply_control(p, "freeze", "all", 500_000, "test", sim.state.time_usec)
				sim._wake_items(sim.state.time_usec)
			"remove": sim.detach("pot")
		sim.advance(.75)
		if mode == "freeze":
			check(sim.equipment.flights.size() == 1, "old deadline ignored while delayed")
			sim.advance(.5)
			check(sim.t01.layers(p,"附炎")==4,"delayed impact ignores newer stacks")
		var attacks := sim.drain_events().filter(func(e): return e.kind == "attack_started" and e.get("instance_id") == "pot")
		check(sim.equipment.flights.is_empty() and p.spirit == initial-5, "no repeated flight or payment "+mode)
		if mode == "remove":
			check(attacks.is_empty() and sim.t01.layers(p,"附炎")==0, "cancellation does not restore spent stacks")
		else:
			var expected := 9_500_000 if mode == "freeze" else 9_000_000
			check(attacks.size() == 1 and attacks[0].at_usec == expected, "one attack at its deadline "+mode)
