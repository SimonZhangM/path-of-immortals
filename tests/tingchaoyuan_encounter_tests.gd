extends "res://tests/spirit_creatures_tests.gd"

const COAST := [
	["songjiaolingyang", 25, 78, 28, 14, 4, 22, 20, 8, 4],
	["jianfenglingyan", 28, 60, 24, 16, 1, 8, 17, 7, 5],
	["guchaolingtun", 31, 64, 20, 18, 2, 6, 18, 7, 5],
]

func run() -> void:
	create_timer(90).timeout.connect(func(): quit(2))
	check(registry.load_base_content(), "load coastal enemies")
	if failures: print(registry.errors); quit(1); return
	var catalog := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(), "register materials: " + catalog.error)
	if failures: quit(1); return
	var sites := MapEventRegistry.new()
	var points := []
	var events := []
	for n in range(25, 34):
		var point := "base.map.quyu.tingchaoyuan.point.n%d" % n
		points.append(point)
		events.append(MapEventRegistry.encounter_at(point))
	check(sites.configure(events, points).is_empty(), "validate nine encounters")
	if failures: quit(1); return
	var state := MapEventState.new(sites, {}, {})
	var bridge = load("res://scripts/map/map_battle_return.gd").new()
	bridge.events = state
	bridge.manager = GameManager.new()
	for row: Array in COAST:
		var mob := enemy(row[0])
		bridge.manager.enemies.assign([mob])
		var sim := duel(mob)
		var shield := mob.armor_type == "灵甲"
		var opening := mob.barrier if shield else mob.armor
		var limit: float = T01CombatRules.barrier_capacity(mob) if shield else mob.maximum("armor")
		var actual := [mob.hp, mob.stamina, mob.spirit, opening, limit]
		for i in actual.size():
			check(actual[i] == row[i+2], "%s opening stat %d expected %s got %s" % [row[0], i, row[i+2], actual[i]])
		check(mob.definition.progression_rewards.cultivation == row[7] and mob.definition.progression_rewards.experience == row[8], "rewards")
		check(mob.board.grid_size == Vector2i(4,3) and mob.inventory.get_instances().size() == row[9], "board")
		check(mob.definition.loot.size() == row[9], "drop count")
		for entry in mob.inventory.get_instances():
			var part := registry.get_item(entry.item_id)
			var material_id := part.id.replace("base.organ.", "base.material.")
			var mat: ItemData = catalog.state.registry.get_item(material_id)
			check(mat != null and mat.quality == "凡品" and mat.effects.is_empty() and mat.grid_size == part.grid_size and mat.icon_path == part.icon_path, "matched inert material " + part.id)
			check(registry.item_base_price(material_id) == 10, "material price")
			check(not ItemTooltip.effect_text(part).is_empty(), "organ description")
			check((load(part.icon_path) as Texture2D).get_image().has_mipmaps(), "icon mipmaps")
		for roll in [.329, .33]:
			var rolls := []
			rolls.resize(row[9])
			rolls.fill(roll)
			var grant := BattleLoot.candidate(catalog.state, mob.definition, "test.%s.%s" % [row[0],roll], rolls, [])
			check(grant.error.is_empty() and grant.drops.size() == (row[9] if roll < .33 else 0), "33 percent, no guaranteed drops")
		for n in range(row[1], row[1]+3):
			var point: String = points[n-25]
			for result in ["retreat", "defeat", "victory"]:
				check(state.try_start(point, point, true, "arrival"), "arrival " + point)
				var site := state.active_event()
				check(site.enemy_id == mob.id and registry.enemy_battle_error(site.enemy_id).is_empty() and site.respawn_days == 20, "correct battle " + point)
				if result == "victory":
					bridge.event_id = site.id
					bridge.point_id = point
					var error: String = bridge._entry_error()
					check(error.is_empty(), "settlement entry " + point + " " + error)
				check(state.resolve_encounter(site.id, result), "outcome " + result)
			state.advance_encounter_days(19)
			check(not state.target_available(point), "still cleared")
			state.advance_encounter_days(1)
			check(state.target_available(point), "day 20")
		sim.t01.direct_hp(mob, mob.hp, sim.state.teams[0][0], 0, "test")
		sim.advance(.1)
		check(sim.state.result == "victory", "victory")
	bridge.manager.free()
	bridge.free()
	_test_puffer()
	_test_swallow()
	_test_ram()
	await _test_map_battles()
	print("TINGCHAOYUAN: %d checks, %d failures" % [checks,failures])
	quit(int(failures > 0))

