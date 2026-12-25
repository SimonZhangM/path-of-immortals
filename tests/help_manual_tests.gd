extends "res://tests/fullscreen_system_menu_tests.gd"

func run() -> void:
	create_timer(50).timeout.connect(func(): push_error("Help manual timed out"); quit(2))
	var snapshots := "--capture-manual" in OS.get_cmdline_user_args()
	if snapshots:
		directory = "res://tmp/help-manual-%d/" % Time.get_ticks_usec()
		DirAccess.make_dir_recursive_absolute(directory)
		print("Manual captures: ", directory)
	root.get_node("SavePlaytime").set_process(false)
	var prefs := root.get_node("GameSettings")
	prefs.apply_values({"background_pause":false,"background_mute":false,"auto_save":false})
	prefs.set_application_focus(true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = "user://help_manual_test.json"
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	await settle()
	check(map.startup_error.is_empty() and map.can_use_region_header_action(),"real map is active")
	await click(map.status_header.settings_button)
	var controller = map.system_menu_controller
	check(map.is_system_menu_open(),"gear opens menu")
	if not map.is_system_menu_open(): quit(1); return
	await click(controller.menu.buttons.help)
	var manual = controller.help_manual
	check(is_instance_valid(manual) and not controller.menu.visible,"help opens through enabled menu action")
	if not is_instance_valid(manual): quit(1); return
	check(manual.pages[manual.page_index].id=="map","exploration opens map instructions")
	var ids := ["basic", "map", "bag", "battle", "cultivation"]
	check(manual.tabs.size() == ids.size() and manual.dots.size() == ids.size(), "five tabs and page indicators")
	for i in ids.size():
		await click(manual.tabs[i])
		var page: Dictionary = manual.canvas.page
		check(manual.page_index == i and page.id == ids[i] and page.rows.size() == 3, "three steps on " + ids[i])
		check(manual.canvas.selected.resource_path == page.texture and manual.canvas.shot != null, "art for " + ids[i])
		if i == 0:
			check(manual.canvas.bindings.dialogue_continue == "空格", "dialogue key in body")
		if i == 1:
			check(manual.canvas.icons.size() == 4 and not manual.canvas.icons.has(null), "map legend")
		if i == 3:
			check(manual.canvas.detail != null and manual.canvas.bindings.speed_normal == "F2", "battle speed detail")
		if snapshots: await capture(ids[i])
	await key(KEY_RIGHT)
	check(manual.next_button.disabled and manual.page_index == 4, "last page boundary")
	await click(manual.previous_button)
	check(manual.page_index == 3, "previous arrow")
	await click(manual.next_button)
	check(manual.page_index == 4, "next arrow")
	await click(manual.dots[2])
	check(manual.page_index == 2, "indicator jumps directly to its page")
	await key(KEY_LEFT)
	check(manual.page_index == 1, "left arrow changes page")
	await key(KEY_RIGHT)
	check(manual.page_index == 2, "right arrow changes page")
	for down in [true, false]:
		var swipe := InputEventScreenTouch.new()
		swipe.position = Vector2(1020 if down else 810, 540)
		swipe.pressed = down
		root.push_input(swipe, true)
		await process_frame
	check(manual.page_index == 3, "horizontal swipe on the illustration")
	await key(KEY_HOME)
	await key(KEY_LEFT)
	check(manual.previous_button.disabled and manual.page_index == 0, "first page boundary")
	await key(KEY_END)
	await key(KEY_I)
	check(manual.page_index == 4 and not map.is_inventory_open(), "map shortcuts stay blocked")
	await key(KEY_ESCAPE)
	check(not is_instance_valid(controller.help_manual) and controller.menu.visible,"Escape returns only to system menu")
	await click(controller.menu.buttons.resume)
	map.set_inventory_open(true)
	await settle()
	check(map.is_inventory_open(), "inventory opens before help")
	if not map.is_inventory_open(): quit(1); return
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
	bindings.dialogue_continue = KEY_J
	check(prefs.apply_values({"bindings":bindings}).is_empty(),"assign alternative shortcut")
	await click(map.status_header.settings_button)
	await click(controller.menu.buttons.help)
	manual = controller.help_manual
	root.content_scale_size = Vector2i(2560, 1440)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.size = Vector2i(1280, 720)
	await settle()
	await click(manual.tabs[0])
	check(manual.page_index == 0 and manual.canvas.bindings.map_quick_save == "K" and manual.canvas.bindings.dialogue_continue == "J", "rebound footer and body at 720p")
	check(manual.get_global_rect().encloses(manual.canvas.get_global_rect()), "manual fits small window")
	if DisplayServer.get_name() != "headless":
		var ratio: float = manual.canvas.get_global_rect().size.y / manual.size.y
		check(ratio > 0.85 and ratio < 0.88, "720p increases the share of screen used for text")
	if snapshots: await capture("basic-rebound-720")
	await click(manual.dots[3])
	check(manual.page_index == 3 and manual.canvas.bindings.speed_normal == "F2", "map remap leaves battle keys intact")
	if snapshots: await capture("battle-720")
	await click(manual.close_button)
	await click(controller.menu.buttons.resume)
	map.deactivate_location()
	print("HELP_MANUAL: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
