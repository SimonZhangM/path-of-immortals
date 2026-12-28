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

func battle(spell_id := "", choice := "", weapon_id := "base.map_item.qingshi_short_sword") -> BattleSimulation:
	var p := actor("test.actor.player")
	var e := actor("test.actor.enemy")
	p.inventory.add_item("weapon",weapon_id,Vector2i(0,3))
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
	if OS.get_environment("ELEMENT_LAYERS_ONLY") == "1":
		test_element_layers()
		test_element_sources()
		test_element_branches()
		test_intrinsic_union()
		test_return_edge_split()
		test_shield_order()
		test_branch_health_damage()
		test_thunder_timing()
		test_thunder_lethal()
		finish()
		return
	if OS.get_environment("THUNDER_TIMING_ONLY") == "1":
		test_thunder_timing()
		test_thunder_lethal()
		finish()
		return
	if OS.get_environment("LEIGUANGZHI_ONLY") == "1":
		test_thunder_lethal()
		finish()
		return
	test_knowledge()
	test_flame_flight()
	test_counter_before_chase()
	test_shield_counter_total()
	test_extra_armor_replay()
	test_cross_root()
	test_command_followup_roots()
	test_review_revisions()
	test_all_spells()
	test_cooldown_target()
	test_cleansing_wind(0, false, true, 8)
	test_cleansing_wind(3, false, true, 5)
	test_cleansing_wind(8, false, true, 0)
	test_cleansing_wind(10, false, true, 0)
	test_cleansing_wind(0, true, true, 0)
	test_cleansing_wind(0, false, false, 0)
	test_cleansing_wind(8, false, true, 0, "bow")
	test_cleansing_wind(0, false, true, 8, "bow")
	test_modes_controls()
	test_control_refresh()
	test_tick_amounts()
	test_special()
	test_prepared()
	test_boundaries()
	test_shared_resource_order()
	test_taxed_weapon_union()
	test_union_timing()
	test_union_budget()
	test_command_draw()
	test_paused_command()
	test_melt_primary_fire()
	test_command_training_charge()
	test_intrinsic_union()
	test_return_edge_split()
	test_water_balance_snapshot()
	test_water_returns()
	test_spell_damage_origin()
	test_wind_choices()
	test_melt_counter()
	test_fatigue_damage()
	test_shield_order()
	test_thunder_timing()
	test_thunder_lethal()
	test_element_layers()
	test_element_sources()
	test_element_branches()
	test_branch_health_damage()
	test_book_rules()
	test_attribution_and_weights()
	test_passives_and_recovery()
	finish()

func test_water_returns() -> void:
	for spell in ["water_05", "water_08"]:
		var finger: bool = spell == "water_05"
		for half in [false, true]:
			var s := battle("base.spell." + spell, "回流" if finger else "回澜")
			var p: PartyMemberState = s.state.teams[0][0]
			var e: PartyMemberState = s.state.teams[1][0]
			p.roots = [] if half else ["water"]
			var book := "base.cultivation_book.water_02"
			learn(p, book, 5, "玄水两仪")
			check(p.knowledge.choose(registry.library, book, 1, "流息"), "learn water recovery")
			s.advance(4 if finger else 10)
			s.t01.forced_rolls.assign([0.0, .99])
			check(s.timeline.request("spell"), "launch before water conditions appear")
			s.advance(.333332 if finger else .666666)
			p.spirit = p.maximum("spirit") * .2
			p.stamina = p.maximum("stamina") * .5
			e.spirit = 4 if finger else e.maximum("spirit") * .5
			e.stamina = e.maximum("stamina") * .5
			var spirit := p.spirit
			var stamina := p.stamina
			s.t01.apply_status(p, "润脉", 2, p, s.state.time_usec)
			s.t01.apply_status(e, "枯脉", 1, p, s.state.time_usec)
			s.advance(.000001)
			var gain := Vector2(p.spirit - spirit, p.stamina - stamina)
			if finger:
				check(gain.is_equal_approx(Vector2(1.2 if half else 2.4, 0)), "drain return gains 20% once")
			else:
				check(gain.is_equal_approx(Vector2(15.4,6.2) if half else Vector2(30.9,12.3)), "boost actual water loss before splitting")

func test_spell_damage_origin() -> void:
	for row in [["wood_04","枯荣夺生",75], ["metal_04","留煞",60], ["wood_03","毒翎",60], ["water_08","回澜",75]]:
		var id: String = "base.spell." + row[0]
		var s := battle(id, row[1])
		var p: PartyMemberState = s.state.teams[0][0]
		var e: PartyMemberState = s.state.teams[1][0]
		s.advance(s.timeline.full_cd("spell") / 1e6)
		s.t01.forced_rolls.assign([0.0,.99])
		s.t01.apply_status(p, "附炎", 20, p, s.state.time_usec)
		e.armor_capacity_sources.test = 200
		e.armor = row[2]
		p.spirit = 50000
		p.stamina = 50000
		e.spirit = 50000
		e.stamina = 50000
		check(s.timeline.request("spell"), "cast mixed spell " + id)
		var paid := p.spirit
		s.advance(registry.library.spell_timelines[id].impact_usec / 1e6)
		var packets := s.drain_events().filter(func(z): return z.kind == "damage")
		check(packets.size() == 2 and packets[1].value > 0, "flame passed armor " + id)
		if row[1] == "回澜":
			check(is_equal_approx(p.spirit - paid + p.stamina - 50000, 34.0), "return counts 75 armor and 27 hp, excludes 28 fire")
		else:
			check(packets[0].value == 0 and s.t01.layers(p,"生机") == 0 and s.t01.layers(e,"流血") == 0 and s.t01.layers(e,"毒蚀") == 0, "flame cannot qualify " + id)
			if row[1] == "留煞": check(s.t01.layers(e,"锋痕") == 6, "on-hit marks still apply")

func test_wind_choices() -> void:
	for manual in [true, false]:
		var s := battle("base.spell.wind_08", "洗尘")
		var p: PartyMemberState = s.state.teams[0][0]
		var e: PartyMemberState = s.state.teams[1][0]
		learn(p, "base.cultivation_book.wind_03", 5, "风过无尘")
		s.cultivation.wind_manual = manual
		s.advance(8)
		s.timeline.change_cd("enemy_weapon", 8_000_000, 8_000_000)
		s.t01.apply_status(e, "坚韧", 12, e, 8_000_000)
		s.t01.forced_rolls.assign([0.0])
		for i in 28: s.t01.forced_rolls.append(.95)
		check(s.timeline.request("spell"), "cast dispel")
		s.advance(.5)
		s.t01.freeze(p, 2_000_000, 8_500_000)
		s.advance(.9)
		check(s.cultivation.pending_delays.get(p.id) == 2 and s.cultivation.counters[p.id+":dispel"] % 5 == 2, "frozen stores two delays and two layers")
		check(s.timeline.remaining("enemy_weapon") == 6_600_000 and not s.clock.paused, "no frozen delay")
		s.advance(1.1)
		if manual:
			s.advance(1)
			check(s.clock.paused and s.state.time_usec == 10_500_000 and not s.cultivation.resolve_wind("weapon"), "reject ally during delay choice")
			check(s.cultivation.resolve_wind("enemy_weapon") and s.clock.paused, "offer second chance at same instant")
			check(s.cultivation.resolve_wind("") and not s.clock.paused, "cancel uses first eligible target")
		check(s.timeline.remaining("enemy_weapon") == 9_500_000 and not s.cultivation.resolve_wind(""), "two delays exactly once")
		var changes := s.drain_events().filter(func(z): return z.kind == "cooldown_changed")
		check(changes.size() == 2 and changes.all(func(z): return z.at_usec == 10_500_000 and z.seconds == 2 and z.label == "风过无尘"), "thaw records both delays")
		var totals: Dictionary = s.replay.snapshot().team_metrics[0]
		check(totals.get("cooldown_delayed_count") == 2 and totals.get("cooldown_delayed") == 4, "only settled thaw delays enter replay")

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
			if spell.opcode == "guard_critical":
				check(sim.state.item_runtime.spell.activation_count == 1 and not p.mountain_guard.is_empty() and p.spirit == old_spirit - spell.spirit_cost,"guard prepays once "+choice)
			elif spell.opcode == "force_critical":
				check(sim.state.item_runtime.spell.activation_count == 1 and not p.mountain_strike.is_empty() and p.spirit == old_spirit - spell.spirit_cost,"strike prepays once "+choice)
			elif spell.prepared:
				check(sim.state.item_runtime.spell.activation_count==0 and p.spirit==old_spirit,"prepared waits without fee "+id+choice)
				check(sim.cultivation.prepared(p,spell.opcode,sim.state.time_usec)=="spell","prepared is eligible "+id)
			else:
				sim.drain_events()
				var target := ("enemy_weapon" if spell.has("delay_cd") else "weapon") if spell.opcode=="change_cd" else ""
				check(sim.timeline.request("spell",target),"manual cast "+id+choice)
				check(sim.state.item_runtime.spell.activation_count==1,"one activation "+id+choice)
				if registry.library.spell_timelines.get(id, {}).get("sequences", {}).has("projectile"):
					check(e.hp == e.maximum("hp"), "target unharmed during flight " + id + choice)
					var track: Dictionary = registry.library.spell_timelines[id]
					sim.advance(float(track.get("command_usec", track.impact_usec)) / 1_000_000)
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

func cast_with_roots(suffix: String, choice: String, roots: Array) -> BattleSimulation:
	var id := "base.spell." + suffix
	var sim := battle(id, choice)
	var caster: PartyMemberState = sim.state.teams[0][0]
	caster.roots = roots
	caster.hp -= 100
	sim.t01.forced_rolls.assign([0.0, 0.99, 0.0, 0.99])
	sim.advance(sim.timeline.full_cd("spell") / 1000000.0)
	check(sim.timeline.request("spell"), "cross-root cast " + id)
	var track: Dictionary = registry.library.spell_timelines.get(id, {})
	sim.advance(float(track.get("command_usec", track.get("impact_usec",0))) / 1000000.0)
	return sim

