extends "res://tests/fullscreen_system_menu_tests.gd"

func run() -> void:
	create_timer(50).timeout.connect(func(): push_error("Help manual timed out"); quit(2))
	directory = "res://artifacts/help-manual-integration-20261202/"
	DirAccess.make_dir_recursive_absolute(directory)
	root.get_node("SavePlaytime").set_process(false)
	var prefs := root.get_node("GameSettings")
	prefs.apply_values({"background_pause":false,"background_mute":false,"auto_save":false})
	prefs.set_application_focus(true)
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
	check(map.startup_error.is_empty(),"real map starts")
	await click(map.status_header.settings_button)
	var controller = map.system_menu_controller
	check(map.is_system_menu_open(),"gear opens menu")
	if not map.is_system_menu_open(): quit(1); return
	await click(controller.menu.buttons.help)
	var manual = controller.help_manual
	check(is_instance_valid(manual) and not controller.menu.visible,"help opens through enabled menu action")
	if not is_instance_valid(manual): quit(1); return
	check(manual.pages[manual.page_index].id=="map","exploration opens map instructions")
	check(manual.tabs.size()==9,"nine tabs")
	for i in manual.tabs.size():
		await click(manual.tabs[i])
		check(manual.page_index==i and manual.art.texture.resource_path==manual.pages[i].texture,"tab displays its approved texture "+str(i))
	check(not manual.binding_text.visible,"default bindings use approved artwork")
	await key(KEY_LEFT)
	check(manual.pages[manual.page_index].id=="enhancement","left arrow changes page")
	await key(KEY_RIGHT)
	await key(KEY_I)
	check(manual.pages[manual.page_index].id=="saves" and not map.is_inventory_open(),"map shortcuts stay blocked")
	await key(KEY_ESCAPE)
	check(not is_instance_valid(controller.help_manual) and controller.menu.visible,"Escape returns only to system menu")
	await click(controller.menu.buttons.resume)
	map.set_inventory_open(true)
	await settle()
	await click(map.status_header.settings_button)
	await click(controller.menu.buttons.help)
	manual = controller.help_manual
	check(is_instance_valid(manual) and manual.pages[manual.page_index].id=="bag","inventory opens bag instructions")
	if not is_instance_valid(manual): quit(1); return
	await click(manual.close_button)
	check(controller.menu.visible and map.inventory_screen.process_mode==Node.PROCESS_MODE_DISABLED,"corner close retains suspended inventory")
	await click(controller.menu.buttons.resume)
	check(map.is_inventory_open() and map.inventory_screen.can_process(),"resume restores original panel")
	map.set_inventory_open(false)
	var bindings: Dictionary = prefs.value("bindings")
	bindings.map_quick_save = KEY_K
	check(prefs.apply_values({"bindings":bindings}).is_empty(),"assign alternative shortcut")
	await click(map.status_header.settings_button)
	await click(controller.menu.buttons.help)
	manual = controller.help_manual
	root.size = Vector2i(1280,720)
	await settle()
	await click(manual.tabs[8])
	check(manual.page_index==8 and manual.binding_text.visible and manual.binding_text.bindings.map_quick_save=="K","custom binding and scaled hotspot")
	await click(manual.tabs[6])
	check(not manual.binding_text.visible,"page without shortcuts uses original art")
	await capture("alchemy-720")
	await click(manual.close_button)
	await click(controller.menu.buttons.resume)
	map.deactivate_location()
	print("HELP_MANUAL: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
