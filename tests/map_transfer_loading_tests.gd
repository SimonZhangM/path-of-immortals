extends "res://tests/single_task_tracking_tests.gd"
const Session = preload("res://scripts/entry/game_save_session.gd")
const OUT := "res://artifacts/map-transfer-loading-20261129/"
const TOWN := "base.map.quyu.qingshizhen"
const SLOPE := "base.map.quyu.xiyuanyaopo"
var metrics: Array = []
var measuring := false
var last_frame := 0
var max_gap_ms := 0.0
var frames := 0
var preview_draws := 0
var first_appearance := ""
var extra_sheets := {}
var other_sheets := {}

func _watch_startup(node: Node) -> void:
	if node.has_signal("startup_progress"):
		node.startup_progress.connect(_observe_appearance.bind(node))

func _observe_appearance(progress: float, scene: Node) -> void:
	if progress >= 0.42 and progress < 0.75:
		for path: String in other_sheets:
			if ResourceLoader.has_cached(path): extra_sheets[path] = true
		if scene.player != null and first_appearance.is_empty():
			first_appearance = scene.player.presentation_gender


func sample_frame() -> void:
	if not measuring: return
	var now := Time.get_ticks_usec()
	max_gap_ms = maxf(max_gap_ms,(now-last_frame)/1000.0)
	last_frame = now
	frames += 1

func place(point: String) -> void:
	map.travel.current_node_id = point
	map.travel.map_position = map.travel.node_positions[point]
	map.travel.stop_at_current_node()
	map.travel.paused = false
	map.player.present(map.travel)
	map.loadout.set_map_location(map.definition.id,point)
	map._visit_exploration(point)
	check(map._save_loadout().is_empty(),"save test location")

func request_close_during_transfer() -> void:
	var guard = root.get_node("SavePlaytime").close_guard
	guard.handle_close_request()
	guard.handle_close_request()
	check(not guard.is_confirm_open(),"defer repeated window close until transfer settles")

func cancel_deferred_close() -> void:
	await settle()
	var guard = root.get_node("SavePlaytime").close_guard
	check(guard.is_confirm_open() and current_scene == map and not map.can_process(),"one confirmation on the surviving map")
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key,true)
	key.pressed = false
	root.push_input(key,true)
	await settle()
	check(not guard.is_confirm_open() and map.can_process() and not map.is_system_menu_open(),"Escape only cancels window close")

func transfer(point: String, target: String, label: String) -> void:
	place(point)
	var before_day := WorldCalendar.current_day(map.loadout.calendar)
	var partial_day: int=map.loadout.growth.day_usec
	check(map._try_open_exit(point),"open exit: "+label)
	check(WorldCalendar.current_day(map.loadout.calendar)==before_day,"opening exit does not consume a day: "+label)
	var draws_before := preview_draws
	var old := map
	var presentation := root.get_node("MapPresentation")
	frames = 0
	max_gap_ms = 0
	last_frame = Time.get_ticks_usec()
	var started := last_frame
	measuring = true
	map._confirm_exit()
	if label == "town-to-slope-first": request_close_during_transfer()
	await process_frame
	await process_frame
	check(presentation.transitioning and not old.exit_dialog.visible,"immediate outgoing feedback: "+label)
	check(old.process_mode==Node.PROCESS_MODE_DISABLED,"source input blocked: "+label)
	var feedback_ms := (Time.get_ticks_usec()-started)/1000.0
	while is_instance_valid(old): await process_frame
	measuring = false
	map = current_scene
	if label == "town-to-slope-first": await cancel_deferred_close()
	check(map.definition.id==target and map.startup_error.is_empty(),"destination loaded: "+label)
	check(map.staged_startup and map.defer_optional_views,"shared staged/lazy startup: "+label)
	check(map.gathering_dialog==null and map.inventory_screen==null and map.technique_screen==null,"optional views remain lazy: "+label)
	check(not presentation.transitioning and not presentation._cover.visible,"cover and input released: "+label)
	check(map._location_active and map.can_process(),"destination playable: "+label)
	check(WorldCalendar.current_day(map.loadout.calendar)==before_day+1,"successful transfer consumes exactly one day: "+label)
	check(WorldCalendar.current_day(map.player_status.calendar_record)==before_day+1,"HUD arrival date updated: "+label)
	check(int(map.loadout.growth.day_usec)==partial_day,"travel preserves partial cultivation time: "+label)
	for path: String in [save_path,Session.Slots.quick_path()]:
		var saved: Dictionary=Session.Files.read(path)
		check(WorldCalendar.current_day(saved.calendar)==before_day+1 and saved.map_location.map_id==target,"date and destination persisted together: "+label)
	metrics.append({"route":label,"feedback_ms":feedback_ms,"total_ms":(Time.get_ticks_usec()-started)/1000.0,
		"max_frame_gap_ms":max_gap_ms,"frames":frames,"stages":map.startup_timings.duplicate(true)})
	await settle()
	if DisplayServer.get_name() != "headless":
		var files = preload("res://scripts/entry/save_preview_files.gd")
		var quick_image: String = files.find(Session.Slots.quick_path())
		var auto_image: String = files.find(Session.Slots.auto_path)
		check(preview_draws == draws_before + 1, "one arrival draw for both slots")
		check(not quick_image.is_empty() and not auto_image.is_empty() and quick_image != auto_image
				and FileAccess.get_sha256(quick_image) == FileAccess.get_sha256(auto_image), "separate previews share the same pixels")