func test_command_followup_roots() -> void:
	# The paid follow-up uses the already adjusted command strike, then checks its own root.
	var full_hit := 0.0
	for roots in [["metal","wind"],["metal"],["wind"],[]]:
		var p := actor("hero")
		var e := actor("enemy")
		p.roots=roots
		check(p.inventory.add_item("blade","base.map_item.qingshi_short_sword",Vector2i(0,4)),"equip command weapon")
		for spell: String in ["metal_06","wind_06"]:
			var d: Dictionary=registry.library.spells["base.spell."+spell]
			learn(p,d.book_id,int(d.learned_at_book_level)+1)
			check(p.inventory.add_item(spell,d.id,Vector2i(0 if spell=="metal_06" else 5,0)),"equip "+spell)
		var sim := BattleSimulation.new([p],[e],registry)
		check(sim.start(),"start command with follow-up")
		sim.timeline.set_all(p,false)
		sim.timeline.set_all(e,false)
		sim.advance(10.0)
		sim.t01.forced_rolls.assign([0.0,.99,0.0,.99,0.0,.99])
		check(sim.timeline.request("metal_06"),"request command "+str(roots))
		var timeline: Dictionary=registry.library.spell_timelines["base.spell.metal_06"]
		sim.advance(float(timeline.command_usec)/1000000.0)
		var hit: float=e.maximum("hp")-e.hp
		if roots.size()==2: full_hit=hit
		check(hit>0 and is_equal_approx(hit,full_hit*(1.0 if "metal" in roots else 0.5)),"command checks metal "+str(roots))
		sim.advance(0.11)
		var extra: float=e.maximum("hp")-e.hp-hit
		check(sim.state.item_runtime.wind_06.activation_count==1 and is_equal_approx(extra,hit*(0.5 if "wind" in roots else 0.25)),"follow-up checks wind once "+str(roots))

func test_cross_root() -> void:
	var both := ["wood", "fire"]
	for row in [["fire_01","烈锋"], ["wood_04","枯荣夺生"], ["fire_07","烈灼"], ["metal_08",""], ["metal_06",""]]:
		var element: String = row[0].get_slice("_",0)
		var full := cast_with_roots(row[0],row[1],both if element in both else ["metal"])
		var half := cast_with_roots(row[0],row[1],[])
		var enemy: PartyMemberState = half.state.teams[1][0]
		var hero: PartyMemberState = half.state.teams[0][0]
		var loss := enemy.maximum("hp") - enemy.hp
		var baseline: float = enemy.maximum("hp") - full.state.teams[1][0].hp
		check(loss>0 and absf(loss*2-baseline)<0.11,"damage halved once "+row[0])
		check(hero.spirit==full.state.teams[0][0].spirit,"full cost "+row[0])
		if row[0]=="wood_04":
			check(half.t01.layers(hero,"生机")==roundi(loss/10.0),"actual damage converted once")
		if row[0]=="fire_07":
			check(half.t01.layers(enemy,"灼烧")==2,"three layers round up to two")
			var hp := enemy.hp
			half.advance(1.01)
			check(is_equal_approx(hp-enemy.hp,2.4),"burn ticks at normal strength per remaining layer")
	var heal := cast_with_roots("wood_07","长养",["fire"])
	var player: PartyMemberState = heal.state.teams[0][0]
	check(is_equal_approx(player.hp-(player.maximum("hp")-100),5.6) and heal.t01.layers(player,"生机")==3,"direct healing and six life stacks reduced separately")
	var hp_before := player.hp
	heal.advance(1.01)
	check(is_equal_approx(player.hp-hp_before,3.0),"life ticks not reduced again")
	var shield := cast_with_roots("metal_03","护主",[])
	check(shield.state.teams[0][0].sword_screen.value==25.0,"strengthened screen halved")
	var barrier := cast_with_roots("metal_07","",[])
	var matched := cast_with_roots("metal_07","",["metal","water"])
	check(barrier.state.teams[0][0].barrier>0 and barrier.state.teams[0][0].barrier*2==matched.state.teams[0][0].barrier,"weapon barrier halved")
	var thunder := cast_with_roots("thunder_05","聚罡",[])
	var owner: PartyMemberState = thunder.state.teams[0][0]
	check(thunder.t01.layers(owner,"雷蕴")==5 and owner.thunder_shields.is_empty(),"halve before thunder conversion")
	thunder.t01.apply_status(owner,"雷蕴",5,owner,thunder.state.time_usec)
	check(owner.thunder_shields==[100.0],"equipment layers and converted shield unchanged")
	var ice := cast_with_roots("water_07","积霜",["fire"])
	check(ice.t01.layers(ice.state.teams[1][0],"寒霜")==4,"ten frost layers become five before freeze spends one")
	var drain := cast_with_roots("water_05","回流",[])
	var water: PartyMemberState = drain.state.teams[0][0]
	var fee: float = registry.library.spells["base.spell.water_05"].spirit_cost
	check(is_equal_approx(water.maximum("spirit")-water.spirit,fee-1.5),"half refund on six spirit drained")
	for row in [["earth_07","伤元","重伤",3],["wind_05","留风","轻灵",2]]:
		var prepared := battle("base.spell."+row[0], row[1])
		var caster: PartyMemberState = prepared.state.teams[0][0]
		caster.roots = ["fire"]
		prepared.advance(10)
		prepared.t01.forced_rolls.assign([0.0,0.99])
		prepared.timeline.request("enemy_weapon")
		var recipient: PartyMemberState = caster if row[2]=="轻灵" else prepared.state.teams[1][0]
		check(prepared.t01.layers(recipient,row[2])==row[3],"prepared spell uses caster roots "+row[0])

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
		sim.cultivation.followup(p,e,registry.get_item("base.map_item.qingshi_short_sword"),[{"value":20.0,"type":"斩击","element":"base.element.none"}],3_000_000)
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
	check(CultivationDescription.book(registry.get_item("base.cultivation_book.wood_02").combat).contains("连携系统将在后续版本开放"),"deferred options visible as preview only")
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
	sim.advance(0.399999)
	check(sim.timeline.remaining("spear") == 3_600_001 and sim.timeline.remaining("bow") == 1_100_001, "Chengfeng waits until contact")
	sim.advance(0.000001)
	var events := sim.drain_events()
	var applied := events.filter(func(e): return e.kind == "status_applied" and e.get("status") == "驱散")
	var accepted := hit and not capped
	var scenario := "light=%d cap=%s hit=%s selected=%s" % [lightness, capped, hit, selected]
	check(sim.state.item_runtime.cleanse.activation_count == 1 and applied.size() == int(accepted), "cast and dispel acceptance " + scenario)
	if accepted and applied.size() == 1:
		check(applied[0].value == 8 and applied[0].replay_added_layers == surviving_new_layers and sim.t01.layers(enemy, "驱散") == surviving_new_layers, "accepted and surviving dispel layers " + scenario)
		check(sim.t01.layers(enemy, "轻灵") == maxi(0, lightness - 8), "opposing layers cancelled " + scenario)
	if capped: check(events.any(func(e): return e.kind == "status_failed" and e.get("reason") == "已达层数上限"), "full pool rejects application")
	check(sim.timeline.remaining("spear") == (1_600_000 if accepted and selected.is_empty() else 3_600_000), "automatic target cooldown " + scenario)
	check(sim.timeline.remaining("bow") == (0 if accepted and selected == "bow" else 1_100_000), "selected target cooldown floors at zero " + scenario)
	if selected == "bow" and lightness == 0:
		sim.advance(8.0)
		at = sim.state.time_usec
		sim.timeline.change_cd("spear", 4_000_000, at)
		sim.timeline.change_cd("bow", 1_500_000, at)
		sim.t01.forced_rolls.assign([0.0])
		sim.timeline.set_mode("cleanse", true)
		sim.advance(0.4)
		check(sim.state.item_runtime.cleanse.activation_count == 2 and sim.timeline.remaining("spear") == 1_600_000 and sim.timeline.remaining("bow") == 1_100_000, "next automatic cast uses board order after a targeted manual cast")

func test_control_refresh() -> void:
	for gap in [600_000, 1_800_000]:
		var sim := battle()
		var target: PartyMemberState = sim.state.teams[1][0]
		var line := sim.timeline
		line.apply_control(target, "root", "weapons", 2_000_000, "first", 0)
		sim.advance(gap / 1e6, true)
		line.apply_control(target, "root", "weapons", 1_000_000, "second", gap)
		var until := maxi(2_000_000, gap + 1_000_000)
		check(line.weapon_root(target, gap).source == ("first" if gap == 600_000 else "second"), "the longer root owns the clock")
		sim.advance((until - gap) / 1e6 + .2, true)
		var ended := sim.drain_events().filter(func(ev): return ev.kind == "status_expired" and ev.status == "定身")
		check(ended.size() == 1 and ended[0].at_usec == until and line.remaining("enemy_weapon") == 5_300_000, "one expiry, no rotation while rooted")
	for scope in ["all", "enemy_weapon"]:
		for duration in [2_000_000, 4_000_000]:
			var sim := battle()
			var target: PartyMemberState = sim.state.teams[1][0]
			sim.timeline.apply_control(target, "freeze", scope, 3_000_000, "first", 0)
			sim.advance(.5, true)
			sim.timeline.apply_control(target, "freeze", scope, duration, "next", 500_000)
			var expected := 3_000_000 + int(duration) if scope == "all" else maxi(3_000_000, 500_000 + duration)
			check(sim.timeline.controls.values()[0].until == expected, "only full-board freezes accumulate")
	var tax := battle("base.spell.earth_07")
	var caster: PartyMemberState = tax.state.teams[0][0]
	var other: PartyMemberState = tax.state.teams[1][0]
	tax.advance(10.1, true)
	check(not tax.timeline.pending_tax(other).is_empty(), "tax ready before silence")
	tax.timeline.apply_control(caster, "silence", "spells", 3_000_000, other.id, tax.state.time_usec)
	tax.advance(12.999999, true)
	check(tax.timeline.pending_tax(other).is_empty(), "no ready indication before full cooldown")
	tax.advance(.000001, true)
	check(not tax.timeline.pending_tax(other).is_empty(), "tax re-arms at the deadline")
	check(tax.request_retreat(), "retreat with a prepared spell")
	tax.advance(3, true)
	check(tax.cultivation.prepared(caster, "tax_cast", tax.state.time_usec).is_empty(), "no trigger after combat")
	check(tax.state.is_finished() and not tax.state.item_runtime.spell.prepared and tax.timeline.remaining("spell") == 0, "no prepared spell or cooldown after combat")

