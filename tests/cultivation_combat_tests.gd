extends SceneTree
var checks := 0
var failures: Array[String] = []
var registry := ContentRegistry.new()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok: failures.append(label); printerr("FAIL: "+label)

func _init() -> void: call_deferred("run")

func learn(member: PartyMemberState, book: String, level: int, choice := "") -> void:
	for stage in range(1,level+1):
		check(member.knowledge.record_achievement(registry.library,book,stage,5),"learn "+book+str(stage))
	if not choice.is_empty(): check(member.knowledge.choose(registry.library,book,level,choice),"choose "+choice)

func actor(id: String) -> PartyMemberState:
	var raw := registry.get_character("base.character.chen_yu")
	raw.id=id
	raw.max_hp=100000; raw.max_stamina=100000; raw.max_spirit=100000
	raw.cultivation_rank="base.cultivation.spirit_transformation"
	var member := PartyMemberState.new(raw,registry)
	member.inventory=InventoryState.new(registry,Vector2i(10,10))
	return member

func battle(spell_id := "", choice := "") -> BattleSimulation:
	var p := actor("test.actor.player")
	var e := actor("test.actor.enemy")
	p.inventory.add_item("weapon","base.map_item.qingshi_short_sword",Vector2i(0,3))
	e.inventory.add_item("enemy_weapon","base.map_item.qingshi_short_sword",Vector2i(0,3))
	if not spell_id.is_empty():
		var definition: Dictionary = registry.library.spells[spell_id]
		learn(p,definition.book_id,int(definition.learned_at_book_level)+1,choice)
		check(p.inventory.add_item("spell",spell_id,Vector2i.ZERO),"equip "+spell_id)
	var sim := BattleSimulation.new([p],[e],registry)
	check(sim.start(),"start "+spell_id)
	sim.timeline.set_all(p,false); sim.timeline.set_all(e,false)
	return sim

func run() -> void:
	check(registry.load_base_content(),"registry "+str(registry.errors))
	if not registry.errors.is_empty(): finish(); return
	var catalog := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(),"assets loaded")
	if not catalog.error.is_empty(): finish(); return
	if OS.get_environment("LEIGUANGZHI_ONLY") == "1":
		test_thunder_lethal()
		finish()
		return
	test_knowledge()
	test_review_revisions()
	test_all_spells()
	test_cleansing_wind(0, false, true, 8)
	test_cleansing_wind(3, false, true, 5)
	test_cleansing_wind(8, false, true, 0)
	test_cleansing_wind(10, false, true, 0)
	test_cleansing_wind(0, true, true, 0)
	test_cleansing_wind(0, false, false, 0)
	test_cleansing_wind(8, false, true, 0, "bow")
	test_cleansing_wind(0, false, true, 8, "bow")
	test_modes_controls()
	test_special()
	test_prepared()
	test_boundaries()
	test_shared_resource_order()
	test_taxed_weapon_union()
	test_fatigue_damage()
	test_shield_order()
	test_thunder_lethal()
	test_branch_health_damage()
	test_book_rules()
	test_attribution_and_weights()
	test_passives_and_recovery()
	finish()

func test_knowledge() -> void:
	check(registry.library.books.size()==35 and registry.library.spells.size()==56,"35 books / 56 spells registered")
	var k := CultivationKnowledge.new()
	check(not k.record_achievement(registry.library,"base.cultivation_book.metal_04",2,5),"no jumping stages")
	check(not k.record_achievement(registry.library,"base.cultivation_book.metal_04",1,0),"mortal cannot learn")
	check(k.record_achievement(registry.library,"base.cultivation_book.metal_04",1,1),"first stage qi")
	check(k.record_achievement(registry.library,"base.cultivation_book.metal_04",2,1),"second stage qi")
	check(not k.record_achievement(registry.library,"base.cultivation_book.metal_04",3,1),"third stage requires foundation")
	check(k.choose(registry.library,"base.cultivation_book.metal_04",2,"剑锋"),"choose branch")
	check(not k.choose(registry.library,"base.cultivation_book.metal_04",2,"留痕"),"no free respec")
	var restored := CultivationKnowledge.new()
	check(restored.restore(k.snapshot(),registry.library,1) and restored.snapshot()==k.snapshot(),"learning snapshot round trip")
	var p := actor("test.learner")
	check(p.cultivation.get("order") == 5, "combat fixture resolves the registered spirit transformation realm")
	check(not p.can_use_item(registry.get_item("base.spell.metal_01")),"unlearned spell denied")
	p.knowledge=restored
	check(p.can_use_item(registry.get_item("base.spell.metal_01")),"learned spell independent of book")
	check(p.inventory.add_item("a","base.spell.metal_01",Vector2i.ZERO) and not p.inventory.add_item("b","base.spell.metal_01",Vector2i(1,0)),"spell unique on board")

func test_all_spells() -> void:
	for id: String in registry.library.spells:
		var definition: Dictionary = registry.library.spells[id]
		var choices: Array = [""]+definition.branches.keys()
		for choice: String in choices:
			if not choice.is_empty() and not registry.library.branch_unavailable_reason(definition.book_id,int(definition.learned_at_book_level)+1,choice).is_empty():
				continue # Unavailable link choices are covered by rejection tests.
			var sim := battle(id,choice)
			var p: PartyMemberState = sim.state.teams[0][0]
			var e: PartyMemberState = sim.state.teams[1][0]
			p.hp-=100
			sim.t01.forced_rolls.assign([0.0,.99,0.0,.99,0.0,.99,0.0,.99])
			var spell := sim.cultivation.data(p,registry.get_item(id))
			if spell.opcode=="change_cd": sim.timeline.change_cd("weapon",30_000_000,0)
			var old_spirit := p.spirit
			sim.advance(float(sim.timeline.full_cd("spell"))/1_000_000)
			if spell.prepared:
				check(sim.state.item_runtime.spell.activation_count==0 and p.spirit==old_spirit,"prepared waits without fee "+id+choice)
				check(sim.cultivation.prepared(p,spell.opcode,sim.state.time_usec)=="spell","prepared is eligible "+id)
			else:
				sim.drain_events()
				check(sim.timeline.request("spell"),"manual cast "+id+choice)
				check(sim.state.item_runtime.spell.activation_count==1,"one activation "+id+choice)
				if registry.library.spell_timelines.get(id, {}).get("sequences", {}).has("projectile"):
					check(e.hp == e.maximum("hp"), "target unharmed during flight " + id + choice)
					sim.advance(float(registry.library.spell_timelines[id].impactMs) / 1000)
				# Payment precedes recovery. Net spirit may stay full (燃灵指·回流).
				# Derive the fee from content and branch rules, not the cost implementation.
				var expected_fee := floorf(float(definition.spirit_cost)*(1.0+float(spell.get("cost_pct",0)))*10.0+.5)/10.0
				var paid := -1.0
				var restored := 0.0
				for event: Dictionary in sim.drain_events():
					if event.kind=="item_activated" and event.get("instance_id")=="spell": paid=float(event.spirit_cost)
					if event.kind=="restore" and event.get("target_id")==p.id and event.get("resource")=="spirit": restored+=float(event.value)
				check(expected_fee>0 and is_equal_approx(paid,expected_fee),"paid fee "+id+choice)
				check(is_equal_approx(old_spirit+restored-p.spirit,expected_fee),"spirit ledger balances payment and recovery "+id+choice)
				if spell.damage>0: check(e.hp<e.maximum("hp"),"spell causes damage "+id+choice)
				if spell.opcode=="sword_screen": check(is_equal_approx(p.sword_screen.value,spell.shield),"screen value "+choice)
				if spell.opcode=="status": check(sim.t01.layers(p,spell.statuses[0].status)>0 or not p.thunder_shields.is_empty(),"self status effect "+id+choice)
				if spell.opcode=="enchant": check(not p.weapon_enchantment.is_empty(),"enchant pending")
				if spell.opcode=="weapon_barrier": check(p.barrier>0,"weapon shield present")
			check(registry.get_item(id).icon_path.ends_with(".webp") and ResourceLoader.exists(registry.get_item(id).icon_path),"spell artwork "+id)

