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

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/character-panel-20261125/"
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = Slots.working_path()
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(),"isolated map starts")
	var header: Control = map.status_header
	var header_rect := header.get_global_rect()
	var before: Dictionary = map.loadout.snapshot()
	await key(KEY_C)
	check(map.is_character_open(),"C opens character page")
	check(map.status_header==header and header.visible and header.get_global_rect()==header_rect,"existing header retained without relocation")
	check(map.calendar_readout.visible and not header.map_title.visible,"date retained and travel plaque hidden")
	check(not map.shortcut_bar.visible and not map.can_save_timed_checkpoint(),"travel shortcuts and timed checkpoints suspended")
	check(not map._cursor_map_available(),"map interactions blocked")
	var position: Vector2 = map.travel.map_position
	map._process(10)
	check(map.travel.map_position==position,"map movement paused")
	var page: Control = map.character_screen
	check(page.background_art.texture.resource_path=="res://assets/ui-mianban-character-male1-lianqi.webp","requested complete artwork used")
	for resolution: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await settle()
		check(page.size==Vector2(resolution),"character canvas fills viewport")
		check(header.z_index>page.z_index,"header draws above character artwork")
		check(not page._has_point(Vector2(500,20)) and page._has_point(page.size*0.5),"page excludes header and blocks body")
		var art: Control = page.background_art
		check(art.size.x>=page.size.x and art.size.y>=page.size.y,"art covers viewport")
		check(absf(art.size.x/art.size.y-2909.0/1637.0)<0.001,"art retains aspect ratio")
		for region: String in page.layout_reference.regions:
			check(page.reference_rect(region).has_area(),"reference region mapped: "+region)
		if DisplayServer.get_name()!="headless": await capture("character-%dx%d" % [resolution.x,resolution.y])
	await key(KEY_C,true)
	check(map.is_character_open(),"key repeat ignored")
	map.set_inventory_open(true)
	map.set_task_open(true)
	map.set_technique_open(true)
	map.set_world_map_open(true)
	check(map.is_character_open() and not map.is_inventory_open() and not map.is_task_open() and not map.is_technique_open() and not map.is_world_map_open(),"direct opens cannot stack workspaces")
	map._open_system_menu()
	check(map.is_system_menu_open() and page.process_mode==Node.PROCESS_MODE_DISABLED,"system menu suspends character page")
	await key(KEY_ESCAPE)
	check(not map.is_system_menu_open() and map.is_character_open(),"Esc from menu restores character page")
	await key(KEY_C)
	check(not map.is_character_open() and header.map_title.visible,"C closes character page")
	await key(KEY_C)
	await key(KEY_ESCAPE)
	check(not map.is_character_open() and not map.is_system_menu_open(),"Esc closes only character page")
	map.event_state.phase = "rest"
	map.event_state.active_id = "test.active"
	await key(KEY_C)
	check(not map.is_character_open(),"event blocks C entry")
	map.event_state.phase = ""
	map.event_state.active_id = ""
	var edit := LineEdit.new()
	map.add_child(edit)
	edit.grab_focus()
	await key(KEY_C)
	check(not map.is_character_open(),"typing C does not open character page")
	edit.release_focus()
	edit.queue_free()
	check(map.loadout.snapshot()==before,"character browsing leaves game state unchanged")
	await key(KEY_C)
	await key(KEY_I)
	check(map.is_inventory_open() and not map.is_character_open(),"I switches character page to inventory")
	await key(KEY_C)
	check(map.is_character_open() and not map.is_inventory_open(),"C switches inventory to character page")
	await key(KEY_ESCAPE)
	var bindings: Dictionary = Settings.values_snapshot().bindings
	bindings.map_character = KEY_I
	check(not Settings.validate_bindings(bindings).is_empty(),"character key participates in conflict validation")
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("CHARACTER_PANEL: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