func test_tick_amounts() -> void:
	var sim := battle()
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	learn(p, "base.cultivation_book.wood_02", 5, "生杀并济")
	learn(p, "base.cultivation_book.water_02", 5, "玄水两仪")
	p.hp = 100
	p.stamina = 100
	p.spirit = 100
	for status in ["缠绕", "寒霜"]: sim.t01.apply_status(e, status, 3, p, 0)
	for status in ["生机", "润脉"]: sim.t01.apply_status(p, status, 1, p, 0)
	sim.advance(1, true)
	check(p.hp == 101.1 and p.stamina == 101.1 and p.spirit == 101.1, "last layer keeps its paired bonus")
	var wet := battle()
	p = wet.state.teams[0][0]
	p.stamina = p.maximum("stamina") - .5
	p.spirit = 10.2
	wet.t01.apply_status(p, "润脉", 1, p, 0)
	wet.advance(1, true)
	check(p.spirit == 11.5 and p.stamina == p.maximum("stamina"), "round only after one overflow transfer")
	for branch in ["封灵", "困体"]:
		var s := battle("base.spell.water_06", branch)
		e = s.state.teams[1][0]
		s.advance(6.1, true)
		s.t01.forced_rolls.assign([.01, .99, .01, .99])
		check(s.timeline.request("spell"), "cast " + branch)
		s.advance(1.8, true)
		check(s.t01.layers(e, "枯脉") == 3, "one wither tick")
		var key := "spirit" if branch == "封灵" else "stamina"
		e.set(key, 10.2)
		s.drain_events()
		s.advance(1, true)
		var events := s.drain_events().filter(func(ev): return ev.kind == "resource_drained" and ev.resource == key)
		check(e.get(key) == 6.5 and events.size() == 1 and events[0].value == 3.7, "rounded balance and actual drain agree: " + branch)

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
	sim.advance(0.533333)
	check(p.barrier == 20 and p.return_edge.is_empty(), "shield and return edge wait for contact")
	sim.advance(0.000001)
	var attributed := sim.cultivation.barrier_from(p,"base.spell.metal_07")
	check(attributed > 0 and p.return_edge == "base.spell.metal_07", "shield and return edge at contact")
	var old := p.barrier
	sim.t01.forced_rolls.assign([0.0,.99])
	check(sim.timeline.request("weapon"),"use return edge")
	check(is_equal_approx(old-p.barrier,sim.t01.q(attributed*.5)),"return edge spends own source only")
	check(is_equal_approx(sim.cultivation.barrier_from(p,"other"),20),"other shield untouched")
	check(p.return_edge.is_empty(),"return edge single use")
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

func test_cooldown_target() -> void:
	for branch: String in ["", "顺风", "逆风"]:
		var sim := battle("base.spell.wind_07", branch)
		var enemy := branch == "逆风"
		var target := "enemy_weapon" if enemy else "weapon"
		var before: float = sim.state.teams[0][0].spirit
		sim.timeline.change_cd(target, 30_000_000, 0)
		sim.timeline.set_mode("spell", true)
		sim.advance(8.0)
		check(sim.state.item_runtime.spell.manual_spell_ready, "first cast awaits a choice " + branch)
		check(not sim.timeline.request("spell") and not sim.timeline.request("spell", "spell"), "cannot default or self-target")
		check(not sim.timeline.request("spell", "weapon" if enemy else "enemy_weapon"), "wrong board rejected")
		check(sim.state.teams[0][0].spirit == before, "no fee without a target")
		var remaining := sim.timeline.remaining(target)
		var delta := 2_000_000 if enemy else (-4_000_000 if branch == "顺风" else -2_000_000)
		check(sim.timeline.request("spell", target), "explicit first choice " + branch)
		check(sim.timeline.remaining(target) == remaining + delta, "exact cooldown adjustment")
		sim.advance(8.0)
		check(sim.timeline.remaining(target) == remaining + delta * 2 - 8_000_000, "auto repeats same target " + branch)
		check(sim.state.teams[0][0].spirit == before - 8, "two casts paid")
		var hits := sim.drain_events().filter(func(e): return e.kind == "spell_impact")
		check(hits.size() == 2 and hits.all(func(e): return e.target_entry.instance_id == target and e.enemy_item == enemy), "both impacts use chosen instance")
		var stats: Dictionary = sim.replay.item("spell").metrics
		var key := "cooldown_delayed" if enemy else "cooldown_shortened"
		check(stats.get(key + "_count") == 2 and stats.get(key) == 2 * absi(delta) / 1000000.0, "manual and auto changes " + branch)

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
	test_command_weapon()
	test_weapon_shield_target()
	var union := battle("base.spell.metal_08","主兵")
	p=union.state.teams[0][0]
	p.inventory.add_item("second","base.map_item.qingshi_short_sword",Vector2i(1,3)); union.attach(p,0,"second",false); union.timeline.set_mode("second",false)
	union.advance(6)
	var old_cd := union.timeline.remaining("weapon")
	# Two weapons: each 2 * 1.25 * .5 = 1.25 -> 1.3, total 2.6.
	p.stamina=2.5
	var old_spirit := p.spirit
	check(union.cultivation.quote_participants("spell",union.state.time_usec).participants.keys()==["weapon"] and p.stamina==2.5 and p.spirit==old_spirit and union.state.item_runtime.spell.activation_count==0,"two 1.3 fees exceed 2.5, quote only the first equal sword without charging")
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
	check(is_equal_approx(p.maximum("hp")-p.hp,7.2),"guard cancels crit without a second reduction")
	var disabled := battle("base.spell.wind_05")
	p=disabled.state.teams[0][0]
	disabled.timeline.set_enabled("spell",false); disabled.advance(8)
	check(disabled.cultivation.prepared(p,"dodge",8_000_000).is_empty(),"prepared off ignores trigger")
	disabled.timeline.set_enabled("spell",true); p.spirit=0
	check(disabled.cultivation.prepared(p,"dodge",8_000_000).is_empty(),"prepared short of resource remains waiting")
	p.spirit=3
	check(disabled.cultivation.prepared(p,"dodge",8_000_000)=="spell","resource restored reopens eligible trigger")

