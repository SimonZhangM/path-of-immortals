extends "res://tests/talisman_v2_tests.gd"
const Model = preload("res://scripts/map/map_enhancement_model.gd")
const Transaction = preload("res://scripts/map/map_enhancement_transaction.gd")
const OUT := "res://artifacts/consumables-20261202/"
const THROW := "base.map_item.throwable_"

func staged(codes: Array, stages: Array, count := 2, layer := 1) -> BattleSimulation:
	var player := actor()
	for i in codes.size():
		equip(player,codes[i],"t"+str(i),Vector2i(i,0),count)
		for unit: Dictionary in player.inventory._instances["t"+str(i)].units: unit.enhancement_level = stages[i]
	check(player.inventory.add_item("keep","base.map_item.t01_0005",Vector2i(7,7)),"staged fixture weapon")
	var enemy := actor(); enemy.id="staged.enemy";enemy.definition.id=enemy.id
	player.definition.cultivation_layer = layer
	enemy.definition.cultivation_layer = layer
	var sim := BattleSimulation.new([player],[enemy],registry)
	for id: String in sim.timeline.timers: sim.timeline.set_mode(id,false)
	check(sim.start(),"staged battle starts: "+sim.configuration_error)
	return sim

func batch_fixture() -> void:
	var raw := loadout.snapshot()
	raw.placements=[];raw.owned_units={};raw.unit_enhancements={};raw.warehouses={};raw.spirit_stones=100
	for i in 25: raw.owned_units["paper.%02d"%i]=TAL+"chiyanfu"
	for i in 5:
		raw.owned_units["stage1.%d"%i]=TAL+"chiyanfu"
		raw.unit_enhancements["stage1.%d"%i]=1
	for i in 3:
		raw.owned_units["jade0.%d"%i]="base.material.culingyu"
		raw.owned_units["jade1.%d"%i]="base.material.lingyu"
	check(loadout.restore(raw).is_empty(),"batch fixture restore")

func test_batches() -> void:
	batch_fixture()
	var before := loadout.snapshot()
	for args in [[21,"base.material.culingyu",0],[0,"base.material.culingyu",0],[20,"base.material.lingyu",0],[20,"base.material.culingyu",1]]:
		check(not Transaction.execute(loadout,"paper.00",[],args[1],args[2],"","sect",args[0]).is_empty(),"invalid quantity/material/stale stage rejected")
		check(loadout.snapshot()==before,"failed request unchanged")
	check(not Transaction.execute(loadout,"paper.00",[],"base.material.culingyu",0,OUT+"missing/no-save.json","sect",20).is_empty(),"failed save rejects batch")
	check(loadout.snapshot()==before,"failed save preserves all papers/materials/stones")
	check(not Transaction.execute(loadout,"paper.00",["paper.01"],"base.material.culingyu",0,"","sect",20).is_empty(),"no auxiliary paper sacrifice")
	check(not Transaction.execute(loadout,"paper.00",[],"base.material.culingyu",0,"","blacksmith",20).is_empty(),"blacksmith rejects talisman batch")
	check(Transaction.execute(loadout,"paper.00",[],"base.material.culingyu",0,OUT+"batch-save.json","sect",20).is_empty(),"20 papers committed")
	check(Model.count_material(loadout,TAL+"chiyanfu")==30,"paper count preserved")
	check(Model.count_material(loadout,"base.material.culingyu")==2 and loadout.spirit_stones==98,"one jade and two stones per batch")
	check(Model.batch_units(loadout,{"id":TAL+"chiyanfu","enhancement_level":0}).size()==5,"five unselected papers remain base")
	check(Model.batch_units(loadout,{"id":TAL+"chiyanfu","enhancement_level":1}).size()==25,"same-stage stacks merge")
	check(loadout.achievements.sets.enhanced_kinds.is_empty(),"first stage grants no enhancement achievement")
	var persisted: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OUT+"batch-save.json"))
	var prepared:=MapLoadoutStore.candidate(loadout)
	check(prepared.error.is_empty() and prepared.state.restore(persisted).is_empty(),"saved mixed stages reload")
	var snapshot:=loadout.snapshot()
	check(not Transaction.execute(loadout,"paper.20",[],"base.material.culingyu",0,"","sect",6).is_empty(),"cannot borrow higher-stage paper")
	check(loadout.snapshot()==snapshot,"mixed-stage rejection unchanged")
	check(Transaction.execute(loadout,"paper.00",[],"base.material.lingyu",1,OUT+"batch-save.json","sect",7).is_empty(),"partial second-stage batch")
	check(Model.batch_units(loadout,{"id":TAL+"chiyanfu","enhancement_level":2}).size()==7 and loadout.spirit_stones==96,"seven enhanced, per-batch fee")
	var shop:=MapShop.new()
	check(shop.load_catalog("res://data/shops/qingshizhen_sect.json",loadout).is_empty(),"shop loads batch stock")
	check(shop.buy_unit_price(TAL+"chiyanfu")==6 and shop.pricing.sell_unit_price(TAL+"chiyanfu")==2,"base trade prices unchanged")
	var rows:=Model.grouped_candidates(Model.bag_units(loadout,false,"sect"))
	check(rows.size()==3,"picker has three stage groups rather than 30 cards")
	check(EquipmentEnhancement.available(TAL+"bifengfu",1) and EquipmentEnhancement.available(TAL+"bifengfu",2),"avoid talisman now supports two-stage enhancement")

