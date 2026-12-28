extends SceneTree

var registry := ContentRegistry.new()
var checks := 0
var failures := 0
const ELEMENTS := {"biyetengling":"wood", "xiwenlingyuan":"water", "taibeishiling":"earth",
	"lanlinglingsun":"thunder", "qingfenglingtang":"metal", "yanbilingyuan_huguo":"earth", "yanbilingyuan_shouxue":"earth"}
const CASES := [
	["biyetengling",72,21,14,0,6,20,8], ["xiwenlingyuan",80,20,12,0,5,22,8],
	["taibeishiling",92,32,28,6,4,24,8], ["lanlinglingsun",68,12,30,0,5,26,8],
	["qingfenglingtang",68,42,24,1,5,28,8], ["yanbilingyuan_huguo",104,55,36,7,9,50,12],
	["yanbilingyuan_shouxue",120,63,40,8,9,60,12]
]
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: "+message)
func enemy(slug: String) -> PartyMemberState:
	var member := PartyMemberState.new(registry.get_enemy("base.enemy."+slug),registry)
	member.equip_definition_loadout()
	return member
func dummy() -> PartyMemberState:
	var raw := registry.get_character("base.character.chen_yu")
	raw.id="test.target"; raw.cultivation_rank="base.cultivation.qi_refining"
	raw.max_hp=100000; raw.max_stamina=10000; raw.max_spirit=10000
	return PartyMemberState.new(raw,registry)
func instance(member: PartyMemberState, suffix: String) -> String:
	for entry: Dictionary in member.inventory.get_instances():
		if entry.item_id.ends_with(suffix): return entry.instance_id
	return ""
func duel(member: PartyMemberState) -> BattleSimulation:
	var sim := BattleSimulation.new([dummy()],[member],registry)
	check(sim.start(),"simulation starts: "+sim.configuration_error)
	return sim
