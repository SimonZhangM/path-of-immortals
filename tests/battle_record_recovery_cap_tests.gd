extends "res://tests/cultivation_combat_tests.gd"

func run() -> void:
	check(registry.load_base_content(), "content loads")
	check(MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag")).error.is_empty(), "real item catalog loads")
	for spec: Array in [["base.map_item.t01_0019", "hp", 4.0], ["base.map_item.t01_0020", "stamina", 6.0]]:
		for initial: float in [50.0, 40.0, 33.0, 30.0, 10.0]:
			var p := actor("test.cap.player")
			var e := actor("test.cap.enemy")
			p.board = null
			p.definition.max_hp = 50
			p.definition.max_stamina = 50
			e.inventory.add_item("enemy_weapon", "base.map_item.qingshi_short_sword", Vector2i.ZERO)
			check(p.inventory.add_item("recovery", spec[0], Vector2i.ZERO), "equip real capped item")
			var sim := BattleSimulation.new([p], [e], registry)
			check(sim.start(), "battle starts")
			sim.timeline.set_all(p, false)
			p.set(spec[1], initial)
			sim.t01.activate("recovery", 7500000)
			var expected := minf(spec[2], maxf(0, 33 - initial))
			check(is_equal_approx(p.get(spec[1]), initial + expected), "actual recovery obeys floor(50 * 2/3), never reduces resources")
			var log := BattleLog.new()
			log.bind(sim.state.teams)
			log.consume(sim.drain_events(), registry, false)
			check(log.rows.size() == 2, "start plus one activation; no extra zero-result row")
			var row: Dictionary = log.rows[-1]
			check(row.target_id == p.id and row.restores[spec[1]] == expected, "self target and actual value preserved, including zero stamina")
			check(log.filtered("recovery").size() == (1 if spec[1] == "hp" else 0), "only HP belongs to healing filter")
			var description := log.result_text(row)
			check(not description.contains("发动"), "activation has explicit outcome")
			var cap_text := "未恢复（%s已达%s上限）" % [BattleLog.RESOURCE_NAMES[spec[1]], registry.get_item(spec[0]).display_name]
			check(description == cap_text if expected == 0 else not description.contains("已达"), "zero cap result identifies resource and item")
			if initial == 40: print(registry.get_item(spec[0]).display_name + ": " + description)
			var count := log.rows.size()
			sim.t01.restore(p, "stamina", 0, 8000000, -1, sim.t01.record_source(p, {"item_id": spec[0]}))
			log.consume(sim.drain_events(), registry, false)
			check(log.rows.size() == count, "standalone no-change resource callback stays omitted")
			check(log.segments(row)[0].color == BattleLog.COLORS.recovery, "restoration text uses recovery color")
	var sim := battle()
	var player: PartyMemberState = sim.state.teams[0][0]
	check(player.inventory.add_item("jade", "base.map_item.warm_jade", Vector2i.ZERO), "equip warm jade")
	sim.attach(player, 0, "jade", false)
	var log := BattleLog.new()
	log.bind(sim.state.teams)
	for sample: Array in [[1,1,"未恢复（气血、体力已达温玉佩上限）"], [1,0,"恢复5点体力，未恢复（气血已达温玉佩上限）"], [0,1,"恢复4点气血，未恢复（体力已达温玉佩上限）"], [0,0,"恢复4点气血，恢复5点体力"]]:
		player.hp = player.maximum("hp") if sample[0] else 10
		player.stamina = player.maximum("stamina") if sample[1] else 10
		sim.t01.activate("jade", log.rows.size() * 6000000)
		log.consume(sim.drain_events(), registry, false)
		check(log.result_text(log.rows[-1]) == sample[2], "warm jade: " + sample[2])
	for kind: String in ["miss", "immune", "damage"]:
		log.consume([{"kind":kind, "label":"攻击", "at_usec":log.rows.size(), "value":3}], registry, false)
		var row := log.rows[-1]
		check("damage" in row.tags and log.segments(row)[0].color == (BattleLog.COLORS.miss if kind == "miss" else BattleLog.COLORS.damage), "result color and filter: " + kind)
	print("BATTLE_RECORD_RECOVERY_CAP: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
