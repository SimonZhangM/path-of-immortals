extends "res://tests/save_actions_tests.gd"
const Settings = preload("res://scripts/settings/game_settings.gd")

func key(code: Key, repeated := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	event.echo = repeated
	root.push_input(event,true)
	await settle()

func check_column_navigation(screen: Control) -> void:
	var list = screen.task_list
	var original: Array = list.entries.duplicate(true)
	var examples: Array = original.duplicate(true)
	for i in 9:
		var row: Dictionary = original[0].duplicate(true)
		row.id = "quest.test.navigation_%d" % i
		row.accepted_at = i + 1
		examples.append(row)
	list.set_entries(examples)
	await settle()
	await click(screen.sidebar.buttons.all)
	await key(KEY_DOWN)
	check(list.category_id == "main" and list.sort_key == "story", "left column changes category and sort")
	await key(KEY_DOWN)
	check(list.category_id == "side" and list.cards.is_empty() and not screen.detail_header.visible, "empty category clears details")
	await key(KEY_UP)
	await click(list.cards[original[0].id])
	var ids: Array = list.cards.keys()
	for i in range(1, ids.size()):
		await key(KEY_DOWN, i > 1)
		check(list.selected_task_id == ids[i] and screen.detail_header.task_id == ids[i], "middle column follows displayed order")
	await key(KEY_DOWN)
	check(list.selected_task_id == ids.back() and list.scroll.scroll_vertical > 0, "stop at last card and scroll")
	check(list.scroll.get_global_rect().encloses(list.cards[ids.back()].get_node("FrameArtwork").get_global_rect()), "selected frame remains visible")
	await key(KEY_UP)
	check(list.selected_task_id == ids[-2] and list.category_id == "main", "up returns to previous card only")
	await click(screen.sidebar.buttons.main)
	await key(KEY_UP)
	check(list.category_id == "all", "clicking current category returns arrows to sidebar")
	list.set_entries(original)
	list.select_task(original[0].id)
	await settle()

func run() -> void:
	create_timer(60).timeout.connect(func(): quit(2))
	directory = "res://artifacts/task-screen/run-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"last.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(2560,1440)
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = Slots.working_path()
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(),"isolated map starts")
	check(map.loadout.restore(map.loadout.snapshot()).is_empty(),"normalize initial snapshot baseline")
	map.loadout.unlock_map_shortcut("base.map_shortcut.tasks")
	map.loadout.mark_map_shortcut_read("map_tasks")
	var before: Dictionary = map.loadout.snapshot().duplicate(true)
	await key(KEY_R)
	check(map.is_task_open(),"R opens task shell")
	check(map.status_header.visible and not map.status_header.map_title.visible and map.calendar_readout.visible,"shell keeps shared header/date and hides travel plaque")
	check(not map.can_save_timed_checkpoint(),"task panel defers timed snapshot")
	var screen: Control = map.task_screen
	check(screen.find_child("ProgressDivider",true,false)==null and screen.detail_header.visible and screen.task_list.cards[screen.task_list.selected_task_id].button_pressed,"opening tasks shows current highlight and details")
	await check_column_navigation(screen)
	for resolution: Vector2i in [Vector2i(2560,1440),Vector2i(1920,1080),Vector2i(2560,1080)]:
		root.size = resolution
		await settle()
		if DisplayServer.get_name()!="headless": await capture("tasks-%dx%d" % [resolution.x,resolution.y])
	var divider_x: float = screen.middle_panel.get_global_rect().end.x
	map.status_header.bars.stamina.value = 1
	await settle()
	check(is_equal_approx(screen.middle_panel.get_global_rect().end.x,divider_x),"stamina changes do not move divider")
	map.status_header.refresh()
	await key(KEY_R,true)
	check(map.is_task_open(),"held shortcut does not toggle repeatedly")
	map.set_inventory_open(true)
	map.set_technique_open(true)
	map.set_world_map_open(true)
	map._open_system_menu()
	map._open_save_browser()
	check(map.is_task_open() and not map.is_inventory_open() and not map.is_technique_open() and not map.is_world_map_open() and map.is_system_menu_open() and map.is_save_browser_open(),"system menu and saves overlay tasks while other full-screen entrypoints remain exclusive")
	map.save_browser_controller.close()
	map.system_menu_controller.close()
	await settle()
	var position: Vector2 = map.travel.map_position
	map._process(10)
	check(map.travel.map_position==position,"map stays paused")
	await click(screen.middle_panel)
	check(map.travel.map_position==position and map.is_task_open(),"blank panel does not click through")
	await key(KEY_R)
	check(not map.is_task_open() and map.status_header.map_title.visible,"R returns to travel")
	await click(map.status_header.tasks_button)
	check(map.quest_tracker_controller.tracker.visible and not map.is_task_open(),"header opens tracker")
	await click(map.quest_tracker_controller.tracker.list_button)
	check(map.is_task_open(),"tracker footer opens tasks")
	await click(map.status_header.tasks_button)
	check(map.is_task_open(),"header cannot toggle tracker while tasks open")
	await key(KEY_R)
	await key(KEY_R)
	await key(KEY_ESCAPE)
	check(not map.is_task_open() and not map.is_system_menu_open(),"Esc closes only task screen")
	map.event_state.phase = "rest"
	map.event_state.active_id = "test.active"
	map.set_task_open(true)
	check(not map.is_task_open(),"active event blocks task entry")
	map.event_state.phase = ""
	map.event_state.active_id = ""
	var bindings: Dictionary = Settings.values_snapshot().bindings.duplicate(true)
	bindings.map_tasks = KEY_I
	check(not Settings.validate_bindings(bindings).is_empty(),"task key conflicts with map inventory")
	bindings.map_tasks = KEY_Y
	check(root.get_node("GameSettings").apply_values({"bindings":bindings}).is_empty(),"task shortcut remaps")
	await key(KEY_R)
	check(not map.is_task_open(),"old shortcut stops opening")
	await key(KEY_Y)
	check(map.is_task_open(),"new task shortcut works; header hint belongs to tracker")
	await key(KEY_ESCAPE)
	bindings.map_tasks = KEY_R
	root.get_node("GameSettings").apply_values({"bindings":bindings})
	var settings = load("res://scripts/settings/settings_panel.gd").new()
	map.add_child(settings)
	settings.select_page("controls")
	for resolution: Vector2i in [Vector2i(2560,1440),Vector2i(1920,1080)]:
		root.size = resolution
		await settle()
		check(settings._key_buttons.size()==settings._config.bindings.size() and settings._key_buttons.map_tasks.text=="R","settings exposes single task key")
		var last: Control = settings._key_buttons.speed_double.get_parent().get_parent()
		check(last.get_rect().end.y<524,"configured bindings fit above toggles")
		if DisplayServer.get_name()!="headless": await capture("bindings-%d" % resolution.x)
	settings.queue_free()
	var after_ui: Dictionary = map.loadout.snapshot()
	after_ui.quest_tracking.shown = before.quest_tracking.shown
	after_ui.achievements.counters.playtime_ms = before.achievements.counters.playtime_ms
	check(after_ui==before,"UI and shortcuts do not mutate gameplay state")
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("TASK_SCREEN: %d checks; %d failures" % [checks,failures])
	print("OUTPUT: "+directory)
	quit(1 if failures else 0)