func test_review_revisions() -> void:
	# Measure the actual timer and resource debit, not just the branch dictionary.
	var fast := battle("base.spell.wind_01","疾羽")
	var caster: PartyMemberState = fast.state.teams[0][0]
	check(fast.timeline.full_cd("spell")==3_000_000,"疾羽 retains three-second CD")
	fast.advance(3)
	var spirit := caster.spirit
	fast.t01.forced_rolls.assign([0.0])
	# 2026-11-14 halves the base fee to 2; 疾羽 still only reduces cooldown.
	check(fast.timeline.request("spell") and is_equal_approx(spirit-caster.spirit,2.0),"疾羽 pays two spirit without a branch discount")
	var normal := battle("base.spell.wind_01","透风")
	check(normal.timeline.full_cd("spell")==4_000_000,"透风 keeps four-second CD")
	for choice: String in ["风锋","灵行"]:
		var sim := battle("base.spell.wind_02")
		var p: PartyMemberState = sim.state.teams[0][0]
		var e: PartyMemberState = sim.state.teams[1][0]
		learn(p,"base.cultivation_book.wind_02",1,choice)
		check(not p.inventory.add_item("wind_general","base.cultivation_book.wind_02",Vector2i(3,0)),"general book cannot equip")
		check(is_equal_approx(sim.cultivation.hit_chance(p,e,.7,"base.element.wind",0),.8 if choice=="风锋" else .7),"learned general applies without book or entry delay")
		sim.advance(3)
		var chance := .8 if choice=="风锋" else .7
		check(is_equal_approx(sim.cultivation.hit_chance(p,e,.7,"base.element.wind",3_000_000),chance),"only 风锋 increases active wind accuracy")
		check(is_equal_approx(sim.cultivation.hit_chance(p,e,.7,"base.element.fire",3_000_000),.7),"wind accuracy excludes other elements")
		check(is_equal_approx(sim.cultivation.hit_chance(p,e,.7,"base.element.wind",3_000_000,false),.7),"wind accuracy excludes counter and followup")
		check(is_equal_approx(sim.cultivation.hit_chance(p,e,1.1,"base.element.wind",3_000_000),1.0),"wind accuracy still capped at100")
		check(is_equal_approx(sim.cultivation.hit_chance(e,p,.9,"base.element.fire",3_000_000),.8 if choice=="灵行" else .9),"灵行 keeps ten-point evasion")
		sim.t01.apply_status(e,"失衡",4,p,3_000_000)
		var hp := e.hp
		sim.t01.forced_rolls.assign([.30,0.0])
		sim.cultivation.followup(p,e,registry.get_item("base.map_item.qingshi_short_sword"),20,3_000_000)
		check((e.hp<hp)==(choice=="灵行"),"灵行 still triggers pursuit at30percent roll, 风锋 does not")
	var k := CultivationKnowledge.new()
	var book := "base.cultivation_book.wood_02"
	for stage in range(1,6): check(k.record_achievement(registry.library,book,stage,5),"pending choice never blocks later level")
	var before := k.snapshot()
	check(not k.choose(registry.library,book,4,"启式") and k.snapshot()==before,"link choice rejection leaves progress unchanged")
	check(not k.choose(registry.library,book,5,"万木同息") and k.branch(book,5).is_empty(),"mixed level allows leaving choice empty")
	check(k.choose(registry.library,book,5,"生杀并济"),"implemented alternative can be chosen later")
	var legacy := k.snapshot()
	legacy.learned[book].branches["4"]="启式"
	var restored := CultivationKnowledge.new()
	check(restored.restore(legacy,registry.library,5) and restored.level(book)==5 and restored.branch(book,4).is_empty() and restored.branch(book,5)=="生杀并济","legacy inactive choice becomes pending, valid progress preserved")
	legacy.learned[book].branches["4"]="unknown"
	var preserved := restored.snapshot()
	check(not restored.restore(legacy,registry.library,5) and restored.snapshot()==preserved,"unknown legacy choice still rejected atomically")
	var tianluo := CultivationKnowledge.new()
	for stage in range(1,9): tianluo.record_achievement(registry.library,"base.cultivation_book.wood_05",stage,5)
	check(not tianluo.choose(registry.library,"base.cultivation_book.wood_05",8,"引火召雷"),"spell-specific link choice also unavailable")
	check(tianluo.choose(registry.library,"base.cultivation_book.wood_05",8,"天罗固缚"),"rejected choice does not consume selection opportunity")
	check(not tianluo.choose(registry.library,"base.cultivation_book.wood_05",8,"引火召雷"),"no link selection after active choice")
	for id: String in registry.library.books:
		var text := CultivationDescription.book(registry.get_item(id).combat)
		check(text.contains("修炼点") and text.contains("修炼度升重") and not text.contains("赢得战斗"),"mechanical description identifies site cultivation requirement "+id)
		if id.ends_with("_02"):
			check(text.begins_with("属性总纲（习得生效）") and text.contains("学会相关强化后生效"), "general book heading matches its learned passive: " + id)
	check(CultivationDescription.book(registry.get_item("base.cultivation_book.wood_02").combat).contains("连携系统开放后可用"),"deferred options visible as preview only")
	check(CultivationDescription.book(registry.get_item("base.cultivation_book.wood_03").combat).contains("【学成常驻】"),"specialization persistent label")
	check(CultivationDescription.book(registry.get_item("base.cultivation_book.wood_04").combat).contains("【上阵生效】"),"combat book explains independent spells")

func test_cleansing_wind(lightness: int, capped: bool, hit: bool, surviving_new_layers: int, selected := "") -> void:
	var player := actor("wind.caster")
	var enemy := actor("wind.target")
	learn(player, "base.cultivation_book.wind_05", 8, "乘风")
	check(player.inventory.add_item("cleanse", "base.spell.wind_08", Vector2i.ZERO), "equip Qingfeng Dichen")
	check(player.inventory.add_item("spear", "base.map_item.t01_0006", Vector2i(0, 3)), "equip first eligible weapon")
	check(player.inventory.add_item("bow", "base.map_item.hunting_bow", Vector2i(4, 3)), "equip second eligible weapon")
	var sim := BattleSimulation.new([player], [enemy], registry)
	check(sim.start(), "start Chengfeng encounter")
	sim.timeline.set_all(player, false)
	sim.advance(8.0)
	var at := sim.state.time_usec
	sim.timeline.change_cd("spear", 4_000_000 - sim.timeline.remaining("spear"), at)
	sim.timeline.change_cd("bow", 1_500_000 - sim.timeline.remaining("bow"), at)
	if lightness > 0: check(sim.t01.apply_status(enemy, "轻灵", lightness, enemy, at), "set up opposing lightness")
	if capped: check(sim.t01.apply_status(enemy, "驱散", sim.t01.capacity(player, "驱散"), player, at), "fill existing dispel pool")
	sim.drain_events()
	sim.t01.forced_rolls.assign([0.0 if hit else 1.0])
	if selected.is_empty(): sim.timeline.set_mode("cleanse", true)
	else: check(sim.timeline.request("cleanse", selected), "cast with explicitly selected target")
	var events := sim.drain_events()
	var applied := events.filter(func(e): return e.kind == "status_applied" and e.get("status") == "驱散")
	var accepted := hit and not capped
	var scenario := "light=%d cap=%s hit=%s selected=%s" % [lightness, capped, hit, selected]
	check(sim.state.item_runtime.cleanse.activation_count == 1 and applied.size() == int(accepted), "cast and dispel acceptance " + scenario)
	if accepted and applied.size() == 1:
		check(applied[0].value == 8 and applied[0].replay_added_layers == surviving_new_layers and sim.t01.layers(enemy, "驱散") == surviving_new_layers, "accepted and surviving dispel layers " + scenario)
		check(sim.t01.layers(enemy, "轻灵") == maxi(0, lightness - 8), "opposing layers cancelled " + scenario)
	if capped: check(events.any(func(e): return e.kind == "status_failed" and e.get("reason") == "已达层数上限"), "full pool rejects application")
	check(sim.timeline.remaining("spear") == (2_000_000 if accepted and selected.is_empty() else 4_000_000), "automatic target cooldown " + scenario)
	check(sim.timeline.remaining("bow") == (0 if accepted and selected == "bow" else 1_500_000), "selected target cooldown floors at zero " + scenario)
	if selected == "bow" and lightness == 0:
		sim.advance(8.0)
		at = sim.state.time_usec
		sim.timeline.change_cd("spear", 4_000_000, at)
		sim.timeline.change_cd("bow", 1_500_000, at)
		sim.t01.forced_rolls.assign([0.0])
		sim.timeline.set_mode("cleanse", true)
		check(sim.state.item_runtime.cleanse.activation_count == 2 and sim.timeline.remaining("spear") == 2_000_000 and sim.timeline.remaining("bow") == 1_500_000, "next automatic cast uses board order after a targeted manual cast")

