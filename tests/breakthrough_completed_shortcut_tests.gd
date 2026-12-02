extends "res://tests/breakthrough_shortcut_tests.gd"

func run() -> void:
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0,true)
	var map=load("res://scenes/maps/baishacun.tscn").instantiate()
	map.inventory_save_path=""
	map.defer_map_music=true; map.defer_location_save=true; map.defer_optional_views=true
	root.add_child(map)
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(),"actual map starts")
	var state: MapLoadoutState=map.loadout
	var fixture: Dictionary=state.snapshot()
	fixture.growth=CultivationGrowth.initial(1)
	fixture.narrative.flags[Run.FIRST_QI_FLAG]=true
	for test_save in [false,true]:
		fixture.is_test_save=test_save
		check(state.restore(fixture).is_empty(),"restore completed fixture")
		check(not Access.can_open(state) and not state.map_shortcut_available("map_breakthrough"),"completed access is hidden for normal/test saves")
		check(not map.shortcut_bar.buttons[ID].visible,"completed shortcut is removed from actual rail")
		map.set_breakthrough_open(true)
		check(not map.is_breakthrough_open(),"completed shortcut cannot reopen through common command")
		var copy := MapLoadoutStore.candidate(state)
		check(copy.error.is_empty() and not Access.can_open(copy.state),"snapshot restoration retains completed gate")
	fixture.growth.breakthrough_attempt={"version":2,"id":Access.rule.id,"phase":"succeeded","progress":20000,"elapsed_usec":3000000,"recent_gains":[]}
	check(state.restore(fixture).is_empty(),"restore unconfirmed successful result")
	check(not Access.can_open(state) and not map.shortcut_bar.buttons[ID].visible,"completed realm hides shortcut even while success receipt is retained")
	check(state.growth.breakthrough_attempt.phase=="succeeded","hiding shortcut preserves successful result receipt")
	map.set_breakthrough_open(true)
	check(not map.is_breakthrough_open(),"retained success cannot reopen through common command")
	key()
	await settle()
	check(not map.is_breakthrough_open(),"retained success cannot reopen through T shortcut")
	var restored := MapLoadoutStore.candidate(state)
	check(restored.error.is_empty() and not restored.state.map_shortcut_available("map_breakthrough"),"retained-success snapshot stays hidden after reload")
	state.growth.erase("breakthrough_attempt"); state.changed.emit()
	check(not Access.can_open(state) and not map.shortcut_bar.buttons[ID].visible,"clearing confirmed result immediately hides icon")
	fixture.growth=CultivationGrowth.initial(0)
	fixture.narrative.flags.erase(Run.FIRST_QI_FLAG)
	check(state.restore(fixture).is_empty() and Access.can_open(state),"unfinished mortal test preview remains available")
	for phase in ["running","paused","failed"]:
		state.is_test_save=false
		state.growth.breakthrough_attempt={"phase":phase}
		check(Access.can_open(state),"unfinished attempt remains reachable: "+phase)
	state.growth.erase("breakthrough_attempt")
	state.growth.realm=1
	check(not Access.can_open(state),"legacy qi save without story flag also hides entry")
	var fixture_path := OS.get_environment("COMPLETED_BREAKTHROUGH_SAVE_FIXTURE")
	if not fixture_path.is_empty():
		var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(fixture_path))
		check(state.restore(saved).is_empty(),"isolated copy of current save restores")
		var receipt: Dictionary=state.growth.get("breakthrough_attempt",{}).duplicate(true)
		check(int(state.growth.realm)>0 and receipt.get("phase","")=="succeeded","current save reproduces completed realm with retained result")
		check(not Access.can_open(state) and not map.shortcut_bar.buttons[ID].visible,"current save no longer shows breakthrough icon")
		check(state.growth.breakthrough_attempt==receipt,"current save result receipt is unchanged")
	map.deactivate_location(); map.free()
	print("COMPLETED BREAKTHROUGH SHORTCUT: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
