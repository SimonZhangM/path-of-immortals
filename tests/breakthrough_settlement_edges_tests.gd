extends "res://tests/breakthrough_audio_tests.gd"

const FIRST := "test.first_qi.guide"
const SECOND := "test.second.guide"

func set_due(sim: CultivationTraining, id: String, usec: int) -> void:
	sim.timeline.timers[id].cd = float(usec)
	sim.timeline.sync(id, 0)

func reload_work() -> MapLoadoutState:
	var fresh: MapLoadoutState = MapLoadoutStore.candidate_from_snapshot(state, baseline).state
	var error := MapLoadoutStore.load_into(fresh, path)
	check(error.is_empty(), "fresh model reads working file: " + error)
	return fresh

func check_deadline(with_payment: bool) -> void:
	var flow := seed_attempt(19950, 299500000, with_payment)
	state.growth.day_usec = 59999991
	var today := WorldCalendar.current_day(state.calendar)
	check(MapLoadoutStore.save(state, path).is_empty(), "write actual paused boundary save")
	check(MapLoadoutStore.load_into(state, path).is_empty(), "read paused save before resume")
	flow.set_paused(false)
	if with_payment: set_due(flow.training.simulation, FIRST, 500000)
	flow.advance(0.5)
	var stored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)).growth.breakthrough_attempt
	var expected := "succeeded" if with_payment else "failed"
	check(flow.phase == expected and flow.elapsed_usec() == 300000000, "terminal phase and deadline " + expected)
	check(stored.phase == expected and int(stored.elapsed_usec) == 300000000, "disk deadline " + str(stored.elapsed_usec))
	var loaded := reload_work()
	var panel := preload("res://scripts/map/map_breakthrough_session.gd").new()
	panel.set_speed(2.0)
	panel.bind_runtime(loaded,map.player_status,path)
	panel.set_speed(4.0)
	check(panel.phase==expected and panel.speed==2.0, "terminal result locks playback speed")
	check(WorldCalendar.current_day(loaded.calendar) == today + 1 and loaded.growth.day_usec == 2999991, "retain exact calendar remainder across fractional day boundary")
	if with_payment:
		check(stored.recent_gains == [{"at_usec":300000000.0, "amount":50.0}], "last valid microsecond pays before timeout")
	check(loaded.growth == state.growth, "terminal growth including nested integers survives a real round trip")
	var attempt: Dictionary = loaded.growth.breakthrough_attempt
	check(attempt.version is int and attempt.elapsed_usec is int and attempt.progress is int and attempt.result.target is int and attempt.result.progress is int and attempt.result.gains.hp is int and attempt.result.chance is float, "receipt preserves numeric types")
	if with_payment:
		check(attempt.recent_gains[0].at_usec is int and attempt.recent_gains[0].amount is int, "history keeps microseconds and cents integral")
		var repaired := loaded.snapshot()
		repaired.narrative.flags.erase(Run.FIRST_QI_FLAG)
		var xp: int = loaded.growth.experience
		check(loaded.restore(repaired).is_empty() and HomecomingQuest.rejoice_available(loaded) and loaded.growth.experience==xp, "the successful receipt restores the missing flag without new rewards")
	else:
		var invalid := loaded.growth.duplicate(true)
		invalid.breakthrough_attempt.recent_gains=[{"amount":19951,"at_usec":300000000}]
		check(not CultivationGrowth.valid(invalid),"timeout history cannot exceed pre-reset earnings")
	check_legacy_overrun(with_payment)

func write_fixture_file(file_path: String, raw: Dictionary) -> void:
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()