func test_modes_controls() -> void:
	var sim := battle("base.spell.metal_01")
	var p: PartyMemberState = sim.state.teams[0][0]
	sim.advance(4)
	check(sim.state.item_runtime.spell.activation_count==0,"manual at zero waits")
	sim.timeline.set_mode("spell",true)
	check(sim.state.item_runtime.spell.activation_count==1,"auto from ready activates once")
	sim.advance(1)
	var remaining := sim.timeline.remaining("spell")
	sim.timeline.set_mode("spell",false)
	check(sim.timeline.remaining("spell")==remaining,"mode preserves remaining")
	sim.timeline.apply_control(p,"disrupt","all",8_000_000,"source.a",sim.state.time_usec)
	sim.timeline.set_speed("spell","haste",.2,sim.state.time_usec)
	check(is_equal_approx(sim.timeline.timers.spell.speed,.95),"speed additive +20 -25 = .95")
	sim.advance(1)
	check(abs(sim.timeline.remaining("spell")-(remaining-950000))<=1,"disrupt runs old work at .95")
	sim.timeline.clear_control(p,"all",["disrupt"],sim.state.time_usec)
	check(is_equal_approx(sim.timeline.timers.spell.speed,1.2),"clearing disrupt recomputes without resetting")
	sim.timeline.apply_control(p,"disable","items",3_000_000,"a",sim.state.time_usec)
	check(sim.timeline.blocked("weapon",sim.state.time_usec) and not sim.timeline.blocked("spell",sim.state.time_usec),"disable only items")
	sim.timeline.apply_control(p,"silence","spells",3_000_000,"a",sim.state.time_usec)
	sim.advance(1)
	sim.timeline.apply_control(p,"silence","spells",3_000_000,"b",sim.state.time_usec)
	check(sim.timeline.controls[p.id+":silence:spells"].source=="b","latest source owns silence")
	sim.timeline.cleanse(p,sim.state.time_usec)
	check(sim.timeline.blocked("spell",sim.state.time_usec),"ordinary cleanse cannot clear silence")
	sim.timeline.clear_control(p,"spells",["silence"],sim.state.time_usec)
	check(sim.timeline.remaining("spell")==sim.timeline.full_cd("spell"),"early clear restarts complete CD")
	sim.timeline.apply_control(p,"root","weapons",2_000_000,"root",sim.state.time_usec)
	check(sim.timeline.blocked("weapon",sim.state.time_usec) and not sim.timeline.blocked("spell",sim.state.time_usec),"root only weapons")
	sim.timeline.apply_control(p,"weakness","all",5_000_000,"weak",sim.state.time_usec)
	check(p.temporary_effects.has("weakness"),"weakness active")
	sim.timeline.cleanse(p,sim.state.time_usec)
	check(not p.temporary_effects.has("weakness"),"cleanse weakness")

func test_special() -> void:
	var sim := battle("base.spell.metal_07","返锋")
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	sim.cultivation.add_barrier(p,20,"other")
	sim.advance(8)
	check(sim.timeline.request("spell"),"cast weapon barrier")
	var attributed := sim.cultivation.barrier_from(p,"base.spell.metal_07")
	var old := p.barrier
	sim.t01.forced_rolls.assign([0.0,.99])
	check(sim.timeline.request("weapon"),"use return edge")
	check(is_equal_approx(old-p.barrier,sim.t01.q(attributed*.5)),"return edge spends own source only")
	check(is_equal_approx(sim.cultivation.barrier_from(p,"other"),20),"other shield untouched")
	check(p.return_edge.is_empty(),"return edge single use")
	var thunder := battle("base.spell.thunder_03")
	p=thunder.state.teams[0][0]; e=thunder.state.teams[1][0]
	thunder.advance(8)
	thunder.t01.apply_status(e,"雷印",10,p,8_000_000)
	thunder.t01.apply_status(e,"连环",5,p,8_000_000)
	thunder.t01.forced_rolls.assign([0.0])
	thunder.timeline.request("spell")
	check(thunder.t01.layers(e,"雷印")==0 and thunder.t01.layers(e,"连环")==4,"chain spell one strike plus extra chain")
	var extra := battle("base.spell.water_02","裂冰")
	p=extra.state.teams[0][0]; e=extra.state.teams[1][0]
	e.armor_capacity_sources.test=100; e.armor=100
	extra.advance(6); extra.t01.forced_rolls.assign([0.0]); extra.timeline.request("spell")
	check(is_equal_approx(e.armor,100),"crack ice leaves armor intact during flight")
	extra.advance(float(registry.library.spell_timelines["base.spell.water_02"].impactMs) / 1000)
	check(is_equal_approx(e.armor,59.4),"crack ice 31.2 normal + 9.4 armor-only")
	var many := battle()
	p=many.state.teams[0][0]
	for i in range(2,6): p.inventory.add_item("w"+str(i),"base.map_item.qingshi_short_sword",Vector2i(i,3))
	check(is_equal_approx(many.t01.costs(p,registry.get_item("base.map_item.qingshi_short_sword"),0).x,4.0),"five weapons 200 percent of two stamina")

