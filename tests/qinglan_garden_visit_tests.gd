extends "res://tests/qingheyuan_tests.gd"
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const SECT := "base.map.quyu.qinglanzong"
const BANK := SECT + ".point.n26"
const GARDEN := SECT + ".point.n27"

func finish_story(map: Control) -> void:
	for i in 30:
		if Departure.story(map.loadout).active.is_empty(): return
		map._advance_dialogue()
	check(false, "dialogue failed to finish")

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglan-garden-20261124"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)
	var map := await boot("qinglanzong", BANK)
	current_scene = map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	var raw: Dictionary = map.loadout.snapshot()
	var saved := Departure.initial()
	saved.accepted_location = Departure.data.accepted_location
	saved.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed","registration"]
	saved.token_received = true
	raw.quests[Departure.ID] = saved
	check(map.loadout.restore(raw).is_empty(), "accepted prologue fixture restores")
	check(Departure.arrival(map.loadout,SECT,BANK).is_empty() and not Departure.point_allowed(map.loadout,SECT,GARDEN),"registration alone cannot trigger the garden")
	var interrupted := saved.duplicate(true)
	interrupted.merge({"dialogue_revision":4,"active":"garden_visit","line":3,"location":Departure.data.locations.garden_visit.duplicate()},true)
	var held := Departure.normalized(interrupted)
	check(Departure.valid(held) and held.active.is_empty() and held.deferred_garden.line==3,"hold a legacy garden cursor until settlement")
	for bad in [{}, {"scene":false,"line":1}, {"scene":"garden_visit","line":-1}, {"scene":"garden_visit","line":"2"}, {"scene":"garden_visit","line":Departure.data.scenes.garden_visit.lines.size()}]:
		held.deferred_garden = bad
		check(not Departure.valid(held),"invalid deferred garden cursor rejected")
	saved.done.append("residence")
	check(map.loadout.restore(raw).is_empty(), "settled fixture restores")
	place(map, BANK)
	check(map.travel.blocked_routes.has(Departure.data.garden_route_id), "cannot cross before the senior offers help")
	check(map.travel.shortest_path(BANK, GARDEN).is_empty(), "route gate applies to pathfinding")
	var growth_before: Dictionary = map.loadout.growth.duplicate(true)
	check(map.qinglan_departure_controller.try_arrival(BANK), "first arrival starts observation")
	check(Departure.story(map.loadout).active == "garden_visit", "correct first scene")
	for i in 3: map._advance_dialogue()
	await capture("01-senior-offer")
	# Reload midway; a one-shot encounter must retain the line and gate.
	map.deactivate_location()
	map.queue_free()
	await settle()
	map = await boot("qinglanzong")
	current_scene = map
	map.activate_location()
	await settle()
	check(Departure.story(map.loadout).active == "garden_visit" and Departure.story(map.loadout).line == 3, "offer resumes after reload")
	finish_story(map)
	check(not map.travel.blocked_routes.has(Departure.data.garden_route_id), "help opens the local crossing")
	check(map.travel.destination_id == GARDEN and map.travel.mode != "idle", "grab-tight line starts journey to garden")
	map.travel.advance(20.0)
	await settle()
	check(map.travel.current_node_id == GARDEN and Departure.story(map.loadout).active == "garden_landing", "arrival produces landing dialogue")
	finish_story(map)
	check(map.event_state.phase == "location_view", "first garden view opens automatically after landing dialogue")
	check(Departure.story(map.loadout).visited_peaks==["baicaofeng"], "escorted tour recorded after settlement")
	map._close_location_view()
	check(not map._try_start_event(GARDEN,"arrival",true), "passing the visited garden never auto-opens again")
	check(map._try_start_event(GARDEN,"click",true), "garden still opens on deliberate click")
	map._close_location_view()
	check(map.travel.request_destination(BANK), "return route remains available")
	var previous: Dictionary = map.loadout.snapshot()
	var before_cross := FileAccess.get_sha256(save_path)
	map.inventory_save_path = output+"/missing/crossing.json"
	map.travel.advance(20.0)
	await settle()
	check(FileAccess.get_sha256(save_path)==before_cross and map.loadout.map_location==previous.map_location and Departure.story(map.loadout).active.is_empty(), "failed crossing keeps far-bank save")
	check(map.qinglan_departure_controller.retry_begin=="garden_return","crossing can retry from the dialogue")
	map.inventory_save_path = save_path
	map._advance_dialogue()
	check(map.loadout.map_location.point_id==BANK and Departure.story(map.loadout).line==0, "retry commits near bank and first line together")
	check(map.travel.current_node_id == BANK and Departure.story(map.loadout).active == "garden_return", "return arrival triggers thanks")
	map._advance_dialogue()
	await capture("02-return-thanks")
	for i in Departure.data.scenes.garden_return.lines.size():
		if Departure.story(map.loadout).line>=Departure.data.scenes.garden_return.lines.size()-1: break
		map._advance_dialogue()
	var blocker := FileAccess.open(output+"/blocked",FileAccess.WRITE)
	blocker.store_string("save failure fixture")
	blocker.close()
	map.inventory_save_path = output+"/blocked/child.json"
	map._advance_dialogue()
	check("garden_return" not in Departure.story(map.loadout).done and not map.travel.blocked_routes.has(Departure.data.garden_route_id), "failed thanks save never publishes route closure")
	map.inventory_save_path = save_path
	finish_story(map)
	check(map.loadout.growth == growth_before, "escort grants no cultivation or flight ability")
	check(Departure.valid(Departure.story(map.loadout)), "completed optional scenes validate")
	check(not map.qinglan_departure_controller.try_arrival(BANK, true), "thanks does not repeat")
	check(not map.travel.request_destination(GARDEN), "completed round trip blocks another crossing")
	check(map.travel.shortest_path(BANK,GARDEN).is_empty(), "closed crossing cannot be used in navigation")
	for route: MapRoute in map.content.get_node("Routes").get_children():
		if route.route_id==Departure.data.garden_route_id: check(not route.visible,"R28 fully hidden without endpoint dashes")
	for point: MapRoutePoint in map.content.get_node("Points").get_children():
		if point.point_id==GARDEN: check(point.visible,"garden node remains visible")
	await capture("03-returned-route-hidden")
	check(Departure.display_entry(map.loadout, {}).stage_id == "settled", "one visit does not complete the seven peak tour")
	map.deactivate_location()
	map.queue_free()
	await settle()
	map = await boot("qinglanzong")
	current_scene = map
	map.activate_location()
	check(map.travel.blocked_routes.has(Departure.data.garden_route_id) and not map.qinglan_departure_controller.try_arrival(BANK,true), "reload retains closure and never repeats escort")
	var legacy: Dictionary = map.loadout.snapshot()
	legacy.quests[Departure.ID].dialogue_revision = 4
	legacy.quests[Departure.ID].erase("visited_peaks")
	legacy.map_location = {"map_id":SECT,"point_id":GARDEN}
	check(map.loadout.restore(legacy).is_empty() and Departure.story(map.loadout).visited_peaks==["baicaofeng"],"legacy completed trip preserves garden credit without softlock")
	place(map,GARDEN)
	check(map.travel.request_destination(BANK),"legacy save on far bank can return safely")
	map.travel.advance(20.0)
	await settle()
	check(map.travel.current_node_id==BANK and map.travel.blocked_routes.has(Departure.data.garden_route_id),"legacy escape recloses crossing on near bank")
	check(Departure.display_entry(map.loadout,{}).objectives[-1].current==1,"seven-peak objective starts with escorted garden credited")
	for peak: Dictionary in Departure.data.exploration.peaks:
		if peak.id=="baicaofeng": continue
		place(map,peak.point_id)
		check(map._try_start_event(peak.point_id,"arrival",true),"remaining peak opens "+peak.id)
		map._close_location_view()
	check(Departure.all_peaks_visited(map.loadout) and Departure.display_entry(map.loadout,{}).stage_id=="homeward","all seven can complete while garden crossing stays closed")
	print("QINGLAN GARDEN: %d checks; %d failures" % [checks, failures])
	map.deactivate_location()
	map.queue_free()
	quit(1 if failures else 0)