func test_batch_achievement() -> void:
	batch_fixture()
	var raw := loadout.snapshot()
	raw.achievements = MapLoadoutState.Achievements.initial()
	for i in 21: raw.unit_enhancements["paper.%02d" % i] = 1
	raw.owned_units["second.kind"] = TAL+"zhixuefu"
	raw.unit_enhancements["second.kind"] = 1
	check(loadout.restore(raw).is_empty(), "two eligible talisman kinds")
	var path := OUT+"batch-achievement.json"
	var jade := "base.material.lingyu"
	var before := loadout.snapshot()
	check(not Transaction.execute(loadout,"paper.00",[],jade,1,OUT+"missing/failed.json","sect",20).is_empty(), "stage two write failure reported")
	check(loadout.snapshot()==before, "stage two write failure publishes neither costs nor credit")
	check(Transaction.execute(loadout,"paper.00",[],jade,1,path,"sect",20).is_empty(), "twenty papers reach stage two")
	var expected := {TAL+"chiyanfu":true}
	check(loadout.achievements.sets.enhanced_kinds==expected, "twenty stage two papers count as one kind")
	check(Transaction.execute(loadout,"paper.20",[],jade,1,path,"sect",1).is_empty(), "one more paper reaches stage two")
	check(loadout.achievements.sets.enhanced_kinds==expected, "repeated stage two batch counts once")
	check(Transaction.execute(loadout,"second.kind",[],jade,1,path,"sect",1).is_empty(), "second talisman kind reaches stage two")
	expected[TAL+"zhixuefu"] = true
	check(MapLoadoutStore.load_into(loadout,path).is_empty() and loadout.achievements.sets.enhanced_kinds==expected, "both kinds persist after reload")