func test_prepared() -> void:
	var sim := battle("base.spell.wind_05","留风")
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	sim.advance(8)
	var hp := p.hp
	var spirit := p.spirit
	sim.t01.forced_rolls.assign([0.0,.99])
	sim.timeline.request("enemy_weapon")
	check(p.hp==hp and is_equal_approx(spirit-p.spirit,3),"ready dodge avoids hit and pays three spirit on trigger")
	check(sim.t01.layers(p,"轻灵")==4,"dodge success produces agility")
	check(sim.timeline.remaining("spell")==8_000_000,"dodge restarts CD after actual trigger")
	var force := battle("base.spell.earth_06")
	p=force.state.teams[0][0]; e=force.state.teams[1][0]
	force.advance(10)
	force.t01.apply_status(e,"疲惫",10,p,10_000_000)
	force.t01.forced_rolls.assign([0.0])
	force.timeline.request("weapon")
	check(force.state.item_runtime.spell.activation_count==1 and force.t01.layers(e,"疲惫")==10,"forced critical does not consume fatigue")
	# Sword base 2 + 镇脉诀 50% = 3. Test one tenth below and exactly at cost.
	for stamina: float in [2.9,3.0]:
		var tax := battle("base.spell.earth_07")
		p=tax.state.teams[0][0]; e=tax.state.teams[1][0]
		tax.advance(10)
		e.stamina=stamina
		var hp_before := p.hp
		var spirit_before := p.spirit
		tax.t01.forced_rolls.assign([0.0,.99])
		tax.timeline.request("enemy_weapon")
		if stamina<3.0:
			check(p.hp==hp_before and e.stamina==stamina and tax.state.item_runtime.enemy_weapon.activation_count==0,"tax interrupts unaffordable cast without enemy payment")
		else:
			check(p.hp<hp_before and e.stamina==0 and tax.state.item_runtime.enemy_weapon.activation_count==1,"tax allows exact payment without charging newly applied injury")
		check(tax.t01.layers(e,"重伤")==3,"tax applies injury whether payment succeeds or fails")
		check(tax.timeline.remaining("enemy_weapon")==5_500_000,"taxed weapon restarts full CD")
		check(tax.state.item_runtime.spell.activation_count==1 and is_equal_approx(spirit_before-p.spirit,5),"tax pays its own fee once")

func finish() -> void:
	print("CULTIVATION CHECKS %d; FAILURES %d" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)

func add_spell(sim: BattleSimulation, member: PartyMemberState, id: String, key: String, cell: Vector2i, choice := "") -> void:
	var raw: Dictionary = registry.library.spells[id]
	learn(member,raw.book_id,int(raw.learned_at_book_level)+1,choice)
	member.inventory.locked=false
	check(member.inventory.add_item(key,id,cell),"additional spell placed "+id)
	sim.attach(member,0 if member==sim.state.teams[0][0] else 1,key,false)
	sim.timeline.set_mode(key,false)

func test_boundaries() -> void:
	var sim := battle()
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	# Approved short sword base fee 2; each additional weapon adds 25%.
	var expected := [2.0,2.5,3.0,3.5,4.0]
	for n in 5:
		if n>0: check(p.inventory.add_item("extra"+str(n),"base.map_item.qingshi_short_sword",Vector2i(n,3)),"weapon limit removed "+str(n+1))
		check(is_equal_approx(sim.t01.costs(p,registry.get_item("base.map_item.qingshi_short_sword"),0).x,expected[n]),"weapon fee "+str(n+1))
	check(not sim.timeline.apply_control(p,"typo","all",3_000_000,"a",0) and not sim.timeline.error.is_empty(),"unknown control rejected explicitly")
	check(not sim.timeline.apply_control(p,"disable","all",3_000_000,"a",0),"disable cannot include spells")
	check(sim.timeline.block_next_round("weapon",0),"voucher during countdown")
	check(not sim.timeline.block_next_round("weapon",0) and not sim.timeline.error.is_empty(),"undecided multi voucher rejected")
	p.stamina=0
	sim.advance(5.5)
	check(sim.timeline.remaining("weapon")==5_500_000 and not sim.timeline.timers.weapon.get("block_next",false),"voucher at zero consumed without affordable target")
	p.stamina=100
	sim.advance(5.5)
	check(sim.timeline.block_next_round("weapon",sim.state.time_usec) and sim.timeline.remaining("weapon")==0,"ready voucher waits for application")
	check(sim.timeline.request("weapon") and sim.state.item_runtime.weapon.activation_count==0 and sim.timeline.remaining("weapon")==5_500_000,"ready voucher cancels one application")
	sim.timeline.apply_control(p,"freeze","all",2_000_000,"f",sim.state.time_usec)
	var work := sim.timeline.remaining("weapon")
	sim.advance(1)
	check(sim.timeline.remaining("weapon")==work,"freeze preserves remaining work")
	sim.timeline.clear_control(p,"all",["freeze"],sim.state.time_usec)
	sim.advance(1)
	check(sim.timeline.remaining("weapon")==work-1_000_000,"release resumes work")
	var exhausted := battle()
	exhausted.state.teams[0][0].stamina=0; exhausted.state.teams[1][0].stamina=0
	exhausted.advance(.1)
	check(exhausted.state.result=="draw","resource exhausted board draws")
	var paralysis := battle()
	p=paralysis.state.teams[0][0]
	p.paralyzed_until=6_000_000
	paralysis.advance(5.5)
	check(paralysis.timeline.remaining("weapon")==5_500_000,"paralysis skips round exactly at zero")
	var equal := battle()
	equal.state.teams[0][0].paralyzed_until=5_500_000
	equal.timeline.set_mode("weapon",true); equal.advance(5.5)
	check(equal.state.item_runtime.weapon.activation_count==1,"paralysis expires before simultaneous activation")
	var command := battle("base.spell.metal_06","疾御")
	p=command.state.teams[0][0]
	command.advance(6)
	command.timeline.change_cd("weapon",3_000_000,command.state.time_usec)
	var old_cd := command.timeline.remaining("weapon")
	var old_spirit := p.spirit
	command.t01.forced_rolls.assign([0.0,.99])
	check(command.timeline.request("spell","weapon"),"manual command chooses eligible weapon")
	check(command.timeline.remaining("weapon")==old_cd and command.state.item_runtime.weapon.activation_count==0,"external command preserves weapon cycle")
	check(is_equal_approx(old_spirit-p.spirit,2.3),"fast command pays 3 times 75 percent rounded to one decimal")
	var union := battle("base.spell.metal_08","主兵")
	p=union.state.teams[0][0]
	p.inventory.add_item("second","base.map_item.qingshi_short_sword",Vector2i(1,3)); union.attach(p,0,"second",false); union.timeline.set_mode("second",false)
	union.advance(6)
	old_cd=union.timeline.remaining("weapon")
	# Two weapons: each 2 * 1.25 * .5 = 1.25 -> 1.3, total 2.6.
	p.stamina=2.5
	old_spirit=p.spirit
	check(not union.timeline.request("spell") and p.stamina==2.5 and p.spirit==old_spirit and union.state.item_runtime.spell.activation_count==0,"union cannot round the combined 2.5 instead of each participant fee")
	p.stamina=2.6
	union.t01.forced_rolls.assign([0.0,.99])
	check(union.timeline.request("spell") and p.stamina==0,"union charges two separately rounded half fees once")
	check(union.timeline.remaining("weapon")==old_cd and union.state.item_runtime.second.activation_count==0,"union preserves participant CDs")
	# 听风步 base 3 + 镇脉诀 50% = 4.5; both cases can pay the untaxed fee.
	for spirit: float in [4.4,4.5]:
		var tax := battle("base.spell.earth_07")
		p=tax.state.teams[0][0]; e=tax.state.teams[1][0]
		add_spell(tax,e,"base.spell.wind_05","enemy_dodge",Vector2i(2,0))
		tax.advance(10)
		e.spirit=spirit
		tax.t01.forced_rolls.assign([0.0,.99])
		var old_hp := e.hp
		var spirit_before := p.spirit
		tax.timeline.request("weapon")
		if spirit<4.5:
			check(e.hp<old_hp and e.spirit==spirit and tax.state.item_runtime.enemy_dodge.activation_count==0,"tax cancels unaffordable prepared dodge before effect")
		else:
			check(e.hp==old_hp and e.spirit==0 and tax.state.item_runtime.enemy_dodge.activation_count==1,"taxed prepared dodge succeeds at exact payment threshold")
		check(tax.t01.layers(e,"重伤")==3,"tax applies injury to prepared dodge on either payment outcome")
		check(tax.state.item_runtime.spell.activation_count==1 and is_equal_approx(spirit_before-p.spirit,5) and tax.timeline.remaining("enemy_dodge")==8_000_000,"tax paid once and prepared restarts")
	var guard := battle("base.spell.earth_05","蓄岳")
	p=guard.state.teams[0][0]; e=guard.state.teams[1][0]
	guard.advance(8)
	guard.t01.apply_status(p,"坚韧",10,p,8_000_000)
	guard.t01.forced_rolls.assign([0.0,.01])
	guard.timeline.request("enemy_weapon")
	check(guard.t01.layers(p,"坚韧")==14,"guard bypasses tenacity consume then grants4")
	# Sword 6 * (unarmored slash 1.2 - guard .2) = 6, with no critical multiplier.
	check(is_equal_approx(p.maximum("hp")-p.hp,6.0),"guard suppresses critical and applies20 percent reduction: "+str(p.maximum("hp")-p.hp))
	var disabled := battle("base.spell.wind_05")
	p=disabled.state.teams[0][0]
	disabled.timeline.set_enabled("spell",false); disabled.advance(8)
	check(disabled.cultivation.prepared(p,"dodge",8_000_000).is_empty(),"prepared off ignores trigger")
	disabled.timeline.set_enabled("spell",true); p.spirit=0
	check(disabled.cultivation.prepared(p,"dodge",8_000_000).is_empty(),"prepared short of resource remains waiting")
	p.spirit=3
	check(disabled.cultivation.prepared(p,"dodge",8_000_000)=="spell","resource restored reopens eligible trigger")

