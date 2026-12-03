extends "res://tests/achievement_tests.gd"

func run() -> void:
	root.get_node("SavePlaytime").set_process(false)
	var path := "user://recovery-cadence-%d.json" % Time.get_ticks_usec()
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = path
	map.defer_optional_views = true
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	map.set_process(false)
	for frame in 3: await process_frame
	check(map.startup_error.is_empty() and map.can_recover_achievements(), "free map is eligible")
	state = map.loadout
	state.achievements.counters.kills = 200
	check(A.claim(state,"base.achievement.vitality.1").is_empty(), "activate HP recovery")
	map.player_status.achievements = state.achievements
	map.player_status.apply_growth(state.growth)
	for key: String in map.player_status.maxima:
		state.growth.resources[key] = CultivationGrowth.cents(map.player_status.maxima[key])
	map.player_status.apply_growth(state.growth)
	var full: Dictionary = state.growth.resources.duplicate()
	check(MapLoadoutStore.save(state,path).is_empty(), "commit full resources")
	var controller = map.achievement_controller
	controller._clock_seconds = 0.0
	var hash_before := FileAccess.get_sha256(path)
	var save_seconds: Array[int] = []
	for second in range(1,61):
		MapLoadoutStore.SaveMetadata.base_ms += 1000
		controller.advance(map,0.5)
		controller.advance(map,0.5)
		var latest := FileAccess.get_sha256(path)
		if latest != hash_before: save_seconds.append(second)
		hash_before = latest
	check(save_seconds == [30,60], "full minute saves only at playtime boundaries: "+str(save_seconds))
	check(state.growth.resources==full and state.achievements.counters.playtime_ms>=60000, "idle resources and playtime correct")

	state.growth.resources.hp -= 1
	controller.advance(map,0.5)
	controller.advance(map,0.5)
	check(state.growth.resources==full and FileAccess.get_sha256(path)!=hash_before, "heals last cent and persists immediately")
	hash_before = FileAccess.get_sha256(path)
	controller.advance(map,0.5)
	controller.advance(map,0.5)
	check(FileAccess.get_sha256(path)==hash_before, "full HP stops extra saves immediately")
	state.achievements.recovery_fraction.hp = 123
	check(MapLoadoutStore.save(state,path).is_empty(), "persist the stale fraction before the next recovery tick")
	controller.advance(map,0.5)
	controller.advance(map,0.5)
	var capped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(state.growth.resources==full and state.achievements.recovery_fraction.hp==0 and capped.achievements.recovery_fraction.hp==0, "full HP clears and persists a previously earned fraction")

	var scaled := int(full.hp)*int(A.bonuses(state.achievements).hp_regen_bp)+123
	state.growth.resources.hp -= 3 * ceili(scaled/10000.0)
	state.achievements.recovery_fraction.hp = 123
	controller.advance(map,0.25)
	check(MapLoadoutStore.save(state,path).is_empty(), "save partial eligible second")
	check(MapLoadoutStore.load_into(state,path).is_empty() and state.achievements.recovery_usec==250000 and state.achievements.recovery_fraction.hp==123, "reload both time and healing fractions")
	var hp_before := int(state.growth.resources.hp)
	controller.advance(map,0.5)
	check(state.growth.resources.hp==hp_before, "partial second does not heal early")
	controller.advance(map,0.25)
	check(state.growth.resources.hp==hp_before+scaled/10000 and state.achievements.recovery_fraction.hp==scaled%10000, "reloaded fractions give exact recovery")
	var persisted := state.snapshot()
	map.inventory_save_path = path.path_join("unwritable.json")
	controller.advance(map,0.5)
	controller.advance(map,0.5)
	check(not controller.last_error.is_empty() and state.snapshot()==persisted, "failed write preserves resource and fraction")
	map.inventory_save_path = path
	controller.advance(map,0.25)
	check(state.growth.resources==persisted.growth.resources, "failed second is not replayed")
	MapLoadoutStore.SaveMetadata.stop()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(saved.save_info.playtime_ms>=60000 and int(saved.growth.resources.hp)==int(state.growth.resources.hp) and int(saved.achievements.recovery_fraction.hp)==int(state.achievements.recovery_fraction.hp), "exit metadata flush keeps recovery and playtime")
	map.deactivate_location()
	map.queue_free()
	for frame in 3: await process_frame
	print("MAP RECOVERY SAVE CADENCE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