func _start_town(raw: Dictionary) -> void:
	raw.map_location = {"map_id":TOWN,"point_id":TOWN+".point.n04"}
	raw.quests[MAIN].counts = {"talk":1,"visit":1,"kuaiye":0,"xilutai":0,"deliver":0}
	raw.quests[MAIN].story = QuestStory.initial()
	raw.quests[MAIN].story.done = ["wake","morning","slope","see_kuaiye","see_xilutai"]
	raw.growth.day_usec = 123456
	check(Session.Files.write(save_path,raw)==OK,"isolated fixture saved")
	map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = save_path
	map.staged_startup = true
	map.defer_optional_views = true
	map.defer_map_music = true
	root.add_child(map)
	await map.initialize_staged()
	check(map.startup_error.is_empty(),"source map ready")
	current_scene = map
	await settle()
	check(int(map.loadout.growth.day_usec) == 123456, "nonzero cultivation remainder loads")

func _check_base_round_trip() -> void:
	# Also exercise the plain loadout initializer, without a creation record or a harvest.
	map.deactivate_location()
	map.queue_free()
	await settle()
	MapLoadoutStore.SaveMetadata.stop()
	MapEventState.begin_session()
	# Creating a loadout registers its items. Do not reuse the creation fixture's registry.
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "load independent base registry")
	var prepared := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(prepared.error.is_empty(), "create base loadout: " + prepared.error)
	check(MapLoadoutStore.load_into(prepared.state, "").is_empty(), "initialize base growth")
	await _start_town(prepared.state.snapshot())
	place(TOWN+".point.n04")
	var initial_day := WorldCalendar.current_day(map.loadout.calendar)
	var resources: Dictionary = map.player_status.resources.duplicate()
	check(map._try_open_exit(map.travel.current_node_id), "open cancellable exit")
	map._cancel_exit()
	check(WorldCalendar.current_day(map.loadout.calendar) == initial_day, "cancel costs no day")
	await transfer(TOWN+".point.n04", SLOPE, "base-town-to-slope")
	await transfer(SLOPE+".point.n01", TOWN, "base-slope-to-town")
	check(WorldCalendar.current_day(map.loadout.calendar) == initial_day + 2, "round trip costs two days")
	check(map.player_status.resources == resources, "travel does not grant rest recovery")

