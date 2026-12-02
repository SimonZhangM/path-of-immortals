extends "res://tests/single_task_tracking_tests.gd"
## Resume must not inherit transient gathering depletion from another timeline.
const Session = preload("res://scripts/entry/game_save_session.gd")
const OUT := "res://artifacts/save03-event-session-20261129/"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	DirAccess.make_dir_recursive_absolute(OUT)
	Session.index_path = OUT+"index.json"
	Session.Slots.auto_path = OUT+"auto.json"
	Session.clear_selection()
	save_path = "user://manual_save_02.json"
	var fixture := OS.get_environment("EVENT_SESSION_FIXTURE")
	var raw: Dictionary
	if not fixture.is_empty():
		raw = JSON.parse_string(FileAccess.get_file_as_string(fixture))
	else:
		var registry := ContentRegistry.new()
		check(registry.load_base_content(),"content loads")
		var created := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
		check(created.error.is_empty(),"fixture state valid")
		raw = created.state.snapshot()
		raw.map_location = {"map_id":"base.map.quyu.xiyuanyaopo","point_id":"base.map.quyu.xiyuanyaopo.point.n08"}
		raw.quests[MAIN].counts = {"talk":1,"visit":1,"kuaiye":0,"xilutai":0,"deliver":0}
		raw.quests[MAIN].story = QuestStory.initial()
		raw.quests[MAIN].story.done = ["wake","morning","slope","see_kuaiye"]
		raw.quest_tracking = {"ids":[MAIN],"shown":true}
	raw.save_info = {"save_kind":"manual"}
	check(Session.Files.write(save_path,raw)==OK,"isolated input written")
	var original_hash := FileAccess.get_sha256(save_path)
	var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/xiyuanyaopo.json"))
	var gathering: Array[Dictionary] = []
	for path: String in definition.event_files:
		var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		if event.type=="gathering":
			gathering.append(event)
			MapEventState.session_completed[event.id] = true
	MapEventState.session_encounters["test.previous_run"] = {"index":2}
	# Regular map reconstruction deliberately preserves the current run.
	var same_run := MapEventState.new(MapEventRegistry.new())
	check(same_run.completed.size()>=gathering.size(),"ordinary map travel preserves depletion")
	var router = load("res://scripts/map/map_session_start.gd").new()
	router._started = true
	router.inventory_save_path = save_path
	router.defer_map_music = true
	root.add_child(router)
	await router._start_with_loading(true)
	await settle()
	map = current_scene
	check(is_instance_valid(map) and map.get("event_state")!=null,"resume creates actual map")
	if map==null or map.get("event_state")==null: quit(1); return
	map.set_process(false)
	map.quest_story_controller.set_process(false)
	check(map.startup_error.is_empty(),"03 copy loads without error")
	for key: String in raw.quests[MAIN].counts:
		check(int(map.loadout.quests[MAIN].counts[key])==int(raw.quests[MAIN].counts[key]),"quest count preserved: "+key)
	check(map.quest_tracker_controller.markers.get_child_count()==4,"four incomplete herb targets visible after resume")
	check(map.quest_tracker_controller.markers.z_index==2 and map.player.z_index==3,"markers above background and below player")
	check(not map.event_state.encounters.has("test.previous_run"),"old encounter cache detached")
	check(same_run.completed.size()>=gathering.size(),"departing scene keeps its own record")
	for event: Dictionary in gathering:
		check(not map.event_state.completed.has(event.id),"fresh availability: "+event.id)
		for point: Node in map.content.get_node("Points").get_children():
			if point.point_id==event.point_id: check(point.get_node("Sign").visible,"sign restored: "+event.id)
		map.travel.current_node_id = event.point_id
		map.travel.map_position = map.travel.node_positions[event.point_id]
		map.travel.stop_at_current_node()
		map.player.position = map.travel.map_position
		check(map._start_registered_event(event.point_id,"click",true),"herb/mining popup opens: "+event.id)
		check(is_instance_valid(map.gathering_dialog) and map.gathering_dialog.visible,"popup visible: "+event.id)
		map._cancel_gathering()
	map.content.position = map.map_viewport.size*0.5-map.travel.node_positions[raw.map_location.point_id]*map.content.scale
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+"restored.jpg",0.9)
	check(FileAccess.get_sha256(save_path)==original_hash,"input snapshot unchanged")
	map.queue_free()
	await settle()
	print("SAVE EVENT SESSION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
