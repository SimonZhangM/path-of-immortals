extends "res://tests/save_actions_tests.gd"

func key(code: Key, shift := false, character := 0) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.shift_pressed = shift
		event.unicode = character if pressed else 0
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame
	await settle()

func panel_for(map: Control, id: String) -> Control:
	match id:
		"inventory", "warehouse": return map.inventory_screen
		"techniques": return map.technique_screen
		"tasks": return map.task_screen
		"breakthrough": return map.breakthrough_screen
		"world": return map.world_map
	return null

func open_panel(map: Control, id: String) -> void:
	match id:
		"inventory": map.set_inventory_open(true)
		"techniques": map.set_technique_open(true)
		"tasks": map.set_task_open(true)
		"breakthrough": map.set_breakthrough_open(true)
		"world": map.set_world_map_open(true)
		"warehouse":
			var point := "base.map.quyu.qingshizhen.point.n03"
			map.travel.current_node_id = point
			map.travel.map_position = map.travel.node_positions[point]
			map.travel.mode = "idle"
			check(map._start_registered_event(point,"click",true),"home rest opens")
			map._open_home_warehouse()

func close_panel(map: Control, id: String) -> void:
	match id:
		"inventory", "warehouse": map.set_inventory_open(false)
		"techniques": map.set_technique_open(false)
		"tasks": map.set_task_open(false)
		"breakthrough": map.set_breakthrough_open(false)
		"world": map.set_world_map_open(false)

