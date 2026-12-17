extends "res://tests/save_actions_tests.gd"
const CATEGORY_IDS := ["all", "main", "side", "character", "inheritance", "commission", "sect", "encounter", "other"]
const CATEGORY_LABELS := ["全部任务", "主线任务", "支线任务", "人物任务", "传承任务", "委托任务", "宗门任务", "奇遇任务", "其他任务"]
var category_events: Array[String] = []

func run() -> void:
	create_timer(60).timeout.connect(func(): quit(2))
	var visual_only := OS.get_cmdline_user_args().has("--visual-only")
	directory = "res://artifacts/task-sidebar%s/run-%d/" % ["-visual" if visual_only else "", Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "last.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(2560, 1440)
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = Slots.working_path()
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(), "isolated map starts")
	map.loadout.unlock_map_shortcut("base.map_shortcut.tasks")
	map.loadout.mark_map_shortcut_read("map_tasks")
	var before: Dictionary = map.loadout.snapshot().duplicate(true)
	map.set_task_open(true)
	await settle()
	var screen = map.task_screen
	var sidebar = screen.sidebar
	screen.category_changed.connect(func(id: String): category_events.append(id))
	check(sidebar.buttons.keys() == CATEGORY_IDS, "nine requested categories in exact order")
	check(sidebar.selected_category_id == "all" and sidebar.buttons.all.button_pressed, "all tasks selected initially")
	for index in CATEGORY_IDS.size():
		var id: String = CATEGORY_IDS[index]
		check(sidebar.captions[id].text == CATEGORY_LABELS[index], "requested category label: " + id)
	var resolutions := [Vector2i(2560,1440), Vector2i(1920,1080)] if visual_only else [Vector2i(2560,1440), Vector2i(1920,1080), Vector2i(2560,1080)]
	for resolution: Vector2i in resolutions:
		root.size = resolution
		sidebar.select_category("all")
		await settle()
		var panel: Rect2 = screen.left_panel.get_global_rect()
		var title: Rect2 = sidebar.title_art.get_global_rect()
		var rows_fit := panel.encloses(title)
		var previous_end := title.end.y
		for id: String in CATEGORY_IDS:
			var row: Rect2 = sidebar.buttons[id].get_global_rect()
			var icon: Rect2 = sidebar.icons[id].get_global_rect()
			var label: Rect2 = sidebar.captions[id].get_global_rect()
			rows_fit = rows_fit and panel.encloses(row) and row.encloses(icon) and row.encloses(label) and row.position.y >= previous_end - 0.5
			previous_end = row.end.y
		check(rows_fit, "title and all nine rows fit without overlap at " + str(resolution))
		if DisplayServer.get_name() != "headless": await capture("all-%dx%d" % [resolution.x, resolution.y])
		if visual_only and DisplayServer.get_name() != "headless":
			for id: String in ["inheritance", "other"]:
				sidebar.select_category(id)
				await capture("%s-%dx%d" % [id, resolution.x, resolution.y])
	if visual_only:
		Meta.stop()
		map.deactivate_location()
		map.queue_free()
		await settle()
		print("TASK_SIDEBAR_VISUAL: %d checks; %d failures; no mouse tests" % [checks, failures])
		print("OUTPUT: " + directory)
		quit(1 if failures else 0)
		return
	root.size = Vector2i(2560, 1440)
	await settle()
	var position: Vector2 = map.travel.map_position
	for index in CATEGORY_IDS.size():
		var id: String = CATEGORY_IDS[index]
		# Exercise real input over artwork/text, not just emitting the button signal.
		await click(sidebar.icons[id] if index % 2 == 0 else sidebar.captions[id])
		await settle()
		var one_selected: bool = sidebar.selected_category_id == id
		for other: String in CATEGORY_IDS:
			one_selected = one_selected and sidebar.highlights[other].visible == (other == id) and sidebar.buttons[other].button_pressed == (other == id)
		check(one_selected, "click selects exactly one category through icon/label: " + id)
	check(category_events.size() == 8, "only real category changes emit once")
	await click(sidebar.buttons.other)
	await click(screen.middle_panel)
	check(sidebar.highlights.other.visible and category_events.size() == 8, "same selection and empty content clicks preserve category")
	check(map.travel.map_position == position, "category clicks do not move underlying map")
	await click(sidebar.icons.inheritance)
	await settle()
	if DisplayServer.get_name() != "headless": await capture("inheritance-2560x1440")
	map.set_task_open(false)
	check(not map.is_task_open(), "task close returns to map")
	map.set_task_open(true)
	check(map.is_task_open() and sidebar.selected_category_id == "inheritance", "reopening retains UI category")
	check(map.loadout.snapshot() == before, "category UI does not mutate gameplay")
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("TASK_SIDEBAR: %d checks; %d failures" % [checks, failures])
	print("OUTPUT: " + directory)
	quit(1 if failures else 0)
