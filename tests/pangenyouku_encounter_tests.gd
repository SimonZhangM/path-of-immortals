extends "res://tests/spirit_creatures_tests.gd"

const CAVE := [
	["yineqiaojia", 58, 26, 12, 1, 8, 14, 6, [31,35,40]],
	["taiyilinge", 54, 18, 20, 2, 6, 16, 6, [32,36,39]],
	["zhaoyinglingbang", 70, 24, 18, 3, 20, 18, 7, [33,37,38]],
	["tieeyanhuan", 94, 48, 24, 5, 30, 36, 10, [34]]
]

func run() -> void:
	check(registry.load_base_content(), "content: " + str(registry.errors))
	if failures: quit(1); return
	var catalog := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(), "loadout catalog")
	var smith := MapShop.new()
	check(smith.load_catalog("res://data/shops/qingshizhen_blacksmith.json", catalog.state).is_empty(), "smith catalog")
	for row: Array in CAVE:
		var mob := enemy(row[0])
		var sim := duel(mob)
		var spirit_armor := mob.armor_type == "灵甲"
		var opening := mob.barrier if spirit_armor else mob.armor
		var capacity: float = T01CombatRules.barrier_capacity(mob) if spirit_armor else mob.maximum("armor")
		for n in 5:
			var actual: float = [mob.hp, mob.stamina, mob.spirit, opening, capacity][n]
			check(actual == row[n+1], "%s opening stat %d expected %s got %s" % [row[0],n,row[n+1],actual])
		var rewards: Dictionary = mob.definition.progression_rewards
		check(rewards.cultivation == row[6] and rewards.experience == row[7], "regular rewards")
		check(registry.enemy_battle_error(mob.id).is_empty(), "battle enabled")
		for n in row[8]:
			var site := MapEventRegistry.encounter_at("base.map.quyu.pangenyouku.point.n%d" % n)
			check(site.get("enemy_id") == mob.id and site.trigger == "arrival" and site.respawn_days == 20 and ResourceLoader.exists(site.presentation.illustration), "N%d" % n)
		for drop: Dictionary in mob.definition.loot:
			check(registry.item_base_price(drop.item_id) == 10 and smith.pricing.sell_unit_price(drop.item_id) == 5, "cave material price: " + drop.item_id)
		var loot := BattleLoot.candidate(catalog.state, mob.definition, "test."+row[0], [.329,.33,.329], [])
		check(loot.error.is_empty() and loot.drops.size() == 2, "independent 33% drops")
		sim.t01.direct_hp(mob, mob.hp, sim.state.teams[0][0], 0, "test")
		sim.advance(.1)
		check(sim.state.result == "victory", "lethal damage finishes battle")
	test_jaws()
	test_wings()
	test_pearls()
	test_ember()
	test_guard()
	print("PANGENYOUKU: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func steady(mob: PartyMemberState) -> BattleSimulation:
	var sim := duel(mob)
	for i in 100: sim.t01.forced_rolls.append(.5)
	return sim

func damage_at(sim: BattleSimulation, suffix: String, seconds: float) -> Array:
	return sim.drain_events().filter(func(e: Dictionary):
		return e.kind == "damage" and e.get("item_id", "").ends_with(suffix) and e.at_usec == roundi(seconds * 1e6))

func test_jaws() -> void:
	var mob := enemy("yineqiaojia")
	var sim := steady(mob)
	check(mob.defense_element == "base.element.fire", "jaw beetle defends as fire")
	sim.advance(6)
	sim.t01.forced_rolls.push_front(.99)
	sim.advance(1)
	check(mob.pending_item_attacks.is_empty(), "missed sand")
	sim.advance(7)
	var sand := damage_at(sim, "yinshanang", 14)
	check(sand.size() == 1 and sand[0].element == "base.element.metal", "sand deals metal damage independently of the beetle body")
	var jaw := "base.organ.yineqiaojia_juyine"
	check(mob.pending_item_attacks.get(jaw) == 4, "sand hit")
	mob.stamina = 0
	sim.advance(2)
	check(mob.pending_item_attacks.has(jaw), "unpaid cycle preserves sand")
	mob.stamina = 20
	sim.t01.forced_rolls.push_front(.99)
	sim.advance(4)
	check(not mob.pending_item_attacks.has(jaw), "miss spends sand")
	sim.advance(8)
	var hits := damage_at(sim, "juyine", 28)
	check(hits.size() == 1 and hits[0].adjusted_damage == 12 and mob.pending_item_attacks.has(jaw), "28s jaw before fresh sand")
	sim.t01.forced_rolls.push_front(.01)
	sim.t01.forced_rolls.push_front(.5)
	sim.advance(4)
	hits = damage_at(sim, "juyine", 32)
	check(hits.size() == 1 and is_equal_approx(hits[0].adjusted_damage, 25.2), "crit includes sand")

func test_wings() -> void:
	var moth := enemy("taiyilinge")
	var player := dummy()
	for n in 3:
		var id := "base.test.cave_weapon%d" % n
		check(registry.register_item({"id":id,"name":"短剑","type":"weapon","category":"weapon","quality":"凡品","tags":[],"size":[1,1],"cooldown":[4,10,16][n],"stamina_cost":0,"rule_version":1,"combat":{"source_location":"test","hit_chance":1.0},"effects":[{"trigger":"on_activate","effect":"damage","value":1,"damage_type":"斩击"}]}), "weapon fixture")
		check(player.inventory.add_item("blade%d" % n, id, Vector2i(n,0)), "equip weapon")
	var sim := BattleSimulation.new([player],[moth],registry)
	check(sim.start(), "moth duel")
	sim.timeline.set_all(player, false)
	sim.timeline.set_speed("blade2","test",1.0,0)
	for i in 20: sim.t01.forced_rolls.append(.5)
	sim.advance(6.5)
	check(sim.timeline.remaining("blade0") == 0 and sim.timeline.remaining("blade1") == 3500000 and sim.timeline.remaining("blade2") == 3500000, "ignore ready, pick accelerated weapon, add 0.5 work")
	sim.timeline.change_cd("blade1", 8000000, 6500000)
	sim.advance(6)
	sim.t01.forced_rolls.push_front(.99)
	sim.advance(.5)
	check(sim.timeline.remaining("blade1") == 5000000, "no delay on miss")
	sim.advance(6.5)
	check(sim.timeline.remaining("blade1") == 0, "no eligible weapons")

func test_pearls() -> void:
	for amount in [2.9, 3.0, 6.0]:
		var clam := enemy("zhaoyinglingbang")
		var sim := steady(clam)
		sim.advance(7.9)
		clam.armor = amount
		sim.t01.forced_rolls.push_front(.99)
		sim.advance(.1)
		check(is_equal_approx(clam.armor, amount if amount < 3 else amount-3) and clam.spirit == 15, "armor fee %s" % amount)
		clam.armor = 6 if amount < 3 else 0
		sim.advance(.4)
		var hits := damage_at(sim, "zhaoyingzhu", 8.4)
		check(hits.is_empty() if amount < 3 else hits.size() == 1 and hits[0].adjusted_damage == 6, "independent pearl after miss")
		check(clam.spirit == 15, "one spirit fee")
	var mob := enemy("zhaoyinglingbang")
	var sim := steady(mob)
	sim.advance(7.9)
	mob.spirit = 2
	sim.advance(.5)
	check(mob.armor == 6 and mob.spirit == 2 and damage_at(sim,"zhaoyingzhu",8.4).is_empty(), "unpaid spirit prevents both")
	sim.advance(47.5)
	mob.armor = 0
	mob.spirit = 3
	sim.advance(.5)
	check(mob.armor == 0 and damage_at(sim,"zhaoyingzhu",56.4).size() == 1, "56s restore before payment")

	mob = enemy("zhaoyinglingbang")
	sim = steady(mob)
	sim.advance(8)
	sim.t01.direct_hp(mob, 100, sim.state.teams[0][0], 8000000, "test")
	sim.advance(.4)
	check(sim.state.result == "victory" and damage_at(sim,"zhaoyingzhu",8.4).is_empty(), "death cancels pearl")

func test_ember() -> void:
	var boss := enemy("tieeyanhuan")
	var sim := steady(boss)
	var teeth := "base.organ.tieeyanhuan_suigujiuchi"
	sim.advance(9)
	check(boss.pending_attack_origins.get(teeth,{}).get("until") == 16000000, "7s ember")
	sim.advance(2)
	sim.t01.forced_rolls.push_front(.01)
	sim.t01.forced_rolls.push_front(.5)
	var target: PartyMemberState = sim.state.teams[0][0]
	target.barrier = 5
	sim.advance(1)
	var hits := damage_at(sim,"suigujiuchi",12)
	check(hits.size() == 2 and hits[0].element == "base.element.fire" and is_equal_approx(hits[0].adjusted_damage,9.6) and hits[0].shield_absorbed == 5 and is_equal_approx(hits[1].adjusted_damage,25.2), "fire first, only physical crits")
	sim.advance(6)
	check(damage_at(sim,"suigujiuchi",18).size() == 1 and boss.pending_attack_origins.get(teeth,{}).get("until") == 25000000, "18s bite before new ember")
	sim.advance(6)
	check(damage_at(sim,"suigujiuchi",24).size() == 2, "24s empowered bite")
	boss = enemy("tieeyanhuan")
	sim = steady(boss)
	sim.advance(9)
	sim.timeline.apply_control(boss,"root","weapons",4000000,"test",9000000)
	check(sim.timeline.blocked(instance(boss,"suigujiuchi"),9000000) and not sim.timeline.blocked(instance(boss,"suihuoegu"),9000000), "root physical only")
	sim.advance(7)
	check(damage_at(sim,"suigujiuchi",16).size() == 1, "expiry wins tie")

	for blocked in [false, true]:
		boss = enemy("tieeyanhuan")
		sim = steady(boss)
		sim.advance(11)
		if blocked:
			sim.state.teams[0][0].temporary_effects.test = {"talisman":true, "kind":"avoid_attack", "charges":1}
		else: sim.t01.forced_rolls.push_front(.99)
		sim.advance(1)
		check(damage_at(sim,"suigujiuchi",12).is_empty() and not boss.pending_attack_origins.has(teeth), "miss/block consumes entire bite")
	boss = enemy("tieeyanhuan")
	sim = steady(boss)
	sim.advance(9)
	sim.clock.paused = true
	sim.advance(10)
	check(sim.presentation_time_usec() == 9000000, "paused ember clock")
	sim.clock.paused = false
	boss.stamina = 0
	sim.advance(3)
	check(boss.pending_attack_origins.has(teeth) and damage_at(sim,"suigujiuchi",12).is_empty(), "unpaid bite retains ember")

func test_guard() -> void:
	var defender := enemy("tieeyanhuan")
	var duel_sim := steady(defender)
	var fighter: PartyMemberState = duel_sim.state.teams[0][0]
	var weapon := registry.get_item("base.organ.tieeyanhuan_suigujiuchi")
	defender.hp = 39
	defender.armor = 0
	var attack := {"damage_type":"钝击", "value":5, "attachment":{"element":"base.element.fire", "value":4, "replay_sources":[]}}
	duel_sim.t01.attack_item(fighter, defender, weapon, attack, 0, {"category":"item"})
	check(is_equal_approx(defender.hp,29.1) and defender.armor == 5, "guard after entire mixed hit")
	for armor in [0,28,30]:
		var boss := enemy("tieeyanhuan")
		var sim := steady(boss)
		var source: PartyMemberState = sim.state.teams[0][0]
		boss.armor = armor
		sim.t01.direct_hp(boss,56.3,source,0,"test")
		check(boss.armor == armor, "37.7 above threshold")
		sim.t01.direct_hp(boss,.1,source,0,"test")
		check(boss.armor == mini(armor+5,30), "37.6 armor response")
		boss.armor = 0
		sim.t01.direct_hp(boss,.1,source,0,"test")
		check(boss.armor == 0, "spent even at cap")