func test_command_weapon() -> void:
	var normal_damage := 0.0
	for branch: String in ["", "疾御", "重御"]:
		var sim := battle("base.spell.metal_06", branch, "base.map_item.t01_0042")
		var p: PartyMemberState = sim.state.teams[0][0]
		var enemy: PartyMemberState = sim.state.teams[1][0]
		var seconds := 6 if branch == "疾御" else 8
		check(sim.timeline.full_cd("spell") == seconds * 1_000_000, "command cooldown " + branch)
		sim.advance(seconds)
		var at := sim.state.time_usec
		var prior := sim.timeline.remaining("weapon")
		var cost := 1.0 if branch == "疾御" else 2.0 # 青木枪 normally costs 4.
		p.stamina = cost - 0.1
		p.spirit = 3
		check(prior > 0 and not sim.timeline.request("spell","weapon") and p.spirit == 3 and sim.timeline.remaining("weapon") == prior, "command cannot partially pay " + branch)
		p.stamina = cost
		var hp := enemy.hp
		sim.t01.forced_rolls.assign([0.0,.99])
		check(sim.timeline.request("spell","weapon"), "command ready with discounted fees " + branch)
		check(p.spirit == 0 and p.stamina == 0, "command exact costs " + branch)
		sim.advance(.933333)
		check(enemy.hp == hp and sim.state.item_runtime.weapon.activation_count == 0, "no attack before spin finishes " + branch)
		sim.advance(.000001)
		check(sim.timeline.remaining("weapon") == sim.timeline.full_cd("weapon") and not sim.timeline.timers.weapon.auto, "restart weapon and retain mode " + branch)
		check(sim.state.item_runtime.weapon.activation_count == 1, "weapon activated once " + branch)
		check(sim.t01.layers(enemy, "缠绕") == 2, "weapon hit effect applied once " + branch)
		if branch == "": normal_damage = hp - enemy.hp
		# The weapon bonus adds to armor-type modifiers on the same base.
		var base := float(sim.cultivation.weapon_attack(sim._definitions.weapon).value)
		var expected := normal_damage + (0.5 * base if branch == "重御" else 0.0)
		check(expected > 0 and is_equal_approx(hp - enemy.hp, expected), "command damage %s got %s expected %s" % [branch, hp - enemy.hp, expected])
		p.stamina = 10
		sim.timeline.set_mode("weapon", true)
		sim.advance(3)
		check(sim.state.item_runtime.weapon.activation_count == 1, "old cooldown invalidated " + branch)
	var rooted := battle("base.spell.metal_06")
	rooted.advance(8)
	rooted.timeline.apply_control(rooted.state.teams[0][0], "root", "weapons", 1_000_000, "test", rooted.state.time_usec)
	check(not rooted.timeline.request("spell", "weapon"), "rooted weapon cannot be commanded")
	var bow := battle("base.spell.metal_06", "疾御", "base.map_item.expansion_huixiangong")
	bow.advance(6)
	bow.t01.forced_rolls=[1.0]
	check(bow.timeline.remaining("weapon")==1_000_000 and bow.timeline.request("spell","weapon"), "command can advance the recharging bow")
	bow.advance(.933334)
	check(bow.state.item_runtime.weapon.activation_count==1 and bow.timeline.remaining("weapon")==4_000_000, "commanded miss shortens the next bow cycle")
	var pair := battle("base.spell.metal_06")
	var owner: PartyMemberState = pair.state.teams[0][0]
	check(owner.inventory.add_item("selected", "base.map_item.t01_0042", Vector2i(3,3)), "second command target")
	pair.attach(owner, 0, "selected", false)
	pair.timeline.set_mode("selected", false)
	pair.advance(8)
	owner.weapon_enchantment = {"ratio": 0.5}
	pair.t01.forced_rolls.assign([0.0,.99])
	check(pair.timeline.request("spell", "selected") and not owner.weapon_enchantment.is_empty(), "enchantment reserved until attack")
	pair.advance(.933334)
	check(owner.weapon_enchantment.is_empty(), "selected weapon uses enchantment")
	check(pair.state.item_runtime.selected.activation_count == 1 and pair.state.item_runtime.weapon.activation_count == 0, "only selected weapon activated")
	check(pair.timeline.remaining("weapon") == 0, "other ready weapon retains its cooldown")
	var race := battle("base.spell.metal_06")
	race.advance(8)
	race.timeline.change_cd("weapon", 200000, race.state.time_usec)
	check(race.timeline.request("spell", "weapon"), "reserve weapon")
	race.timeline.set_mode("weapon", true)
	race.advance(.933333)
	check(race.state.item_runtime.weapon.activation_count == 0, "natural expiry cannot steal command")
	race.advance(.000001)
	check(race.state.item_runtime.weapon.activation_count == 1, "release a single attack after convergence")
	var held := battle("base.spell.metal_06")
	var caster: PartyMemberState = held.state.teams[0][0]
	held.advance(8)
	check(held.timeline.request("spell", "weapon"), "command before control")
	held.timeline.apply_control(caster, "root", "weapons", 2_000_000, "test", held.state.time_usec)
	held.advance(1)
	check(held.state.item_runtime.weapon.activation_count == 0 and held.cultivation.pending_impacts == 1, "root holds prepaid attack")
	held.timeline.clear_control(caster, "weapons", ["root"], held.state.time_usec)
	held.advance(.000001)
	check(held.state.item_runtime.weapon.activation_count == 1 and held.cultivation.pending_impacts == 0, "cleanse releases only one attack")

func test_weapon_shield_target() -> void:
	var sim := battle("base.spell.metal_07", "固元")
	var owner: PartyMemberState = sim.state.teams[0][0]
	check(owner.inventory.add_item("strong", "base.map_item.t01_0042", Vector2i(3,3)), "second shield source")
	sim.attach(owner, 0, "strong", false)
	sim.timeline.set_mode("strong", false)
	sim.advance(8)
	var amount := float(sim.cultivation.weapon_attack(sim._definitions.strong).value) * 1.5
	var remaining := sim.timeline.remaining("strong")
	check(sim.timeline.request("spell"), "cast enhanced shield")
	var launches := sim.drain_events().filter(func(e): return e.kind == "spell_launch")
	check(launches.size() == 1 and launches[0].weapon_entry.instance_id == "strong", "target strongest occupied slot")
	sim.advance(.533334)
	check(owner.barrier == amount and sim.timeline.remaining("strong") == maxi(0, remaining - 533334), "enhanced shield without CD change")
	check(sim.state.item_runtime.strong.activation_count == 0 and sim.state.item_runtime.weapon.activation_count == 0, "no command by shield")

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

func test_union_timing() -> void:
	for count: int in [1, 2, 4, 8]:
		var sim := battle("base.spell.metal_08", "群兵")
		var owner: PartyMemberState = sim.state.teams[0][0]
		var enemy: PartyMemberState = sim.state.teams[1][0]
		var ids := ["weapon"]
		for k in range(1,count):
			var id := "blade%d" % k
			check(owner.inventory.add_item(id, "base.map_item.qingshi_short_sword", Vector2i(k,3)), "same type weapon instance")
			sim.attach(owner, 0, id, false)
			ids.append(id)
		check(owner.inventory.add_item("helmet","base.map_item.old_iron_helmet",Vector2i(3,0)), "helmet on mixed board")
		sim.attach(owner,0,"helmet",false)
		sim.timeline.set_all(owner,false)
		sim.advance(6)
		sim.timeline.change_cd("weapon", 3000000, sim.state.time_usec)
		check(owner.inventory.add_item("entering","base.map_item.t01_0002",Vector2i(4,0)), "weapon entering")
		sim.attach(owner,0,"entering",true)
		sim.timeline.set_mode("entering",false)
		var miss := count == 2
		sim.t01.forced_rolls.assign([1.0 if miss else 0.0, .99])
		sim.drain_events()
		var health := enemy.hp
		check(sim.timeline.request("spell"),"union ready")
		sim.advance(1.199999)
		var events := sim.drain_events()
		check(enemy.hp == health and sim.cultivation.pending_impacts == 1, "no early strike")
		var phases := events.filter(func(e): return e.has("weapon_entries"))
		check(phases.size()==3,"launch, converge, light")
		for e in phases:
			check(e.weapon_entries.map(func(entry): return entry.instance_id) == ids, "all and only eligible weapons " + e.kind)
			check(e.at_usec=={"union_flight":6000000,"union_converge":6533334,"spell_launch":6933334}[e.kind], "phase time")
		sim.advance(.000001)
		events = sim.drain_events()
		check(events.filter(func(e): return e.kind=="attack_started" and e.at_usec==7200000).size()==1,"one attack at contact")
		check(events.filter(func(e): return e.kind=="spell_impact").size()==int(not miss) and (enemy.hp==health)==miss, "impact only on hit")
		check(events.filter(func(e): return e.kind=="miss").size()==int(miss),"one miss branch")
		check(sim.timeline.remaining("weapon")==1800000 and sim.cultivation.pending_impacts==0, "no weapon CD change or pending strike")

func test_union_budget() -> void:
	var pair := battle("base.spell.metal_08")
	var owner: PartyMemberState = pair.state.teams[0][0]
	check(owner.inventory.add_item("upgraded","base.map_item.qingshi_short_sword",Vector2i(1,3)), "add second sword")
	owner.inventory._instances.upgraded.units[0].enhancement_level = 2
	pair.attach(owner,0,"upgraded",false)
	pair.timeline.set_mode("upgraded",false)
	pair.advance(6)
	owner.stamina = 1.3
	check(pair.cultivation.quote_participants("spell",pair.state.time_usec).participants.keys()==["upgraded"], "enhanced attack overrides board order")
	# In board order: weak stamina weapon, spirit weapon, strongest stamina weapon.
	for row in [[3.0, 6.0, ["strong"]], [1.5, 7.0, ["weapon","magic"]], [1.5, 6.0, ["weapon"]], [0.0, 7.0, ["magic"]], [1.4, 6.9, []], [9.0, 5.9, []]]:
		var sim := battle("base.spell.metal_08")
		var payer: PartyMemberState = sim.state.teams[0][0]
		var expected: Array = row[2]
		check(payer.inventory.add_item("magic","base.map_item.expansion_yulingjian",Vector2i(2,3)), "equip spirit weapon")
		check(payer.inventory.add_item("strong","base.map_item.t01_0042",Vector2i(5,3)), "equip strongest last")
		for id: String in ["magic","strong"]: sim.attach(payer,0,id,false)
		sim.timeline.set_all(payer,false)
		sim.advance(6)
		sim.drain_events()
		payer.stamina = row[0]
		payer.spirit = row[1]
		var at := sim.state.time_usec
		var fee := sim.cultivation.quote_participants("spell",at)
		check(fee.participants.keys()==expected, "budget selects "+str(expected)+" got "+str(fee.participants))
		check(sim.timeline.has_future_action("spell",at)==(not expected.is_empty()), "no stalemate from unfunded union")
		check(sim.timeline.request("spell")== (not expected.is_empty()), "only launch a funded strike")
		if expected.is_empty():
			check(payer.stamina==row[0] and payer.spirit==row[1] and sim.state.item_runtime.spell.activation_count==0, "no partial charge")
			continue
		check(payer.stamina==0 and payer.spirit==0, "exact participant fees after reserving spell cost")
		sim.advance(1.0)
		var events := sim.drain_events()
		var phases := events.filter(func(e): return e.has("weapon_entries"))
		check(phases.size()==3 and events.any(func(e): return e.kind=="replay_participants" and e.items==expected), "same funded replay and spell")
		for e in phases:
			check(e.weapon_entries.map(func(entry): return entry.instance_id)==expected, "only paid weapons in "+e.kind)

