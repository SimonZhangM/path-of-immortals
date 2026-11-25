extends "res://tests/save_actions_tests.gd"
var monitored_map
var frame_count := 0
var premature_frames := 0
var watching := false

func observe_frame() -> void:
	if not watching or not is_instance_valid(monitored_map) or not monitored_map.is_inside_tree(): return
	frame_count+=1
	if monitored_map.status_header.is_visible_in_tree() and not monitored_map.shortcut_bar.is_visible_in_tree():
		premature_frames+=1

func run() -> void:
	create_timer(40).timeout.connect(func(): quit(2))
	directory="res://artifacts/shortcut-exit-sync-20261125/"+OS.get_environment("SHORTCUT_EXIT_MODE")+"/"
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path=directory+"auto.json"
	Session.index_path=directory+"session.json"
	Session.clear_selection()
	preload("res://scripts/entry/start_menu_background_cycle.gd").state_path=directory+"background.cfg"
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var map=load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path=Slots.working_path()
	map.defer_map_music=true
	map.defer_location_save=true
	map.defer_optional_views=true
	root.add_child(map)
	current_scene=map
	await settle()
	map._location_active=true
	map.travel.paused=false
	map._sync_shortcut_visibility()
	await click(map.status_header.settings_button)
	check(map.is_system_menu_open(),"real menu opens")
	check(map.shortcut_bar.is_visible_in_tree(),"rail stays beneath modal")
	var menu=map.system_menu_controller.menu
	map.inventory_save_path=directory+"missing/auto.json"
	await click(menu.buttons.main_menu)
	check(not menu.busy and not menu.message.text.is_empty(),"failed save keeps menu usable")
	check(map.shortcut_bar.is_visible_in_tree() and map.status_header.is_visible_in_tree(),"failed leave preserves complete UI")
	map.inventory_save_path=Slots.working_path()
	map.loadout.spirit_stones=7632
	monitored_map=map
	watching=true
	RenderingServer.frame_pre_draw.connect(observe_frame)
	if OS.get_environment("SHORTCUT_EXIT_MODE")=="quit":
		map.tree_exiting.connect(func():
			check(map.shortcut_bar.visible and map.status_header.visible,"quit keeps all UI visible until tree exit")
			check(Files.read(Slots.working_path()).spirit_stones==7632,"quit saves current state")
			print("SHORTCUT_EXIT_QUIT: %d checks, %d failures" % [checks,failures])
			if failures>0: quit(1))
		await click(menu.buttons.quit)
		return
	var start_position: Vector2=map.travel.map_position
	await click(menu.buttons.main_menu)
	check(menu.busy and map.shortcut_bar.visible and map.status_header.visible,"whole UI remains during music fade")
	if not menu.busy:
		push_error("Leave did not start: "+menu.message.text)
		quit(1)
		return
	check(not map.shortcut_bar._interactive,"rail cannot act while leaving")
	await create_timer(0.07).timeout
	check(is_instance_valid(map) and map.travel.map_position==start_position,"gameplay stays paused during fade")
	while is_instance_valid(map): await process_frame
	watching=false
	check(frame_count>0 and premature_frames==0,"no rendered frame loses rail before header")
	check(current_scene.scene_file_path=="res://scenes/entry/start_menu.tscn","return reaches actual main menu")
	check(Files.read(Slots.working_path()).spirit_stones==7632,"return saves current state")
	check(not FileAccess.file_exists(Slots.auto_path),"leave does not overwrite readable snapshots")
	check(Meta.active_path.is_empty(),"playtime stopped")
	print("SHORTCUT_EXIT_RETURN: %d checks, %d failures, %d observed frames" % [checks,failures,frame_count])
	quit(1 if failures else 0)
