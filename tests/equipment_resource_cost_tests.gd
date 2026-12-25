extends "res://tests/equipment_revision_tests.gd"
const Model = preload("res://scripts/map/map_enhancement_model.gd")

func fixture(id: String, stage: int, training := false) -> BattleSimulation:
	var player := actor()
	check(player.inventory.add_item("main", id, Vector2i.ZERO), "equip cost fixture")
	player.inventory._instances.main.units[0].enhancement_level = stage
	if training: return CultivationTraining.new(player, registry)
	var enemy := actor()
	enemy.id = "cost.enemy"
	enemy.definition.id = enemy.id
	enemy.definition.max_hp = 100000
	enemy.hp = 100000
	return BattleSimulation.new([player], [enemy], registry)

func check_exhaustion() -> void:
	for code in ["t01_0021", "expansion_jiexipei", "expansion_jingyangyu", "expansion_lixuehu", "ningxidan"]:
		var sim := fixture("base.map_item." + code, 0)
		var p: PartyMemberState = sim.state.teams[0][0]
		p.stamina = 105 # Exactly 35% does not activate the pendant.
		p.spirit = 201 if code == "ningxidan" else 200
		p.hp = 4
		check(sim.start() and sim.state.result == "draw", "ineffective recovery cannot hold a battle open " + code)
	var low := fixture("base.map_item.t01_0021", 0)
	var owner: PartyMemberState = low.state.teams[0][0]
	owner.spirit = 199
	check(low.start() and not low.state.is_finished(), "one more point available")
	low.advance(8.0, true)
	check(owner.spirit == 200 and low.state.result == "draw", "stop at actual ceiling")
	for code in ["t01_0020", "t01_0021"]:
		var p := actor()
		check(p.inventory.add_item("bead", "base.map_item." + code, Vector2i.ZERO), "equip recovery")
		check(p.inventory.add_item("sword", "base.map_item.qingshi_short_sword", Vector2i(3, 0)), "equip sword")
		p.stamina = 0
		p.spirit = 200
		var e := actor()
		e.id = "cost.enemy"
		e.definition.id = e.id
		e.hp = 1
		var sim := BattleSimulation.new([p], [e], registry)
		sim.t01.forced_rolls.assign([0.01, 0.99])
		check(sim.start(), "exhausted sword starts")
		sim.advance(20.0, true)
		check(sim.state.result == ("victory" if code == "t01_0020" else "draw"), "funded sword or exhausted board " + code)

