extends "res://tests/status_onset_tests.gd"

func bleed_fixture(reverse := false) -> BattleSimulation:
	var p := actor("test.bleed.player")
	var e := actor("test.bleed.enemy")
	e.definition.battle_time_limit_seconds = 60
	var sim := BattleSimulation.new([p], [e], registry)
	check(sim.start(), "start bleed fixture " + str(reverse))
	sim.timeline.set_all(p, false)
	sim.timeline.set_all(e, false)
	return sim

func test_boundaries(reverse: bool) -> void:
	var sim := bleed_fixture(reverse)
	var p: PartyMemberState = sim.state.teams[1 if reverse else 0][0]
	var e: PartyMemberState = sim.state.teams[0 if reverse else 1][0]
	var initial := e.hp
	sim.t01.apply_status(e, "流血", 1, p, 0)
	check(e.hp == initial and e.combat_statuses["流血"].expires == 4_000_000, "application starts four-second duration without damage")
	sim.advance(0.999999)
	check(e.hp == initial, "full first-second wait")
	sim.advance(0.000001)
	check(e.hp == initial - 1, "first tick at one second")
	sim.advance(2)
	check(e.hp == initial - 3, "three ticks by third second")
	sim.advance(1)
	check(e.hp == initial - 3 and sim.t01.layers(e, "流血") == 0, "expiry before fourth tick")
	sim.t01.apply_status(e, "流血", 1, p, 4_000_000)
	check(sim.t01.layers(e, "流血") == 1 and e.combat_statuses["流血"].next == 5_000_000, "exact-boundary application starts fresh")
	sim.advance(1)
	check(e.hp == initial - 4, "fresh pool waits one second")
	for refresh_at in [0.5, 2.8, 3.999999]:
		sim = bleed_fixture(reverse)
		p = sim.state.teams[1 if reverse else 0][0]
		e = sim.state.teams[0 if reverse else 1][0]
		sim.t01.apply_status(e, "流血", 1, p, 0)
		sim.advance(refresh_at)
		var before := e.hp
		var next: int = e.combat_statuses["流血"].next
		var at := sim.state.time_usec
		sim.t01.apply_status(e, "流血", 1, p, at)
		check(sim.t01.layers(e, "流血") == 2 and e.combat_statuses["流血"].expires == at + 4_000_000, "strictly-before-expiry refresh " + str(refresh_at))
		check(e.hp == before and e.combat_statuses["流血"].next == next, "refresh preserves cadence without extra tick")
		sim.advance(float(next - at) / 1e6)
		check(e.hp == before - 2, "refreshed layers damage at original next tick")
		sim.advance(float(at + 4_000_000 - next) / 1e6)
		check(sim.t01.layers(e, "流血") == 0, "refreshed pool expires exactly four seconds later")
	# Exercise a caller that reaches the boundary before the queued expiry.
	sim = bleed_fixture(reverse)
	p = sim.state.teams[0][0]; e = sim.state.teams[1][0]
	sim.t01.apply_status(e, "流血", 1, p, 0)
	sim.t01.apply_status(e, "流血", 1, p, 4_000_000)
	check(sim.t01.layers(e, "流血") == 1 and e.combat_statuses["流血"].next == 5_000_000 and e.combat_statuses["流血"].expires == 8_000_000, "expiry boundary independent of caller ordering")

func test_steel() -> void:
	for level in 3:
		var p := actor("test.steel.player")
		var e := actor("test.steel.enemy")
		e.definition.battle_time_limit_seconds = 60
		p.inventory = InventoryState.new(registry, Vector2i(10,10))
		check(p.inventory.add_item("steel", "base.map_item.t01_0031", Vector2i.ZERO), "equip steel")
		p.inventory._instances.steel.units[0].enhancement_level = level
		var sim := BattleSimulation.new([p], [e], registry)
		check(sim._definitions.steel.cooldown_usec == [5_000_000,4_500_000,4_000_000][level], "steel runtime CD stage " + str(level))
		check(sim.start(), "start steel battle")
		sim.timeline.set_all(e, false)
		for i in 100: sim.t01.forced_rolls.append(0.5)
		var cd: float = [5.0,4.5,4.0][level]
		sim.advance(cd)
		check(sim.t01.layers(e,"流血") == 1, "steel first hit applies one layer")
		sim.advance(cd)
		check(sim.state.item_runtime.steel.activation_count == 2, "steel second attack on schedule")
		check(sim.t01.layers(e,"流血") == 1, "steel cannot self-stack stage " + str(level))
		check(e.combat_statuses["流血"].next == sim.state.time_usec + 1_000_000, "second steel hit starts fresh wait")
		var hp := e.hp
		sim.advance(1)
		check(e.hp == hp - 1, "second steel bleed first tick")

func test_bleed_dagger() -> void:
	for level in 3:
		var p := actor("test.dagger.player")
		var e := actor("test.dagger.enemy")
		e.definition.battle_time_limit_seconds = 60
		p.inventory = InventoryState.new(registry, Vector2i(10,10))
		check(p.inventory.add_item("dagger", "base.map_item.t01_0050", Vector2i.ZERO), "equip bleed dagger")
		p.inventory._instances.dagger.units[0].enhancement_level = level
		var sim := BattleSimulation.new([p], [e], registry)
		check(sim.start(), "start dagger stage " + str(level))
		sim.timeline.set_all(e, false)
		for i in 100: sim.t01.forced_rolls.append(0.5)
		var cd := 4.5 - 0.5 * level
		var initial := e.hp
		e.armor = 100
		sim.advance(cd)
		check(e.armor < 100 and e.hp == initial and sim.t01.layers(e,"流血") == 0, "dagger needs HP damage")
		e.armor = 0
		sim.advance(cd)
		check(e.hp < initial and sim.t01.layers(e,"流血") == 1, "dagger adds one layer at stage " + str(level))
		var hp := e.hp
		sim.advance(1)
		check(e.hp == hp - 1, "dagger first tick deals one")
		sim.advance(cd - 1)
		check(sim.t01.layers(e,"流血") == (2 if level == 2 else 1), "only stage two stacks before expiry")

func run() -> void:
	check(registry.load_base_content(), "load registry")
	var loaded := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(), "load current item catalog")
	if not loaded.error.is_empty(): quit(1); return
	registry = loaded.state.registry
	for reverse in [false,true]: test_boundaries(reverse)
	test_steel()
	test_bleed_dagger()
	print("STEEL BLEED: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