func test_enhanced_effects() -> void:
	var count:=0
	for id: String in loadout.records:
		if loadout.records[id].category != "talisman": continue
		count+=1
		for level in [1,2]:
			var item:=registry.get_item(id,level)
			check(item!=null and int(item.combat.enhancement_level)==level,"enhanced definition resolves "+id)
			check(item.cooldown_usec==0 and item.spirit_cost==registry.get_item(id).spirit_cost,"zero CD and unchanged mana "+id)
			check(TalismanRules.valid_effect(item.effects[0]),"enhanced action validates "+id)
	check(count==29,"29 enhanced talismans")
	var sim:=staged(["chiyanfu","chiyanfu"],[2,0])
	var p: PartyMemberState=sim.state.teams[0][0]; var e: PartyMemberState=sim.state.teams[1][0]
	e.armor=0;e.barrier=0;var hp:=e.hp
	sim.t01.forced_rolls.assign([0.0,.99,.99,.99,.99])
	check(sim.timeline.request("t0"),"enhanced fire casts")
	var enhanced_loss := hp-e.hp
	var baseline_sim := staged(["chiyanfu"],[0])
	var baseline_enemy: PartyMemberState=baseline_sim.state.teams[1][0]
	baseline_enemy.armor=0;baseline_enemy.barrier=0
	var baseline_hp := baseline_enemy.hp
	baseline_sim.t01.forced_rolls.assign([0.0,.99,.99,.99])
	check(baseline_sim.timeline.request("t0"),"base fire comparison casts")
	check(is_equal_approx(enhanced_loss,(baseline_hp-baseline_enemy.hp)*1.4),"enhanced42 versus base30 under same existing damage modifiers")
	check(not sim.timeline.request("t1") and count_papers(p,"t1")==2,"mixed stages share instant CD")
	sim=staged(["zhenweifu","zhenweifu"],[2,0]);p=sim.state.teams[0][0]
	check(sim.timeline.request("t0") and is_equal_approx(TalismanRules.bonus(p,"damage_bonus",0),.28),"enhanced28% active")
	check(not sim.timeline.request("t1"),"same-name stage cannot overlap")
	check(SpecialStatuses.snapshot(p,sim)["振威符"].description.contains("28%"),"active status shows enhanced magnitude")
	# Check both the low-cap clamp and the full enhanced amount.
	for layer in [1, 10]:
		sim = staged(["ranrenfu"], [2], 2, layer)
		p = sim.state.teams[0][0]
		check(sim.t01.capacity(p, "附炎") == layer, "pulse capacity")
		check(sim.timeline.request("t0"), "enhanced pulse casts")
		for pulse in 10:
			check(sim.t01.layers(p, "附炎") == mini(layer, 7), "enhanced pulse %d at layer %d" % [pulse, layer])
			sim.t01.consume(p, "附炎", 100)
			step(sim, 3)
		check(sim.t01.layers(p, "附炎") == 0, "no extra pulse")
		sim = staged(["qingefu"], [2], 2, layer)
		p = sim.state.teams[0][0]
		e = sim.state.teams[1][0]
		for status in ["流血", "毒蚀", "枯脉"]:
			sim.t01.apply_status(p, status, 7, e, 0)
			check(sim.t01.layers(p, status) == mini(layer, 7), "cleanse input " + status)
		check(sim.timeline.request("t0"), "enhanced cleanse casts")
		for status in ["流血", "毒蚀", "枯脉"]:
			check(sim.t01.layers(p, status) == (0 if layer == 1 else 2), "enhanced cleanse " + status)
	sim=staged(["xuzhangfu","xuzhangfu","xuzhangfu"],[2,1,0]);p=sim.state.teams[0][0];e=sim.state.teams[1][0]
	p.barrier=20;p.armor=0;strike(sim,e,p,100)
	check(p.barrier==20 and count_papers(p,"t0")==1 and count_papers(p,"t1")==1 and count_papers(p,"t2")==2,"mixed stage18+2+0 respects no-waste and capacity")
	sim=staged(["huixifu","huixifu"],[2,0]);p=sim.state.teams[0][0];e=sim.state.teams[1][0];p.stamina=100
	var source:Dictionary={"kind":"active","stamina_cost":9}
	sim.talismans.begin_weapon(p,sim._definitions.keep,e,source)
	sim.talismans.after_attack(p,e,source,{"hit":false,"hp_loss":0.0},0,false)
	check(p.stamina==109 and count_papers(p,"t0")==1 and count_papers(p,"t1")==2,"enhanced refund cannot exceed original payment")
	# Bifengfu 3-stage duration & charge progression: 10s/2 -> 20s/2 -> 20s/3.
	sim=staged(["bifengfu"],[0]);p=sim.state.teams[0][0]
	check(sim.timeline.request("t0"),"bifengfu s0 casts")
	var bf0: Dictionary=SpecialStatuses.snapshot(p,sim)["避锋符"]
	check(bf0.until==10_000_000 and bf0.current=="剩余2次" and bf0.description.contains("10秒内") and bf0.description.contains("2次"),"bifengfu s0 10s/2")
	check(not bf0.description.contains("类型：") and not bf0.description.contains("消耗："),"active effect excludes use instructions")
	step(sim,10.0)
	check(not sim.talismans.block(p,sim.state.time_usec),"bifengfu s0 expires at 10s")
	sim=staged(["bifengfu"],[1]);p=sim.state.teams[0][0]
	check(sim.timeline.request("t0"),"bifengfu s1 casts")
	var bf1: Dictionary=SpecialStatuses.snapshot(p,sim)["避锋符"]
	check(bf1.until==20_000_000 and bf1.current=="剩余2次" and bf1.description.contains("20秒内") and bf1.description.contains("2次"),"bifengfu s1 20s/2")
	step(sim,15.0)
	check(sim.talismans.block(p,sim.state.time_usec) and sim.talismans.block(p,sim.state.time_usec) and not sim.talismans.block(p,sim.state.time_usec),"bifengfu s1 still blocks 2 hits at 15s")
	sim=staged(["bifengfu"],[1]);p=sim.state.teams[0][0]
	check(sim.timeline.request("t0"),"bifengfu s1 timer test casts")
	step(sim,20.0)
	check(not sim.talismans.block(p,sim.state.time_usec),"bifengfu s1 expires at 20s")
	sim=staged(["bifengfu"],[2]);p=sim.state.teams[0][0]
	check(sim.timeline.request("t0"),"bifengfu s2 casts")
	var bf2: Dictionary=SpecialStatuses.snapshot(p,sim)["避锋符"]
	check(bf2.until==20_000_000 and bf2.current=="剩余3次" and bf2.description.contains("20秒内") and bf2.description.contains("3次"),"bifengfu s2 20s/3")
	step(sim,15.0)
	check(sim.talismans.block(p,sim.state.time_usec) and sim.talismans.block(p,sim.state.time_usec) and sim.talismans.block(p,sim.state.time_usec) and not sim.talismans.block(p,sim.state.time_usec),"bifengfu s2 blocks 3 hits within 20s")
	sim=staged(["bifengfu"],[2]);p=sim.state.teams[0][0]
	check(sim.timeline.request("t0"),"bifengfu s2 timer test casts")
	step(sim,20.0)
	check(not sim.talismans.block(p,sim.state.time_usec),"bifengfu s2 expires at 20s")