func run() -> void:
	check(registry.load_base_content(),"content loads: "+str(registry.errors))
	if not registry.errors.is_empty(): quit(1); return
	var catalog := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(),"inventory catalog: "+catalog.error)
	if not catalog.error.is_empty(): quit(1); return
	check(registry.register_item({"id":"base.test.spirit_sword","name":"结算测试剑","type":"weapon","category":"weapon","quality":"凡品","tags":[],"size":[1,1],"cooldown":4,"stamina_cost":1,"rule_version":1,"combat":{"source_location":"isolated test only","hit_chance":1.0},"effects":[{"trigger":"on_activate","effect":"damage","value":100,"damage_type":"斩击"}]}),"register isolated lethal fixture")
	for row: Array in CASES:
		var member := enemy(row[0]); var sim := duel(member)
		check(member.defense_element == "base.element." + ELEMENTS[row[0]], row[0]+" innate defensive element")
		check(member.hp==row[1] and member.stamina==row[2] and member.spirit==row[3] and member.armor==row[4],row[0]+" exact equipped full resources")
		check(member.inventory.get_instances().size()==row[5],row[0]+" loadout count")
		check(member.definition.progression_rewards.cultivation==row[6] and member.definition.progression_rewards.experience==row[7],row[0]+" reward values")
		check(registry.enemy_battle_error(member.id).is_empty(),row[0]+" art ready")
		check(member.board.grid_size==Vector2i(4,4 if row[0].begins_with("yanbilingyuan") else 3),"board dimensions")
		for entry: Dictionary in member.inventory.get_instances():
			var item := registry.get_item(entry.item_id)
			check((load(item.icon_path) as Texture2D).get_image().has_mipmaps(),"mipmap "+item.id)
		sim.advance(2.6)
		check(not sim.drain_events().any(func(e:Dictionary):return e.kind=="item_activated"),"first cast waits full CD")
		sim.advance(12)
		check(sim.drain_events().any(func(e:Dictionary):return e.kind=="damage"),row[0]+" attacks execute")
		var fighter:=dummy()
		check(fighter.inventory.add_item("test.sword", "base.test.spirit_sword", Vector2i.ZERO),"equip live attack fixture")
		var opponent:=enemy(row[0])
		var full:=BattleSimulation.new([fighter],[opponent],registry)
		check(full.start(),"full battle starts")
		full.advance(300)
		check(full.state.result=="victory" and opponent.hp==0,row[0]+" actual attacks finish battle")
		var materials: Array = member.definition.loot
		check(materials.size() >= 3 and materials.all(func(e: Dictionary): return e.chance == 0.33),row[0]+" drop pool")
		var rolls: Array = []; rolls.resize(materials.size()); rolls.fill(0.329)
		var remaining: Array = member.inventory.get_instances().map(func(e:Dictionary):return e.item_id)
		var reward := BattleLoot.candidate(catalog.state,member.definition,"test."+row[0],rolls,remaining)
		check(reward.error.is_empty() and reward.drops.size()==materials.size(),"all eligible 33% rolls can drop")
		for drop: String in reward.drops:
			check(registry.get_item(drop).quality=="凡品" and registry.get_item(drop).effects.is_empty(),"drop is inert mortal-quality material")
	test_periodic()
	test_controlled_recovery()
	test_controlled_responses()
	test_thresholds()
	test_combo()
	test_organ_reactions()
	test_last_combo()
	test_buff_and_fruit(catalog.state)
	test_reinsertion_and_order()
	test_validation()
	print("SPIRIT CREATURES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func test_controlled_recovery() -> void:
	# Control starts at 9 s with 1 s of work left. Trigger on the first
	# eligible microsecond and invalidate all earlier queue entries.
	for mode in ["freeze", "disable", "disrupt", "root", "overlap", "cleanse"]:
		var pet := enemy("biyetengling")
		var sim := duel(pet)
		sim.timeline.set_all(pet, false)
		pet.spirit = 0
		sim.advance(9)
		var id := instance(pet, "xulubao")
		var kind: String = "freeze" if mode in ["overlap", "cleanse"] else mode
		var scope: String = {"disable":"items", "root":"weapons", "cleanse":id}.get(mode, "all")
		check(sim.timeline.apply_control(pet, kind, scope, 3_000_000, "test", 9_000_000), "control " + mode)
		if mode == "overlap":
			check(sim.timeline.apply_control(pet, "disable", "items", 1_000_000, "test", 9_000_000), "overlap")
		if mode == "cleanse":
			sim.advance(0.5)
			sim.timeline.clear_control(pet, id, ["freeze"], sim.state.time_usec)
		var due: int = {"freeze":13_000_000, "disable":22_000_000, "disrupt":10_333_334,
			"root":10_000_000, "overlap":22_000_000, "cleanse":10_500_000}[mode]
		sim.advance((due - 1 - sim.state.time_usec) / 1e6, true)
		check(pet.spirit == 0, "no early recovery " + mode)
		sim.advance(0.000001, true)
		check(pet.spirit == 7, "first eligible recovery " + mode)
		sim.advance(2.1)
		check(pet.spirit == 7, "one recovery only " + mode)

	# Already consumed fruit is independent of the skin's periodic recovery.
	var ape := enemy("yanbilingyuan_huguo")
	var battle := duel(ape)
	battle.timeline.set_all(ape, false)
	battle.timeline.set_mode(instance(ape, "shanlingguo"), true)
	ape.hp = 20
	battle.advance(12)
	check(instance(ape, "shanlingguo").is_empty(), "fruit consumed before freeze")
	var hp := ape.hp
	ape.stamina = 0
	check(battle.timeline.apply_control(ape, "freeze", "all", 7_000_000, "test", battle.state.time_usec), "freeze after fruit")
	battle.advance(6)
	check(ape.hp == hp + 18 and ape.stamina == 24, "three fruit ticks survive freeze, skin does not tick")

func test_controlled_responses() -> void:
	for slug: String in ["tieeyanhuan", "yanbilingyuan_huguo", "yanbilingyuan_shouxue"]:
		for kind in ["freeze", "disable"]:
			for recovered in [false, true]:
				var pet := enemy(slug)
				var sim := duel(pet)
				sim.timeline.set_all(pet, false)
				var badger := slug == "tieeyanhuan"
				var id := instance(pet, "juedijiangu" if badger else "hujing")
				var record := sim.item_rules.unit(id)
				var scope := "items" if kind == "disable" else "all"
				check(sim.timeline.apply_control(pet, kind, scope, 3_000_000, "test", 0), "control " + slug)
				var attacker: PartyMemberState = sim.state.teams[0][0]
				pet.armor = 0
				pet.hp = pet.maximum("hp") * 0.4 + 2
				sim.t01.direct_hp(pet, 2, attacker, 0, "流血")
				check(not record.triggered and pet.armor == 0 and not pet.temporary_effects.has(record.item.id), "held " + slug)
				if recovered: sim.t01.restore(pet, "hp", 5, 0)
				sim.advance(3)
				if recovered:
					check(not record.triggered, "recovered before release " + slug)
					sim.t01.direct_hp(pet, 5, attacker, 3_000_000, "流血")
				check(record.triggered, "eligible at forty percent " + slug)
				if badger:
					check(pet.armor == 5, "armor once")
					pet.armor = 0
					sim.t01.direct_hp(pet, 1, attacker, 3_000_000, "流血")
					check(pet.armor == 0, "no duplicate armor")
				else:
					check(pet.temporary_effects.get(record.item.id, {}).get("until") == 11_000_000, "full buff after release")

func test_periodic() -> void:
	for row: Array in [["biyetengling",10,7],["xiwenlingyuan",9,8],["yanbilingyuan_huguo",6,3]]:
		var member := enemy(row[0]); var sim := duel(member)
		sim.timeline.set_all(member,false)
		member.spirit=0; member.stamina=0
		sim.advance(row[1]-.01)
		check(member.spirit==0,"periodic no immediate tick")
		sim.advance(.01)
		check(member.spirit==row[2],"periodic first exact tick")
		if row[0].begins_with("yanbi"): check(member.stamina==6,"dual periodic resources")
		member.hp=0; var before:=member.spirit
		sim.advance(row[1]); check(member.spirit==before,"death prevents periodic healing")

func test_thresholds() -> void:
	var member := enemy("lanlinglingsun"); var sim := duel(member)
	for entry: Dictionary in member.inventory.get_instances(): sim.timeline.set_mode(entry.instance_id,false)
	var id := instance(member,"guixiweiyu")
	sim.timeline.set_mode(id,true)
	sim.advance(12)
	check(sim.state.item_runtime[id].activation_count==0 and sim.timeline.remaining(id)==0,"tail ready at full CD, waits for threshold")
	member.stamina=4.8; sim._wake_items(sim.state.time_usec)
	check(member.stamina==12 and member.spirit==28,"40% inclusive, restore capped at new maximum and costs once")
	member.stamina=0; sim.advance(12)
	check(sim.state.item_runtime[id].activation_count==2,"second allowed use")
	member.stamina=0; sim.advance(24)
	check(member.stamina==0 and sim.state.item_runtime[id].activation_count==2,"two-use limit")
	# Reinsertion of the same unit cannot renew use count or refill resources.
	sim.detach(id); sim.attach(member,1,id,true)
	check(not sim.item_rules.available(id) and member.stamina==0,"reinsertion retains use limit without refill")
	var stone := enemy("taibeishiling"); var s := duel(stone)
	s.timeline.set_all(stone,false); var repair:=instance(stone,"jutu");s.timeline.set_mode(repair,true)
	stone.armor = stone.maximum("armor")
	s.advance(13);check(stone.spirit==28 and s.state.item_runtime[repair].activation_count==0,"full armor skips cost")
	stone.armor=20;s._wake_items(s.state.time_usec)
	check(stone.armor==26 and stone.spirit==26 and s.t01.layers(stone,"坚韧")==3,"damaged armor repairs and gains tenacity")

func test_organ_reactions() -> void:
	var mantis := enemy("qingfenglingtang")
	var sim := duel(mantis)
	var p: PartyMemberState = sim.state.teams[0][0]
	sim.timeline.set_all(mantis,false)
	sim.advance(10)
	sim.t01.forced_rolls.assign([0.0,.999,0.0,.99,0.0,.99])
	check(sim.timeline.request(instance(mantis,"_jinfeng")) and sim.t01.layers(p,"锋痕")==2,"wing leaves marks")
	check(sim.timeline.request(instance(mantis,"_qingfenglianzhi")) and sim.t01.layers(p,"锋痕")==2,"missed first cut does not consume marks")
	sim.advance(.21)
	check(sim.t01.layers(p,"锋痕")==0 and sim.timeline.request(instance(mantis,"_chuanyeci")),"second cut consumes marks before pierce")
	var marks := sim.drain_events().filter(func(ev): return ev.kind=="damage" and ev.get("label")=="锋痕")
	check(marks.size()==1,"combo and pierce cannot spend the same marks twice")

	for suffix in ["cslz_tusk","cslz_hoof","qingfenglingtang_jinfeng"]:
		var item := registry.get_item("base.organ."+suffix)
		var hit: Dictionary = item.effects_for("on_activate").filter(func(effect): return effect.effect=="damage")[0]
		var physical: bool = suffix != "qingfenglingtang_jinfeng"
		for status in ["反锋","锋痕"]:
			var attacker := enemy("chisong_liaozhu" if physical else "qingfenglingtang")
			var fight := duel(attacker)
			var target: PartyMemberState = fight.state.teams[0][0]
			target.barrier = 16
			# Seed both pools independently of a wild boar's zero status capacity.
			target.definition.cultivation_layer = 4
			attacker.definition.status_capacity = 4
			check(fight.t01.apply_status(target,status,2,target if status=="反锋" else attacker,0),"seed "+status)
			check(fight.t01.apply_status(target,"失衡",4,attacker,0),"seed imbalance")
			target.temporary_effects.block = {"talisman":true,"kind":"avoid_attack","charges":1}
			fight.t01.forced_rolls.assign([0.0,0.0,.99,0.0,0.0])
			var src := {"kind":"active","item_id":item.id}
			var blocked := fight.t01.attack_item(attacker,target,item,hit,0,src)
			check(blocked.get("talisman_blocked",false) and fight.t01.layers(target,status)==2,"blocked organ "+status)
			var result := fight.t01.attack_item(attacker,target,item,hit,0,src)
			check(result.hit and result.post_shield>0 and target.barrier<16,"organ passes shield "+suffix)
			check(fight.t01.layers(target,status)==(0 if physical else 2),suffix+" "+status)
			var reactions := fight.drain_events().filter(func(ev): return ev.kind=="damage" and ev.get("label")==status)
			check(reactions.size()==(1 if physical else 0) and fight.t01.layers(target,"失衡")==4,"no weapon chase "+suffix)

func test_combo() -> void:
	var falcon := enemy("lanlinglingsun")
	var flight := duel(falcon)
	for i in 16: flight.t01.forced_rolls.append(.5)
	flight.advance(6.1)
	var attacks := flight.drain_events().filter(func(e): return e.kind == "damage")
	check(attacks.map(func(e): return [e.element, e.damage_type]) == [
		["base.element.thunder", "穿刺"], ["base.element.thunder", "穿刺"], ["base.element.wind", "法术型"]
	], "two single-hit thunder pecks, then a wind strike")
	var mantis := enemy("qingfenglingtang")
	var battle := duel(mantis)
	var pierce := instance(mantis,"_chuanyeci")
	for i in 24: battle.t01.forced_rolls.append(.1)
	battle.advance(9.99, true)
	var target: PartyMemberState = battle.state.teams[0][0]
	check(battle.state.item_runtime[pierce].activation_count == 0 and battle.t01.layers(target,"锋痕")==2,"gold marks precede the first pierce")
	battle.advance(.01, true)
	check(battle.state.item_runtime[pierce].activation_count == 1 and battle.t01.layers(target,"锋痕")==0,"pierce consumes marks at 10s")
	for row: Array in [["qingfenglingtang","qingfenglianzhi",3.8,.2,3],["yanbilingyuan_huguo","lianbizhongchui",8.2,.3,6],["yanbilingyuan_shouxue","lianbizhongchui_shouxue",8.2,1.1,6]]:
		var member := enemy(row[0]);var sim := duel(member)
		sim.timeline.set_all(member,false);var id:=instance(member,row[1]);sim.timeline.set_mode(id,true)
		for i in 20:sim.t01.forced_rolls.append(.1)
		sim.advance(row[2]);var first:=sim.drain_events().filter(func(e:Dictionary):return e.kind=="damage" and e.get("instance_id")==id)
		var stamina:=member.stamina
		check(first.size()==1,"combo first hit at CD")
		sim.advance(row[3]-.01);check(not sim.drain_events().any(func(e:Dictionary):return e.kind=="damage"),"combo gap respected")
		sim.advance(.01);check(sim.drain_events().filter(func(e:Dictionary):return e.kind=="damage").size()==1 and member.stamina==stamina,"second hit no duplicate fee")

func test_buff_and_fruit(catalog: MapLoadoutState) -> void:
	# Crossing the HP threshold must wake an already held dispel even if
	# there is no other queued action at the hit timestamp.
	var ape := enemy("yanbilingyuan_shouxue")
	var active := duel(ape)
	active.timeline.set_all(ape, false)
	var attacker: PartyMemberState = active.state.teams[0][0]
	active.t01.apply_status(ape, "驱散", 1, attacker, 0)
	active.advance(1.2, true)
	check(active.t01.layers(ape, "驱散") == 1, "dispel is held before the hit")
	ape.hp = 49
	active.t01.direct_hp(ape, 2, attacker, active.state.time_usec, "流血")
	check(ape.temporary_effects.has("base.organ.yanbilingyuan_hujing"), "first low-HP hit registers protection immediately")
	active.advance(1, true)
	check(not ape.temporary_effects.has("base.organ.yanbilingyuan_hujing") and active.t01.layers(ape, "驱散") == 0, "protection dispelled once")
	var member:=enemy("yanbilingyuan_huguo");var sim:=duel(member)
	sim.timeline.set_all(member,false)
	var target: PartyMemberState = sim.state.teams[0][0]
	var physical := sim.t01.adjusted_damage(member,target,10,"钝击","base.element.none",0,{},true)
	var spell := sim.t01.adjusted_damage(member,target,10,"法术型","base.element.earth",0,{},true)
	member.hp=41.6;sim._wake_items(0)
	check(sim.t01.adjusted_damage(member,target,10,"钝击","base.element.none",0,{},true)==physical+2,"low HP adds 20% of base physical damage")
	check(sim.t01.adjusted_damage(member,target,10,"法术型","base.element.earth",0,{},true)==spell,"buff excludes spells")
	sim.advance(8)
	check(sim.t01.adjusted_damage(member,target,10,"钝击","base.element.none",8_000_000,{},true)==physical,"buff expires without retrigger")
	var fruit:=instance(member,"shanlingguo");sim.timeline.set_mode(fruit,true)
	member.hp=member.maximum("hp")*0.21;member.stamina=0;sim.advance(4)
	check(not member.inventory.get_instance(fruit).is_empty(),"ready fruit waits above 20% HP")
	member.hp=member.maximum("hp")/5.0
	sim._wake_items(sim.state.time_usec)
	check(member.inventory.get_instance(fruit).is_empty(),"ready fruit consumed at exactly 20%")
	var hp:=member.hp;var stamina:=member.stamina
	sim.advance(5.99)
	var achievement := MapLoadoutState.Achievements
	achievement.record_ape_victory(catalog,member)
	check(catalog.achievements.sets.quick_ape.size()==1,"winning before third fruit heal qualifies")
	catalog.achievements.sets.quick_ape.clear()
	sim.advance(0.01)
	achievement.record_ape_victory(catalog,member)
	check(catalog.achievements.sets.quick_ape.is_empty(),"winning after third fruit heal does not qualify")
	check(member.hp==hp+18 and member.stamina==stamina+30,"fruit delivers both resources three times plus one skin tick")
	var rolls: Array=[];rolls.resize(member.definition.loot.size());rolls.fill(0.0)
	var reward:=BattleLoot.candidate(catalog,member.definition,"fruit.eaten",rolls,member.inventory.get_instances().map(func(e:Dictionary):return e.item_id))
	check(reward.drops.size()==3 and not reward.drops.has("base.material.yanbilingyuan_shanlingguo"),"consumed fruit excluded from drops")
	rolls.fill(.33)
	check(BattleLoot.candidate(catalog,member.definition,"boundary",rolls).drops.is_empty(),"33% boundary excluded, no first-kill guarantee")
	for suffix in ["yanyuanzhanggu","yanyuanbigu"]:
		var item:=registry.get_item("base.organ.yanbilingyuan_"+suffix)
		check(item.cooldown_usec==0 and item.effects.is_empty(),"bones never attack")
	check(registry.get_item("base.organ.biyetengling_huichunya").effects.is_empty() and not registry.get_item("base.organ.biyetengling_chouya").effects.is_empty(),"bud separate from sprout")

func test_validation() -> void:
	var ape := registry.get_enemy("base.enemy.yanbilingyuan_huguo").duplicate(true)
	ape.loot[-1].requires_remaining_item = "base.organ.cslz_tusk"
	check(not registry.enemy_loadout_error(ape).is_empty(), "conditional loot requires a local organ")
	var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/items/lanlinglingsun_guixiweiyu.json"))
	for patch: Dictionary in [{"battle_use_limit":0},{"activation_threshold":{"resource":"armor","numerator":1,"denominator":2}},{"periodic_restore":{"interval":0,"resources":{"spirit":1}}},{"periodic_restore":{"interval":0.0000001,"resources":{"spirit":1}}},{"resource_bonuses":{"bad":10}},{"multi_hit":{"count":2,"interval":0}}]:
		var bad:=raw.duplicate(true);bad.combat.merge(patch,true)
		check(not T01Definition.runtime_error(bad).is_empty(),"invalid common rule rejected")

func test_reinsertion_and_order() -> void:
	var member:=enemy("biyetengling");var sim:=duel(member)
	sim.timeline.set_all(member,false);member.spirit=0
	sim.advance(5)
	var id:=instance(member,"xulubao")
	sim.detach(id);sim.attach(member,1,id,true)
	sim.advance(4.99);check(member.spirit==0,"reinsertion does not grant immediate periodic recovery")
	sim.advance(.01);check(member.spirit==7,"reinsertion preserves original ten-second deadline")
	var falcon:=enemy("lanlinglingsun");var f:=duel(falcon)
	f.timeline.set_all(falcon,false);var tail:=instance(falcon,"guixiweiyu");f.timeline.set_mode(tail,true)
	falcon.spirit=0;f.advance(12)
	check(f.timeline.remaining(tail)==0,"unmet threshold stays ready even without payment resources")
	var stone:=enemy("taibeishiling");var s:=duel(stone)
	var shell:=instance(stone,"yanke")
	stone.inventory.take(shell);s.detach(shell)
	check(stone.maximum("spirit")==18 and stone.spirit==18,"removing resource capacity clamps current resource")
	var mantis := enemy("qingfenglingtang")
	var combat := duel(mantis)
	var heart := instance(mantis,"qingtangxin")
	mantis.inventory.take(heart)
	combat.detach(heart)
	check(mantis.maximum("stamina")==36 and mantis.maximum("spirit")==18 and mantis.maximum("armor")==7,"core and shell capacities are independent")
	# A lethal hit cannot activate a threshold passive on the corpse.
	var ape:=enemy("yanbilingyuan_huguo");var a:=duel(ape)
	ape.hp=0;a._wake_items(0)
	check(not ape.temporary_effects.has("base.organ.yanbilingyuan_hujing"),"dead owner never triggers low-HP buff")

func test_last_combo() -> void:
	for hp in [5, 9, 100]:
		var member := enemy("qingfenglingtang")
		var sim := duel(member)
		var player: PartyMemberState = sim.state.teams[0][0]
		player.hp = hp
		member.stamina = 2
		member.spirit = 0
		for i in 10: sim.t01.forced_rolls.append(.1)
		sim.advance(3.8)
		check(member.stamina == 0, "last combo paid in full")
		if hp == 5:
			check(sim.state.result == "defeat" and sim.queue.size() == 0, "first hit death cancels followup")
			continue
		check(not sim.state.is_finished(), "keep paid second hit despite exhaustion")
		sim.advance(.2)
		var hits := sim.drain_events().filter(func(e): return e.kind == "damage")
		check(hits.size() == 2 and hits[1].at_usec == 4_000_000, "paid followup at exact time")
		check(sim.state.result == ("defeat" if hp == 9 else "draw"), "only draw after all hits resolve")