func test_command_draw() -> void:
	var p := actor("test.actor.player")
	var e := actor("test.actor.enemy")
	learn(p,"base.cultivation_book.metal_05",3)
	check(p.inventory.add_item("spell","base.spell.metal_06",Vector2i.ZERO),"equip only command")
	check(e.inventory.add_item("enemy_weapon","base.map_item.qingshi_short_sword",Vector2i.ZERO),"one final enemy attack")
	e.stamina = 2
	var sim := BattleSimulation.new([p],[e],registry)
	check(sim.start(),"command-only battle starts")
	sim.advance(30)
	check(sim.state.result=="draw" and sim.state.time_usec==5_500_000,"command with no weapon cannot prevent a draw")
	var waiting := battle("base.spell.metal_06")
	p = waiting.state.teams[0][0]
	waiting.advance(8)
	waiting.timeline.apply_control(p,"root","weapons",1_000_000,"test",waiting.state.time_usec)
	p.spirit = 3
	p.stamina = 1
	check(waiting.timeline.has_future_action("spell",waiting.state.time_usec),"temporary root does not erase a funded command")
	p.stamina = .9
	check(not waiting.timeline.has_future_action("spell",waiting.state.time_usec),"future command includes the discounted weapon fee")
	waiting.advance(1)
	check(p.inventory.add_item("entering","base.map_item.t01_0042",Vector2i(3,0)),"place a more expensive weapon first")
	waiting.attach(p,0,"entering",true)
	p.stamina=1.3
	check(waiting.timeline.has_future_action("spell",waiting.state.time_usec) and waiting.timeline.request("spell"),"a cheaper available target can still act during entry")

func test_paused_command() -> void:
	for control in ["root", "paralyze", "freeze"]:
		var sim := battle("base.spell.metal_06")
		var p: PartyMemberState = sim.state.teams[0][0]
		var e: PartyMemberState = sim.state.teams[1][0]
		p.stamina = 1
		p.spirit = 3
		e.stamina = 0
		e.hp = 7
		sim.advance(8)
		sim.t01.forced_rolls.assign([.01, .99])
		check(sim.timeline.request("spell", "weapon"), "prepay last strike")
		var at := sim.state.time_usec
		match control:
			"root": sim.timeline.apply_control(p, "root", "weapons", 2_000_000, "test", at)
			"paralyze": sim.t01.paralyze_until(p, at, at + 2_000_000)
			"freeze": sim.t01.freeze(p, 2_000_000, at)
		sim.advance(1)
		var manager := GameManager.new()
		manager.registry = registry
		manager.party.assign([p])
		manager.simulation = sim
		manager.use_saved_loadout = false
		manager.loadout_save_path = ""
		manager.toggle_pause()
		check(manager.set_adjustment(true), "edit paused board")
		for x in [2, 4]:
			check(manager.unequip(0, "weapon") and sim.cultivation.pending_impacts == 0, "detach cancels held strike")
			check(manager.equip("weapon", 0, Vector2i(x, 3)), "restore same unit")
			check(sim.cultivation.pending_impacts == 1, "exactly one held command after restore " + control)
		manager.toggle_pause()
		sim.advance(2)
		check(sim.state.result == "victory" and sim.state.time_usec == 10_000_000, "wait for final weapon " + control)
		manager.free()

func test_melt_primary_fire() -> void:
	for code in ["expansion_liangyifenren", "t01_0029", "qingshi_short_sword"]:
		for armor in [4, 100]:
			var sim := battle("", "", "base.map_item." + code)
			var p: PartyMemberState = sim.state.teams[0][0]
			var e: PartyMemberState = sim.state.teams[1][0]
			learn(p, "base.cultivation_book.fire_03", 1, "熔痕")
			sim.t01.apply_status(e, "破甲", 1, p, 0)
			sim.advance(7)
			e.armor = armor
			if code == "qingshi_short_sword":
				sim.t01.apply_status(p, "附炎", 2, p, sim.state.time_usec)
			sim.t01.forced_rolls.assign([.01, .99])
			check(sim.timeline.request("weapon") and e.armor < armor, "strike armor")
			# Four armor is exhausted by the water part before the fire part lands.
			var refresh: bool = code == "t01_0029" or (code == "expansion_liangyifenren" and armor == 100)
			check(e.combat_statuses["破甲"].next == (17_000_000 if refresh else 10_000_000), "melt from primary fire only " + code)
			sim.advance(3)
			check(e.combat_statuses.has("破甲") == refresh, "old decay deadline after melt")

func test_command_training_charge() -> void:
	for hit in [true, false]:
		var p := actor("test.actor.player")
		learn(p, "base.cultivation_book.metal_05", 3)
		check(p.inventory.add_item("weapon", "base.map_item.expansion_mingguchui", Vector2i(2,3)), "equip hammer")
		check(p.inventory.add_item("spell", "base.spell.metal_06", Vector2i.ZERO), "equip command")
		var sim := CultivationTraining.new(p, registry)
		sim.timeline.set_all(p, false)
		check(sim.start(), "start command practice")
		sim.advance(8)
		sim.t01.forced_rolls.assign([.01 if hit else .99, .99])
		check(sim.timeline.request("spell", "weapon"), "synchronous command")
		check(sim.item_rules.unit("weapon").get("charge", false) == (not hit), "use charge on current hit, retain on miss")
		var damage := sim.drain_events().filter(func(e): return e.kind == "damage")
		check((damage.size() == 1 and is_equal_approx(damage[0].value, 22.4)) if hit else damage.is_empty(), "boost first swing")
		var payments := sim.take_payments()
		check(payments.size() == 2 and payments[0].spirit == 3 and payments[1].stamina == 1.5 and payments[1].spirit == .5, "practice credits each payment once")

func test_intrinsic_union() -> void:
	for missed: bool in [false,true]:
		var sim := battle("base.spell.metal_08","","base.map_item.t01_0030")
		var p: PartyMemberState = sim.state.teams[0][0]
		var e: PartyMemberState = sim.state.teams[1][0]
		add_spell(sim,p,"base.spell.wind_06","follow",Vector2i(4,0))
		sim.advance(12)
		p.weapon_enchantment = {"ratio":.5, "bleed":2}
		p.return_edge = "base.spell.metal_07"
		sim.cultivation.add_barrier(p,8,p.return_edge)
		sim.t01.apply_status(p,"附炎",4,p,sim.state.time_usec)
		sim.t01.apply_status(e,"锋痕",3,p,sim.state.time_usec)
		sim.t01.forced_rolls.assign([1.0 if missed else 0.0, .99, 0.0])
		var hp := e.hp
		check(sim.timeline.request("spell"),"union with stored attacks")
		sim.advance(1.32)
		check(is_equal_approx(hp-e.hp,0.0 if missed else 10.8),"only intrinsic water damage on hit")
		check(e.frozen_until==0 and sim.t01.layers(e,"寒霜")==0 and sim.t01.layers(e,"流血")==0,"no weapon frost or enchanted bleed")
		check(p.barrier==8 and not p.return_edge.is_empty() and not p.weapon_enchantment.is_empty(),"union preserves return edge and enchantment")
		check(sim.t01.layers(p,"附炎")==4 and sim.t01.layers(e,"锋痕")==3 and sim.state.item_runtime.follow.activation_count==0,"no flame, marks or followup spent")
		sim.t01.forced_rolls.assign([0.0,.99,0.0])
		sim.drain_events()
		check(sim.timeline.request("weapon"),"normal attack after union")
		var hits := sim.drain_events().filter(func(ev): return ev.kind=="damage")
		check(hits.any(func(ev): return ev.get("flame_packet",false)) and hits.any(func(ev): return ev.get("replay_status","")=="兵刃附魔"),"stored flame and metal packets reach the next attack")
		check(p.weapon_enchantment.is_empty() and sim.t01.layers(p,"附炎")==0 and p.barrier==4 and p.return_edge.is_empty(),"normal attack spends the reserves once")
		check(sim.state.item_runtime.follow.activation_count==1 and sim.t01.layers(e,"锋痕")==0 and e.frozen_until>sim.state.time_usec,"normal weapon reactions still work")
	for branch: String in ["","主兵","群兵"]:
		var sim := battle("base.spell.metal_08",branch,"base.map_item.expansion_liangyifenren")
		var p: PartyMemberState = sim.state.teams[0][0]
		var e: PartyMemberState = sim.state.teams[1][0]
		check(p.inventory.add_item("other","base.map_item.t01_0030",Vector2i(4,3)),"secondary frost sword")
		sim.attach(p,0,"other",false)
		sim.timeline.set_mode("other",false)
		sim.advance(8)
		sim.t01.apply_status(e,"缠绕",1,p,sim.state.time_usec)
		sim.t01.forced_rolls.assign([0.0,.99])
		check(sim.timeline.request("spell"),"split union "+branch)
		sim.advance(1.2)
		var hits := sim.drain_events().filter(func(ev): return ev.kind=="damage")
		var lead := 19.2 if branch=="主兵" else 9.6
		var other := 10.8 if branch=="群兵" else 5.4
		check(hits.size()==3 and hits[0].element=="base.element.water" and hits[1].element=="base.element.fire","one water/fire pair "+branch)
		check(hits.size()==3 and hits[0].value==lead and hits[1].value==lead and hits[2].value==other,"per-weapon weights "+branch)
		check(sim.t01.layers(e,"缠绕")==1 and sim.t01.layers(e,"寒霜")==0,"no status reaction or secondary effect")

func test_return_edge_split() -> void:
	var sim := battle("base.spell.metal_07","返锋","base.map_item.expansion_liangyifenren")
	var p: PartyMemberState = sim.state.teams[0][0]
	sim.advance(8)
	check(sim.timeline.request("spell"),"prepare split edge")
	sim.advance(.54)
	check(p.barrier==16,"full split weapon base shield")
	sim.t01.forced_rolls.assign([0.0,.99])
	check(sim.timeline.request("weapon"),"split attack with edge")
	var hits := sim.drain_events().filter(func(ev): return ev.kind=="damage")
	check(p.barrier==8 and p.return_edge.is_empty(),"spend exactly eight shield")
	check(hits.size()==2 and hits[0].value==14.4 and hits[1].value==14.4,"(16+8) split in half before the 1.2 multiplier")

