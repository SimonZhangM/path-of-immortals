extends SceneTree
const Session = preload("res://scripts/entry/game_save_session.gd")
var output := "res://artifacts/unified-startup-tests-%d/" % Time.get_ticks_usec()
var checks := 0
var failures := 0
var captured_state: Dictionary = {}
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok: failures+=1; push_error(label)
func write_json(path: String, value: Variant) -> void:
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(value))
func settle() -> void:
	for i in 4: await process_frame
func enter(path: String, resume: bool) -> Node:
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		await settle()
	Session.clear_selection()
	if resume:
		# Also exercises a target disappearing after the menu accepted it.
		Session.active_path=path
		Session.resume_requested=true
	var router: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	router.inventory_save_path=path
	root.add_child(router)
	current_scene=router
	await process_frame
	check(root.has_node("GameLoadingOverlay"),"both entries show loading feedback")
	var deadline := Time.get_ticks_msec()+20000
	while is_instance_valid(router) or root.has_node("GameLoadingOverlay"):
		if Time.get_ticks_msec()>deadline:
			check(false,"entry completes within timeout"); quit(1); return null
		await process_frame
	return current_scene
func check_map(map: Node) -> bool:
	var ok: bool=map!=null and map.has_method("initialize_staged") and map.get("startup_error")==""
	check(ok,"valid map reached")
	if not ok: return false
	check(map.staged_startup and map.defer_optional_views,"shared staged startup with lazy UI")
	check(map.inventory_screen==null and map.technique_screen==null and map.reward_dialog==null,"optional views absent at entry")
	check(map.process_mode==Node.PROCESS_MODE_INHERIT,"input restored after loading")
	check(not Session.resume_requested,"resume request cleared")
	return true
func check_interrupted_resume(fixture: Dictionary) -> void:
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		await settle()
	var auto_path: String = Session.Slots.auto_path
	Session.Slots.auto_path = output+"auto.json"
	var working: String = Session.Slots.working_path()
	var manual := output+"manual.json"
	var record := fixture.duplicate(true)
	record.spirit_stones = 937
	write_json(working,record)
	record.spirit_stones = 311
	record.save_info = {"version":1,"save_kind":"manual","saved_at_unix_ms":12345000}
	write_json(manual,record)
	var before := [FileAccess.get_sha256(working),FileAccess.get_sha256(manual)]
	Session.clear_selection()
	check(Session.begin_resume(manual),"start manual resume")
	var router: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	router.inventory_save_path = manual
	root.add_child(router)
	current_scene = router
	while is_instance_valid(router) and (router._destination == null or router._destination.loadout == null):
		await process_frame
	check(is_instance_valid(router) and router._destination.loadout.spirit_stones == 311,"snapshot loaded before adoption")
	if is_instance_valid(router): router.queue_free()
	await settle()
	while preload("res://scripts/map/map_scene_loader.gd").preparing_entry(): await process_frame
	await settle()
	check(not Session.resume_requested and not root.has_node("GameLoadingOverlay"),"cancel releases resume and overlay")
	check(get_nodes_in_group("save_preview_maps").is_empty(),"no abandoned destination map")
	check(before == [FileAccess.get_sha256(working),FileAccess.get_sha256(manual)],"no late adoption or manual overwrite")
	Session.Slots.auto_path = auto_path