func test_shared_resource_order() -> void:
	var sword := "base.map_item.qingshi_short_sword"
	for balance: float in [4.9, 5.0]:
		var player := actor("player")
		var enemy := actor("enemy")
		check(player.inventory.add_item("last", sword, Vector2i(3,0)), "place later sword first")
		check(player.inventory.add_item("first", sword, Vector2i.ZERO), "place earlier sword second")
		check(enemy.inventory.add_item("opponent", sword, Vector2i.ZERO), "opponent keeps shortfall encounter active")
		var sim := BattleSimulation.new([player], [enemy], registry)
		sim.timeline.set_mode("opponent", false)
		check(sim.start(), "start shared stamina encounter")
		player.stamina = balance
		sim.advance(5.5)
		var both := balance == 5.0
		var failures_at_cd := sim.drain_events().filter(func(event): return event.kind == "item_activation_failed" and event.reason == "insufficient_resources" and event.at_usec == 5_500_000)
		check(sim.state.item_runtime.first.activation_count == 1 and sim.state.item_runtime.last.activation_count == int(both), "pay 2.5 per sword from left to right")
		check(player.stamina == (0.0 if both else 2.4) and sim.timeline.remaining("last") == 5_500_000, "shared stamina and second sword rotation")
		check(failures_at_cd.size() == int(not both) and (both or failures_at_cd[0].instance_id == "last"), "only the later unaffordable sword reports failure")
	for sword_first in [true, false]:
		var player := actor("player")
		learn(player, "base.cultivation_book.fire_04", 1)
		var upper := Vector2i(3, 0)
		var lower := Vector2i(0, 2)
		check(player.inventory.add_item("sword", "base.map_item.expansion_zhuofengjian", upper if sword_first else lower), "equip Zhuofeng sword")
		check(player.inventory.add_item("spell", "base.spell.fire_01", lower if sword_first else upper), "equip fire blade")
		var sim := BattleSimulation.new([player], [actor("enemy")], registry)
		check(sim.start() and sim.timeline.change_cd("spell", 1_500_000, 0), "align both actions at 5.5s")
		player.stamina = 10
		player.spirit = 2.9
		sim.advance(5.5)
		check(sim.state.item_runtime.sword.activation_count == int(sword_first) and sim.state.item_runtime.spell.activation_count == int(not sword_first), "upper row gets shared spirit first")
		check(player.stamina == (7.0 if sword_first else 10.0) and player.spirit == (1.9 if sword_first else 0.9), "only the winning action pays")
		check(sim.timeline.remaining("sword") == 5_500_000 and sim.timeline.remaining("spell") == (0 if sword_first else 4_000_000), "unaffordable automatic weapon rotates, spell stays ready")
		var missed := sim.drain_events().filter(func(event): return event.kind == "item_activation_failed" and event.instance_id == "sword" and event.reason == "insufficient_resources" and event.at_usec == 5_500_000)
		check(missed.size() == int(not sword_first), "failed weapon rotation reported exactly once")

func test_taxed_weapon_union() -> void:
	for spirit: float in [9.4, 9.5]:
		var sim := battle("base.spell.earth_07")
		var collector: PartyMemberState = sim.state.teams[0][0]
		var payer: PartyMemberState = sim.state.teams[1][0]
		add_spell(sim, payer, "base.spell.metal_08", "union", Vector2i.ZERO)
		check(payer.inventory.add_item("second", "base.map_item.expansion_zhuofengjian", Vector2i(3,0)), "equip a participating weapon with a spirit fee")
		sim.attach(payer, 1, "second", false)
		sim.timeline.set_mode("second", false)
		sim.advance(10)
		var affordable := spirit == 9.5
		payer.spirit = spirit
		var stamina := payer.stamina
		var tax_spirit := collector.spirit
		var hp := collector.hp
		sim.t01.forced_rolls.assign([0.0, .99])
		sim.timeline.request("union")
		var events := sim.drain_events()
		var interrupts := events.filter(func(event): return event.kind == "cast_interrupted" and event.item_id == "base.spell.metal_08")
		check(interrupts.size() == int(not affordable) and sim.state.item_runtime.union.activation_count == int(affordable), "taxed union resolves once at the full threshold")
		check(payer.spirit == (0.0 if affordable else spirit) and is_equal_approx(stamina - payer.stamina, 3.2 if affordable else 0.0), "union pays the taxed spell and both separately rounded participant fees")
		check((collector.hp < hp) == affordable and sim.state.item_runtime.enemy_weapon.activation_count == 0 and sim.state.item_runtime.second.activation_count == 0, "only the funded union delivers its combined attack")
		check(tax_spirit - collector.spirit == 5 and sim.state.item_runtime.spell.activation_count == 1 and sim.t01.layers(payer, "重伤") == 3, "collector pays once on either outcome")

func test_fatigue_damage() -> void:
	for scenario in ["normal", "retained", "no critical", "no fatigue", "forced critical"]:
		var forced: bool = scenario == "forced critical"
		var sim := battle("base.spell.earth_06" if forced else "")
		var player: PartyMemberState = sim.state.teams[0][0]
		var enemy: PartyMemberState = sim.state.teams[1][0]
		var book := "base.cultivation_book.earth_03"
		learn(player, book, 5, "疲势崩裂")
		if scenario == "retained": check(player.knowledge.choose(registry.library, book, 1, "疲势难消"), "learn reduced fatigue consumption")
		sim.advance(10.0 if forced else 5.5)
		var initial := 0 if scenario == "no fatigue" else 9
		if initial > 0: sim.t01.apply_status(enemy, "疲惫", initial, player, sim.state.time_usec)
		sim.t01.forced_rolls.assign([0.0, .99 if scenario == "no critical" else 0.0])
		check(sim.timeline.request("weapon"), "strike target for fatigue damage")
		if forced: check(sim.state.item_runtime.spell.activation_count == 1, "Poyue actually forces this critical")
		var spent := 4 if scenario == "normal" else 3 if scenario == "retained" else 0
		var damage := sim.drain_events().filter(func(event): return event.kind == "damage" and event.get("label") == "疲势崩裂")
		check(sim.t01.layers(enemy, "疲惫") == initial - spent, "fatigue actually spent " + scenario)
		# Unarmored targets take 120% spell damage, after the base 2 per spent layer.
		check(damage.size() == int(spent > 0) and (spent == 0 or is_equal_approx(damage[0].value, 2 * spent * 1.2)), "unarmored derived damage follows actual fatigue consumed " + scenario)