func run() -> void:
	check(registry.load_base_content(), "base registry")
	var loaded := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(), "catalog: " + loaded.error)
	if not loaded.error.is_empty(): quit(1); return
	registry = loaded.state.registry
	check_exhaustion()
	check_weapon_shortfall()
	check_injury_discount()
	check_fractional_weapon_fee(false)
	check_fractional_weapon_fee(true)
	var ledger: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/equipment/resource_costs.json")).items
	var model := Model.new()
	for id: String in ledger:
		for stage in 3:
			var item := EquipmentEnhancement.item(registry.get_item(id), stage)
			var expected: Dictionary = ledger[id].stages[stage]
			if item.category == "armor":
				var counter := id == PREFIX+"huijidun"
				check(item.spirit_cost == 0 and item.stamina_cost == (2+stage if counter else 0), "armor fees "+id)
				check(ItemTooltip.effect_text(item).contains("消耗：") == counter, "only counter has a cost line "+id)
			check(item.stamina_cost == expected.base_stamina_cost and item.spirit_cost == expected.spirit_cost, "effective fees " + id)
			if stage < 2:
				var record: Dictionary = loaded.state.records[id].duplicate(true)
				record.enhancement_level = stage
				var preview: Dictionary = model.preview(record)
				for pair in [["base_stamina_cost", "每次触发体力消耗"], ["spirit_cost", "每次触发灵力消耗"]]:
					if ledger[id].stages[0][pair[0]] == ledger[id].stages[1][pair[0]] and ledger[id].stages[1][pair[0]] == ledger[id].stages[2][pair[0]]: continue
					check(preview.rows.any(func(r): return r.label == pair[1] and r.before == str(int(expected[pair[0]])) and r.after == str(int(ledger[id].stages[stage+1][pair[0]]))), "preview fee " + id)
	var samples := [
		["base.map_item.t01_0028", [2,3,3], [0,0,0]],
		[PREFIX+"zhenyuezhongchui", [6,8,9], [0,0,0]],
		[PREFIX+"yulingjian", [0,0,0], [2,2,3]],
		[PREFIX+"chisuideng", [0,0,0], [1,2,2]],
		[PREFIX+"futingbo", [0,0,0], [5,6,8]],
		[PREFIX+"zhuofengjian", [3,3,4], [1,2,2]],
		[PREFIX+"chengluping", [0,0,0], [1,2,2]],
		["base.map_item.t01_0088", [0,0,0], [2,2,3]],
		["base.map_item.t01_0098", [0,0,0], [1,2,2]],
	]
	for sample: Array in samples:
		for stage in 3:
			var sim := fixture(sample[0], stage)
			check(sim.start(), "sample starts " + sample[0] + sim.configuration_error)
			var p: PartyMemberState = sim.state.teams[0][0]
			p.hp = 200
			var item: ItemData = sim._definitions.main
			var expected := Vector2(sample[1][stage], sample[2][stage])
			check(sim.t01.costs(p, item, 0) == expected, "approved example fees")
			var before := Vector2(p.stamina, p.spirit)
			check(sim.t01.can_activate(p, item, 0), "affordable action")
			sim.t01.activate("main", 0)
			check(Vector2(p.stamina, p.spirit) == before - expected, "real payment once")
			sim = fixture(sample[0], stage)
			check(sim.start(), "insufficient fixture starts")
			p = sim.state.teams[0][0]
			p.hp = 200
			p.stamina = 0
			p.spirit = 0
			for tick in 601: sim.advance(.1)
			check(p.stamina >= 0 and p.spirit >= 0 and sim.state.item_runtime.main.activation_count == 0, "60s unaffordable action never pays or fires")
	# One split action pays its summed base damage band exactly once.
	var split := fixture(PREFIX+"liangyifenren", 2)
	check(split.start(), "split starts")
	var p: PartyMemberState = split.state.teams[0][0]
	var split_item: ItemData = split._definitions.main
	var total: float = split_item.combat.equipment_rules.power + split_item.combat.equipment_rules.secondary
	var before := Vector2(p.stamina, p.spirit)
	split.t01.activate("main", 0)
	check(Vector2(p.stamina, p.spirit) == before - Vector2(ceilf(total/5), 3), "split pays one combined fee")
	# Existing weapon-count surcharge survives the data update.
	var sim := fixture("base.map_item.t01_0028", 1)
	p = sim.state.teams[0][0]
	check(p.inventory.add_item("second", "base.map_item.t01_0005", Vector2i(7,7)), "second weapon")
	sim.attach(p,0,"second",false)
	check(sim.start(), "two weapons start")
	check(is_equal_approx(sim.t01.costs(p,sim._definitions.main,0).x, 3.8), "two weapons retain 25 percent fee and existing tenth rounding")
	p.stamina = 80
	for checkpoint in [30,60]:
		for tick in 300: sim.advance(.1)
		check(p.stamina >= 0 and p.spirit >= 0 and sim.state.item_runtime.main.activation_count > 0, "two-weapon battle checkpoint " + str(checkpoint))
	# Training uses the same enhanced costs; retain directional helper addition.
	for stage in [0,2]:
		sim = fixture("base.map_item.t01_0028", stage, true)
		check(sim.start(), "training starts")
		for tick in 601: sim.advance(.1)
		var payments: Array = sim.take_payments()
		check(not payments.is_empty(), "60s real training payments")
		for payment: Dictionary in payments:
			check(payment.stamina == [2,3][int(stage/2)], "training uses stage fee")
		p = sim.state.teams[0][0]
		check(p.stamina >= 0 and p.spirit >= 0, "training stays nonnegative")
	var result := {"checks":checks,"failures":failures}
	DirAccess.make_dir_recursive_absolute("res://artifacts/equipment-resource-costs-20261118")
	var file := FileAccess.open("res://artifacts/equipment-resource-costs-20261118/result.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"\t")); file.close()
	print("RESOURCE COSTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check_weapon_shortfall() -> void:
	for stage: int in [0, 2]:
		var stamina_fee := 3.0 if stage == 0 else 4.0
		var spirit_fee := 1.0 if stage == 0 else 2.0
		var cd := 5_500_000 if stage == 0 else 4_500_000
		for scenario in ["low stamina", "low spirit", "exact", "manual"]:
			var sim := fixture(PREFIX+"zhuofengjian", stage)
			var owner: PartyMemberState = sim.state.teams[0][0]
			var enemy: PartyMemberState = sim.state.teams[1][0]
			check(enemy.inventory.add_item("opponent", "base.map_item.qingshi_short_sword", Vector2i.ZERO), "keep the encounter active during the resource shortfall")
			sim.attach(enemy, 1, "opponent", false)
			sim.timeline.set_mode("opponent", false)
			sim.timeline.set_mode("main", scenario != "manual")
			check(sim.start(), "start enchanted sword rotation")
			var stamina := stamina_fee - 0.1 if scenario == "low stamina" else stamina_fee
			var spirit := spirit_fee - 0.1 if scenario in ["low spirit", "manual"] else spirit_fee
			owner.stamina = stamina
			owner.spirit = spirit
			sim.advance(cd / 1_000_000.0)
			var label := "stage %d %s" % [stage, scenario]
			var failed := sim.drain_events().filter(func(event): return event.kind == "item_activation_failed" and event.instance_id == "main" and event.reason == "insufficient_resources")
			check(failed.size() == int(scenario in ["low stamina", "low spirit"]) and (failed.is_empty() or failed[0].at_usec == cd), "automatic shortfall reported once " + label)
			check(sim.timeline.remaining("main") == (0 if scenario == "manual" else cd) and sim.state.item_runtime.main.activation_count == int(scenario == "exact"), "rotation and activation " + label)
			check(owner.stamina == (0.0 if scenario == "exact" else stamina) and owner.spirit == (0.0 if scenario == "exact" else spirit), "both balances " + label)

func check_injury_discount() -> void:
	for resource: String in ["stamina", "spirit"]:
		for scenario: String in ["exact", "short", "expires", "manual"]:
			var physical: bool = resource == "stamina"
			var sim := fixture("base.map_item.qingshi_short_sword" if physical else PREFIX+"yulingjian", 0)
			var p: PartyMemberState = sim.state.teams[0][0]
			var e: PartyMemberState = sim.state.teams[1][0]
			var talisman := "base.map_item.talisman_" + ("qingshenfu" if physical else "jielingfu")
			check(p.inventory.add_item("discount", talisman, Vector2i(5,0)), "equip cost reduction")
			sim.attach(p, 0, "discount", false)
			sim.timeline.set_all(p, false)
			check(sim.start() and sim.timeline.request("discount"), "activate cost reduction")
			if scenario == "expires": p.temporary_effects[talisman].until = 5_500_000
			sim.advance(.1)
			sim.t01.apply_status(p, "重伤", 1, e, sim.state.time_usec)
			p.set(resource, 1.4 if scenario == "short" else 1.5)
			e.hp = 1
			if scenario != "manual": sim.timeline.set_mode("main", true)
			sim.advance(1)
			var affordable: bool = scenario in ["exact", "manual"]
			check(sim.timeline.has_future_action("main", sim.state.time_usec) == affordable, "fee after injury %s/%s" % [resource, scenario])
			sim.t01.forced_rolls.assign([.01, .99])
			sim.advance(4.4)
			if scenario == "manual" and not sim.state.is_finished():
				check(sim.timeline.request("main"), "manual strike after injury")
				sim.advance(.01)
			check(sim.state.result == ("victory" if affordable else "draw"), "last discounted strike %s/%s" % [resource, scenario])
			if affordable: check(p.get(resource) == 0 and sim.state.time_usec == 5_500_000, "exact discounted payment")

	# Injury can fall off, but the second weapon's 25% surcharge remains.
	var pair := fixture("base.map_item.qingshi_short_sword", 0)
	var owner: PartyMemberState = pair.state.teams[0][0]
	check(owner.inventory.add_item("other", "base.map_item.t01_0003", Vector2i(5,0)), "reserve second weapon")
	pair.attach(owner, 0, "other", false)
	check(pair.start(), "two weapons under injury")
	pair.t01.apply_status(owner, "重伤", 1, pair.state.teams[1][0], 0)
	pair.advance(1)
	owner.stamina = 2
	check(not pair.timeline.has_future_action("main", 1_000_000), "injury expiry keeps congestion")
	owner.stamina = 2.5
	check(pair.timeline.has_future_action("main", 1_000_000), "exact congestion fee after injury")

func check_fractional_weapon_fee(training: bool) -> void:
	# Two weapons turn the base 5 into 6.25, payable at the precision of this activity.
	var exact := 6.25 if training else 6.3
	var short := 6.24 if training else 6.2
	for balance: float in [short, exact]:
		var sim := fixture(PREFIX+"sandieqiang", 0, training)
		var player: PartyMemberState = sim.state.teams[0][0]
		check(player.inventory.add_item("reserve", "base.map_item.qingshi_short_sword", Vector2i(6,0)), "equip second weapon for the 25% surcharge")
		sim.attach(player, 0, "reserve", false)
		sim.timeline.set_mode("reserve", false)
		check(sim.start(), "start two-weapon payment case")
		player.stamina = balance
		var spirit := player.spirit
		var enough := balance == exact
		check(sim.timeline.has_future_action("main", 0) == enough, "future-action check agrees on the decimal fee")
		sim.advance(sim.timeline.full_cd("main") / 1_000_000.0)
		check(sim.state.item_runtime.main.activation_count == int(enough) and player.stamina == (0.0 if enough else balance) and player.spirit == spirit - 2 * int(enough), "one payment at the activity's exact threshold, balance " + str(balance))
