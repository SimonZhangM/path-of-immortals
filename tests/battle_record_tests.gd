extends "res://tests/cultivation_combat_tests.gd"

func records(sim: BattleSimulation) -> BattleLog:
	var log := BattleLog.new()
	log.bind(sim.state.teams)
	log.consume(sim.drain_events(), registry, false)
	return log

func run() -> void:
	check(registry.load_base_content(), "content loads")
	check(MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag")).error.is_empty(), "item catalog loads")
	if not failures.is_empty(): finish(); return
	test_rows()
	test_recovery_caps()
	test_segments()
	test_status_ticks()
	test_shield_sources()
	test_filters()
	test_trace_lifetime()
	test_shared_sources()
	print("BATTLE_RECORD: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

func test_recovery_caps() -> void:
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
			var count := log.rows.size()
			sim.t01.restore(p, "stamina", 0, 8000000, -1, sim.t01.record_source(p, {"item_id": spec[0]}))
			log.consume(sim.drain_events(), registry, false)
			check(log.rows.size() == count, "standalone no-change resource callback stays omitted")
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

func test_rows() -> void:
	var sim := battle()
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	var item := registry.get_item("base.map_item.t01_0033")
	sim.record_trace.begin(sim.t01.record_source(p, {"item_id": item.id}), 0)
	sim.t01.emit("item_activated", 0, {"stamina_cost": 2, "spirit_cost": 4})
	sim.t01.damage(p, e, 12, "钝击", "base.element.none", 0, {"adjusted": true}, true, {})
	sim.t01.apply_status(e, "破甲", 1, p, 0)
	sim.record_trace.end()
	var log := records(sim)
	check(log.rows.size() == 2 and log.rows[0].system, "one system start and one combined settlement")
	var row := log.rows[1]
	check(row.tags.has("damage") and row.tags.has("debuff") and row.effects.size() == 1, "damage and status share a row")
	check(row.item_id == item.id and row.source_id == p.id and row.target_id == e.id, "source item and target preserved")
	check(row.cost == Vector2(2, 4), "common costs recorded once")
	check(not log.result_text(row).contains("耗体") and not log.result_text(row).contains("耗灵"), "cost information omitted from display")
	check(log.filtered("damage").size() == 1 and log.filtered("debuff").size() == 1 and log.filtered("all").size() == 2, "multi-category filtering does not duplicate all")
	check(log.filtered("me").size() == 1 and log.filtered("enemy").is_empty(), "faction follows source")
	sim.t01.restore(p, "hp", 10, 1, -1, sim.t01.record_source(p, {"item_id": item.id}))
	sim.t01.restore(p, "stamina", 1, 2)
	log.consume(sim.drain_events(), registry, false)
	check(log.filtered("recovery").size() == 1 and log.filtered("recovery")[0].restores.hp == 0, "full-health healing retained; natural recovery omitted")
	sim._finish("victory", 3)
	log.consume(sim.drain_events(), registry, false)
	check(log.rows[-1].system and log.rows[-1].event_name == "战斗结束 · 胜利", "one actual end row")

func test_segments() -> void:
	var p := actor("segments.player")
	var e := actor("segments.enemy")
	check(p.inventory.add_item("multi", "base.organ.qingfenglingtang_qingfenglianzhi", Vector2i.ZERO), "equip real multi-hit item")
	var sim := BattleSimulation.new([p], [e], registry)
	check(sim.start(), "multi-hit battle starts")
	sim.timeline.set_all(p, false)
	sim.t01.forced_rolls.assign([0, .99, .999])
	var before := Vector2(p.stamina, p.spirit)
	sim.t01.activate("multi", 0)
	var paid := before - Vector2(p.stamina, p.spirit)
	sim.advance(.2)
	var log := records(sim)
	var attacks := log.filtered("damage")
	check(attacks.size() == 2, "two independent segments")
	if attacks.size() != 2: return
	check(paid.x > 0 and attacks[0].cost == paid and attacks[1].cost == Vector2.ZERO, "multi-hit records actual payment once: %s" % paid)
	check(attacks[0].action_id == attacks[1].action_id, "segments link to one action")
	check(attacks[1].parent_id != attacks[1].action_id and log.details_text(attacks[1]).contains("起手"), "segment links to first hit without a parent cycle")
	check(attacks[1].miss.begins_with("未命中") and attacks[1].at_usec == 200000, "miss retained at actual segment time")

func test_status_ticks() -> void:
	var sim := battle()
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	sim.record_trace.begin(sim.t01.record_source(p, {"item_id": "base.spell.wood_02"}), 0)
	sim.t01.apply_status(e, "毒蚀", 2, p, 0)
	sim.record_trace.end()
	sim.advance(1.1)
	var log := records(sim)
	var dot := log.filtered("damage")
	check(not dot.is_empty(), "actual poison ticks recorded")
	for row: Dictionary in dot:
		check(row.source_id == p.id and row.item_id == "base.spell.wood_02" and row.event_name == "毒蚀", "DOT keeps original owner and item")
	var before := log.rows.size()
	sim.t01.apply_status(e, "毒蚀", 1000, p, 1100000)
	sim.t01.apply_status(e, "毒蚀", 1, p, 1200000)
	log.consume(sim.drain_events(), registry, false)
	check(log.rows.size() > before and log.rows[-1].applications.is_empty() and log.result_text(log.rows[-1]).contains("上限"), "failed full-cap application retained with zero count")
	sim.record_trace.begin(sim.t01.record_source(p, {"item_id": "base.spell.metal_01"}), 1300000)
	sim.t01.apply_status(e, "流血", 2, p, 1300000)
	sim.record_trace.end()
	sim.advance(6.5)
	log.consume(sim.drain_events(), registry, false)
	check(log.status_details.any(func(v): return v.status == "流血"), "natural expiry retained in details")
	check(not log.rows.any(func(v): return v.event_name.contains("到期")), "natural expiry does not create action row")
	p.hp -= 20
	sim.record_trace.begin(sim.t01.record_source(p, {"item_id": "base.spell.wood_02"}), sim.state.time_usec)
	sim.t01.apply_status(p, "生机", 2, p, sim.state.time_usec)
	sim.record_trace.end()
	sim.advance(1.1)
	log.consume(sim.drain_events(), registry, false)
	var healing := log.filtered("recovery")
	check(not healing.is_empty() and healing[-1].event_name == "生机" and healing[-1].source_id == p.id, "HOT names its actual status and original source")

func test_shield_sources() -> void:
	var sim := battle()
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	p.thunder_shields.assign([3.0])
	p.armor = 4
	sim.t01.damage(e, p, 20, "钝击", "base.element.none", 0, {"adjusted": true}, true, {"special": true})
	var log := records(sim)
	var attack: Dictionary = log.filtered("enemy")[0]
	var reaction: Dictionary = log.filtered("me")[0]
	check(attack.damage.thunder_shield == 3 and attack.damage.armor == 4 and attack.damage.hp == 13, "shield armor HP share actual attacker result")
	check(log.result_text(attack).contains("雷盾破裂") and log.result_text(attack).contains("护甲耗尽"), "break and depleted notes belong to incoming attack")
	check(reaction.event_name == "雷盾·破裂" and reaction.tags == ["debuff"] and reaction.target_id == e.id, "defender separately owns paralysis")
	check(attack.action_id == reaction.parent_id and log.rows.find(attack) < log.rows.find(reaction), "shield reaction links to triggering action in order")
	check(reaction.applications.get("麻痹", 0) == 1, "new control counts once")
	p.thunder_shields.assign([1.0])
	sim.t01.damage(e, p, 20, "钝击", "base.element.none", 0, {"adjusted": true}, true, {"special": true})
	log.consume(sim.drain_events(), registry, false)
	check(log.filtered("me")[-1].applications.is_empty(), "same-time non-extending control counts zero")

func test_filters() -> void:
	var sim := battle()
	var p: PartyMemberState = sim.state.teams[0][0]
	p.stamina -= 10
	sim.record_trace.begin(sim.t01.record_source(p, {"item_id": "base.map_item.t01_0033"}), 0)
	sim.t01.restore(p, "stamina", 3, 0)
	sim.cultivation.add_barrier(p, 4, "test")
	sim.t01.emit("temporary_buff", 0, {"target_id": p.id, "target_name": p.definition.name, "label": "攻击提高", "value": .2, "duration": 5})
	sim.record_trace.end()
	var log := records(sim)
	check(log.filtered("recovery").is_empty() and log.filtered("buff").size() == 1, "non-HP restoration excluded from healing")
	var parts := log.segments(log.rows[-1])
	check(parts.filter(func(part): return part.text.begins_with("恢复")).all(func(part): return part.color == BattleLog.COLORS.recovery), "restoration uses recovery color")
	check(parts.filter(func(part): return not part.text.begins_with("恢复")).all(func(part): return part.color == BattleLog.COLORS.buff), "buff uses buff color")

func test_trace_lifetime() -> void:
	var first: Array[Dictionary] = []
	for split in [false, true]:
		var sim := battle()
		var batch: Array[Dictionary] = []
		if split: batch.append_array(sim.drain_events())
		sim.t01.forced_rolls.assign([0, .99])
		sim.t01.activate("weapon", 0)
		batch.append_array(sim.drain_events())
		for i in batch.size(): check(batch[i].record_sequence == i + 1, "sequence assigned before draining")
		if split: check(batch == first, "drain boundary does not affect a published event")
		else: first = batch
	for reason in ["retreat", "timeout"]:
		var sim := battle()
		sim._finish(reason, 0)
		var log := records(sim)
		var replay := sim.replay.snapshot()
		check(replay.result == "defeat" and replay.finish_reason == reason and log.text().contains("撤退" if reason == "retreat" else "超时"), "preserve reason " + reason)
	var fight := battle()
	var owner: PartyMemberState = fight.state.teams[0][0]
	var target: PartyMemberState = fight.state.teams[1][0]
	fight.t01.apply_status(target, "流血", 2, owner, 0)
	fight.t01.consume(target, "流血", 2)
	# Reapplication at the very same timestamp starts a new lifetime.
	fight.record_trace.begin(fight.t01.item_source("weapon"), 0)
	fight.t01.apply_status(target, "流血", 2, owner, 0)
	fight.record_trace.end()
	fight.advance(.5)
	fight.t01.apply_status(target, "流血", 1, owner, 500000)
	fight.advance(4.1)
	var log := records(fight)
	var applications := log.rows.filter(func(row): return row.applications.has("流血"))
	check(applications.size() == 3, "three bleeding applications")
	if applications.size() == 3:
		check(not log.details_text(applications[0]).contains("自然到期"), "consumed pool has no natural expiry")
		for row in applications.slice(1):
			check(log.details_text(row).contains("4.50秒自然到期"), "refresh retains new pool identity")

func test_shared_sources() -> void:
	var sim := battle()
	var p: PartyMemberState = sim.state.teams[0][0]
	var e: PartyMemberState = sim.state.teams[1][0]
	for pair in [["0048", 1], ["0114", 3]]:
		var source := {"instance_id":pair[0], "item_id":"base.map_item.t01_" + pair[0]}
		sim.record_trace.begin(sim.t01.record_source(p, source), 0)
		sim.t01.apply_status(e, "毒蚀", pair[1], p, 0, false, -1, source)
		sim.record_trace.end()
	sim.advance(1.05)
	var log := records(sim)
	var ticks := log.filtered("damage")
	check(ticks.size() == 1, "one shared settlement")
	if ticks.size() != 1: return
	var row := ticks[0]
	check(row.item_id.is_empty() and row.parent_id == 0 and row.damage.hp == 4, "no single icon for shared damage")
	var detail := log.details_text(row)
	check(detail.contains("藤鞭 · 1点") and detail.contains("毒针 · 3点"), "display the same shares as the snapshot")