func test_enhanced_persistence() -> void:
	batch_fixture()
	check(Transaction.execute(loadout,"paper.00",[],"base.material.culingyu",0,"","sect",20).is_empty(),"prepare enhanced papers for consumption")
	var entry: Dictionary={}
	for row: Dictionary in loadout.storage.entries():
		if row.item_id==TAL+"chiyanfu" and int(row.units[0].get("enhancement_level",0))==1: entry=row;break
	check(loadout.place(loadout.drag_data("storage",entry.instance_id,3),Vector2i.ZERO),"place three enhanced papers")
	check(Model.batch_units(loadout,{"id":TAL+"chiyanfu","enhancement_level":1}).size()==22,"batch excludes three deployed papers")
	var path:=OUT+"enhanced-consumption-save.json"
	check(MapLoadoutStore.save(loadout,path).is_empty(),"persist deployed enhanced papers")
	var manager:=GameManager.new()
	manager.registry=registry;manager.use_saved_loadout=true;manager.loadout_save_path=path
	manager._durable_loadout=loadout;manager._durable_snapshot=loadout.snapshot();manager.storage=loadout.storage
	var owner:=actor();owner.inventory=loadout.inventory;owner.board=loadout.board
	var enemy:=actor();enemy.id="enhance.save.enemy";enemy.definition.id=enemy.id
	manager.party.append(owner)
	manager.simulation=BattleSimulation.new([owner],[enemy],registry)
	check(manager.simulation.start(),"enhanced persistent battle starts")
	var id: String=owner.inventory.item_at(Vector2i.ZERO)
	check(manager.activate_manual(id),"enhanced manual use persists")
	var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	check(saved.owned_units.values().count(TAL+"chiyanfu")==29,"exactly one enhanced paper consumed")
	var retained:=0
	for unit: String in saved.unit_enhancements:
		if saved.owned_units.get(unit)==TAL+"chiyanfu" and saved.unit_enhancements[unit]==1:retained+=1
	check(retained==24,"remaining enhanced papers retain their individual stage")
	var candidate: MapLoadoutState=MapLoadoutStore.candidate(loadout).state
	check(MapLoadoutStore.load_into(candidate,path).is_empty(),"consumed enhanced papers reload")
	var remainder:=candidate.inventory.get_instance(candidate.inventory.item_at(Vector2i.ZERO))
	check(remainder.units.size()==2 and remainder.units[0].enhancement_level==1,"deployed remainder retains enhancement after reload")
	manager.free()

