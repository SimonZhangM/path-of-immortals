extends "res://tests/map_shortcuts_tests.gd"

func key_g() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_G
		event.physical_keycode = KEY_G
		event.pressed = pressed
		root.push_input(event, true)
	await settle()

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/shortcut-book-hover-20261129"
	DirAccess.make_dir_recursive_absolute(output)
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
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	await settle()
	map.set_process(false)
	map._location_active = true
	map.travel.paused = false
	var state: MapLoadoutState = map.loadout
	check(map.startup_error.is_empty(), "actual isolated map starts")
	state.knowledge.learned.clear()
	state.granted_rewards.clear()
	for id: String in state._owned.keys():
		if state.registry.library.books.has(state._owned[id]): state._owned.erase(id)
	state._owned["test.reading"] = "base.book.yinqijue"
	state.map_shortcuts = {"version":1,"collapsed":false,"unlocked":[BAG,BOOKS],"unread":[BOOKS],"observed":{"books":{"base.book.yinqijue":1}}}
	check(not state.map_shortcut_available("map_techniques"), "old unlocked flag does not bypass real-book gate")
	state.sync_map_shortcuts()
	map._sync_shortcut_visibility()
	var rail: Control = map.shortcut_bar
	await settle()
	check(not rail.buttons[BOOKS].visible and BOOKS not in state.map_shortcuts.unread, "reading-only book and old false unlock removed")
	check(not Shortcuts.facts(state).books.has("base.book.yinqijue"), "reading-only booklet excluded from book facts")
	map.set_technique_open(true)
	check(not map.is_technique_open(), "direct open blocked before genuine book")
	if DisplayServer.get_name() == "headless":
		await key_g()
		check(not map.is_technique_open(), "actual G key blocked before genuine book")
	var book_id: String = state.registry.library.books.keys()[0]
	state._owned["test.realbook"] = book_id
	state.changed.emit()
	await settle()
	check(rail.buttons[BOOKS].visible and state.map_shortcut_available("map_techniques"), "first genuine physical book unlocks icon and command")
	state._owned.erase("test.realbook")
	state.changed.emit()
	check(state.map_shortcut_available("map_techniques"), "genuine unlock remains after book leaves inventory")
	check(state.map_shortcuts.technique_book_acquired, "durable genuine acquisition marker")
	check(rail.hover_timer.wait_time == 1.0, "one-second delay")
	if DisplayServer.get_name() == "headless":
		await key_g()
		check(map.is_technique_open(), "actual G key opens after book acquisition")
		map.set_technique_open(false)
		map.travel.paused = false
		map._sync_shortcut_visibility()
		await settle()
		move(rail.buttons[BAG].get_global_rect().get_center())
		await create_timer(0.7).timeout
		check(not rail.tooltip.visible, "tooltip hidden before one second")
		await create_timer(0.4).timeout
		check(rail.tooltip.visible and rail.tooltip.title_label.text == "储物袋", "tooltip shown after one second")
		move(Vector2(700,500))
		await settle()
		check(not rail.tooltip.visible, "leaving dismisses tooltip")
		move(rail.buttons[BAG].get_global_rect().get_center())
		await create_timer(0.25).timeout
		move(Vector2(700,500))
		await create_timer(1.1).timeout
		check(not rail.tooltip.visible, "short hover cancels pending tooltip")
		var registry := ContentRegistry.new()
		check(registry.load_base_content(), "fresh character content")
		var created := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"林清", "surname":"", "given_name":"", "gender":"male", "root_selection":{"elements":["wood"]}}, registry)
		check(created.error.is_empty(), "formal character created")
		var formal: MapLoadoutState = created.state
		check(not formal.map_shortcut_available("map_techniques"), "formal new game has no technique access")
		check(MapLoadoutStore.claim_reward(formal,{"id":"base.map_reward.shortcut_reading","item_id":"base.book.yinqijue","quantity":1},"").is_empty() and not formal.map_shortcut_available("map_techniques"), "actual story booklet receipt does not unlock")
		check(MapLoadoutStore.claim_reward(formal,{"id":"base.map_reward.shortcut_realbook","item_id":book_id,"quantity":1},"").is_empty() and formal.map_shortcut_available("map_techniques"), "actual real-book receipt unlocks")
		var snapshot := formal.snapshot()
		check(MapLoadoutStore.save(formal, output + "/book-access.json").is_empty(), "acquisition marker saves")
		formal.map_shortcuts = {}
		check(MapLoadoutStore.load_into(formal, output + "/book-access.json").is_empty() and formal.map_shortcut_available("map_techniques") and formal.map_shortcuts.technique_book_acquired, "acquisition marker survives disk reload")
		snapshot.map_shortcuts.erase("technique_book_acquired")
		check(formal.restore(snapshot).is_empty() and formal.map_shortcuts.technique_book_acquired, "old genuine book save migrates")
	else:
		for resolution in [Vector2i(1920,1080), Vector2i(2560,1440)]:
			root.size = resolution
			await settle()
			for entry: Dictionary in Shortcuts.config.entries:
				var hint = rail.tooltip
				hint.present(entry)
				hint.position = Vector2(110,300) * (resolution.x / 1920.0)
				await settle()
				check((hint.title_label.get_theme_font("font") as FontVariation).variation_embolden > 0, "bold title " + entry.title)
				check(hint.body_label.get_line_count() == 1, "description fits one line " + entry.title)
				check(hint.body_label.get_global_rect().end.y < hint.get_global_rect().end.y - 3, "text inside lower border " + entry.title)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(output + "/%s-%d.png" % [entry.action,resolution.x])
	map.queue_free()
	await settle()
	print("SHORTCUT BOOK / HOVER: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
