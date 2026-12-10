extends "res://tests/save_actions_tests.gd"

const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")

func run() -> void:
	create_timer(60).timeout.connect(func(): quit(2))
	directory = "user://checkpoint-focus-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "index.json"
	var clock = root.get_node("SavePlaytime")
	clock.set_process(false)
	var settings := root.get_node("GameSettings")
	settings.apply_values({"background_pause":false, "auto_save":true, "auto_save_minutes":10, "quick_save":true})
	settings.set_application_focus(true)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "load definitions")
	var made := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"卢宁","gender":"female","root_selection":{"elements":["water"]}},registry)
	check(made.error.is_empty(), "make isolated character")
	var id := "base.map.quyu.xiyuanyaopo"
	made.state.set_map_location(id,id+".point.n08")
	check(Files.write(Slots.quick_path(),made.state.snapshot())==OK and Session.begin_resume(Slots.quick_path()), "select isolated quick snapshot")
	var router = load("res://scenes/maps/session_start.tscn").instantiate()
	root.add_child(router)
	current_scene = router
	while is_instance_valid(router) or root.has_node("GameLoadingOverlay"): await process_frame
	var map = current_scene
	map.set_process(false)
	var path := Slots.working_path()
	check(map.staged_startup and map.can_save_timed_checkpoint() and Meta.active_path==path, "normal router activated the working map")
	clock._process(0.0)
	map.loadout.spirit_stones = 71
	check(MapLoadoutStore.save(map.loadout,path).is_empty(), "commit first balance to working file")
	check(DirAccess.make_dir_absolute(Slots.quick_path()+".tmp")==OK, "block only 01")
	Checkpoints.after_action(map.loadout,path,"trade_buy")
	var queued := Checkpoints.pending_quick.duplicate(true)
	check(queued.get("spirit_stones")==71 and DirAccess.remove_absolute(Slots.quick_path()+".tmp")==OK, "queue frozen quick and unblock the same path")
	map.loadout.spirit_stones = 72
	var old_quick := FileAccess.get_sha256(Slots.quick_path())
	var old_working := FileAccess.get_sha256(path)
	clock.schedule.elapsed = 595.0
	clock.elapsed = 28.0
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var frozen := Meta.current_playtime_ms(path)
	OS.delay_msec(10)
	clock._process(65.0)
	check(not paused and frozen>=0 and Meta.current_playtime_ms(path)==frozen, "unpaused background map has frozen playtime")
	check(clock.schedule.elapsed==595.0 and not FileAccess.file_exists(Slots.auto_path), "background leaves 02 five seconds from due")
	check(Checkpoints.pending_quick==queued and Checkpoints.retry_seconds==5.0 and FileAccess.get_sha256(Slots.quick_path())==old_quick, "background leaves the unlocked 01 waiting")
	check(clock.elapsed==28.0 and FileAccess.get_sha256(path)==old_working, "no periodic metadata write in background")
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	clock._process(1.0)
	check(clock.elapsed==29.0 and clock.schedule.elapsed==596.0 and Checkpoints.retry_seconds==4.0, "foreground resumes each countdown independently")
	check(FileAccess.get_sha256(path)==old_working and FileAccess.get_sha256(Slots.quick_path())==old_quick and not FileAccess.file_exists(Slots.auto_path), "first second writes none of the three files")
	clock._process(1.0)
	check(clock.elapsed==0.0 and FileAccess.get_sha256(path)!=old_working and Files.read(path).spirit_stones==71, "30-second flush updates committed working data only")
	clock._process(3.0)
	check(Files.read(Slots.quick_path())==JSON.parse_string(JSON.stringify(queued)) and Checkpoints.pending_quick.is_empty(), "fifth foreground second writes frozen 01")
	var auto_slot := Files.read(Slots.auto_path)
	check(auto_slot.get("spirit_stones")==72 and auto_slot.get("save_info",{}).get("checkpoint_reason")=="timer", "02 takes current map state on the fifth foreground second")

	# If 02 was already due but its file was blocked, the five-second retry also freezes.
	clock.schedule.elapsed = 599.0
	var auto_hash := FileAccess.get_sha256(Slots.auto_path)
	check(DirAccess.make_dir_absolute(Slots.auto_path+".tmp")==OK, "block 02")
	clock._process(1.0)
	check(clock.schedule.pending and clock.schedule.retry_after==5.0 and DirAccess.remove_absolute(Slots.auto_path+".tmp")==OK, "02 failure leaves one due request")
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	clock._process(31.0)
	check(clock.schedule.pending and clock.schedule.retry_after==5.0 and FileAccess.get_sha256(Slots.auto_path)==auto_hash, "background does not release a previously due 02")
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	clock._process(4.0)
	check(FileAccess.get_sha256(Slots.auto_path)==auto_hash, "02 retry waits its remaining foreground time")
	map.loadout.spirit_stones = 73
	clock._process(1.0)
	check(not clock.schedule.pending and Files.read(Slots.auto_path).get("spirit_stones")==73, "02 retries once with latest balance")
	await check_menu_rollback(map,clock,settings)
	print("CHECKPOINT FOCUS AND MENU: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check_menu_rollback(map, clock, settings) -> void:
	var path := Slots.working_path()
	var controller = load("res://tests/fixtures/failing_main_menu_router.gd").new()
	map.add_child(controller)
	controller.map = map
	map.system_menu_controller = controller
	map._open_system_menu()
	var started := Meta.started_ms
	var schedule = clock.schedule
	clock.schedule.elapsed = 430.0
	check(DirAccess.make_dir_absolute(Slots.quick_path()+".tmp")==OK, "block quick before leaving")
	Checkpoints.after_action(map.loadout,path,"trade_sell")
	var queued := Checkpoints.pending_quick.duplicate(true)
	var quick_hash := FileAccess.get_sha256(Slots.quick_path())
	check(DirAccess.remove_absolute(Slots.quick_path()+".tmp")==OK, "unblock 01 before return attempt")
	controller.menu.buttons.main_menu.pressed.emit()
	check(controller.menu.busy and root.has_node("MenuBlackTransition"), "return button starts covered transition")
	var frozen := Meta.current_playtime_ms(path)
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	clock._process(35.0)
	while root.has_node("MenuBlackTransition"): await process_frame
	check(current_scene==map and map._location_active and not controller.menu.busy and controller.menu.message.text.contains("主菜单打开失败"), "rejected switch restores original map and menu")
	check(frozen>=0 and Meta.current_playtime_ms(path)==frozen and Meta.active_path==path and Meta.started_ms==started, "failed switch in background retains original frozen session")
	check(clock.schedule==schedule and clock.schedule.elapsed==430.0 and Checkpoints.pending_quick==queued and Checkpoints.retry_seconds==5.0, "return failure preserves both checkpoint countdowns")
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	OS.delay_msec(12)
	check(Meta.current_playtime_ms(path)>=frozen+10, "return to foreground resumes clock")
	controller.menu.buttons.resume.pressed.emit()
	check(map.can_save_timed_checkpoint(), "resume button restores playable map")
	clock._process(5.0)
	check(Checkpoints.pending_quick.is_empty() and FileAccess.get_sha256(Slots.quick_path())!=quick_hash and Files.read(Slots.quick_path())==JSON.parse_string(JSON.stringify(queued)), "failed return does not lose the queued action")
	check(clock.schedule.elapsed==435.0, "map resumes original 02 schedule")
	map.loadout.spirit_stones = 74
	map._open_system_menu()
	controller.reject = false
	controller.menu.buttons.main_menu.pressed.emit()
	while is_instance_valid(map) or root.has_node("MenuBlackTransition"): await process_frame
	check(current_scene.scene_file_path=="res://scenes/entry/start_menu.tscn" and Meta.active_path.is_empty(), "retry from same menu reaches main menu and stops old session")
	check(Files.read(path).spirit_stones==74 and Files.read(path).save_info.playtime_ms>=frozen, "successful return commits original character and foreground time")