func test_branch_health_damage() -> void:
	for row in [["water_01", "凝锋", 27.5, 38.5], ["water_04", "断江", 28.8, 40.3],
			["fire_01", "烈锋", 27.5, 38.5], ["wind_04", "贯日", 28.8, 40.3]]:
		var id: String = "base.spell." + row[0]
		var sim := battle(id, row[1])
		var caster: PartyMemberState = sim.state.teams[0][0]
		var target: PartyMemberState = sim.state.teams[1][0]
		var spell := sim.cultivation.data(caster, registry.get_item(id))
		# Start after the ordinary spell damage modifier: 50 at the shield.
		var source := {"spell":spell, "primary":true, "adjusted":true}
		for sample in [[40.0, 35.0, 0.0], [35.0, 35.0, 0.0], [10.0, 10.0, row[2]], [0.0, 0.0, row[3]]]:
			target.barrier = 50
			target.armor = sample[0]
			var hp := target.hp
			sim.drain_events()
			var result := sim.t01.damage(caster, target, 50, "法术型", spell.element, 0, source, true, {})
			check(is_equal_approx(target.barrier, 35.0) and is_equal_approx(target.armor, sample[0]-sample[1]), "ordinary shield and armor loss: %s %s" % [row[1], sample[0]])
			check(is_equal_approx(result.hp_loss, sample[2]) and is_equal_approx(hp-target.hp, sample[2]), "only HP share is amplified: %s %s" % [row[1], sample[0]])
			var hits := sim.drain_events().filter(func(e): return e.kind == "damage")
			check(hits.size() == 1 and is_equal_approx(hits[0].value, sample[2]) and is_equal_approx(hits[0].armor_absorbed, sample[1]) and is_equal_approx(hits[0].shield_absorbed, 15.0), "one hit reports actual losses")
		target.armor = 0
		target.barrier = 0
		var secondary := source.merged({"primary":false}, true)
		var extra := sim.t01.damage(caster, target, 50, "法术型", spell.element, 0, secondary, false, {})
		check(is_equal_approx(extra.hp_loss, 50.0), "secondary damage does not inherit " + str(row[1]))
		if id == "base.spell.fire_01":
			sim.t01.apply_status(target, "破甲", 10, caster, 0)
			target.armor = 50
			target.barrier = 50
			var bypass := sim.t01.damage(caster, target, 50, "法术型", "base.element.fire", 0, source, true, {})
			check(is_equal_approx(bypass.armor_loss, 31.5) and is_equal_approx(bypass.hp_loss, 3.9), "existing fire bypass amplifies only the 3.5 HP share")
			target.armor = 0
			target.barrier = 0
			target.hp = 7
			var lethal := sim.t01.damage(caster, target, 50, "法术型", "base.element.fire", 0, source, true, {})
			check(lethal.hp_loss == 7.0 and target.hp == 0.0, "overkill capped at remaining HP")
	var ice := battle("base.spell.water_02", "裂冰")
	var owner: PartyMemberState = ice.state.teams[0][0]
	var enemy: PartyMemberState = ice.state.teams[1][0]
	var ice_spell := ice.cultivation.data(owner, registry.get_item("base.spell.water_02"))
	# Initial armor, base armor loss, extra armor loss, HP loss, for a 20-point hit.
	for sample in [[30, 20, 6, 0], [24, 20, 4, 0], [20, 20, 0, 0], [10, 10, 0, 10], [0, 0, 0, 20]]:
		enemy.armor = sample[0]
		var hp := enemy.hp
		ice.drain_events()
		var hit := ice.t01.damage(owner, enemy, 20, "法术型", "base.element.water", 0, {"spell":ice_spell,"primary":true,"adjusted":true}, true, {})
		var extra_loss := 0.0
		for event in ice.drain_events():
			if event.kind == "armor_only": extra_loss += event.value
		check(hit.armor_loss == sample[1] and extra_loss == sample[2] and enemy.armor == sample[0] - sample[1] - sample[2], "裂冰 spends only armor remaining after base damage: %s" % sample[0])
		check(hit.hp_loss == sample[3] and hp - enemy.hp == sample[3], "裂冰 permits only ordinary overflow to reach HP: %s" % sample[0])

func test_shield_order() -> void:
	var sim := battle()
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	sim.advance(6)
	p.hp=1; e.hp=1
	p.sword_screen={"value":1.0,"absorption":.4,"counter":15.0}
	sim.t01.forced_rolls.assign([0.0,.99,0.0])
	sim.timeline.request("enemy_weapon")
	check(e.hp==0 and p.hp==1,"broken screen counter kills attacker before lethal remainder")
	var mixed := battle("base.spell.fire_03")
	p=mixed.state.teams[0][0]; e=mixed.state.teams[1][0]
	mixed.advance(8)
	mixed.t01.apply_status(e,"灼烧",5,p,8_000_000)
	e.thunder_shields.assign([1.0]); mixed.cultivation.add_barrier(e,30,"other")
	mixed.t01.forced_rolls.assign([0.0])
	mixed.timeline.request("spell")
	mixed.advance(float(registry.library.spell_timelines["base.spell.fire_03"].impactMs) / 1000)
	check(e.thunder_shields.is_empty() and e.barrier==30,"burst shares original special-shield type and cannot switch to barrier")
	var replacement := battle("base.spell.metal_03","返剑")
	p=replacement.state.teams[0][0]; e=replacement.state.teams[1][0]
	learn(p,"base.cultivation_book.thunder_03",3,"盾破留印")
	replacement.settlement_interval_usec = 500_000
	e.inventory.locked = false
	check(e.inventory.add_item("pill", "base.map_item.t01_0026", Vector2i(3,0)), "equip Jinchuang powder before paralysis")
	replacement.attach(e, 1, "pill", false)
	replacement.advance(8)
	replacement.t01.apply_status(p, "雷蕴", 20, p, 8_000_000)
	check(p.thunder_shields.size() == 2 and replacement.timeline.remaining("pill") == 0, "two converted shields and a ready healing pill")
	check(replacement.timeline.request("spell"), "cast sword screen over both shields")
	check(p.thunder_shields.is_empty() and e.paralyzed_until==10_000_000 and replacement.t01.layers(e,"雷印")==0,"replacement only total paralysis, no broken-shield responses")
	replacement.advance(.5)
	replacement.t01.forced_rolls.assign([0.0, .99])
	check(replacement.timeline.request("weapon"), "strike while enemy is paralyzed")
	var wounded_hp := e.hp
	replacement.advance(1)
	check(wounded_hp < e.maximum("hp") and e.hp == wounded_hp and not e.inventory.get_instance("pill").is_empty(), "ready pill waits while wounded through 9.5s")
	replacement.advance(.5)
	var doses := replacement.drain_events().filter(func(event): return event.kind == "pill_used" and event.item_id == "base.map_item.t01_0026")
	check(doses.size() == 1 and doses[0].at_usec == 10_000_000 and e.hp > wounded_hp and e.inventory.get_instance("pill").is_empty(), "ready pill heals exactly at sword screen paralysis expiry")
	var kill := battle("base.spell.wood_04","枯荣夺生")
	p=kill.state.teams[0][0]; e=kill.state.teams[1][0]
	kill.advance(10); e.hp=20; kill.t01.forced_rolls.assign([0.0])
	kill.timeline.request("spell")
	kill.advance(registry.library.spell_timelines["base.spell.wood_04"].impact_usec / 1000000.0)
	var kill_events := kill.drain_events()
	check(kill.state.result == "victory" and kill_events.back().kind == "finished" and kill_events.any(func(event): return event.kind == "status_applied" and event.target_id == p.id and event.status == "生机" and event.value == 2), "lethal hit grants self feedback before terminal cleanup")