func _test_map_battles() -> void:
	const A = MapLoadoutState.Achievements
	const MAP := "base.map.quyu.tingchaoyuan"
	const SAVE := "user://coast-battles.json"
	AudioServer.set_bus_mute(0, true)
	MapEventState.begin_session()
	var coast = load("res://scenes/maps/tingchaoyuan.tscn").instantiate()
	coast.inventory_save_path = SAVE
	coast.defer_map_music = true
	coast.defer_optional_views = true
	root.add_child(coast)
	current_scene = coast
	check(coast.startup_error.is_empty(), "coast map: " + coast.startup_error)
	if failures: return
	# Simulate a map started before the new cave definitions were installed.
	# Only the in-memory copy is stale. The on-disk catalog is complete.
	var missing := "base.enemy.cuizhenlingfeng"
	A.catalog().enemy_rules.erase(missing)
	check(A.registry_error(registry).contains(missing), "missing rule still rejected by validation")
	var species := {}
	for n in range(33, 24, -1):
		var point := MAP + ".point.n%d" % n
		var expected: String = "base.enemy." + COAST[(n - 25) / 3][0]
		coast._place_after_encounter(point)
		coast.loadout.set_map_location(MAP, point)
		check(coast._try_start_event(point, "arrival", true), "open " + point)
		if failures: break
		await coast._start_encounter_battle()
		check(current_scene != coast, point + " battle entry: " + coast.encounter_dialog.error_label.text)
		if failures: break
		var game: GameManager = current_scene.get_node("GameManager")
		var flow = current_scene.get_node("MapBattleReturn")
		game.set_process(false)
		check(game.enemy_id == expected and game.simulation.state.phase == GameState.Phase.PREPARATION, "prepare " + point)
		check(A.registry_error(game.registry).is_empty(), "fresh achievement rules for battle")
		game.start_battle()
		check(game.simulation.state.phase == GameState.Phase.BATTLE, "fight " + point)
		if failures: break
		game._process(.1)
		game.simulation.t01.direct_hp(game.enemies[0], game.enemies[0].hp, game.party[0], game.simulation.state.time_usec, "test")
		game._process(.1)
		check(game.simulation.state.result == "victory" and flow.reward_error.is_empty(), "settle " + point + " " + flow.reward_error)
		var issue: String = await flow.return_to_map()
		check(issue.is_empty() and current_scene == coast, "return " + point + " " + issue)
		if failures: break
		species[expected] = true
		var ledger: Dictionary = coast.loadout.achievements
		check(ledger.counters.kills == 34 - n and ledger.counters.flawless_kills == 34 - n, "one flawless kill per encounter")
		check(ledger.sets.enemy_kinds == species, "one species per distinct enemy")
	if not failures:
		var copy: MapLoadoutState = MapLoadoutStore.candidate(coast.loadout).state
		check(MapLoadoutStore.load_into(copy, SAVE).is_empty() and copy.achievements.counters.kills == 9 and copy.achievements.sets.enemy_kinds == species, "nine kills and three species survive reload")
	current_scene.queue_free()
	await process_frame
	root.get_node("MapPresentation").music.stop()

func _steady(mob: PartyMemberState) -> BattleSimulation:
	var sim := duel(mob)
	for i in 100: sim.t01.forced_rolls.append(.5)
	return sim

func _hits(sim: BattleSimulation) -> Array:
	return sim.drain_events().filter(func(e): return e.kind == "damage")

func _test_puffer() -> void:
	var fish := enemy("guchaolingtun")
	var sim := _steady(fish)
	sim.advance(4)
	check(fish.barrier == 4 and fish.stamina == 18, "first spines and shield")
	sim.t01.forced_rolls.push_front(.99)
	sim.advance(2.6)
	check(fish.spirit == 15 and fish.barrier == 6 and _hits(sim).size() == 1, "miss still shields")
	sim.advance(3.4)
	check(fish.barrier == 6 and fish.stamina == 20 and fish.spirit == 18, "restore and cap")
	sim.advance(3.2)
	check(fish.spirit == 15 and _hits(sim).back().item_id.ends_with("huichaozhu"), "cast at full shield")

func _test_swallow() -> void:
	var bird := enemy("jianfenglingyan")
	var sim := _steady(bird)
	sim.advance(6.8)
	var times := _hits(sim).map(func(e): return e.at_usec)
	check(times == [3200000,6000000,6400000,6800000], "wind, tail, return: " + str(times))
	check(bird.spirit == 13 and bird.stamina == 22 and bird.armor == 3, "one cost per pair")
	sim.advance(2.2)
	check(bird.spirit == 16 and bird.stamina == 24, "nine second recovery")
	sim.advance(2.9)
	_hits(sim)
	sim.t01.forced_rolls.push_front(.99)
	sim.advance(.9)
	var hits := _hits(sim)
	check(hits.size() == 2 and hits[0].at_usec == 12800000 and hits[1].at_usec == 12800000 and hits[1].item_id != hits[0].item_id, "return after miss, simultaneous tail")
	sim.advance(5.2)
	_hits(sim)
	sim.t01.direct_hp(bird, bird.hp, sim.state.teams[0][0], 0, "test")
	sim.advance(1)
	check(sim.state.result == "victory" and _hits(sim).is_empty(), "return canceled on death")

func _test_ram() -> void:
	const BUD := "base.organ.songjiaolingyang_jiaogensongya"
	var ram := enemy("songjiaolingyang")
	var sim := _steady(ram)
	sim.advance(4.8)
	check(ram.pending_item_attacks.get(BUD) == 5, "charge on hit")
	sim.advance(3.2)
	check(ram.pending_item_attacks.is_empty() and ram.armor == 8 and ram.spirit == 11, "charge spent")
	var empowered: float = _hits(sim).back().adjusted_damage
	sim.advance(16)
	var hits := _hits(sim).filter(func(e): return e.at_usec == 24000000)
	check(hits.size()==2 and hits[0].item_id == BUD and hits[0].adjusted_damage == empowered and ram.pending_item_attacks.get(BUD)==5, "24s: shoot before charging again")
	ram = enemy("songjiaolingyang")
	sim = _steady(ram)
	sim.t01.forced_rolls.push_front(.99)
	sim.advance(8)
	check(is_equal_approx(_hits(sim).back().adjusted_damage * 17, empowered * 12), "unprimed 12 vs primed 17")
	sim.advance(7.9)
	ram.spirit = 0
	sim.advance(.1)
	check(ram.pending_item_attacks.get(BUD)==5, "failed payment preserves one charge")
	sim.advance(7.9)
	ram.spirit = 3
	sim.t01.forced_rolls.push_front(.99)
	sim.t01.forced_rolls.push_front(.99)
	sim.advance(.1)
	check(ram.pending_item_attacks.is_empty(), "missed needles consume charge, missed ram gives none")