func test_water_balance_snapshot() -> void:
	for frost: bool in [true,false]:
		var sim := battle("base.spell.water_02" if frost else "base.spell.water_01","" if frost else "覆霜")
		var p: PartyMemberState = sim.state.teams[0][0]
		var e: PartyMemberState = sim.state.teams[1][0]
		learn(p,"base.cultivation_book.water_02",5,"玄水两仪")
		sim.advance(6)
		sim.t01.apply_status(p,"润脉",1,p,sim.state.time_usec)
		if frost: sim.t01.apply_status(e,"寒霜",1,p,sim.state.time_usec)
		var hp := e.hp
		sim.t01.forced_rolls.assign([0.0,.99])
		check(sim.timeline.request("spell"),"water balance hit")
		sim.advance(.47)
		check(is_equal_approx(hp-e.hp,34.3 if frost else 14.5),"water balance uses only prior frost")
		check(sim.t01.layers(e,"寒霜")==(0 if frost else 2),"unchanged freeze consumption")

func test_flame_flight() -> void:
	for mode in ["late", "intercept", "miss", "烈火", "蓄炎"]:
		var sim := battle("base.spell.fire_01")
		var p: PartyMemberState = sim.state.teams[0][0]
		var e: PartyMemberState = sim.state.teams[1][0]
		e.armor_type_sources = {"test":"轻甲"}
		if mode in ["烈火","蓄炎"]:
			p.set_cultivation_rank("base.cultivation.qi_refining")
			p.definition.cultivation_layer = 10
			learn(p,"base.cultivation_book.fire_02",1,mode)
		sim.advance(10)
		if mode == "miss": learn(p,"base.cultivation_book.fire_03",1,"余焰")
		if mode != "late": check(sim.t01.apply_status(p,"附炎",10,p,sim.state.time_usec),"seed flame "+mode)
		if mode == "intercept":
			var spirit := p.spirit
			p.spirit = 0
			check(not sim.timeline.request("spell") and sim.t01.layers(p,"附炎")==10,"unpaid spell cannot reserve flame")
			p.spirit = spirit
		sim.drain_events()
		sim.t01.forced_rolls.assign([.999 if mode == "miss" else 0.0,.99,0.0])
		check(sim.timeline.request("spell") and sim.t01.layers(p,"附炎")==0,"reserve at launch "+mode)
		sim.advance(.1)
		if mode == "intercept": check(sim.timeline.request("weapon"),"weapon between launch and contact")
		if mode == "late":
			sim.t01.apply_status(e,"破甲",10,p,sim.state.time_usec)
			e.armor = 10
		sim.t01.apply_status(p,"附炎",4,p,sim.state.time_usec)
		sim.advance(.31)
		var events := sim.drain_events()
		var hits := events.filter(func(ev): return ev.kind=="damage").map(func(ev): return ev.value)
		var expected := {"late":[2.0],"intercept":[6.0,13.2,11.0],"miss":[],"烈火":[13.2,10.0],"蓄炎":[13.2,11.0]}
		check(hits == expected[mode] and sim.t01.layers(p,"附炎")==(9 if mode=="miss" else 4),"outgoing snapshot, live armor "+mode)
		var log := BattleLog.new()
		log.bind(sim.state.teams)
		log.consume(events,registry,false)
		var spent := log.rows.filter(func(row): return "附炎消耗10层" in row.notes)
		if mode == "late": check(spent.is_empty() and e.armor==0,"no late resonance, charge or stale armor")
		else: check(spent.size()==1 and spent[0].item_id=="base.spell.fire_01" and spent[0].miss.is_empty()==(mode!="miss"),"one consumption on contact row "+mode)

func test_counter_before_chase() -> void:
	for mode in ["chase","paid","reflect","survive"]:
		var p := actor("test.attacker")
		var e := actor("test.defender")
		check(p.inventory.add_item("weapon","base.map_item.qingshi_short_sword",Vector2i.ZERO),"equip sword")
		if mode == "paid":
			learn(p,"base.cultivation_book.wind_05",4)
			check(p.inventory.add_item("wind","base.spell.wind_06",Vector2i(4,0)),"equip chase")
		var charged: bool = mode in ["reflect","survive"]
		var shield := "t01_0076" if charged else "expansion_huijidun"
		e.definition.innate_armor_type = "重甲"
		check(e.inventory.add_item("shield","base.map_item."+shield,Vector2i.ZERO),"equip "+shield)
		var sim := BattleSimulation.new([p],[e],registry)
		check(sim.start(),"ready shield "+mode)
		sim.timeline.set_all(p,false)
		sim.timeline.set_all(e,false)
		sim.advance(16)
		p.hp = .2 if mode=="reflect" else 1.0
		e.hp = 7
		e.armor = 0
		if mode != "paid": sim.t01.apply_status(e,"失衡",4,p,sim.state.time_usec)
		var stamina := e.stamina
		var spirit := p.spirit
		sim.t01.forced_rolls.assign([0.0,.9,0.0,0.0,0.0])
		check(sim.timeline.request("weapon"),"attack "+mode)
		sim.advance(.15)
		if mode == "survive":
			check(p.hp==.8 and e.hp==0,"survives reflection and follows up")
		else:
			check(p.hp==0 and e.hp==2.2 and p.spirit==spirit,"lethal counter prevents chase and payment "+mode)
			check(stamina-e.stamina==(0 if charged else 2),"counter fee once "+mode)

func test_shield_counter_total() -> void:
	for kind in ["derived","dot","counter","marks"]:
		var sim := battle()
		var p: PartyMemberState = sim.state.teams[0][0]
		var e: PartyMemberState = sim.state.teams[1][0]
		learn(e,"base.cultivation_book.thunder_03",5,"雷罡反震")
		e.thunder_shields.assign([5.0,50.0])
		p.armor_type_sources = {"test":"轻甲"}
		e.armor_type_sources = {"test":"轻甲"}
		p.hp = 20 if kind=="marks" else 6
		e.hp = 10
		sim.t01.forced_rolls.assign([0.0,.9,0.0])
		if kind == "marks":
			sim.t01.apply_status(e,"锋痕",20,p,0)
			sim.t01.attack_item(p,e,sim._definitions.weapon,{"value":2,"damage_type":"法术型"},0,{"kind":"active"})
			check(p.hp==13.4 and e.thunder_shields==[41.8],"reflect half of 1.2 + 12 once")
		else:
			sim.t01.damage(p,e,30,"法术型","base.element.none",0,{"kind":kind},false,{"special":true})
			check(p.hp==0 and e.hp==10 and e.thunder_shields==[37.0],"reflect 5+13 before HP "+kind)

func test_extra_armor_replay() -> void:
	for mode in ["ice","low","melt","screen"]:
		var sim := battle("base.spell.fire_06") if mode=="melt" else battle("base.spell.water_02","裂冰")
		var p: PartyMemberState = sim.state.teams[0][0]
		var e: PartyMemberState = sim.state.teams[1][0]
		e.armor_type_sources = {"test":"轻甲"}
		e.armor = 2 if mode=="low" else 55
		if mode=="melt": sim.t01.apply_status(e,"破甲",10,p,0)
		if mode=="screen":
			e.sword_screen = {"value":5.0,"absorption":.4,"counter":15.0}
			p.hp = 1
		sim.t01.forced_rolls.assign([0.0,0.0])
		var item: ItemData = sim._definitions.spell
		var spell := sim.cultivation.data(p,item)
		var src := sim.t01.item_source("spell")
		src.kind = "active"
		var result := sim.cultivation.spell_attack(p,e,item,spell,src,0)
		var events := sim.drain_events()
		var metrics: Dictionary = sim.replay.item("spell").metrics
		var expected: float = {"ice":33.8,"low":26.0,"melt":24.8,"screen":5.0}[mode]
		check(is_equal_approx(result.effective,expected) and is_equal_approx(metrics.get("damage_total",0),expected),"skill and replay total "+mode)
		check(metrics.get("hits",0)==1 and metrics.get("attack_hits",0)==1,"one attack hit "+mode)
		var extra := events.filter(func(ev): return ev.kind=="armor_only")
		check(extra.size()==(1 if mode in ["ice","melt"] else 0),"only positive extra armor "+mode)

func test_melt_counter() -> void:
	for armor: float in [100.0,24.0]:
		var sim := battle("base.spell.fire_06")
		var p: PartyMemberState = sim.state.teams[0][0]
		var e: PartyMemberState = sim.state.teams[1][0]
		add_spell(sim,e,"base.spell.earth_08","counter",Vector2i.ZERO)
		sim.advance(10)
		e.armor_capacity_sources.test=100
		e.armor=armor
		sim.t01.apply_status(e,"破甲",10,p,sim.state.time_usec)
		sim.t01.forced_rolls.assign([0.0,.99])
		check(sim.timeline.request("spell"),"melt on stored counter")
		var pending := sim.queue._heap.filter(func(ev): return ev.kind=="spell_arrival")
		var loss := minf(armor,27.1)
		check(is_equal_approx(armor-e.armor,loss),"melt cannot exceed remaining armor")
		check(pending.size()==1 and is_equal_approx(pending[0].payload.source.spell.damage,20+loss),"only real melt armor loss counts, once")

