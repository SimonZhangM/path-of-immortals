extends "res://tests/cultivation_combat_tests.gd"

func spell_outcomes(seed_value: int, frames_usec: Array[int], speed := 1.0) -> Dictionary:
	var p:=actor("test.seed.player")
	learn(p,"base.cultivation_book.wood_05",1)
	p.inventory.add_item("vines","base.spell.wood_05",Vector2i.ZERO)
	var e:=PartyMemberState.new(registry.get_enemy("base.enemy.biyetengling"),registry)
	e.equip_definition_loadout()
	var sim:=BattleSimulation.new([p],[e],registry,[],[],false,seed_value)
	sim.settlement_interval_usec = 500_000
	check(sim.random_seed==seed_value and sim.t01.rng.seed==seed_value,"explicit seed injected")
	check(sim.start(),"seeded simulation starts")
	sim.clock.set_speed(speed)
	var remaining_usec := roundi(15_000_000 / speed)
	var frame := 0
	while remaining_usec > 0:
		var step_usec := mini(frames_usec[frame % frames_usec.size()], remaining_usec)
		sim.advance(step_usec / 1_000_000.0)
		remaining_usec -= step_usec
		frame += 1
	var events := sim.drain_events()
	check(events.any(func(event): return event.kind == "started" and event.random_seed == seed_value), "start event retains seed")
	check(events.any(func(event): return event.get("item_id") == "base.spell.wood_05" and event.kind in ["miss","damage","status_applied"]), "seeded spell produces a combat outcome")
	check(sim.state.time_usec == 15_000_000, "same simulated duration across frame schedules")
	return {"events": events, "rng": sim.t01.rng.state, "player": [p.hp,p.stamina,p.spirit,p.armor], "enemy": [e.hp,e.stamina,e.spirit,e.armor]}

func run()->void:
	check(registry.load_base_content(),"registry")
	check(MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag")).error.is_empty(),"catalog")
	var first := spell_outcomes(42, [500_000])
	var uneven: Array[int] = [10_000, 70_000, 420_000, 1_330_000]
	for speed: float in [1.0, .5, 2.0]:
		check(spell_outcomes(42, uneven, speed) == first, "same events, resources and RNG under uneven frames at speed " + str(speed))
	var stream_a:=BattleSimulation.new([actor("a")],[actor("b")],registry,[],[],false,42)
	var stream_b:=BattleSimulation.new([actor("c")],[actor("d")],registry,[],[],false,43)
	check(stream_a.t01.roll()!=stream_b.t01.roll(),"different seeds select different random streams")
	var game:=GameManager.new()
	game.use_saved_loadout=false
	root.add_child(game);game.set_process(false)
	check(game.startup_error.is_empty(),"real manager startup")
	var previous:=game.simulation.random_seed
	check(previous==game.simulation.t01.rng.seed,"production seed reaches rules")
	for result:String in ["defeat","retreat","victory"]:
		game.start_battle()
		var seed_state:=game.simulation.t01.rng.state
		game.toggle_pause();game.set_adjustment(true);game.set_adjustment(false);game.toggle_pause()
		game.set_speed(2.0);game.set_speed(1.0)
		check(game.simulation.random_seed==previous and game.simulation.t01.rng.state==seed_state,"pause adjustment speed retain stream")
		if result=="retreat":
			check(game.request_retreat(),"real retreat request")
			game.simulation.advance(3.0)
			check(game.simulation.state.is_finished(),"retreat reaches terminal state")
		else: game.simulation._finish(result,game.simulation.state.time_usec)
		game.restart()
		check(game.simulation.random_seed!=previous,"new seed after "+result)
		previous=game.simulation.random_seed
	game.free()
	var next:=GameManager.new()
	root.add_child(next);next.set_process(false)
	check(next.startup_error.is_empty() and next.simulation.random_seed!=previous,"recreated scene gets new seed")
	next.battle_seed_override=42;next.restart()
	check(next.simulation.random_seed==42,"explicit manager fixture seed")
	next.restart()
	check(next.simulation.random_seed==42,"fixture restart reproducible")
	next.free()
	print("BATTLE_SEED: %d checks, %d failures"%[checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