func throw_battle(code: String) -> BattleSimulation:
	var p:=actor(); var e:=actor();e.id="throw.enemy";e.definition.id=e.id
	# Test the full listed debuffs (up to four layers) without the starting layer's cap.
	p.definition.cultivation_layer = 4
	var item_id := code if code.begins_with("base.") else THROW+code
	check(p.inventory.add_item("throw",item_id,Vector2i.ZERO),"equip throwable "+code)
	var sim:=BattleSimulation.new([p],[e],registry)
	check(sim.timeline.timers.throw.auto,"throwable keeps default auto")
	sim.timeline.set_mode("throw",false)
	check(sim.start(),"throw battle starts "+sim.configuration_error)
	return sim

func test_throwable_marks() -> void:
	var physical := 0
	var magical := 0
	for record: Dictionary in loadout.records.values():
		if record.category != "throwable": continue
		var item := registry.get_item(record.id)
		var eligible: bool = record.damage_type in ["斩击","穿刺","钝击"]
		if eligible: physical += 1
		else: magical += 1
		var text := ItemTooltip.effect_text(item)
		check(not text.contains("锋痕") and not text.contains("使用：") and not text.contains("基础命中") and not text.contains("炼气起可用"), "throwable omits shared rules "+record.name)
		if record.name == "蚀脉针":
			check(text.count("减益：") == 1 and text.contains("2层枯脉和2层重伤"), "combine debuffs with the same trigger")
		var sim := throw_battle(record.id)
		var owner: PartyMemberState = sim.state.teams[0][0]
		var target: PartyMemberState = sim.state.teams[1][0]
		step(sim, item.cooldown_usec/1e6)
		sim.t01.apply_status(target,"锋痕",2,owner,sim.state.time_usec)
		sim.t01.forced_rolls.assign([0.0,0.0,0.0])
		check(sim.timeline.request("throw"),"throw at marked target "+record.name)
		var hits := sim.drain_events().filter(func(e): return e.kind == "damage")
		var marks := hits.filter(func(e): return e.get("label") == "锋痕" and e.value > 0)
		check(hits.size() == (2 if eligible else 1) and marks.size() == int(eligible), "one mark hit only on physical throw "+record.name)
		check(sim.t01.layers(target,"锋痕") == (0 if eligible else 2), "mark pool "+record.name)
		check(not hits.any(func(e): return e.get("critical",false)), "throws cannot crit "+record.name)
	check(physical == 10 and magical == 4, "full throwable catalogue")
	for blocked in [false,true]:
		var sim := throw_battle("base.map_item.t01_0112")
		var target: PartyMemberState = sim.state.teams[1][0]
		step(sim,8.5)
		sim.t01.apply_status(target,"锋痕",2,sim.state.teams[0][0],sim.state.time_usec)
		if blocked:
			target.temporary_effects.avoid = {"talisman":true,"family":TAL+"bifengfu","kind":"avoid_attack","charges":1,"until":0}
		sim.t01.forced_rolls.assign([0.0 if blocked else .99])
		check(sim.timeline.request("throw") and sim.t01.layers(target,"锋痕") == 2, "miss or complete block preserves marks")
		check(not sim.drain_events().any(func(e): return e.kind == "damage"), "no damage through miss or block")