func test_thunder_lethal() -> void:
	var thunder := battle("base.spell.thunder_01")
	var p: PartyMemberState = thunder.state.teams[0][0]
	var e: PartyMemberState = thunder.state.teams[1][0]
	learn(p,"base.cultivation_book.thunder_03",5,"双霆引印")
	thunder.advance(4); e.hp=25; thunder.t01.apply_status(e,"雷印",20,p,4_000_000); thunder.t01.forced_rolls.assign([0.0])
	check(thunder.timeline.request("spell"), "launch into 20 existing thunder marks")
	thunder.advance(0.299999)
	check(e.hp == 25 and thunder.t01.layers(e,"雷印") == 20 and not thunder.state.is_finished(), "existing marks cannot trigger before arrival")
	thunder.advance(0.000001)
	var spent_marks := thunder.drain_events().filter(func(event): return event.kind == "status_consumed" and event.target_id == e.id and event.status == "雷印")
	check(thunder.state.result == "victory" and e.hp == 0 and spent_marks.size() == 1 and spent_marks[0].value == 10, "double lightning first strike kills, no second10 consumed")

func test_book_rules() -> void:
	var sim := battle("base.spell.metal_01")
	var p: PartyMemberState = sim.state.teams[0][0]
	learn(p,"base.cultivation_book.metal_02",1,"锐金")
	check(sim.cultivation.general(p,"metal",1,"锐金"),"learned general active without original book")
	check(not p.inventory.add_item("general","base.cultivation_book.metal_02",Vector2i(3,0)),"original book cannot enter board")
	sim.advance(3)
	check(sim.cultivation.general(p,"metal",1,"锐金"),"general active after entry")
	sim.timeline.apply_control(p,"disable","items",3_000_000,"enemy",3_000_000)
	check(sim.cultivation.general(p,"metal",1,"锐金"),"item disable does not remove learned passive")
	learn(p,"base.cultivation_book.metal_03",1,"回锋")
	check(sim.cultivation.spec(p,"metal",1,"回锋"),"specialization passive requires no book slot")
	var k := CultivationKnowledge.new()
	check(k.acquire(registry.library,"base.cultivation_book.metal_04") and k.level("base.cultivation_book.metal_04")==0,"acquire at zero without free spell")
	var copy := CultivationKnowledge.new()
	check(copy.restore(k.snapshot(),registry.library,4) and copy.learned.has("base.cultivation_book.metal_04"),"zero-stage acquisition survives reload")
	check(not copy.restore({"version":1,"learned":{"bad.id":{"level":0,"branches":{}}}},registry.library,4),"unknown zero-stage book rejected")
	var bag := InventoryState.new(registry,Vector2i(3,3))
	check(not bag.add_item("vertical","base.cultivation_book.metal_04",Vector2i(2,1),true),"rotated book also forbidden")
	check(bag.available_cells("base.cultivation_book.metal_04").is_empty(),"book has no deployment cells")
	check(bag.add_item("spell","base.spell.metal_01",Vector2i.ZERO),"independent spell still deploys")
	var bad: Dictionary = registry.library.spells["base.spell.metal_01"].duplicate(true)
	bad.silent_new_effect=10
	check(not CultivationLibrary.validate_spell(bad),"unknown spell property rejected")
	bad.erase("silent_new_effect"); bad.opcode="unknown"
	check(not CultivationLibrary.validate_spell(bad),"unknown opcode rejected")

func test_attribution_and_weights() -> void:
	var sim := battle()
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	sim.cultivation.add_barrier(p,20,"base.spell.metal_07")
	sim.cultivation.add_barrier(p,30,"orb")
	sim.cultivation.spend_barrier(p,10)
	check(p.barrier==40 and sim.cultivation.barrier_from(p,"base.spell.metal_07")==20 and sim.cultivation.barrier_from(p,"orb")==20,"approved other origins consumed before weapon barrier")
	sim.cultivation.spend_barrier(p,25)
	check(p.barrier==15 and sim.cultivation.barrier_from(p,"base.spell.metal_07")==15,"weapon origin consumed only after all other origins")
	var body := ItemData.new({"id":"test.armor.body","name":"测试身甲","type":"armor","category":"armor","tags":[],"effects":[],"size":[1,1],"cooldown":0,"armor_type":"轻甲","armor_slot":"身甲","element":"base.element.water"})
	var shield := ItemData.new({"id":"test.armor.shield","name":"测试盾","type":"armor","category":"armor","tags":[],"effects":[],"size":[2,1],"cooldown":0,"armor_type":"重甲","armor_slot":"盾","element":"base.element.none"})
	registry._items[body.id]=body; registry._items[shield.id]=shield
	p.inventory.add_item("earlier_shield",shield.id,Vector2i.ZERO)
	p.inventory.add_item("later_body",body.id,Vector2i(0,1))
	sim.t01.refresh_equipment(p)
	check(p.armor_type=="重甲","all weighted scores tied: earlier shield wins row scan")
	check(p.defense_element=="base.element.none","equal element weights independently scan NONE first")
	p.inventory.take("later_body")
	var other := ItemData.new({"id":"test.armor.other","name":"测试轻盾","type":"armor","category":"armor","tags":[],"effects":[],"size":[2,1],"cooldown":0,"armor_type":"轻甲","armor_slot":"盾"})
	registry._items[other.id]=other
	p.inventory.add_item("other",other.id,Vector2i(2,0))
	sim.t01.refresh_equipment(p)
	check(not p.armor_choice_required and p.armor_type=="重甲","complete tie resolves automatically by row scan")
	p.armor_choice="轻甲"; sim.t01.refresh_equipment(p)
	check(not p.armor_choice_required and p.armor_type=="重甲","legacy manual choice does not override weighted selection")
	for lethal: bool in [true,false]:
		var mixed := battle()
		p=mixed.state.teams[0][0]; e=mixed.state.teams[1][0]
		learn(e,"base.cultivation_book.thunder_03",5,"雷罡反震")
		mixed.advance(6)
		p.weapon_enchantment={"ratio":.5}
		p.hp=1 if lethal else 20
		e.thunder_shields.assign([5.0,100.0] if lethal else [2.0,3.0,100.0])
		mixed.drain_events()
		mixed.t01.forced_rolls.assign([0.0,.99,0.0])
		mixed.timeline.request("weapon")
		if lethal:
			check(p.hp==0 and e.hp==e.maximum("hp"),"shield reflection stops entire mixed attack before HP stage")
		else:
			# Reflect the entire 6.5 absorbed, including the unbroken final layer:
			# 6.5 * .5 * 1.2 = 3.9. The original attack's 4.3 continues.
			check(is_equal_approx(p.hp,16.1) and is_equal_approx(e.maximum("hp")-e.hp,4.3),"nonlethal reflection uses total shield loss and resumes remaining damage")
		# Sword 6*1.2 + enchant (6*.5)*1.2 = 10.8; .6 absorption -> 6.5.
		var events := mixed.drain_events()
		if lethal:
			check(mixed.state.result == "defeat" and events.any(func(event): return event.kind == "shield_interrupted" and event.target_id == e.id and is_equal_approx(event.value, 6.5)), "lethal reflection accounts for full shield loss before cleanup")
		else:
			check(e.thunder_shields.size()==1 and is_equal_approx(e.thunder_shields[0],98.5),"reflection consumes full shield loss across both packets")
		var reflections := 0
		for event: Dictionary in events:
			if event.kind=="attack_started" and event.get("label")=="雷罡反震": reflections+=1
		check(reflections==1,"one reflection even when the attack breaks multiple shield layers")
	var frost := battle("base.spell.water_01","覆霜")
	p=frost.state.teams[0][0]; e=frost.state.teams[1][0]
	learn(p,"base.cultivation_book.water_03",1,"初霜")
	frost.advance(4); frost.t01.apply_status(e,"润脉",3,e,4_000_000)
	frost.t01.forced_rolls.assign([0.0])
	frost.timeline.request("spell")
	frost.advance(0.4)
	check(frost.t01.layers(e,"寒霜")==1 and e.frozen_until==0,"initial frost bonus survives cancellation but cannot trigger in same attack")

