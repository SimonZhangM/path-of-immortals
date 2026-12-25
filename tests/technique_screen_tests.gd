extends "res://tests/fixtures/shop_test_base.gd"

func key(code: Key, repeated := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	event.echo = repeated
	root.push_input(event, true)
	await settle()

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(2560, 1440)
	if DisplayServer.get_name() != "headless":
		await preview()
		return
	for scene_path in ["res://scenes/maps/qingshihewan.tscn", "res://scenes/maps/qingshizhen.tscn"]:
		var map = load(scene_path).instantiate()
		map.inventory_save_path = ""
		map.defer_map_music = true
		root.add_child(map)
		await settle()
		check(map.startup_error.is_empty(), "map startup: " + scene_path)
		if not map.startup_error.is_empty(): quit(1); return
		for id in map.loadout.registry.library.books: map.loadout.knowledge.admit(map.loadout.registry.library,id)
		map.loadout.sync_map_shortcuts()
		map.loadout.mark_map_shortcut_read("map_techniques")
		var before: Dictionary = map.loadout.snapshot().duplicate(true)
		await key(KEY_G)
		check(map.is_technique_open(), "G opens technique screen")
		check(not map.is_inventory_open(), "inventory stays closed")
		check(map.calendar_readout.visible, "technique screen shares inventory calendar")
		check(not map.status_header.map_title.visible, "travel title hidden")
		await key(KEY_G, true)
		check(map.is_technique_open(), "held G does not close repeatedly")
		await key(KEY_I)
		check(not map.is_technique_open() and map.is_inventory_open(), "I switches directly to inventory")
		map.inventory_screen.search_box.grab_focus()
		await key(KEY_G)
		check(map.is_inventory_open() and not map.is_technique_open(), "typing G in search does not switch")
		map.inventory_screen.search_box.text = ""
		map.inventory_screen.search_box.release_focus()
		await key(KEY_G)
		check(map.is_technique_open() and not map.is_inventory_open(), "G switches directly to techniques")
		var screen = map.technique_screen
		for viewport_size in [Vector2i(1920,1080), Vector2i(2560,1440), Vector2i(2560,1080)]:
			root.size = viewport_size
			await settle()
			check(valid_sidebar(screen), "sidebar includes title, return, categories and 35 book cards")
		root.size = Vector2i(2560,1440)
		await settle()
		if DisplayServer.get_name() != "headless" and scene_path.contains("qingshihewan"):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/technique-screen.png")
		var position: Vector2 = map.travel.map_position
		map._process(10.0)
		check(map.travel.map_position == position, "map travel does not advance while open")
		await key(KEY_G)
		check(not map.is_technique_open(), "G closes technique screen")
		await key(KEY_G)
		await key(KEY_ESCAPE)
		check(not map.is_technique_open(), "Esc returns to map")
		map.set_inventory_open(true)
		map.loadout.revision += 1
		map.inventory_save_path = "res://artifacts/missing-technique-test-directory/save.json"
		await key(KEY_G)
		check(map.is_inventory_open() and not map.is_technique_open(), "failed save keeps inventory open")
		for child in map.get_children():
			if child is AcceptDialog: child.queue_free()
		map.inventory_save_path = ""
		await settle()
		await key(KEY_G)
		check(not map.is_inventory_open() and map.is_technique_open(), "successful save permits direct switch")
		await click(screen.return_button)
		check(not map.is_technique_open() and not map.is_inventory_open(), "return button goes back to travel")
		map.event_state.phase = "rest"
		map.event_state.active_id = "test.active_event"
		map.set_technique_open(true)
		check(not map.is_technique_open(), "active event blocks technique screen")
		map.event_state.phase = ""
		map.event_state.active_id = ""
		map.set_process(false)
		var edge: Dictionary = map.travel.adjacency[map.travel.current_node_id][0]
		map.travel.request_destination(edge.to)
		map._process(0.01)
		check(map.travel.mode != "idle", "fixture starts a real route")
		position = map.travel.map_position
		await key(KEY_G)
		map._process(0.1)
		check(map.travel.map_position == position, "G pauses an in-progress journey")
		await key(KEY_ESCAPE)
		map._process(0.01)
		check(map.travel.map_position != position, "Esc resumes the same journey")
		check(map.loadout.snapshot() == before, "browsing does not mutate player data")
		map.travel.stop_at_current_node()
		await special_contexts(map, scene_path)
		map.queue_free()
		await settle()
	print("TECHNIQUE SCREEN: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func preview() -> void:
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "actual map starts")
	for id in map.loadout.registry.library.books: map.loadout.knowledge.admit(map.loadout.registry.library,id)
	map.set_inventory_open(true)
	await settle()
	var calendar_caption: String = map.calendar_readout.caption.text
	map.set_inventory_open(false)
	map.set_technique_open(true)
	await settle()
	var screen = map.technique_screen
	check(valid_sidebar(screen), "sidebar includes title, return, categories and 35 book cards")
	check(map.calendar_readout.visible, "date shown in techniques")
	check(map.calendar_readout.caption.text == calendar_caption, "same actual game date")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://artifacts/technique-screen.png")
	map.set_technique_open(false)
	check(map.calendar_readout.visible, "date retained in shared travel header")
	print("TECHNIQUE SCREEN STATIC: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func valid_sidebar(screen: MapTechniqueScreen) -> bool:
	if not (screen.title_art.is_visible_in_tree() and screen.return_button.is_visible_in_tree() and screen.primary_button.is_visible_in_tree()): return false
	if screen.category_buttons.size() != 7 or screen.book_cards.size() != 35: return false
	for tab in screen.category_buttons:
		if tab.disabled or screen.book_cards.filter(func(card): return card.element_id == tab.get_meta("element_id")).size() != 5: return false
	var selected := screen.book_cards.filter(func(card): return card.button_pressed)
	return selected.size() == 1 and selected[0].book_id == screen.selected_book_id and screen.book_cards.filter(func(card): return card.visible).size() == 5

func special_contexts(map: Node, scene_path: String) -> void:
	var home := scene_path.contains("qingshizhen")
	var point := "base.map.quyu.qingshizhen.point.n03" if home else "base.map.quyu.qingshihewan.point.n32"
	map.travel.current_node_id = point
	map.travel.map_position = map.travel.node_positions[point]
	map.travel.stop_at_current_node()
	if not home:
		check(not map._try_start_event(point, "click", true), "N32 stays locked before the story unlock")
		map.loadout.narrative.flags[RiverQuest.CULTIVATION_UNLOCKED_FLAG] = true
	check(map._try_start_event(point, "click", true), "open real home/cultivation context")
	if home:
		map._open_home_warehouse()
		await settle()
		await key(KEY_I)
		check(map.is_inventory_open() and map.inventory_screen.warehouse_id.is_empty() and not map.event_state.is_active(), "warehouse I opens normal inventory and closes rest context")
		map.set_inventory_open(false)
		map._try_start_event(point, "click", true)
		map._open_home_warehouse()
		await key(KEY_G)
		check(map.is_technique_open() and not map.is_inventory_open() and not map.event_state.is_active(), "warehouse G opens techniques and closes rest context")
		await click(map.technique_screen.return_button)
		check(not map.is_technique_open() and not map.travel.paused, "warehouse switch can return to travel")
	else:
		map._request_cultivation("balanced", 15)
		map._open_cultivation_inventory()
		await key(KEY_G)
		check(map.is_technique_open() and map._cultivation_adjusting and not map.cultivation_progress_dialog.visible, "cultivation context retained while switching to techniques")
		await key(KEY_I)
		check(map.is_inventory_open() and map._cultivation_adjusting, "switch back retains cultivation context")
		await key(KEY_G)
		await click(map.technique_screen.return_button)
		check(map.cultivation_progress_dialog.visible and not map.is_technique_open() and not map._cultivation_adjusting, "return button restores cultivation parent")
		map._close_cultivation()