func test_taxed_weapon_union() -> void:
	for spirit: float in [8.9, 9.4, 9.5]:
		var sim := battle("base.spell.earth_07")
		var collector: PartyMemberState = sim.state.teams[0][0]
		var payer: PartyMemberState = sim.state.teams[1][0]
		add_spell(sim, payer, "base.spell.metal_08", "union", Vector2i.ZERO)
		check(payer.inventory.add_item("second", "base.map_item.expansion_zhuofengjian", Vector2i(3,0)), "equip a participating weapon with a spirit fee")
		sim.attach(payer, 1, "second", false)
		sim.timeline.set_mode("second", false)
		sim.advance(10)
		var affordable := spirit >= 9.0
		var both := spirit == 9.5
		payer.spirit = spirit
		var stamina := payer.stamina
		var tax_spirit := collector.spirit
		var hp := collector.hp
		sim.t01.forced_rolls.assign([0.0, .99])
		sim.timeline.request("union")
		var events := sim.drain_events()
		var interrupts := events.filter(func(event): return event.kind == "cast_interrupted" and event.item_id == "base.spell.metal_08")
		check(interrupts.size() == int(not affordable) and sim.state.item_runtime.union.activation_count == int(affordable), "taxed union resolves once at the full threshold")
		check(is_equal_approx(payer.spirit, 0.0 if both else (0.4 if affordable else spirit)) and is_equal_approx(stamina - payer.stamina, 3.2 if both else (1.3 if affordable else 0.0)), "reserve taxed spell fee before choosing weapons")
		if affordable:
			var ids := ["second","enemy_weapon"] if both else ["enemy_weapon"]
			check(events.any(func(e): return e.kind=="replay_participants" and e.items==ids), "taxed list excludes unfunded weapons")
		check(collector.hp == hp, "taxed union waits for contact")
		sim.advance(1.2)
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

func test_element_layers() -> void:
	var sim := battle()
	var caster: PartyMemberState = sim.state.teams[0][0]
	var target: PartyMemberState = sim.state.teams[1][0]
	caster.set_cultivation_rank("base.cultivation.qi_refining")
	target.set_cultivation_rank("base.cultivation.qi_refining")
	target.armor_type_sources = {"test":"轻甲"}
	# Row and column order: metal, wood, water, fire, earth, wind, thunder.
	var elements := ["metal","wood","water","fire","earth","wind","thunder"]
	var pairs := ["0+0-0+-","-0+-0+0","0-0++0-","++-0-00","00-+0-+","--00+0+","+0+0--0"]
	for i in elements.size():
		for j in elements.size():
			target.defense_element = "base.element."+elements[j]
			var row_hit := sim.t01.damage(caster,target,10,"法术型","base.element."+elements[i],0,{},true,{})
			check(row_hit.hp_loss == {"+":12,"-":8,"0":10}[pairs[i][j]],"element pair "+elements[i]+"/"+elements[j])
	# Defense, ordinary shield, current armor, actual shield / armor / HP losses.
	for row in [
		["metal", 0, 11, 0, 11, 108], ["water", 0, 9, 0, 9, 72],
		["metal", 0, 50, 0, 50, 65.5], ["water", 0, 50, 0, 50, 35.6],
		["metal", 100, 50, 30, 50, 29.5], ["water", 100, 50, 30, 50, 11.6],
		["metal", 10, 0, 10, 0, 108], ["water", 10, 0, 10, 0, 72],
		["metal", 0, 0, 0, 0, 120], ["water", 0, 0, 0, 0, 80],
		["metal", 0, 110, 0, 110, 0], ["water", 0, 120, 0, 90, 0],
		["metal", 0, 1, 0, 1, 118.9], ["fire", 100, 50, 30, 50, 20],
		["none", 0, 50, 0, 50, 50], ["wind", 0, 50, 0, 50, 50]
	]:
		target.defense_element = "base.element." + row[0]
		target.barrier = row[1]
		target.armor = row[2]
		var hp := target.hp
		sim.drain_events()
		var hit := sim.t01.damage(caster,target,100,"法术型","base.element.fire",0,{"kind":"active"},true,{})
		check(hit.adjusted == 100 and target.barrier == row[1]-row[3] and target.armor == row[2]-row[4] and is_equal_approx(hp-target.hp,row[5]), "element layers "+str(row))
		var hits := sim.drain_events().filter(func(e): return e.kind == "damage")
		check(hits.size() == 1 and hits[0].shield_absorbed == row[3] and hits[0].armor_absorbed == row[4] and hits[0].value == row[5] and is_equal_approx(hit.effective,row[3]+row[4]+row[5]), "actual losses "+str(row))
	target.defense_element = "base.element.metal"
	target.armor = 1.5
	var rounded := sim.t01.damage(caster,target,1.4,"法术型","base.element.fire",0,{},true,{})
	check(rounded.armor_loss == 1.5 and rounded.hp_loss == 0,"rounded armor absorbs the entire hit")
	target.barrier = 10
	target.thunder_shields.assign([60.0])
	target.armor = 20
	var special := sim.t01.damage(caster,target,100,"法术型","base.element.fire",0,{},true,{"special":true})
	check(target.thunder_shields.is_empty() and target.barrier == 10 and special.hp_loss == 26.2, "60% thunder shield, no second shield, then counter")
	target.barrier = 0
	for source in [{"kind":"dot","label":"灼烧"}, {"kind":"derived","label":"锋痕"}]:
		target.defense_element = "base.element.wood"
		target.armor = 50
		var element := "fire" if source.kind == "dot" else "metal"
		var damage := sim.t01.damage(caster,target,100,"法术型","base.element."+element,0,source,false,{})
		check(damage.hp_loss == 50 and damage.armor_loss == 50, "status damage ignores counters "+source.label)
	for ranks in [["mortal","qi_refining",100],["qi_refining","mortal",100],["qi_refining","foundation",120],["foundation","qi_refining",120]]:
		caster.set_cultivation_rank("base.cultivation."+ranks[0])
		target.set_cultivation_rank("base.cultivation."+ranks[1])
		var packet := sim.t01.damage(caster,target,100,"法术型","base.element.fire",0,{},true,{})
		check(packet.hp_loss == ranks[2],"both parties need qi or higher "+str(ranks))
	target.armor = 50
	sim.drain_events()
	sim.t01.damage(caster,target,100,"法术型","base.element.fire",0,{"replay_flat_support":{"value":10}},true,{})
	var assists := sim.drain_events().filter(func(e): return e.kind=="replay_assist")
	check(assists.size()==1 and is_equal_approx(assists[0].value,12),"support compares actual HP loss 65.5 vs 53.5")
	target.armor = 0
	var local_bonus := sim.t01.damage(caster,target,100,"法术型","base.element.fire",0,{"primary":true,"spell":{"armor_bonus":.1}},true,{})
	check(local_bonus.hp_loss == 130,"HP-only branch adds to the same layer")

func test_element_sources() -> void:
	var caster := actor("test.element.caster")
	caster.set_cultivation_rank("base.cultivation.foundation")
	check(caster.inventory.add_item("sword","base.map_item.t01_0029",Vector2i.ZERO),"equip fire sword")
	check(caster.inventory.add_item("shield","base.map_item.t01_0075",Vector2i(3,0)),"equip wooden shield")
	var enemy := PartyMemberState.new(registry.get_enemy("base.enemy.jinsuilinghuang"),registry)
	enemy.equip_definition_loadout()
	var sim := BattleSimulation.new([caster],[enemy],registry)
	check(sim.start(),"cross-realm battle starts "+sim.configuration_error)
	sim.advance(.01)
	check(not sim.clock.paused and sim.configuration_error.is_empty(),"cross-realm battle advances")
	check(caster.defense_element=="base.element.wood" and enemy.defense_element=="base.element.fire","player gear vs creature element")
	var wings := registry.get_item("base.organ.jinsuilinghuang_jinwenhuangchi")
	caster.armor = 0
	sim.t01.forced_rolls.assign([0.0])
	var strike := sim.t01.attack_item(enemy,caster,wings,wings.effects[0],0,{"kind":"active"})
	check(caster.armor_type == "无甲" and is_equal_approx(strike.hp_loss,13.0),"fire organ against unarmored wooden shield defense (9 x 1.2 x 1.2)")
	# Keep the fire-vs-metal armor overflow example on a metal creature.
	enemy = PartyMemberState.new(registry.get_enemy("base.enemy.cuizhenlingfeng"),registry)
	enemy.equip_definition_loadout()
	sim = BattleSimulation.new([caster],[enemy],registry)
	check(sim.start() and enemy.defense_element == "base.element.metal", "metal target for fire talisman")
	enemy.armor = 4
	var talisman := registry.get_item("base.map_item.talisman_chiyanfu")
	sim.t01.forced_rolls.assign([0.0])
	var hp := enemy.hp
	sim.talismans.activate(caster,talisman,talisman.effects[0],0,{"kind":"active"})
	check(enemy.armor == 0 and is_equal_approx(hp-enemy.hp,31.6),"fire talisman (30 - 4 / 1.1) x 1.2")
	var no_element := registry.get_enemy("base.enemy.qingfenglingtang")
	no_element.erase("element")
	var other := PartyMemberState.new(no_element,registry)
	other.equip_definition_loadout()
	var unmarked := BattleSimulation.new([actor("test.unmarked.caster")],[other],registry)
	check(unmarked.start() and other.defense_element=="base.element.none","metal attack never grants innate metal defense")
	var isolated := battle()
	caster = isolated.state.teams[0][0]
	enemy = isolated.state.teams[1][0]
	caster.set_cultivation_rank("base.cultivation.qi_refining")
	caster.definition.cultivation_layer = 10 # This damage fixture needs five 附炎 and ten 破甲.
	enemy.set_cultivation_rank("base.cultivation.qi_refining")
	enemy.armor_type_sources = {"test":"轻甲"}
	enemy.defense_element = "base.element.wood"
	for row in [["t01_0029",9.6],["expansion_chisuideng",7.2],["throwable_chizonghuoji",43.2]]:
		var item := registry.get_item("base.map_item."+row[0])
		isolated.t01.forced_rolls.assign([0.0,0.99])
		var hit := isolated.t01.attack_item(caster,enemy,item,item.effects[0],0,{"kind":"active"})
		check(is_equal_approx(hit.hp_loss,row[1]),"intrinsic elemental damage "+item.id)
	caster.weapon_enchantment = {"ratio":.5}
	isolated.t01.apply_status(caster,"附炎",5,caster,0)
	isolated.t01.forced_rolls.assign([0.0,0.99])
	var sword := registry.get_item("base.map_item.t01_0029")
	var mixed := isolated.t01.attack_item(caster,enemy,sword,sword.effects[0],0,{"kind":"active"})
	check(is_equal_approx(mixed.hp_loss,18.6),"fire sword 9.6 + enchantment 4 + flame 5, statuses get no counter")
	isolated.t01.apply_status(enemy,"破甲",10,caster,0)
	enemy.armor = 200
	var bypass := isolated.t01.damage(caster,enemy,100,"法术型","base.element.fire",0,{},true,{})
	check(bypass.armor_loss==99 and bypass.hp_loss==12,"10% bypass skips armor factor")
	enemy.armor = 11
	var partial := isolated.t01.damage(caster,enemy,100,"法术型","base.element.fire",0,{},true,{})
	check(partial.armor_loss==11 and partial.hp_loss==108 and partial.effective==119,"10 bypass + 80 overflow, actual losses include all 11 armor")
	enemy.combat_statuses.clear()
	enemy.armor = 0
	isolated.t01.apply_status(enemy,"失衡",1,caster,0)
	isolated.t01.forced_rolls.assign([0.0,0.99,0.0,0.0])
	isolated.drain_events()
	var split := registry.get_item("base.map_item.expansion_liangyifenren")
	isolated.t01.attack_item(caster,enemy,split,split.effects[0],0,{"kind":"active"})
	var halves := isolated.drain_events().filter(func(e): return e.kind=="damage")
	check(halves.map(func(e): return e.value)==[6.4,9.6,3.2,4.8],"water disadvantage and fire advantage stay separate on follow-up")
	enemy.armor = 50
	enemy.barrier = 100
	isolated.t01.forced_rolls.assign([0.0])
	var spell := registry.get_item("base.spell.fire_01")
	hp = enemy.hp
	isolated.cultivation.spell_attack(caster,enemy,spell,{"element":"fire","damage":100}, {}, 0)
	check(enemy.barrier==70 and enemy.armor==0 and is_equal_approx(hp-enemy.hp,29.5),"spell attack shares the same shield-first settlement")

