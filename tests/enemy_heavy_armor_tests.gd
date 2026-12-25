extends "res://tests/lower_grade_armor_tests.gd"

const ENEMIES := [
	["qingke_heyuan","heyuan_shell",2,6.5],
	["yanfu_duzhu","yanfu_shell",3,4.0],
	["taibeishiling","taibeishiling_jutu",6,13.0],
	["yanbilingyuan_huguo","yanbilingyuan_huyan",7,13.5],
	["yanbilingyuan_shouxue","yanbilingyuan_huyan_shouxue",8,13.5]
]

func run() -> void:
	check(registry.load_base_content(),"load enemy registry")
	if not registry.errors.is_empty(): print(registry.errors); quit(1); return
	var configured := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(configured.error.is_empty(),"load actual player catalog")
	if not configured.error.is_empty(): quit(1); return
	registry = configured.state.registry
	for row in ENEMIES:
		var definition := registry.get_enemy("base.enemy."+row[0])
		check(not definition.is_empty(),"enemy "+row[0])
		if definition.is_empty(): continue
		var enemy := PartyMemberState.new(definition,registry)
		enemy.equip_definition_loadout()
		var player := actor()
		var sim := BattleSimulation.new([player],[enemy],registry)
		var expected: float = minf(row[2],enemy.maximum("armor"))
		check(enemy.armor==0,"preparation never fills armor "+row[0])
		check(sim.start(),"start "+row[0]+sim.configuration_error)
		check(enemy.armor==expected,"only component grant at opening "+row[0])
		var item := registry.get_item("base.organ."+row[1])
		check(item.effects_for("on_activate")[0].value==row[2] and item.cooldown_usec==roundi(row[3]*1e6),"actual configuration "+row[0])
		check(ItemTooltip.effect_text(item).contains("每件每战一次"),"opening tooltip "+row[0])
		var id := ""
		for entry: Dictionary in enemy.inventory.get_instances():
			if entry.item_id==item.id: id=entry.instance_id
		enemy.armor=0
		sim.equipment.grant_entry_defense(id)
		check(enemy.armor==0,"cannot repeat entry grant "+row[0])
		advance(sim,row[3]-.02)
		check(enemy.armor==0,"periodic effect waits full cooldown "+row[0])
		advance(sim,.03)
		check(enemy.armor==row[2],"periodic armor after cooldown "+row[0])
		var fresh := BattleSimulation.new([actor()],[enemy],registry)
		check(fresh.start() and enemy.armor==expected,"next battle resets grant eligibility "+row[0])
	for name: String in ["cslz_hide","yanzhi_feather","huizhu_shell"]:
		check(EquipmentMechanics.config(registry.get_item("base.organ."+name)).is_empty(),"light armor unchanged "+name)
	var fang := registry.get_item("base.organ.yanfu_fang")
	check(fang.effects[0].value==7 and fang.cooldown_usec==3000000 and fang.stamina_cost==2,"fang 7 damage, original cooldown and cost")
	check(ItemTooltip.effect_text(fang).contains("7点穿刺伤害"),"fang tooltip")
	check(registry.get_item("base.organ.yanfu_shell").armor_capacity==5,"shell capacity remains five")
	var owner := actor()
	var target := actor("test.target")
	target.definition.innate_armor_type="无甲"
	check(owner.inventory.add_item("test.fang",fang.id,Vector2i.ZERO),"equip fang")
	var sim := BattleSimulation.new([owner],[target],registry)
	check(sim.start(),"fang simulation starts")
	var before := target.hp
	sim.t01.forced_rolls.append_array([0.5,0.5])
	sim.t01.attack_item(owner,target,fang,fang.effects[0],0,sim.t01.item_source("test.fang"))
	check(is_equal_approx(before-target.hp,8.4),"unarmored piercing damage (7 x 1.2): %s" % (before-target.hp))
	all_enemy_startup()
	legacy_definition_guards()
	for row: Array in [["taiyilinge","tairongpi",2,6], ["biyetengling","tengpi",3,9],
			["lanlinglingsun","lansunfuyu",2,6], ["xiwenlingyuan","shuiwenyuanpi",3,9]]:
		spirit_armor_cycle(row[0], row[1], row[2], row[3])
	mantis_armor_cycle()
	await actual_scene()
	print("ENEMY HEAVY ARMOR: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func all_enemy_startup() -> void:
	var totals := {"huiji_shanlang":[23,21], "heiwei_cishu":[20,18], "huiyi_fu":[21,20], "qingke_heyuan":[26,23], "qingling_yanzhi":[23,23]}
	for definition: Dictionary in registry._enemies.values():
		# The test dummy is not a playable enemy profile.
		if not definition.has("presentation") or not definition.get("battle_enabled",true): continue
		var enemy := PartyMemberState.new(definition,registry)
		enemy.equip_definition_loadout()
		var sim := BattleSimulation.new([actor()],[enemy],registry)
		check(enemy.armor==0,"all enemies preparation zero: "+enemy.id)
		check(sim.start(),"all enemies start: "+enemy.id)
		if enemy.armor_type in ["无甲","灵甲"]: check(enemy.armor==0,"nonphysical armor starts zero: "+enemy.id)
		if enemy.armor_type=="轻甲":
			var expected: float = {"base.enemy.jinsuilinghuang":4,"base.enemy.shouheweng":23.5,
				"base.enemy.shilianmukui":0,
				"base.enemy.chisong_liaozhu":0.5,"base.enemy.qingling_yanzhi":0.5,"base.enemy.xueju_huizhu":0.5}.get(enemy.id,1)
			check(enemy.armor==expected,"light half grant: "+enemy.id)
		if definition.get("initialize_equipped_full",false):
			for key in ["hp","stamina","spirit"]:
				check(enemy.get(key)==enemy.maximum(key),"vital resource remains full: "+enemy.id+key)
		var slug := enemy.id.trim_prefix("base.enemy.")
		if totals.has(slug):
			check(enemy.hp==totals[slug][0] and enemy.stamina==totals[slug][1],"%s equipped %s/%s" % [slug,enemy.hp,enemy.stamina])
		if definition.battle_role=="boss":
			var cast := false
			advance(sim,12.1)
			for entry: Dictionary in enemy.inventory.get_instances():
				var part := registry.get_item(entry.item_id)
				if "首领专属法术" not in part.tags: continue
				cast = sim.state.item_runtime[entry.instance_id].activation_count>0 and ItemTooltip.effect_text(part).contains(part.combat.action_name)
			check(cast,"boss cast and tooltip "+slug)
		if enemy.armor_type != "灵甲": check(enemy.barrier == 0, "no opening barrier " + slug)

func legacy_definition_guards() -> void:
	for armor_type: String in ["无甲","轻甲","灵甲","重甲"]:
		var definition := registry.get_enemy("base.enemy.yanfu_duzhu")
		definition.innate_armor_type=armor_type
		definition.initial_armor=5
		definition.initialize_equipped_full=true
		var enemy := PartyMemberState.new(definition,registry)
		enemy.equip_definition_loadout()
		var sim := BattleSimulation.new([actor()],[enemy],registry)
		check(enemy.armor==0,"legacy full flag no preparation armor "+armor_type)
		check(sim.start() and enemy.armor==(3 if armor_type=="重甲" else 1.5 if armor_type=="轻甲" else 0),"legacy fixed armor ignored, component gated "+armor_type)
		enemy.armor=0
		for entry: Dictionary in enemy.inventory.get_instances(): sim.equipment.grant_entry_defense(entry.instance_id)
		check(enemy.armor==0,"midbattle nonheavy grant blocked / heavy not repeated "+armor_type)
		advance(sim,4.01)
		check(enemy.armor==3,"normal periodic restoration retained "+armor_type)

func spirit_armor_cycle(slug: String, part: String, amount: int, capacity: int) -> void:
	var enemy := PartyMemberState.new(registry.get_enemy("base.enemy." + slug), registry)
	enemy.equip_definition_loadout()
	var item := registry.get_item("base.organ." + slug + "_" + part)
	var id := ""
	for entry: Dictionary in enemy.inventory.get_instances():
		if entry.item_id == item.id: id = entry.instance_id
	var size := Vector2i(2,1) if slug == "taiyilinge" else Vector2i(1,2)
	check(item.grid_size == size and item.barrier_capacity == capacity and item.cooldown_usec == 4000000, "component " + slug)
	check(item.stamina_cost == 0 and item.spirit_cost == 0, "free barrier " + slug)
	var text := ItemTooltip.effect_text(item)
	check(text.contains("开战时提供%d点灵盾" % amount) and text.contains("冷却：4秒") and not text.contains("护甲"), "barrier tooltip " + slug)
	check(ItemTooltip.keyword_meanings(item).get("上阵","").contains("灵盾"), "opening glossary " + slug)
	var player := actor()
	var sim := BattleSimulation.new([player], [enemy], registry)
	check(enemy.barrier == 0 and T01CombatRules.barrier_capacity(enemy) == capacity, "preparation and cap " + slug)
	check(sim.start() and enemy.barrier == amount and enemy.armor_type == "灵甲", "one opening cycle " + slug)
	check("灵甲" in ItemTooltip.classification_tags(item, false, enemy.armor_type), "spirit armor tag " + slug)
	check(enemy.maximum("armor") == 0 and not enemy.has_defense_item("armor") and enemy.has_defense_item("barrier"), "shield row only " + slug)
	check(sim.cultivation.barrier_from(enemy, item.id) == amount, "opening source " + slug)
	sim.advance(3.999999)
	check(enemy.barrier == amount, "no early recovery " + slug)
	sim.advance(.000001)
	check(enemy.barrier == 2 * amount, "4s recovery " + slug)
	sim.advance(4)
	check(enemy.barrier == capacity, "8s cap " + slug)
	sim.advance(4)
	check(enemy.barrier == capacity, "no overflow " + slug)
	var hit := sim.t01.damage(player, enemy, 40, "法术型", "base.element.none", sim.state.time_usec, {"kind":"active"}, true, {})
	check(hit.hp_loss == 32 - capacity and enemy.barrier == 0 and enemy.armor_type == "灵甲", "shield break " + slug)
	sim.drain_events()
	var metrics: Dictionary = sim.replay.item(id).get("metrics", {})
	check(metrics.get("generated_barrier") == capacity and metrics.get("absorbed_barrier") == capacity, "opening and periodic shield attribution " + slug)
	sim.advance(4)
	check(enemy.barrier == amount, "recovery after break " + slug)
	var fresh := BattleSimulation.new([actor()], [enemy], registry)
	check(fresh.start() and enemy.barrier == amount and enemy.barrier_sources.size() == 1, "fresh grant " + slug)
	fresh.detach(id)
	check(enemy.barrier == 0, "removed capacity clamps barrier " + slug)
	fresh.attach(enemy, 1, id, true)
	check(enemy.barrier == 0, "no new grant on reattach " + slug)

func actual_scene() -> void:
	await scene_case("yanfu_duzhu",3,5)
	await scene_case("biyetengling",0,0,3,9)
	await scene_case("qingfenglingtang",1,7)

func mantis_armor_cycle() -> void:
	var enemy := PartyMemberState.new(registry.get_enemy("base.enemy.qingfenglingtang"),registry)
	enemy.equip_definition_loadout()
	var item := registry.get_item("base.organ.qingfenglingtang_qingtangjiake")
	check(item.grid_size==Vector2i(1,2) and item.armor_capacity==7 and item.cooldown_usec==5000000,"mantis footprint/capacity/CD")
	check(item.stamina_cost==0 and item.spirit_cost==0,"mantis periodic armor costs nothing")
	var heart := registry.get_item("base.organ.qingfenglingtang_qingtangxin")
	check(not item.combat.has("resource_bonuses") and heart.combat.resource_bonuses.stamina==6 and heart.combat.resource_bonuses.spirit==6,"mantis core owns both bonuses")
	var text := ItemTooltip.effect_text(item)
	check(text.contains("每次触发为自身提供2点护甲") and text.contains("冷却：5秒") and text.contains("上阵：开战时，直接按一次触发回复量的一半提供护甲。") and not text.contains("不提供护甲"),"mantis published tooltip")
	var sim := BattleSimulation.new([actor()],[enemy],registry)
	check(enemy.armor==0,"mantis no grant in preparation")
	check(sim.start() and enemy.armor==1 and enemy.armor_type=="轻甲","mantis opening one armor")
	advance(sim,4.99)
	check(enemy.armor==1,"mantis waits full five seconds")
	advance(sim,.02)
	check(enemy.armor==3,"mantis first cycle restores two")
	advance(sim,5)
	check(enemy.armor==5,"mantis second cycle restores two")
	advance(sim,5)
	check(enemy.armor==7,"mantis third cycle caps at seven")
	advance(sim,5)
	check(enemy.armor==7,"mantis full armor no overflow")
	enemy.armor=0
	advance(sim,5)
	check(enemy.armor==2,"mantis next cycle no stored overflow")
	var fresh := BattleSimulation.new([actor()],[enemy],registry)
	check(fresh.start() and enemy.armor==1,"mantis new battle renews half grant")

func scene_case(enemy_name: String, armor: int, capacity: int, shield := 0, shield_cap := 0) -> void:
	var scene = preload("res://scenes/main/main.tscn").instantiate()
	var manager = scene.get_node("GameManager")
	manager.enemy_id="base.enemy."+enemy_name
	manager.use_saved_loadout=false
	root.add_child(scene)
	manager.set_process(false)
	check(manager.startup_error.is_empty(),"actual battle scene starts")
	if manager.startup_error.is_empty():
		check(manager.enemies[0].armor==0,"actual scene preparation zero "+enemy_name)
		manager.start_battle()
		check(manager.enemies[0].armor==armor and manager.enemies[0].maximum("armor")==capacity,"actual scene armor "+enemy_name)
		if shield_cap > 0:
			var card: PartyMemberCard = scene.get_node("MainUI").enemy_panel.cards[0]
			card.refresh(manager.enemies[0])
			check(card.barrier_status.visible and not card.armor_status.visible, "actual scene spirit armor row " + enemy_name)
			check(card.barrier_status.current_label.text == str(shield) and card.barrier_status.maximum_label.text == str(shield_cap), "actual scene barrier values " + enemy_name)
	scene.queue_free()
	for i in 3: await process_frame