func run() -> void:
	create_timer(90).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(output)
	Session.index_path=output+"index.json"
	load("res://scripts/entry/start_menu_background_cycle.gd").state_path=output+"background.cfg"
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_volume_db(0,-75)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	if "--smoke-startup" in OS.get_cmdline_user_args():
		var fresh_map := await enter("", false)
		if check_map(fresh_map):
			var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
			check(fresh_map.scene_file_path == maps.scenes[maps.default_map] and fresh_map.loadout != null, "default map and inventory ready")
			fresh_map.deactivate_location()
			fresh_map.queue_free()
			await settle()
			# Let the audio server release the last map playback before exit.
			await create_timer(0.25).timeout
		print("MAP STARTUP: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"fixture registry")
	var created := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(created.error.is_empty(),"fixture definitions")
	if not created.error.is_empty(): quit(1); return
	var model: MapLoadoutState=created.state
	model.spirit_stones=321
	model.set_map_location("base.map.quyu.qingshizhen","base.map.quyu.qingshizhen.point.n31")
	check(not registry.library.books.is_empty() and model.knowledge.admit(registry.library, str(registry.library.books.keys()[0])), "fixture admits a real technique book")
	model.sync_map_shortcuts()
	model.mark_map_shortcut_read("map_inventory")
	model.mark_map_shortcut_read("map_techniques")
	var fixture := model.snapshot()
	for mode: String in ["direct","resume"]:
		var path := output+mode+".json"
		write_json(path,fixture)
		var map := await enter(path,mode=="resume")
		if not check_map(map): quit(1); return
		check(map.travel.current_node_id=="base.map.quyu.qingshizhen.point.n31" and map.loadout.spirit_stones==321,"saved position and currency restored")
		var snapshot: Dictionary=map.loadout.snapshot()
		if mode=="direct": captured_state=snapshot
		else: check(snapshot==captured_state,"both entry paths restore identical gameplay state")
		if mode=="direct":
			var unseen := "res://assets/item-faqi-xp-daoyinshi.webp"
			check(ResourceLoader.exists(unseen) and not ResourceLoader.has_cached(unseen),"unshown item artwork not eagerly loaded")
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(output+"ready.png")
			var t := Time.get_ticks_usec()
			map.set_inventory_open(true)
			await settle()
			print("FIRST_BAG_MS=",(Time.get_ticks_usec()-t)/1000.0)
			check(map.is_inventory_open(),"bag opens on demand")
			var bag: Control=map.inventory_screen
			map.set_inventory_open(false)
			map.set_inventory_open(true)
			check(map.inventory_screen==bag,"bag reused")
			map.set_inventory_open(false)
			map.set_technique_open(true)
			await settle()
			check(map.is_technique_open(),"techniques open on demand")
			var techniques: Control=map.technique_screen
			map.set_technique_open(false)
			map.set_technique_open(true)
			check(map.technique_screen==techniques,"techniques reused")
			map.set_technique_open(false)
			map._ensure_event_views()
			check(map.reward_dialog!=null and map.shop_dialog.purchase_requested.is_connected(map._purchase_shop_item),"deferred event commands connected")
			var reward: Control=map.reward_dialog
			map._ensure_event_views()
			check(map.reward_dialog==reward,"event views reused")
			check(map.loadout.snapshot()==snapshot,"opening panels does not alter gameplay state")
		map.deactivate_location()
	# Development entry with no save still initializes a valid default character.
	var fresh := await enter(output+"no-save.json",false)
	if not check_map(fresh): quit(1); return
	fresh.deactivate_location()
	# Invalid saved location falls back to an existing point without losing currency.
	var invalid_location := fixture.duplicate(true)
	invalid_location.map_location.point_id="base.map.quyu.qingshizhen.point.n999"
	write_json(output+"old-point.json",invalid_location)
	var fallback := await enter(output+"old-point.json",false)
	if not check_map(fallback): quit(1); return
	check(fallback.travel.node_positions.has(fallback.travel.current_node_id) and fallback.loadout.spirit_stones==321,"invalid point safely falls back")
	fallback.deactivate_location()
	# Backup restoration remains available for direct entry.
	write_json(output+"backup.json.bak",fixture)
	var backup := await enter(output+"backup.json",false)
	if not check_map(backup): quit(1); return
	check(backup.loadout.spirit_stones==321,"backup save restored")
	backup.deactivate_location()
	await check_interrupted_resume(fixture)
	for resume in [false,true]:
		var path := output+"broken-%s.json" % resume
		write_json(path,{"version":2,"board_id":"unknown.board","placements":[],"owned_units":{}})
		var before := FileAccess.get_sha256(path)
		var menu := await enter(path,resume)
		check(menu.scene_file_path.ends_with("start_menu.tscn") and menu.error_label.visible and menu.error_label.text.contains("存档阵盘不存在"),"bad save returns to menu with the board error")
		check(FileAccess.get_sha256(path)==before,"bad save bytes preserved")
	# Simulate a packed but unusable map without writing any project resource.
	var wrong := PackedScene.new()
	var layout := Node2D.new()
	check(wrong.pack(layout) == OK, "wrong-root fixture")
	layout.free()
	wrong.take_over_path("res://scenes/maps/qingshizhen.tscn")
	var wrong_path := output + "wrong-root.json"
	write_json(wrong_path, fixture)
	var original := FileAccess.get_sha256(wrong_path)
	var rejected := await enter(wrong_path, true)
	wrong.resource_path = ""
	check(rejected.scene_file_path.ends_with("start_menu.tscn") and rejected.error_label.visible, "invalid map releases loading and reports error")
	check(FileAccess.get_sha256(wrong_path) == original, "invalid map leaves save intact")
	var missing_path := output+"missing-resume.json"
	var menu := await enter(missing_path,true)
	check(menu.scene_file_path.ends_with("start_menu.tscn") and menu.error_label.visible,"missing resume returns to menu")
	check(not FileAccess.file_exists(missing_path),"missing resume never creates replacement character")
	var catalog := MapInventoryCatalog.new()
	catalog.configure(JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json")))
	var record: Dictionary=model.records.values()[0].duplicate(true)
	var no_mips := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	check(ResourceSaver.save(no_mips,output+"no-mips.tres")==OK,"audit texture fixture saved")
	record.icon=output+"no-mips.tres"
	check(catalog.replace_entries([record]).is_empty(),"runtime checks resource without pixel readback")
	check(not catalog.replace_entries([record],true).is_empty(),"explicit art audit rejects missing mipmaps")
	record.icon=output+"missing.webp"
	check(not catalog.replace_entries([record]).is_empty(),"runtime still rejects missing artwork")
	record.icon=""
	record.quantity=-1
	check(not catalog.replace_entries([record]).is_empty(),"runtime still rejects invalid gameplay data")
	write_json(output+"result.json",{"checks":checks,"failures":failures})
	print("UNIFIED_STARTUP: %d checks; %d failures; %s" % [checks,failures,output])
	if is_instance_valid(current_scene): current_scene.queue_free()
	# Menu music belongs to the root, not to the menu. End its session before
	# quitting so the audio server can release the last playback.
	preload("res://scripts/entry/entry_music.gd").finish_for(self, 0.0)
	await settle()
	await create_timer(0.25).timeout
	quit(1 if failures else 0)
