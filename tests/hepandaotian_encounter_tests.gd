extends SceneTree

var registry := ContentRegistry.new()
var checks := 0
var failures := 0
const CASES := [
	["jinsuilinghuang",46,20,8,4,6,10,5,[30,31,32]],
	["xianlinglingdiao",50,20,12,0,7,12,5,[26,27,29]],
	["libeilingxie",62,30,8,20,6,15,6,[33,34,35]],
	["shouheweng",78,50,20,23.5,6,28,9,[28]]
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
	check(registry.register_item({"id":"base.test.paddy_sword","name":"结算测试剑","type":"weapon","category":"weapon","quality":"凡品","tags":[],"size":[1,1],"cooldown":4,"stamina_cost":1,"rule_version":1,"combat":{"source_location":"isolated test only","hit_chance":1.0},"effects":[{"trigger":"on_activate","effect":"damage","value":100,"damage_type":"斩击"}]}),"register isolated lethal fixture")
	for row: Array in CASES:
		var member := enemy(row[0]); var sim := duel(member)
		check(member.hp==row[1] and member.stamina==row[2] and member.spirit==row[3] and member.armor==row[4],row[0]+" exact equipped full resources")
		check(member.inventory.get_instances().size()==row[5],row[0]+" loadout count")
		check(member.definition.progression_rewards.cultivation==row[6] and member.definition.progression_rewards.experience==row[7],row[0]+" reward values")
		check(registry.enemy_battle_error(member.id).is_empty(),row[0]+" art ready")
		check(member.board.grid_size==Vector2i(4,3),"board dimensions")
		for entry: Dictionary in member.inventory.get_instances():
			var item := registry.get_item(entry.item_id)
			check((load(item.icon_path) as Texture2D).get_image().has_mipmaps(),"mipmap "+item.id)
		sim.advance(2.6)
		check(not sim.drain_events().any(func(e:Dictionary):return e.kind=="item_activated"),"first cast waits full CD")
		sim.advance(12)
		check(sim.drain_events().any(func(e:Dictionary):return e.kind=="damage"),row[0]+" attacks execute")
		var fighter:=dummy()
		check(fighter.inventory.add_item("test.sword", "base.test.paddy_sword", Vector2i.ZERO),"equip live attack fixture")
		var opponent:=enemy(row[0])
		var full:=BattleSimulation.new([fighter],[opponent],registry)
		check(full.start(),"full battle starts")
		full.advance(300)
		check(full.state.result=="victory" and opponent.hp==0,row[0]+" actual attacks finish battle")
		var materials: Array = member.definition.loot
		var rolls: Array = []; rolls.resize(materials.size()); rolls.fill(0.329)
		var remaining: Array = member.inventory.get_instances().map(func(e:Dictionary):return e.item_id)
		var reward := BattleLoot.candidate(catalog.state,member.definition,"test."+row[0],rolls,remaining)
		check(reward.error.is_empty() and reward.drops.size()==materials.size(),"all eligible 33% rolls can drop")
		for drop: String in reward.drops:
			check(registry.get_item(drop).quality=="凡品" and registry.get_item(drop).effects.is_empty(),"drop is inert mortal-quality material")
		for number in row[8]:
			var event := MapEventRegistry.encounter_at("base.map.quyu.hepandaotian.point.n%d" % number)
			check(event.get("enemy_id")==member.id and event.trigger=="arrival" and event.respawn_days==20 and ResourceLoader.exists(event.presentation.illustration), "encounter n%d" % number)
			var events := MapEventRegistry.new()
			var point: String = event.point_id
			check(events.configure([event], [point]).is_empty(), "valid encounter n%d" % number)
			var map := MapEventState.new(events, {}, {})
			check(map.try_start(point, point, true, "arrival") and map.active_event().enemy_id == member.id, "arrival n%d" % number)
			check(map.resolve_encounter(event.id, "victory"), "victory n%d" % number)
			map.advance_encounter_days(19)
			check(not map.try_start(point, point, true, "arrival"), "still cleared n%d" % number)
			map.advance_encounter_days(1)
			check(map.try_start(point, point, true, "arrival"), "respawn n%d" % number)
		check(materials.size() == 3 and materials.all(func(e: Dictionary): return e.chance == .33), "loot chances")
	test_parts()
	test_links()
	test_armor()
	if DisplayServer.get_name() != "headless": await render_boards()
	print("HEPANDAOTIAN: %d checks, %d failed" % [checks,failures])
	quit(int(failures>0))

func test_parts() -> void:
	for row: Array in [["xianlinglingdiao","fengxidiaoxin",4,3],["libeilingxie","chaoxixiexin",4,3]]:
		var member := enemy(row[0])
		var sim := duel(member)
		sim.timeline.set_all(member,false)
		member.spirit=0
		member.stamina=0
		sim.advance(10)
		check(member.stamina==row[2] and member.spirit==row[3],"single core restore "+row[0])
		var core := instance(member,row[1])
		member.inventory.take(core)
		sim.detach(core)
		sim.advance(10)
		check(member.stamina==row[2] and member.spirit==(6 if row[0]=="xianlinglingdiao" else 3),"only whiskers restore after core removal "+row[0])
		if row[0]=="libeilingxie": check(member.maximum("spirit")==6 and member.maximum("armor")==20,"crab core owns spirit only")
	var low_rate := registry.get_enemy("base.enemy.jinsuilinghuang")
	low_rate.loot[0].chance = .25
	check(registry.enemy_loadout_error(low_rate)=="invalid encounter drop rate","reject obsolete encounter drop rates")
	var missing := registry.get_enemy("base.enemy.jinsuilinghuang")
	missing.loadout.remove_at(3)
	check(registry.enemy_loadout_error(missing)=="missing encounter part","core required")
	var boss := registry.get_enemy("base.enemy.shouheweng")
	boss.loadout.remove_at(1)
	check(registry.enemy_loadout_error(boss)=="missing boss-only spell","boss-only cast required")
	var common := registry.get_enemy("base.enemy.shouheweng")
	common.battle_role="ordinary"
	check(registry.enemy_loadout_error(common)=="invalid boss-only spell","ordinary enemy cannot cast boss-only spell")

func test_links() -> void:
	var insect := registry.get_enemy("base.enemy.jinsuilinghuang")
	for link in [["daomangxu","combo_accuracy","source"], ["mingchijie","combo_advance","source"], ["mingchijie","combo_advance","target"]]:
		var rule: Dictionary = registry.get_item("base.organ.jinsuilinghuang_" + link[0]).combat[link[1]]
		var original: String = rule[link[2]]
		rule[link[2]] = "base.organ.yanbilingyuan_lianbizhongchui"
		check(not registry.enemy_loadout_error(insect).is_empty(), "combo references must be local")
		rule[link[2]] = original
	var bug := enemy("jinsuilinghuang")
	var sim := duel(bug)
	check(bug.defense_element == "base.element.fire", "locust defends as fire")
	var wing := instance(bug,"jinwenhuangchi")
	for i in 10: sim.t01.forced_rolls.append(.5)
	sim.advance(3.6)
	sim.t01.forced_rolls.push_front(.95)
	sim.advance(.25)
	check(sim.item_rules.unit(wing).get("combo_advanced",false) and bug.stamina==18, "both kicks, single fee")
	sim.advance(2.35)
	check(sim.state.item_runtime[wing].activation_count == 1 and not sim.item_rules.unit(wing).get("combo_advanced",false), "wing at 6.2s and cycle reset")
	var strikes := sim.drain_events().filter(func(e): return e.kind == "damage")
	check(strikes.map(func(e): return e.element) == ["base.element.none", "base.element.none", "base.element.fire"], "neutral double kick followed by fire")
	check(strikes.size() == 3 and strikes[2].item_id.ends_with("_jinwenhuangchi") and strikes[2].at_usec == 6200000 and bug.spirit == 6, "one fire cast and one spirit fee at 6.2s")
	var miss := enemy("jinsuilinghuang")
	var other := duel(miss)
	other.t01.forced_rolls.append(.99)
	other.advance(3.85)
	check(not other.item_rules.unit(instance(miss,"jinwenhuangchi")).get("combo_advanced",false),"first miss blocks advance")
	# A ready manual weapon stays ready. Only the marten skips it.
	for test in [["xianlinglingdiao", true], ["xianlinglingdiao", false], ["huiyi_fu", false]]:
		var player := dummy()
		check(player.inventory.add_item("iron","base.map_item.t01_0002",Vector2i.ZERO), "iron")
		if test[1]: check(player.inventory.add_item("axe","base.map_item.t01_0003",Vector2i(1,0)), "axe")
		var caster := enemy(test[0])
		var fight := BattleSimulation.new([player], [caster], registry)
		check(fight.start(), "ready target battle")
		fight.timeline.set_all(player, false)
		for i in 40: fight.t01.forced_rolls.append(0.5)
		if test[0] == "huiyi_fu":
			fight.advance(6.5)
			check(fight.timeline.remaining("iron") == 500_000, "bat may delay a ready weapon")
			continue
		fight.advance(7.5)
		check(caster.spirit == 9 and fight.timeline.remaining("iron") == 0, "bell pays but skips ready iron")
		check(T01CombatRules.layers(caster,"轻灵") == (4 if test[1] else 0), "agility requires actual delay")
		if test[1]: check(fight.timeline.remaining("axe") == 1_800_000, "bell delays rotating axe")
	var marten := enemy("xianlinglingdiao")
	var bell := duel(marten)
	bell.advance(7.5)
	check(marten.spirit==9 and T01CombatRules.layers(marten,"轻灵")==0, "no target, fee without agility")
	var armed := dummy()
	armed.inventory.add_item("slow","base.test.paddy_sword",Vector2i.ZERO)
	registry.get_item("base.test.paddy_sword").cooldown_usec = 30000000
	var swift := enemy("xianlinglingdiao")
	var duel2 := BattleSimulation.new([armed],[swift],registry)
	check(duel2.start(),"bell battle starts")
	duel2.advance(7.5)
	check(T01CombatRules.layers(swift,"轻灵")==4 and is_equal_approx(duel2.timeline.timers.slow.cd,23300000.0), "bell delays and grants agility")

	for suffix: String in ["shuanghoudiaorong","tafenghouzu"]:
		var target := dummy()
		target.inventory.add_item("slow","base.test.paddy_sword",Vector2i.ZERO)
		var weakened := enemy("xianlinglingdiao")
		weakened.inventory.take(instance(weakened,suffix))
		var trial := BattleSimulation.new([target],[weakened],registry)
		check(trial.start(),"partial relay starts")
		trial.advance(7.5)
		check(T01CombatRules.layers(weakened,"轻灵")==0 and is_equal_approx(trial.timeline.timers.slow.cd,23300000.0),"bell delay without agility: "+suffix)

func test_armor() -> void:
	var crab := enemy("libeilingxie")
	var repair := duel(crab)
	check(crab.defense_element == "base.element.water", "crab defends as water")
	for i in 12: repair.t01.forced_rolls.append(.5)
	crab.armor=0
	repair.advance(9)
	var waves := repair.drain_events().filter(func(e): return e.kind == "damage" and e.get("item_id") == "base.organ.libeilingxie_lvshasai")
	check(waves.size() == 1 and waves[0].element == "base.element.water", "sand wave retains water damage")
	check(crab.armor==5 and crab.spirit==4,"shell and small claw")
	var boss := enemy("shouheweng")
	var sim := duel(boss)
	var rope := instance(boss,"fanqingcaosheng")
	var clapper := instance(boss,"bangxinmu")
	for i in 40: sim.t01.forced_rolls.append(.5)
	sim.advance(10)
	check(sim.item_rules.unit(clapper).counter==2 and sim.item_rules.available(rope),"two warning grains, rope ready")
	boss.armor=0
	boss.hp=31.3
	sim._wake_items(sim.state.time_usec)
	check(boss.armor==0,"above threshold")
	boss.hp=31.2
	sim._wake_items(sim.state.time_usec)
	check(boss.armor==14 and not sim.item_rules.available(rope),"one repair at 40%")
	var hp: float = sim.state.teams[0][0].hp
	sim.advance(2)
	check(sim.item_rules.unit(clapper).counter==0 and is_equal_approx(hp-sim.state.teams[0][0].hp,24.2),"third clapper vs unarmored: 11 * (1.2 + 1.0), then reset")
	var strikes := sim.drain_events().filter(func(e: Dictionary): return e.has("heavy_clapper"))
	check(strikes.map(func(e: Dictionary): return e.heavy_clapper)==[false,false,true],"heavy cue only on third clapper")
	boss.armor=0
	sim.advance(10)
	check(sim.state.item_runtime[rope].activation_count==1,"no second repair")

func render_boards() -> void:
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920,1080)
	for row: Array in CASES:
		var scene := preload("res://scenes/main/main.tscn").instantiate()
		var game: GameManager = scene.get_node("GameManager")
		game.enemy_id = "base.enemy."+row[0]
		game.loadout_save_path = ""
		scene.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(scene)
		current_scene = scene
		for i in 6: await process_frame
		check(game.startup_error.is_empty(), "battle entry: "+row[0])
		var ui = scene.get_node("MainUI")
		var boards: Array = ui.enemy_panel.find_children("*","InventoryView",true,false)
		check(boards.size()==1 and boards[0]._artworks.size()==row[5], "rendered loadout "+row[0])
		game.start_battle()
		game._process(.6)
		if ui._opening_fade: ui._opening_fade.custom_step(.6)
		ui._process(.6)
		ui.enemy_panel._process(.6)
		ui.ally_panel._process(.6)
		check(game.enemies[0].armor==row[4], "visible battle opening armor "+row[0])
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/paddy-check/"+row[0]+".png")
		if row[0]=="shouheweng":
			game._process(7.5)
			ui._process(7.5)
			ui.enemy_panel._process(7.5)
			ui.ally_panel._process(7.5)
			boards[0].queue_redraw()
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/paddy-check/third-strike.png")
		scene.queue_free()
		await process_frame