func test_throwables() -> void:
	var prices:Dictionary={"bojiabiao":6,"liaoyading":5,"fuzusuochui":6,"zhuifengyubiao":10,"liekezhui":12,"chizonghuoji":12,"shuangxizhu":10,"zhenmingdan":10,"shimaizhen":12}
	var published:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/shops/item_base_prices.json")).prices
	for code: String in prices:
		var item:=registry.get_item(THROW+code)
		check(item!=null and item.grid_size==Vector2i.ONE and item.uses_per_unit==1,"new throwable identity "+code)
		check(item.stamina_cost==0 and item.spirit_cost==0 and item.combat.hit_chance==.9,"zero resources /90% "+code)
		check(published[item.id]==prices[code] and not item.material_tags.is_empty(),"price and materials "+code)
		var sim:=throw_battle(code);var p:PartyMemberState=sim.state.teams[0][0];var e:PartyMemberState=sim.state.teams[1][0]
		var mana:=p.spirit;var stamina:=p.stamina
		check(not sim.timeline.request("throw"),"not first-ready "+code)
		step(sim,item.cooldown_usec/1000000.0)
		sim.t01.forced_rolls.assign([0.0,.99,.99,.99,.99,.99])
		check(sim.timeline.request("throw"),"cast after full CD "+code)
		check(p.inventory.get_instance("throw").is_empty() and p.spirit==mana and p.stamina==stamina,"one item consumed, no resource charge "+code)
		match code:
			"bojiabiao":check(sim.t01.layers(e,"破甲")==2,"applies armor-pierce status2")
			"liaoyading":check(sim.t01.layers(e,"流血")==2,"bleed after HP damage")
			"fuzusuochui":check(sim.t01.layers(e,"缠绕")==4,"entangle4")
			"chizonghuoji":check(sim.t01.layers(e,"灼烧")==3,"burn3")
			"shuangxizhu":check(sim.t01.layers(e,"寒霜")==3 and e.frozen_until==sim.state.time_usec+500000,"four frost supplied, existing water reaction consumes one for0.5s freeze")
			"zhenmingdan":check(sim.t01.layers(e,"失衡")==3,"imbalance3")
			"shimaizhen":check(sim.t01.layers(e,"枯脉")==2 and sim.t01.layers(e,"重伤")==2,"both anti-recovery statuses")
		var mortal:=actor();mortal.set_cultivation_rank("base.cultivation.mortal")
		check(mortal.can_use_item(item)==(item.quality=="凡品"),"quality use threshold "+code)
	# Compare conditional armor loss to the same attack without the ability.
	var sim:=throw_battle("liekezhui");var p:PartyMemberState=sim.state.teams[0][0];var e:PartyMemberState=sim.state.teams[1][0]
	e.armor_capacity_sources["test"]=100;e.armor=100;e.barrier=0
	sim.t01.forced_rolls.assign([0.0,0.0,.99,.99])
	var result:=sim.t01.attack_item(p,e,sim._definitions.throw,{"value":38,"damage_type":"穿刺"},0,sim.t01.item_source("throw").merged({"kind":"active"}))
	check(not result.get("critical",false) and is_equal_approx(100-e.armor,result.armor_loss+6),"noncritical attack then additional6 current armor; result="+str(result)+" remaining="+str(e.armor)+" source="+str(sim.t01.item_source("throw")))
	e.armor=100;e.barrier=20;p.temporary_effects.clear();e.temporary_effects.clear()
	# An avoided attack cannot deliver the post-hit armor loss.
	e.temporary_effects["avoid"]={"talisman":true,"family":TAL+"bifengfu","kind":"avoid_attack","charges":1,"until":0}
	sim.t01.forced_rolls.assign([0.0,0.0,.99,.99])
	result=sim.t01.attack_item(p,e,sim._definitions.throw,{"value":38,"damage_type":"穿刺"},0,sim.t01.item_source("throw").merged({"kind":"active"}))
	check(e.armor==100 and result.get("talisman_blocked",false),"avoid blocks conditional armor loss")
	sim=throw_battle("zhuifengyubiao");e=sim.state.teams[1][0]
	var source:Dictionary={};sim.equipment.modify_attack("throw",{"value":36,"damage_type":"斩击"},source,e,0)
	check(source.damage_pct==0,"feather no bonus without prior status")
	sim.t01.apply_status(e,"失衡",1,sim.state.teams[0][0],0)
	source={};sim.equipment.modify_attack("throw",{"value":36,"damage_type":"斩击"},source,e,0)
	check(source.damage_pct==.25,"feather prior-status bonus25%")
	for r:Dictionary in loadout.records.values():
		if r.category not in ["pill","throwable"]:continue
		var text:=ItemTooltip.effect_text(registry.get_item(r.id))
		check(text.split("\n")[-1].begins_with("冷却：") and text.split("\n")[-2].begins_with("消耗：每次触发消耗"),"consumable wording format "+r.name)
	check(not ItemTooltip.effect_text(registry.get_item(PREFIX+"luojinzhan",2)).contains("没有可使用"),"lamp obsolete restriction removed")

func run() -> void:
	create_timer(50).timeout.connect(func():quit(2))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	check(registry.load_base_content(),"base registry")
	var loaded:=MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(),"loadout registry "+loaded.error)
	if not loaded.error.is_empty():quit(1);return
	loadout=loaded.state;registry=loadout.registry
	if OS.get_environment("POI_THROWABLES_ONLY") != "1":
		test_batches();test_batch_achievement();test_enhanced_effects();test_enhanced_persistence()
	test_throwables()
	test_throwable_marks()
	print("CONSUMABLE INTEGRATION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