func test_element_branches() -> void:
	var sim := battle("base.spell.water_02","贯寒")
	var caster: PartyMemberState = sim.state.teams[0][0]
	var target: PartyMemberState = sim.state.teams[1][0]
	target.armor_type_sources = {"test":"轻甲"}
	learn(caster,"base.cultivation_book.fire_02",2,"乘克")
	learn(target,"base.cultivation_book.metal_02",2,"逆克")
	# Fire 乘克, metal 逆克 requires an actual matching body armor.
	for row in [["metal","none",0,12,117],["metal","none",0,50,75.8],["metal","none",100,50,36.8],["metal","metal",0,50,65.5],["water","metal",0,50,35.6]]:
		target.defense_element = "base.element."+row[0]
		target.body_element = "base.element."+row[1]
		target.armor = row[3]
		target.barrier = row[2]
		var hit := sim.t01.damage(caster,target,100,"法术型","base.element.fire",0,{"primary":true},true,{})
		check(hit.adjusted == 100 and hit.armor_loss == row[3] and hit.hp_loss == row[4],"counter branches on armor and HP "+str(row))
	target.defense_element = "base.element.metal"
	target.armor = 50
	var guarded := sim.t01.damage(caster,target,100,"法术型","base.element.thunder",0,{},true,{})
	check(guarded.hp_loss == 55,"inverse counter alone reduces both layers by 10 points")
	target.defense_element = "base.element.fire"
	target.body_element = "base.element.none"
	var spear := registry.get_item("base.spell.water_02")
	var params := sim.cultivation.data(caster,spear)
	for boosted in [false,true]:
		if boosted: learn(caster,"base.cultivation_book.water_02",2,"乘克")
		target.armor = 20
		sim.t01.forced_rolls.assign([0.0])
		var strike := sim.cultivation.spell_attack(caster,target,spear,params,{},0)
		# From 33.8, armor absorbs 20 / 1.2 or 20 / 1.3 before applying the HP rate.
		check(is_equal_approx(strike.hp_loss,25.8 if boosted else 22.3),"贯寒 and 乘克 add points at each layer")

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

func test_thunder_timing() -> void:
	for sky in [false, true]:
		var spell := "base.spell.thunder_04" if sky else "base.spell.thunder_03"
		for branch: String in (["","镇邪","引劫"] if sky else ["","疾霆","重链"]):
			var sim := battle(spell,branch)
			var p: PartyMemberState = sim.state.teams[0][0]
			var e: PartyMemberState = sim.state.teams[1][0]
			var hp := e.hp
			var miss := branch in ["疾霆","镇邪"]
			var marks := 0 if branch=="重链" else 10
			sim.advance(10 if sky else (6 if branch=="疾霆" else 8))
			if marks: sim.t01.apply_status(e,"雷印",marks,p,sim.state.time_usec)
			sim.t01.apply_status(e,"连环",5,p,sim.state.time_usec)
			sim.t01.forced_rolls.assign([.999999 if miss else 0.0])
			check(sim.timeline.request("spell"),"cast "+spell+branch)
			sim.advance(.699999 if sky else .499999)
			check(e.hp==hp and sim.t01.layers(e,"雷印")==marks,"no early damage "+branch)
			sim.advance(.000001)
			if miss:
				sim.advance(2)
				check(e.hp==hp and not sim.drain_events().any(func(event): return event.kind in ["thunder_launch","spell_impact","status_consumed"]), "dodge cancels burst and reactions "+branch)
				continue
			check(e.hp<hp and sim.t01.layers(e,"雷印")==marks and sim.t01.layers(e,"连环")==5,"only primary lands "+branch)
			hp=e.hp
			sim.advance(.8 if sky else .5)
			sim.advance(.099999 if marks else .166666)
			check(e.hp==hp and sim.t01.layers(e,"雷印")==marks and sim.t01.layers(e,"连环")==5,"no early debit "+branch)
			sim.advance(.000001)
			check(e.hp<hp and sim.t01.layers(e,"雷印")==0 and sim.t01.layers(e,"连环")== (5 if marks else 4),"first reaction at contact "+branch)
			sim.advance(1)
			var hits := sim.drain_events().filter(func(event): return event.kind=="damage" and event.has("derived_effect"))
			check(hits.size()==(1 if sky else 2) and sim.t01.layers(e,"连环")== (5 if sky else (4 if marks else 3)), "reaction count and costs "+branch)
			# The unarmored fixture has SPELL efficiency 120%. Status reactions do not counter.
			if branch=="重链": check(hits.size()==2 and hits[0].value==12 and hits[1].value==13.6,"bonus only on second chain")
			if branch=="引劫": check(hits.size()==1 and hits[0].value==153,"enhanced thunder strike")
	var canceled := battle("base.spell.thunder_03")
	var owner: PartyMemberState = canceled.state.teams[0][0]
	var target: PartyMemberState = canceled.state.teams[1][0]
	canceled.advance(8)
	canceled.t01.apply_status(target,"雷印",10,owner,8_000_000)
	canceled.t01.forced_rolls.assign([0.0])
	canceled.timeline.request("spell")
	canceled.advance(.6)
	canceled.t01.consume(target,"雷印",10)
	canceled.t01.apply_status(target,"雷印",10,owner,8_600_000)
	canceled.advance(1)
	check(canceled.t01.layers(target,"雷印")==10 and canceled.cultivation.pending_impacts==0 and not canceled.drain_events().any(func(event): return event.kind=="thunder_launch"),"new marks cannot replace dispelled marks")
	canceled.advance(6.4)
	canceled.t01.forced_rolls.assign([0.0])
	check(canceled.timeline.request("spell"),"cast again on the replacement marks")
	canceled.advance(1)
	canceled.t01.consume(target,"雷印",10)
	var hp_before := target.hp
	canceled.advance(.1)
	var events := canceled.drain_events()
	check(target.hp==hp_before and events.any(func(event): return event.kind=="thunder_cancel" and event.launch_usec==17_000_000),"dispel during windup interrupts the strike")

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
	thunder.advance(0.599999)
	check(e.hp>0 and e.hp<25 and thunder.t01.layers(e,"雷印")==20, "double lightning reserves without spending")
	thunder.advance(.000001)
	check(thunder.cultivation.pending_impacts==0 and thunder.cultivation.thunder_pending.is_empty(),"victory cancels remaining strike")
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
	check(p.armor_type=="轻甲","earlier shield cannot affect body classification")
	check(p.defense_element=="base.element.none","equal element weights independently scan NONE first")
	p.inventory.take("later_body")
	var other := ItemData.new({"id":"test.armor.other","name":"测试轻盾","type":"armor","category":"armor","tags":[],"effects":[],"size":[2,1],"cooldown":0,"armor_type":"轻甲","armor_slot":"盾"})
	registry._items[other.id]=other
	p.inventory.add_item("other",other.id,Vector2i(2,0))
	sim.t01.refresh_equipment(p)
	check(not p.armor_choice_required and p.armor_type=="无甲","shields without body armor resolve as unarmored")
	p.armor_choice="轻甲"; sim.t01.refresh_equipment(p)
	check(not p.armor_choice_required and p.armor_type=="无甲","legacy manual choice cannot override unarmored without body armor")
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
	check(is_equal_approx(poison.t01.adjusted_damage(p,e,100,"钝击","base.element.none",2_000_000,{"kind":"active"},true),100),"weakness direct reduction20 percent")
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
