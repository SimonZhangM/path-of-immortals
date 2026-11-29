extends "res://tests/world_map_discovery_tests.gd"
const ROAD := "base.map.quyu.qinglanshandao"
const PEAK := "base.map.quyu.diecuifeng"
const ENEMIES := {4:"qingfenglingtang",7:"lanlinglingsun",8:"qingfenglingtang",9:"lanlinglingsun",12:"lanlinglingsun",17:"lanlinglingsun",18:"yanbilingyuan_shouxue",28:"qingfenglingtang",29:"qingfenglingtang"}

func place(map: Control, n: int) -> void:
	var point := ROAD+".point.n%02d" % n
	map.travel.stop_at_current_node()
	map.travel.current_node_id = point
	map.travel.map_position = map.travel.node_positions[point]
	map.travel.paused = false
	map.loadout.set_map_location(ROAD, point)
	map._visit_exploration(point)
	map.player.present(map.travel)

func capture(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await settle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output+"/"+label+".png")==OK,"capture "+label)

func run() -> void:
	create_timer(55).timeout.connect(func():quit(2))
	output = "res://artifacts/qinglanshandao-20261117/run-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/session.json"
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	var map := await boot("qinglanshandao")
	current_scene = map
	check(map.startup_error.is_empty(),"startup: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	check(map.travel.node_positions.size()==33,"33 marked nodes")
	check(map.content.get_node("Routes").get_child_count()==33,"33 route segments")
	check(map.event_registry.events.size()==15,"9 encounters, 3 chests, rest, herb and mine")
	var seen := {ROAD+".point.n01":true}
	var pending: Array = seen.keys()
	while not pending.is_empty():
		var point: String = pending.pop_back()
		for edge: Dictionary in map.travel.adjacency[point]:
			if not seen.has(edge.to): seen[edge.to]=true; pending.append(edge.to)
	check(seen.size()==33,"all routes connected")
	var endpoints := true
	for route: MapRoute in map.content.get_node("Routes").get_children():
		endpoints = endpoints and route.curve.get_point_position(0).is_equal_approx(route.get_node(route.start_point).position)
		endpoints = endpoints and route.curve.get_point_position(route.curve.point_count-1).is_equal_approx(route.get_node(route.end_point).position)
	check(endpoints,"curves attach to exact endpoints")
	check(not map.content.get_node("Points/N24").visible,"far herb initially undiscovered")
	check(map.status_header.map_title.visible,"dedicated plaque is visible")
	for point: MapRoutePoint in map.content.get_node("Points").get_children(): point.present_exploration(true,true)
	for route: MapRoute in map.content.get_node("Routes").get_children(): route.present_exploration(true,false,false,72)
	map.zoom_factor = 1.0
	map._fit_map()
	await capture("route-overview")
	for n: int in ENEMIES:
		place(map,n)
		check(map._try_start_event(map.travel.current_node_id,"arrival",true),"encounter opens %d" % n)
		var event: Dictionary = map.event_state.active_event()
		check(event.enemy_id=="base.enemy."+ENEMIES[n] and event.respawn_days==20,"species and cooldown %d" % n)
		check(map.loadout.registry.enemy_battle_error(event.enemy_id).is_empty(),"enemy ready %d" % n)
		check(map.encounter_dialog.location_illustration.texture!=null and map.encounter_dialog.location_illustration.texture.resource_path==event.presentation.illustration and not map.encounter_dialog.fight_button.disabled,"confirmed location art is shown")
		if n==18: await capture("guard-encounter")
		map._retreat_encounter()
	for n: int in [5,13,31]:
		place(map,n)
		check(map._try_start_event(map.travel.current_node_id,"arrival",true),"chest observation")
		check(map.chest_observation_dialog.location_illustration.texture!=null,"dedicated chest scene")
		map._open_chest()
		var items: Array = MapChestRewards.items(map.loadout,map.event_state.active_event())
		check(items.size()==2 and items.all(func(id):return map.loadout.records[id].quality=="凡品"),"two ordinary quality rewards")
		map._cancel_chest()
	place(map,16)
	check(map._try_start_event(map.travel.current_node_id,"arrival",true,true),"rest opens")
	check(map.event_state.active_event().recovery_percent==30 and map.rest_dialog.illustration.texture!=null,"existing outdoor rest rule and dedicated art")
	map._cancel_rest()
	for n: int in [24,30]:
		place(map,n)
		check(map._try_start_event(map.travel.current_node_id,"arrival",true),"gathering opens")
		var event: Dictionary = map.event_state.active_event().duplicate(true)
		var expected := "base.material.kuaiye" if n==24 else "base.material.jianshi"
		check(event.item_id==expected and map.gathering_dialog.location_illustration.texture!=null,"correct gathering record and dedicated scene")
		if n==30: await capture("stone-mine")
		map._cancel_gathering()
		var method := "base.gathering.quick" if n==24 else "base.gathering.mining_shallow"
		var rng := RandomNumberGenerator.new()
		rng.seed=17
		check(MapGatheringRewards.prepare(map.loadout,event,method,save_path,rng).is_empty(),"prepare real gathering reward")
		check(MapGatheringRewards.claim(map.loadout,event,save_path).is_empty(),"claim real gathering reward")
		check(map.loadout.carried_owned().values().has(expected),"gathered material owned")
	place(map,19)
	check(map._save_loadout().is_empty(),"save location")
	map.queue_free()
	await settle()
	map = await boot("qinglanshandao")
	current_scene=map
	check(map.travel.current_node_id==ROAD+".point.n19","reload saved node")
	map.set_world_map_open(true)
	await settle()
	var view: Control = map.world_map
	check(view.player_world_position==Vector2(2748,1628),"reserved world coordinate used")
	view.present(PEAK,{})
	check(not view.landmark_markers["base.world_location.qinglanshandao"].visible,"unvisited road hidden")
	view.present(ROAD,map.loadout.map_visited)
	check(view.landmark_markers["base.world_location.qinglanshandao"].visible,"road visible when current")
	await capture("world-map")
	map.set_world_map_open(false)
	place(map,1)
	check(map._try_open_exit(ROAD+".point.n01"),"return to peak opens")
	map.exit_dialog.confirm_button.pressed.emit()
	while is_instance_valid(map): await process_frame
	while root.get_node("MapPresentation").transitioning: await process_frame
	map=current_scene
	check(map.definition.id==PEAK and map.travel.current_node_id==PEAK+".point.n32","arrive peak east exit")
	check(map._try_open_exit(PEAK+".point.n32"),"peak east enters road")
	map.exit_dialog.confirm_button.pressed.emit()
	while is_instance_valid(map): await process_frame
	while root.get_node("MapPresentation").transitioning: await process_frame
	map=current_scene
	check(map.definition.id==ROAD and map.travel.current_node_id==ROAD+".point.n01","arrive road west entry")
	place(map,18)
	check(map._try_start_event(map.travel.current_node_id,"click",true),"open guard for live battle entry")
	map.encounter_dialog.select_action(1)
	map.encounter_dialog.fight_button.pressed.emit()
	while current_scene==map or root.get_node("MapPresentation").transitioning: await process_frame
	var battle := current_scene
	var game: GameManager = battle.get_node("GameManager")
	game.set_process(false)
	check(game.startup_error.is_empty() and game.enemy_id=="base.enemy.yanbilingyuan_shouxue","actual guard battle loads")
	check(battle.get_node("MainUI").game_audio.music.stream.data==(load("res://assets/battle2.mp3") as AudioStreamMP3).data,"battle2 music")
	check(battle.get_node("MainUI")._backdrop.texture.resource_path=="res://assets/battle-qinglanshandao-yanbilingyuan.webp","guard battlefield")
	await capture("guard-battle")
	game.simulation._finish("retreat",game.simulation.state.time_usec)
	game._process(0)
	var result: String = await battle.get_node("MapBattleReturn").return_to_map()
	check(result.is_empty(),"return from battle")
	await settle()
	map=current_scene
	check(map.definition.id==ROAD,"battle returns to new map")
	map.queue_free()
	await settle()
	root.get_node("MapPresentation").music.stop()
	print("QINGLANSHANDAO: %d checks, %d failures; output=%s" % [checks,failures,output])
	quit(1 if failures else 0)
