extends "res://tests/spirit_creatures_tests.gd"

const ROSTER := [
	["cuizhenlingfeng", "轻甲", "穿刺", "metal", 1, 10],
	["renweiyanxi", "重甲", "斩击", "earth", 5, 28],
	["mingquanlingchan", "灵甲", "钝击", "thunder", 3, 9],
	["tanyingmuqiu", "灵甲", "斩击", "wood", 4, 14],
]

func run() -> void:
	check(registry.load_base_content(), "load cave enemies")
	if failures: print(registry.errors); quit(1); return
	var catalog := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(), "load materials: " + catalog.error)
	if failures: quit(1); return
	for row: Array in ROSTER:
		var mob := enemy(row[0])
		var boss: bool = row[0] == "tanyingmuqiu"
		var spec := mob.definition
		check(spec.battle_role == ("boss" if boss else "ordinary"), mob.id + " role")
		check(spec.cultivation_rank == "base.cultivation.qi_refining" and spec.cultivation_stage == ("中期" if boss else "初期"), mob.id + " stage")
		check(spec.element == "base.element." + row[3], mob.id + " element")
		check(mob.board.grid_size == Vector2i(4, 4 if boss else 3), mob.id + " layout")
		check(spec.battle_enabled and not mob.board.pending_art, mob.id + " available")
		check(spec.presentation.battle_background == "res://assets/battle-biluolingyuan-%s.png" % row[0], mob.id + " battlefield")
		check(registry.enemy_loadout_error(spec).is_empty(), mob.id + " roles, boss spell and loot")
		check(registry.enemy_battle_error(mob.id).is_empty(), mob.id + " availability")
		var tags := EnemyPresentation.combat_tags(mob)
		check(tags.armor == row[1] and tags.attacks == [row[2], "法术型"] and tags.missing.is_empty(), mob.id + " attack types")
		var expected_drops := []
		for entry in mob.inventory.get_instances():
			var part := registry.get_item(entry.item_id)
			check(not ItemTooltip.effect_text(part).is_empty(), "part description " + part.id)
			var icon := load(part.icon_path) as Texture2D
			check(icon != null and icon.get_image().has_mipmaps() and is_equal_approx(icon.get_size().aspect(), Vector2(part.grid_size).aspect()), "icon fits " + part.id)
			if part.id == "base.organ.tanyingmuqiu_fuchunya":
				check(part.display_name == "虬枝新芽", "healing bud retains its ID")
			else:
				expected_drops.append(part.id.replace("base.organ.", "base.material."))
		var drop_count := 4
		check(expected_drops.size() == drop_count and spec.loot.map(func(d): return d.item_id) == expected_drops, mob.id + " includes the core, excludes the bud")
		check(spec.loot.size() == drop_count, mob.id + " drop count")
		for drop in spec.loot:
			var mat: ItemData = catalog.state.registry.get_item(drop.item_id)
			var part := registry.get_item(drop.item_id.replace("base.material.", "base.organ."))
			check(mat != null and part != null and mat.quality == "凡品" and mat.effects.is_empty() and part.grid_size == mat.grid_size and part.icon_path == mat.icon_path and part.display_name == mat.display_name, "material " + drop.item_id)
			check(registry.item_base_price(drop.item_id) == 10, "price " + drop.item_id)
		for roll in [.329, .33]:
			var rolls := []
			rolls.resize(drop_count)
			rolls.fill(roll)
			var grant := BattleLoot.candidate(catalog.state, mob.definition, "test.%s.%s" % [row[0], roll], rolls, [])
			check(grant.error.is_empty() and grant.drops.size() == (drop_count if roll < .33 else 0), mob.id + " independent 33% drops")
		var sim := _steady(mob)
		if mob.armor_type == "灵甲":
			check(mob.armor == 0 and mob.barrier == row[4] and T01CombatRules.barrier_capacity(mob) == row[5], mob.id + " starting shield")
			sim.advance(4)
			check(mob.barrier == row[4] * 2, mob.id + " shield cadence")
		else:
			check(mob.armor == row[4] and mob.maximum("armor") == row[5], mob.id + " starting armor")
	_test_bee()
	_test_lizard()
	_test_echoes()
	print("BILUOLINGYUAN: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func _steady(mob: PartyMemberState) -> BattleSimulation:
	var sim := duel(mob)
	for i in 60: sim.t01.forced_rolls.append(0.5)
	return sim

func _hits(sim: BattleSimulation) -> Array:
	return sim.drain_events().filter(func(event): return event.kind == "damage")

func _test_bee() -> void:
	const NEEDLE := "base.organ.cuizhenlingfeng_cuifengweizhen"
	var pollen := ItemTooltip.effect_text(registry.get_item("base.organ.cuizhenlingfeng_fenmai"))
	var embers := ItemTooltip.effect_text(registry.get_item("base.organ.tieeyanhuan_suihuoegu"))
	check("6点木伤" in pollen and "火伤" not in pollen and ItemTooltip.attachment_label("base.element.wood") == "附木", "wood tooltip and timer")
	check("火伤" in embers and ItemTooltip.attachment_label("base.element.fire") == "余火", "preserve fire tooltip and timer")
	for hit in [true, false]:
		var bee := enemy("cuizhenlingfeng")
		var sim := _steady(bee)
		sim.advance(7)
		_hits(sim)
		if not hit: sim.t01.forced_rolls.push_front(.99)
		sim.advance(.4)
		check(bee.pending_attack_origins.has(NEEDLE) == hit, "pollen requires spell hit")
		if hit: check(bee.pending_attack_origins.get(NEEDLE, {}).get("element") == "base.element.wood", "pollen grants wood damage")
		sim.advance(1.6)
		check(not bee.pending_attack_origins.has(NEEDLE), "next sting consumes pollen")
		var hits := _hits(sim)
		check(hits.size() == (3 if hit else 1), "spell and attached wood hit")

func _test_lizard() -> void:
	for armor in [3, 4]:
		var lizard := enemy("renweiyanxi")
		var sim := _steady(lizard)
		sim.advance(6)
		_hits(sim)
		lizard.armor = armor
		sim.advance(.8)
		check(lizard.armor == (0 if armor == 4 else 3), "pay on cast only with enough armor")
		sim.advance(.6)
		check(_hits(sim).size() == (2 if armor == 4 else 1), "later armor recovery cannot buy another hit")

func _test_echoes() -> void:
	var toad := enemy("mingquanlingchan")
	var sim := _steady(toad)
	var throat := registry.get_item("base.organ.mingquanlingchan_mingnang")
	var tooltip := ItemTooltip.effect_text(throat)
	check("前2击各造成6点水伤" in tooltip and "末击造成6点雷伤" in tooltip, "chant tooltip follows each element")
	var target: PartyMemberState = sim.state.teams[0][0]
	target.armor_type_sources = {"test":"轻甲"}
	target.defense_element = "base.element.water"
	sim.advance(8.4)
	var pulses := _hits(sim)
	check(pulses.map(func(e): return e.at_usec) == [4400000, 7200000, 7800000, 8400000], "jump and three pulses")
	check(toad.defense_element == "base.element.thunder" and pulses.slice(1).map(func(e): return e.element) == ["base.element.water", "base.element.water", "base.element.thunder"], "only final pulse changes to thunder")
	check(pulses.slice(1).map(func(e): return e.value) == [6.0, 6.0, 7.2], "only the thunder strike counters water")
	check(toad.spirit == 22 and throat.element == "base.element.water", "one payment, original item stays water")
	var retry := enemy("mingquanlingchan")
	var misses := _steady(retry)
	misses.advance(7.1)
	_hits(misses)
	misses.t01.forced_rolls.assign([.99, .99, .5])
	misses.advance(1.3)
	var last := _hits(misses)
	check(last.size() == 1 and last[0].at_usec == 8400000 and last[0].element == "base.element.thunder" and retry.spirit == 22, "last strike rolls independently after two misses")
	var dragon := enemy("tanyingmuqiu")
	sim = _steady(dragon)
	sim.advance(11)
	var hits := _hits(sim)
	check(hits.map(func(e): return e.at_usec) == [5000000, 9000000, 10000000, 11000000], "tail between two spell hits")
	check(hits.size() == 4 and hits[1].item_id.ends_with("yingtanjiao") and hits[2].item_id.ends_with("liuyewei") and hits[3].item_id == hits[1].item_id, "reflection from same antler")
	dragon.hp -= 20
	sim.advance(2)
	check(T01CombatRules.layers(dragon, "生机") == 4, "new growth")
