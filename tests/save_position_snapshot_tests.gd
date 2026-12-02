extends SceneTree
const Files = preload("res://scripts/entry/save_file.gd")
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Meta = preload("res://scripts/entry/save_metadata.gd")
const Ops = preload("res://scripts/entry/save_operations.gd")
const Preview = preload("res://scripts/entry/save_preview_files.gd")
const Catalog = preload("res://scripts/entry/save_catalog.gd")
const Browser = preload("res://scripts/entry/save_browser.gd")
const OUT := "res://artifacts/save-position-preview-20261129/"
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(message)
func settle() -> void:
	for frame in 4: await process_frame
	while root.get_node("SavePreviewCapture").pending > 0: await process_frame
	await RenderingServer.frame_post_draw
func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"auto_save":true,"quick_save":true})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"registry loads")
	var made := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"方观岳","gender":"male","root_selection":{"elements":["water"]}},registry)
	check(made.error.is_empty(),"isolated new state")
	var state: MapLoadoutState = made.state
	var map_id := "base.map.quyu.xiyuanyaopo"
	state.set_map_location(map_id,map_id+".point.n08")
	check(Files.write(Slots.working_path(),state.snapshot())==OK,"working fixture")
	var map = load("res://scenes/maps/xiyuanyaopo.tscn").instantiate()
	map.inventory_save_path = Slots.working_path()
	root.add_child(map)
	current_scene=map
	check(map.startup_error.is_empty(),"map loads")
	await settle()
	map.player.pause()
	map.quest_tracker_controller._refresh_markers([{"map_id":map_id,"point_id":map.travel.current_node_id}])
	check(map.quest_tracker_controller.markers.z_index < map.player.z_index,"quest marker behind player")
	var camera_before: Transform2D = map.content.transform
	var catalog := Catalog.new()
	var manual: String = catalog.next_manual_slot().path
	var browser = Browser.new()
	browser.in_game=true
	browser.z_index=80
	browser.catalog=catalog
	map.add_child(browser)
	check(Ops.store_manual(catalog,map.loadout,map.inventory_save_path,manual).is_empty(),"manual snapshot saved while browser visible")
	var manual_hash := FileAccess.get_sha256(manual)
	browser.refresh()
	await settle()
	var first_image := Preview.find(manual)
	check(not first_image.is_empty(),"manual position screenshot exists")
	check(map.content.transform == camera_before,"capture does not move live camera")
	check(FileAccess.get_sha256(manual)==manual_hash,"async capture never rewrites save payload")
	var image := Image.load_from_file(first_image)
	check(image!=null and image.get_size()==Vector2i(1024,569),"snapshot dimensions")
	image.save_png(OUT+"position.png")
	var index := -1
	for i in browser.entries.size():
		if browser.entries[i].path==manual: index=i
	browser.select(index)
	check(browser.picture.texture is ImageTexture,"right preview displays captured texture")
	check(browser.entries[index].picture.begins_with("res://assets/map-worldmap"),"left row keeps regional illustration")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+"browser-1920.jpg",0.92)
	root.size=Vector2i(2560,1440)
	await settle()
	root.get_texture().get_image().save_jpg(OUT+"browser-2560.jpg",0.92)
	browser.queue_free()
	await process_frame
	for kind in ["quick","auto"]:
		check(preload("res://scripts/entry/save_checkpoints.gd").write(map.loadout,map.inventory_save_path,kind,"preview_test").is_empty(),kind+" checkpoint succeeds")
		await settle()
		check(not Preview.find(Slots.quick_path() if kind=="quick" else Slots.auto_path).is_empty(),kind+" screenshot exists")
	var node: String = map_id+".point.n01"
	map.travel.current_node_id=node
	map.travel.map_position=map.travel.node_positions[node]
	map.player.position=map.travel.map_position
	map.loadout.set_map_location(map_id,node)
	check(Ops.store_manual(catalog,map.loadout,map.inventory_save_path,manual).is_empty(),"overwrite snapshot")
	await settle()
	var second_image := Preview.find(manual)
	check(second_image!=first_image and not second_image.is_empty(),"overwrite changes screenshot identity")
	check(FileAccess.file_exists(first_image),"backup screenshot retained")
	Image.load_from_file(second_image).save_png(OUT+"edge-position.png")
	check(Preview.find(manual+".bak")==first_image,"backup resolves its own picture")
	check(Ops.delete_slot(catalog,manual).is_empty(),"delete test slot")
	check(not FileAccess.file_exists(first_image) and not FileAccess.file_exists(second_image),"deleted slot sidecars cleaned")
	var legacy := "user://legacy-preview.json"
	var old: Dictionary = map.loadout.snapshot()
	old.save_info={"save_kind":"manual"}
	check(Files.write(legacy,old)==OK,"legacy fixture")
	check(Preview.find(legacy).is_empty(),"old snapshot does not invent historic screenshot")
	map._open_system_menu()
	map.system_menu_controller._leave("main_menu")
	var seen_black := false
	var seen_transition := false
	var sampled_gap := false
	var deadline := Time.get_ticks_msec()+6000
	while Time.get_ticks_msec()<deadline:
		await RenderingServer.frame_post_draw
		var transition = root.get_node_or_null("MenuBlackTransition")
		if transition!=null:
			seen_transition=true
			if transition.veil.color.a>=0.999:
				seen_black=true
				var shot := root.get_texture().get_image()
				check(shot.get_pixel(shot.get_width()/2,shot.get_height()/2).get_luminance()<0.01,"fully black bridge")
				if not sampled_gap: shot.save_jpg(OUT+"black-bridge.jpg"); sampled_gap=true
		if not is_instance_valid(map) and transition==null: break
		await process_frame
	check(seen_transition and seen_black,"map return passes through opaque black")
	check(current_scene!=null and current_scene.scene_file_path=="res://scenes/entry/start_menu.tscn","menu reached")
	await settle()
	root.get_texture().get_image().save_jpg(OUT+"menu.jpg",0.90)
	var menu=current_scene
	while menu.entrance.active: await process_frame
	menu._open_saves()
	await settle()
	menu._close_saves()
	check(root.has_node("MenuBlackTransition"),"menu save-browser return also uses black veil")
	while root.has_node("MenuBlackTransition"): await process_frame
	check(menu.save_browser==null and not menu._navigating,"menu browser return completed")
	print("SAVE_POSITION_PREVIEW: %d checks, %d failures" % [checks,failures])
	current_scene.queue_free()
	current_scene=null
	finish.call_deferred()

func finish() -> void:
	for frame in 4: await process_frame
	quit(1 if failures else 0)