func test_passives_and_recovery() -> void:
	for branch: String in ["", "深蚀", "回流"]:
		for remaining: float in [0.0, 1.0, 12.0]:
			var drain := battle("base.spell.water_05", branch)
			var caster: PartyMemberState = drain.state.teams[0][0]
			var target: PartyMemberState = drain.state.teams[1][0]
			drain.advance(4)
			caster.spirit = 10
			target.spirit = 15
			drain.t01.forced_rolls.assign([0.0])
			check(drain.timeline.request("spell"), "cast spirit drain " + branch)
			drain.advance(0.333332)
			check(target.spirit == 15 and caster.spirit == 8, "only the fee is paid during flight")
			target.spirit = remaining
			drain.advance(0.000001)
			var taken := minf(remaining, 9.0 if branch == "深蚀" else 6.0)
			check(is_equal_approx(target.spirit, remaining - taken), "drain reads spirit at contact " + branch)
			check(is_equal_approx(caster.spirit, 8.0 + (taken * 0.5 if branch == "回流" else 0.0)), "回流 restores half the actual drain")
	var sim := battle()
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	learn(p,"base.cultivation_book.wood_03",5,"生生不息")
	p.knowledge.choose(registry.library,"base.cultivation_book.wood_03",2,"养生")
	p.knowledge.choose(registry.library,"base.cultivation_book.wood_03",4,"生息绵长")
	p.hp=p.maximum("hp")-6
	sim.t01.apply_status(p,"生机",10,p,0)
	sim.advance(1)
	check(p.hp==p.maximum("hp") and is_equal_approx(p.barrier,3.5),"life 30 percent strengthening;13 heal uses6, overflow7 creates3.5 shield")
	var old_barrier := p.barrier
	sim.advance(1)
	check(p.barrier==old_barrier,"life starting full gives no overflow shield")
	var resources := battle()
	p=resources.state.teams[0][0]
	learn(p,"base.cultivation_book.water_03",3,"盈流成护")
	resources.t01.apply_status(p,"润脉",10,p,0)
	resources.advance(1)
	check(p.barrier==10,"both resources full convert20 directly at50 percent")
	var frost := battle("base.spell.water_01","覆霜")
	p=frost.state.teams[0][0]; e=frost.state.teams[1][0]
	learn(p,"base.cultivation_book.water_03",4,"玄霜")
	p.knowledge.choose(registry.library,"base.cultivation_book.water_03",3,"霜回活水")
	frost.advance(4); frost.t01.forced_rolls.assign([0.0]); frost.timeline.request("spell")
	check(e.frozen_until==0 and frost.t01.layers(p,"润脉")==0,"moon blade waits for contact before freeze and recovery")
	frost.advance(0.4)
	check(e.frozen_until==5_400_000 and frost.t01.layers(p,"润脉")==1,"frost specialization extends to1s from contact and returns one resource layer")
	var poison := battle()
	p=poison.state.teams[0][0]; e=poison.state.teams[1][0]
	learn(p,"base.cultivation_book.wood_03",4,"蚀骨渐深")
	p.knowledge.choose(registry.library,"base.cultivation_book.wood_03",2,"蚀骨")
	poison.timeline.apply_control(p,"weakness","all",5_000_000,"enemy",0)
	poison.t01.apply_status(e,"毒蚀",10,p,0)
	poison.advance(1)
	check(is_equal_approx(e.maximum("hp")-e.hp,13),"poison30 percent specialization unaffected by weakness")
	check(is_equal_approx(poison.t01.adjusted_damage(p,e,100,"钝击","base.element.none",2_000_000,{"kind":"active"},true),90),"weakness direct reduction20 percent")
	var thunder := battle()
	p=thunder.state.teams[0][0]
	learn(p,"base.cultivation_book.thunder_03",4,"雷罡凝实")
	p.knowledge.choose(registry.library,"base.cultivation_book.thunder_03",2,"凝罡")
	learn(p,"base.cultivation_book.thunder_02",1,"雷罡")
	check(p.inventory.get_instance("thunder_general").is_empty(),"thunder general works without a book instance")
	thunder.t01.apply_status(p,"雷蕴",10,p,0)
	check(p.thunder_shields==[140.0] and thunder.cultivation.absorption(p)==.8,"new thunder shield +10+20+10 percent and absorption80 percent")
	var return_flow := battle("base.spell.water_08","回澜")
	p=return_flow.state.teams[0][0]; e=return_flow.state.teams[1][0]
	return_flow.advance(10)
	# Current fee is 10. Keep the intended 20% / 50% ratios AFTER payment.
	p.spirit=p.maximum("spirit")*.2+10; p.stamina=p.maximum("stamina")*.5
	var before_spirit := p.spirit-10
	var before_stamina := p.stamina
	return_flow.t01.forced_rolls.assign([0.0]); return_flow.timeline.request("spell")
	return_flow.advance(0.666666)
	check(is_equal_approx(p.spirit,before_spirit) and is_equal_approx(p.stamina,before_stamina),"return flow waits for the waves to meet")
	e.spirit=e.maximum("spirit")*.5; e.stamina=e.maximum("stamina")*.5
	return_flow.advance(0.000001)
	# SPELL against NONE:60*(1.2+.5)=102; R=102*.5/1.5=34.
	check(is_equal_approx(p.spirit-before_spirit,24.3) and is_equal_approx(p.stamina-before_stamina,9.7),"return flow splits34 inverse to current20/50 percent ratios")
	var tax := battle("base.spell.earth_07")
	p=tax.state.teams[0][0]; e=tax.state.teams[1][0]
	add_spell(tax,e,"base.spell.earth_07","enemy_tax",Vector2i.ZERO)
	tax.advance(10); tax.t01.forced_rolls.assign([0.0,.99]); tax.timeline.request("enemy_weapon")
	check(tax.state.item_runtime.spell.activation_count==1 and tax.state.item_runtime.enemy_tax.activation_count==1,"mutual prepared taxes each settle once without recursion")
	var control := battle("base.spell.metal_01")
	p=control.state.teams[0][0]
	control.advance(4); control.clock.paused=true; control.timeline.set_mode("spell",true)
	check(control.state.item_runtime.spell.activation_count==0,"mode change while paused never casts")
	control.clock.paused=false; control.timeline.wake(control.state.time_usec)
	check(control.state.item_runtime.spell.activation_count==1,"resuming wakes ready automatic spell")
	control.timeline.apply_control(p,"silence","spells",3_000_000,"a",4_000_000)
	control.advance(1)
	control.timeline.clear_control(p,"spells",["silence"],5_000_000)
	control.advance(2)
	check(control.timeline.remaining("spell")==2_000_000,"stale natural end cannot restart CD after early release")