func check_inventory_modals(map: Control) -> void:
	var seed: Dictionary = map.loadout.snapshot()
	const LETTER := "base.map_item.yesongnian_letter"
	const BOOK := "base.cultivation_book.water_04"
	seed.owned_units["test.key.letter"] = LETTER
	seed.owned_units["test.key.book"] = BOOK
	check(map.loadout.restore(seed) == "", "inventory modal fixture")
	map.set_inventory_open(true)
	await settle()
	var bag: MapInventoryScreen = map.inventory_screen
	for letter in [true,false]:
		if letter: bag._open_item_document(LETTER)
		else: bag._open_admission(BOOK)
		var dialog: Control = bag.item_document if letter else bag.admission_dialog
		check(dialog.is_visible_in_tree(), "inventory subdialog visible")
		map.status_header.settings_button.pressed.emit()
		await key(KEY_I)
		check(map.is_system_menu_open() and dialog.visible, "inventory shortcut does not cross menu")
		await key(KEY_ESCAPE)
		check(not map.is_system_menu_open() and dialog.visible, "Escape dismisses only menu")
		await key(KEY_ESCAPE)
		check(not dialog.visible and map.is_inventory_open(), "next Escape dismisses only subdialog")
	bag.search_box.grab_focus()
	bag._open_formation_dialog()
	for backward in [false,true]:
		await key(KEY_TAB,backward)
		check(bag.formation_name_input.has_focus(), "new formation traps forward and reverse Tab")
	await key(KEY_ESCAPE)
	check(bag.search_box.has_focus(), "cancel restores search focus")
	bag._open_formation_dialog()
	bag.formation_name_input.release_focus()
	await key(KEY_TAB,true)
	check(bag.formation_name_input.has_focus(), "Tab after losing focus returns to the open dialog")
	await key(KEY_A,false,"a".unicode_at(0))
	check(bag.formation_name_input.text == "a" and bag.search_box.text == "" and bag.catalog.search_text == "", "Tab keeps text out of the item filter")
	var count := bag.loadout.formations.size()
	await key(KEY_ENTER)
	check(bag.loadout.formations.size() == count + 1 and not bag.is_formation_dialog_open() and bag.search_box.has_focus(), "Enter saves and restores focus")
	if not bag.loadout.formations.is_empty():
		bag._open_formation_dialog(bag.loadout.formations.back().id)
		await key(KEY_TAB)
		check(bag.formation_replace_layout.has_focus(), "edit includes the visible layout checkbox")
		await key(KEY_R)
		check(bag.is_formation_dialog_open() and not map.is_task_open(), "focused checkbox protects draft")
		await key(KEY_TAB,true)
		check(bag.formation_name_input.has_focus(), "editing cycles back to name")
		await key(KEY_ESCAPE)
	map.set_inventory_open(false)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/fullscreen-system-menu-20261123/"
	DirAccess.make_dir_recursive_absolute(directory)
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	map.defer_location_save = true
	root.add_child(map)
	current_scene = map
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(),"isolated real map starts")
	if not map.startup_error.is_empty(): quit(1); return
	map._location_active = true
	map.inventory_save_path = directory+"working.json"
	map.loadout.is_test_save = true
	map.loadout.growth = map.loadout._growth_for_rank("base.cultivation.mortal")
	map.loadout.cultivation_rank_id = "base.cultivation.mortal"
	map.loadout.quests[QuestState.ID].counts.talk = 1
	map.loadout.knowledge.admit(map.loadout.registry.library,map.loadout.registry.library.books.keys()[0])
	map.loadout.visit_map_point("base.map.quyu.xiyuanyaopo","base.map.quyu.xiyuanyaopo.point.n01")
	map.loadout.changed.emit()
	check(MapLoadoutStore.save(map.loadout,map.inventory_save_path).is_empty(),"isolated save ready")
	var catalog := Catalog.new()
	catalog.legacy_path = map.inventory_save_path
	catalog.index_path = directory+"slots.json"
	catalog.manual_directory = directory
	map._open_save_browser()
	map.save_browser_controller.close()
	map.save_browser_controller.catalog_override = catalog
	await settle()
	for resolution: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await settle()
		for id: String in ["inventory","techniques","tasks","breakthrough","world","warehouse"]:
			open_panel(map,id)
			await settle()
			var panel := panel_for(map,id)
			check(panel!=null and panel.visible,id+" opens")
			if panel==null or not panel.visible: quit(1); return
			var title_visible: bool = map.status_header.map_title.visible
			var mode: int = panel.process_mode
			var position: Vector2 = map.travel.map_position
			var state: Dictionary = map.loadout.snapshot()
			var selected_book: String = map.technique_screen.selected_book_id
			await click(map.status_header.settings_button)
			check(map.is_system_menu_open(),id+" gear click opens system menu")
			if not map.is_system_menu_open(): quit(1); return
			var menu = map.system_menu_controller.menu
			check(panel.visible and panel.process_mode==Node.PROCESS_MODE_DISABLED,id+" remains visible with input suspended")
			map._process(2.0)
			await key(KEY_I)
			await key(KEY_R)
			await key(KEY_SPACE)
			check(map.is_system_menu_open() and panel.visible and map.loadout.snapshot()==state and map.travel.map_position==position,id+" menu blocks gameplay and fullscreen shortcuts")
			await click(menu.buttons.settings)
			check(is_instance_valid(map.system_menu_controller.settings) and not menu.visible,id+" settings opens above panel")
			await key(KEY_ESCAPE)
			check(not is_instance_valid(map.system_menu_controller.settings) and menu.visible and panel.visible,id+" settings Escape returns to menu")
			await click(menu.buttons.saves)
			check(map.is_save_browser_open() and not menu.visible,id+" save browser opens from menu")
			await key(KEY_ESCAPE)
			check(not map.is_save_browser_open() and menu.visible and panel.visible,id+" save Escape returns to menu")
			if id in ["inventory","world"] and DisplayServer.get_name()!="headless":
				await capture(id+"-menu-%d"%resolution.x)
			await key(KEY_ESCAPE)
			check(not map.is_system_menu_open() and panel.visible and panel.process_mode==mode,id+" menu Escape restores original panel processing")
			check(map.status_header.map_title.visible==title_visible and not map.player.is_playing(),id+" restores title and panel pause")
			check(map.technique_screen.selected_book_id==selected_book,id+" keeps selected technique")
			close_panel(map,id)
			await settle()
			check(not panel.visible,id+" can close normally afterwards")
	# Verify menu priority before breakthrough processing using an in-memory session.
	map.set_breakthrough_open(true)
	map.breakthrough_session.runtime = null
	check(map.breakthrough_session.start(),"in-memory breakthrough timer starts")
	var elapsed: int = map.breakthrough_session.elapsed_usec
	await click(map.status_header.settings_button)
	map._process(5.0)
	check(map.breakthrough_session.elapsed_usec==elapsed,"running breakthrough stops advancing while menu is open")
	await key(KEY_ESCAPE)
	map._process(0.1)
	check(map.breakthrough_session.elapsed_usec>elapsed,"running breakthrough resumes after menu closes")
	map.breakthrough_session.set_paused(true)
	map.set_breakthrough_open(false)
	await check_inventory_modals(map)
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("FULLSCREEN SYSTEM MENU: %d checks; %d failures"%[checks,failures])
	quit(1 if failures else 0)