func run() -> void:
	create_timer(100).timeout.connect(func(): quit(2))
	# Check before opening either scene. Loading the shaders here would mask cold worker reads.
	for fragment in ["river_surface", "river_bend", "mountain_mist", "qingshizhen_falls", "qingshizhen/street_wind"]:
		check(ResourceLoader.has_cached("res://scripts/map/%s.gdshaderinc" % fragment), "shared shader include ready: " + fragment)
	for region in ["qingshizhen", "xiyuanyaopo"]:
		check(not ResourceLoader.has_cached("res://scenes/maps/%s.tscn" % region), "map still loads on demand: " + region)
	DirAccess.make_dir_recursive_absolute(OUT)
	root.get_node("SavePreviewCapture").child_entered_tree.connect(func(child: Node):
		if child is SubViewport: preview_draws += 1)
	root.size = Vector2i(1920,1080)
	root.content_scale_size = Vector2i.ZERO
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	root.get_node("GameSettings").set_application_focus(true)
	# Keep playback running while making the isolated test effectively silent.
	root.get_node("GameSettings")._base_gain.volume_master = 0.000001
	root.get_node("GameSettings").apply_values({"volume_master":1.0})
	Session.index_path = OUT+"index.json"
	Session.Slots.auto_path = OUT+"auto.json"
	Session.clear_selection()
	save_path = Session.Slots.working_path()
	MapEventState.begin_session()
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"content loads")
	# The route includes claiming a new herb. Start with the formal character's
	# inventory so the fixture has room for that reward under normal capacity rules.
	var details := {"full_name": "何青", "gender": "female", "root_selection": {"elements": ["wood", "water"]}}
	var created := preload("res://scripts/entry/new_game_state.gd").create(details, registry)
	check(created.error.is_empty(),"fixture configured")
	var raw: Dictionary = created.state.snapshot()
	raw.quest_tracking = {"ids":[MAIN],"shown":true}
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/player.json"))
	var loader = preload("res://scripts/map/map_startup_resources.gd").new()
	loader._collect_textures(config, other_sheets)
	for action: Dictionary in config.animations_by_gender.female.values():
		other_sheets.erase(action.texture)
	node_added.connect(_watch_startup)
	await _start_town(raw)
	check(first_appearance == "female" and extra_sheets.is_empty(), "initial load uses only current sheets and never constructs a default male actor")
	first_appearance = ""
	process_frame.connect(sample_frame)
	var resources: Dictionary = map.player_status.resources.duplicate()
	await transfer(TOWN+".point.n04",SLOPE,"town-to-slope-first")
	node_added.disconnect(_watch_startup)
	check(first_appearance == "female" and extra_sheets.is_empty(), "cross-map transfer keeps only the active appearance")
	check(map.player_status.resources==resources,"resources preserved across separate HUD models")
	check(map.quest_tracker_controller.markers.get_child_count()==4,"four initial quest markers")
	var event: Dictionary = map.event_registry.events["base.map_event.xiyuanyaopo.gathering_n07"]
	place(event.point_id)
	check(map._start_registered_event(event.point_id,"click",true),"herb popup created on first use")
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	check(MapGatheringRewards.prepare(map.loadout,event,"base.gathering.quick",save_path,rng).is_empty(),"prepare partial herb harvest")
	map._show_gathering_result()
	map._accept_gathering()
	check(map.event_state.completed.has(event.id),"actual harvest exhausts point: " + map.gathering_result.error_label.text)
	var count := int(map.loadout.quests[MAIN].counts.kuaiye)
	check(count>0 and count<3,"partial objective keeps other source")
	await transfer(SLOPE+".point.n01",TOWN,"slope-to-town")
	await transfer(TOWN+".point.n04",SLOPE,"town-to-slope-repeat")
	check(map.event_state.completed.has(event.id),"ordinary transfer retains depletion")
	check(int(map.loadout.quests[MAIN].counts.kuaiye)==count,"harvest count survives round trip")
	check(map.quest_tracker_controller.markers.get_child_count()==3,"only unharvested quest points marked")
	for suffix: String in ["n12","n15"]:
		var point := SLOPE+".point."+suffix
		place(point)
		check(map._start_registered_event(point,"click",true),"available herb/mining opens: "+suffix)
		check(map.gathering_dialog.visible,"gathering dialog visible")
		map._cancel_gathering()
	# Invalid arrival is rejected under black, then restores the original scene.
	place(SLOPE+".point.n01")
	check(map._try_open_exit(map.travel.current_node_id),"open failure fixture")
	var target_scene: String = map._active_exit.scene
	map._active_exit.target_point = TOWN+".point.missing"
	var before: Dictionary = map.loadout.snapshot()
	var hash_before := FileAccess.get_sha256(save_path)
	await map._complete_exit()
	check(current_scene==map and map.can_process() and map.visible,"failure restores source input/scene")
	check(ResourceLoader.load_threaded_get_status(target_scene) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "rejected arrival leaves no pending scene request")
	check(map.exit_dialog.visible and not map.exit_dialog.confirm_button.disabled and not map.exit_dialog.error_label.text.is_empty(),"failure returns actionable dialog")
	check(map.loadout.snapshot()==before and FileAccess.get_sha256(save_path)==hash_before,"failure leaves source progress unchanged")
	var presentation := root.get_node("MapPresentation")
	check(not presentation.transitioning and not presentation._cover.visible and not presentation._loading_label.visible,"failure leaves no black cover")
	map._cancel_exit()
	# A layout is a real PackedScene but not a playable map.
	check(map._try_open_exit(map.travel.current_node_id), "open wrong scene fixture")
	map._active_exit.scene = "res://scenes/maps/qingshizhen_layout.tscn"
	await map._complete_exit()
	check(current_scene == map and map.can_process() and not presentation.transitioning and not presentation._cover.visible, "wrong root restores control")
	check(map.exit_dialog.visible and not map.exit_dialog.confirm_button.disabled and not map.exit_dialog.error_label.text.is_empty(), "wrong root permits retry")
	check(map.loadout.snapshot() == before and FileAccess.get_sha256(save_path) == hash_before, "wrong root preserves source")
	map._cancel_exit()
	# Preserve the actual player even across a failed arrival checkpoint.
	presentation.music.seek(15.0)
	await create_timer(0.18).timeout
	var original: AudioStreamPlayback = presentation.music.get_stream_playback()
	# Force only the isolated arrival checkpoint to fail after full preparation.
	var quick: String = Session.Slots.quick_path()
	var quick_backup := quick+".fixture"
	check(DirAccess.rename_absolute(quick,quick_backup)==OK,"stage test checkpoint")
	check(DirAccess.make_dir_absolute(quick)==OK,"block test checkpoint with directory")
	check(map._try_open_exit(map.travel.current_node_id),"open checkpoint failure fixture")
	map._confirm_exit()
	while not presentation._loading_label.visible: await process_frame
	request_close_during_transfer()
	check(presentation.music.stream_paused and presentation.music.get_stream_playback() == original,"black cover holds the source playback")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OUT+"black-loading.jpg",0.9)
	while presentation.transitioning: await process_frame
	await cancel_deferred_close()
	check(current_scene==map and map.can_process() and map.visible,"checkpoint failure restores source")
	check(map.exit_dialog.visible and not map.exit_dialog.confirm_button.disabled,"checkpoint failure unlocks dialog")
	check(map.loadout.snapshot()==before and FileAccess.get_sha256(save_path)==hash_before,"checkpoint failure preserves source state/file")
	check(presentation.map_id==map.definition.id and presentation.music.playing,"source music restored after failure: %s / %s"%[presentation.map_id,presentation.music_state])
	check(presentation.music.get_stream_playback() == original and presentation.music.get_playback_position() >= 15.0,"arrival rollback resumes the original playback position")
	check(map.event_state.completed.has(event.id),"failure preserves harvested point")
	check(DirAccess.remove_absolute(quick)==OK and DirAccess.rename_absolute(quick_backup,quick)==OK,"restore isolated checkpoint fixture")
	map._cancel_exit()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OUT+"returned.jpg",0.9)
	var before_retry := WorldCalendar.current_day(before.calendar)
	await transfer(SLOPE+".point.n01", TOWN, "retry-after-checkpoint-failure")
	check(WorldCalendar.current_day(map.loadout.calendar) == before_retry + 1, "retry charges only one day")
	var restored := MapLoadoutStore.candidate(map.loadout)
	check(restored.error.is_empty() and MapLoadoutStore.load_into(restored.state,save_path).is_empty(), "reload arrived save")
	check(WorldCalendar.current_day(restored.state.calendar) == before_retry + 1, "reload does not charge another day")
	await _check_base_round_trip()
	# Replacing the scene before arrival must drain the request without charging a day.
	check(map._try_open_exit(map.travel.current_node_id),"open interrupted transfer")
	map._confirm_exit()
	while not presentation.transitioning: await process_frame
	var original_saves := [FileAccess.get_sha256(save_path),FileAccess.get_sha256(quick)]
	map.queue_free()
	while presentation.transitioning: await process_frame
	await settle()
	check(not presentation._cover.visible and not presentation._loading_label.visible,"abandoned transfer releases cover")
	check(get_nodes_in_group("save_preview_maps").is_empty(),"abandoned transfer retains no map")
	check(original_saves == [FileAccess.get_sha256(save_path),FileAccess.get_sha256(quick)],"abandoned transfer never publishes arrival")
	var file := FileAccess.open(OUT+"timings.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(metrics,"\t"))
	file.close()
	print("MAP TRANSFER LOADING: %d checks, %d failures"%[checks,failures])
	print(JSON.stringify(metrics))
	quit(1 if failures else 0)