func check_legacy_overrun(with_payment: bool) -> void:
	var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var legacy := original.duplicate(true)
	var attempt: Dictionary = legacy.growth.breakthrough_attempt
	attempt.elapsed_usec=300000001
	if with_payment: attempt.recent_gains.back().at_usec=300000001
	# A visible checkpoint keeps its historical bytes. Its adopted state has the legal clock.
	write_fixture_file(Slots.quick_path(), legacy)
	var frozen := FileAccess.get_sha256(Slots.quick_path())
	var fresh: MapLoadoutState = MapLoadoutStore.candidate_from_snapshot(state, baseline).state
	check(MapLoadoutStore.load_into(fresh, Slots.quick_path()).is_empty() and FileAccess.get_sha256(Slots.quick_path())==frozen, "read legacy checkpoint without rotating its JSON")
	check(JSON.parse_string(JSON.stringify(fresh.growth.breakthrough_attempt))==original.growth.breakthrough_attempt, "recover original terminal receipt and gains")
	write_fixture_file(path, legacy)
	var hash_before := FileAccess.get_sha256(path)
	DirAccess.make_dir_absolute(path+".tmp")
	var before := fresh.snapshot()
	check(not MapLoadoutStore.load_into(fresh,path).is_empty() and fresh.snapshot()==before and FileAccess.get_sha256(path)==hash_before, "failed migration preserves original file and model")
	DirAccess.remove_absolute(path+".tmp")
	check(MapLoadoutStore.load_into(fresh,path).is_empty(), "same-path migration retry succeeds")
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(disk.growth==original.growth and FileAccess.get_sha256(path+".bak")==hash_before, "correct only legacy clock fields, retain previous bytes in backup")
	for damage in ["two_ticks","running","invalid_receipt","future_gain"]:
		var invalid := legacy.duplicate(true)
		var bad: Dictionary = invalid.growth.breakthrough_attempt
		match damage:
			"two_ticks": bad.elapsed_usec+=1
			"running": bad.phase="running"
			"invalid_receipt": bad.result.target=19999
			"future_gain": bad.recent_gains=[{"at_usec":300000002,"amount":1}]
		write_fixture_file(path,invalid)
		hash_before=FileAccess.get_sha256(path)
		before=fresh.snapshot()
		check(not MapLoadoutStore.load_into(fresh,path).is_empty() and fresh.snapshot()==before and FileAccess.get_sha256(path)==hash_before,"still reject "+damage)

func check_order(second_due: int, near_target: bool) -> void:
	var flow := seed_attempt(19950 if near_target else 0, 0, true)
	var snapshot := state.snapshot()
	snapshot.owned_units[SECOND] = GUIDE
	snapshot.placements.append({"instance_id":SECOND, "item_id":GUIDE, "cell":[1,0]})
	check(state.restore(snapshot).is_empty(), "two real guide stones on the board")
	flow.set_paused(false)
	var sim: CultivationTraining = flow.training.simulation
	set_due(sim, FIRST, 5600000)
	set_due(sim, SECOND, second_due)
	flow.advance(6)
	if near_target:
		check(flow.phase == "succeeded" and flow.elapsed_usec() == 5600000, "finish at first sufficient action")
		check(state.growth.resources.stamina == 7800 and state.growth.day_usec == 33600000, "charge first action in full and stop the calendar there")
		check(sim.state.item_runtime[FIRST].activation_count == 1 and sim.state.item_runtime[SECOND].activation_count == 0, "stop before next action, including tied time")
		var terminal := FileAccess.get_sha256(path)
		flow.advance(10)
		var loaded := reload_work()
		check(FileAccess.get_sha256(path) == terminal and loaded.growth.resources.stamina == 7800 and loaded.growth.breakthrough_attempt.elapsed_usec == 5600000, "terminal reload and further advance cannot charge again")
	else:
		var expected := [{"at_usec":5600000, "amount":400}] if second_due == 5600000 else [{"at_usec":5600000, "amount":200}, {"at_usec":second_due, "amount":200}]
		check(state.growth.breakthrough_attempt.recent_gains == expected, "history merges only equal timestamps")
		sim.timeline.set_all(sim.state.teams[0][0], false)
		flow.advance(9.5)
		check(flow.recent_gain() == 400, "both actions still within ten seconds")
		flow.advance(0.1)
		flow.set_paused(true)
		check(flow.recent_gain() == (0 if second_due == 5600000 else 200), "ten-second cutoff excludes its left endpoint")
		flow.set_paused(false)
		flow.advance(0.2)
		flow.set_paused(true)
		check(reload_work().growth.breakthrough_attempt.recent_gains.is_empty(), "expired history stays empty on disk")

func run() -> void:
	if not await prepare_audio_fixture("res://artifacts/breakthrough-settlement-edges"): quit(1); return
	var mortal := baseline.duplicate(true)
	mortal.narrative.flags[Run.FIRST_QI_FLAG]=true
	check(state.restore(mortal).is_empty() and preload("res://scripts/map/map_breakthrough_access.gd").can_open(state),"a stray promotion flag cannot block an eligible mortal")
	var bad := state.snapshot()
	var before := state.snapshot()
	bad.growth.breakthrough_attempt={"version":2,"id":"base.breakthrough.first_qi","phase":"paused","progress":20000,"elapsed_usec":0}
	check(not state.restore(bad).is_empty() and state.snapshot()==before,"an unfinished v2 attempt cannot start full")
	bad.growth.breakthrough_attempt.progress=1
	bad.growth.breakthrough_attempt.recent_gains=[{"at_usec":0,"amount":19000}]
	check(not state.restore(bad).is_empty() and state.snapshot()==before,"reject impossible recent earnings atomically")
	check_deadline(false)
	check_deadline(true)
	for second_due: int in [5800000, 5600000]:
		check_order(second_due, true)
		check_order(second_due, false)
	map.deactivate_location()
	map.free()
	print("Breakthrough settlement edges: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
