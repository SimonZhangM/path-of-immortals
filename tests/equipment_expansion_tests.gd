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
	check(p.barrier==6 and p.armor==0,"spirit armor restores shield not armor")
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
	training_boundaries()
	commerce()
	print("EQUIPMENT EXPANSION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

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
	sim=battle("sandieqiang");check(sim.start(),"third attack fixture")
	var src: Dictionary={}
	for i in 3:
		src={};sim.equipment.modify_attack("test.main",{"damage_type":"穿刺"},src,sim.state.teams[1][0],0)
		check(src.damage_pct==(0.5 if i==2 else 0.0),"every third real attempt")
	sim=battle("liangyifenren");check(sim.start(),"split fixture")
	src={};sim.equipment.modify_attack("test.main",{"damage_type":"斩击"},src,sim.state.teams[1][0],0)
	check(src.components.size()==2 and src.components[0].base==8 and src.components[1].base==8,"water then fire half amounts")
	sim=battle("huixiangong");check(sim.start(),"bow fixture")
	sim.timeline.set_mode("test.keep",false)
	check(not sim.timeline.change_cd("test.main",-2000000,0) and not sim.timeline.set_speed("test.main","test",.5,0),"bow rejects external acceleration")
	sim.t01.forced_rolls=[1.0];advance(sim,8)
	check(sim.timeline.remaining("test.main")<=sim.timeline.full_cd("test.main")-2000000,"miss shortens next cycle")
	for code in ["xuanshajin","chenshahuyao"]:
		sim=battle(code);check(sim.start(),"reduction fixture "+code)
		p=sim.state.teams[0][0]
		check(sim.equipment.incoming(p,"法术型",{"kind":"dot"})==0 and sim.equipment.incoming(p,"法术型",{"kind":"active"})<0,"only direct attack reduction "+code)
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
	check(model.matches(loadout.records[PREFIX+"yinlingfayi"],loadout.records[PREFIX+"xuanshajin"]),"same quality armor type accepts different slots")
	check(not model.matches(loadout.records[PREFIX+"yinlingfayi"],loadout.records[PREFIX+"xingyunhutui"]),"different armor type rejected")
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
