extends "res://tests/save_position_snapshot_tests.gd"

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	root.get_node("GameSettings").apply_values({"background_pause":false,"auto_save":false,"quick_save":false})
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0, true)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "base content loads")
	var made := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"方观岳","gender":"male","root_selection":{"elements":["water"]}}, registry)
	check(made.error.is_empty(), "isolated character ready")
	if not made.error.is_empty(): quit(1); return
	var dir := "res://artifacts/save-registration-preview/%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir)
	Slots.auto_path = dir + "auto.json"
	var catalog := Catalog.new()
	catalog.index_path = dir + "slots.json"
	catalog.legacy_path = Slots.auto_path
	catalog.manual_directory = dir
	var map_id := "base.map.quyu.xiyuanyaopo"
	made.state.set_map_location(map_id, map_id + ".point.n08")
	var snapshot := Meta.stamp(made.state.snapshot(), "")
	snapshot.save_info.save_kind = "quick"
	check(Files.write(Slots.quick_path(), snapshot) == OK, "isolated quick checkpoint")
	var start = preload("res://scenes/entry/start_menu.tscn").instantiate()
	start.continue_fallback_path = Slots.auto_path
	root.add_child(start)
	current_scene = start
	while start.entrance.active: await process_frame
	start.continue_button.pressed.emit()
	while is_instance_valid(start) or root.has_node("GameLoadingOverlay"): await process_frame
	var map = current_scene
	await settle()
	check(map.startup_error.is_empty() and map.definition.id == map_id and map.inventory_save_path == Slots.working_path(), "Continue opens the rendered map and adopts the working save")
	map._ensure_save_browser_controller().catalog_override = catalog
	map._open_system_menu()
	map.system_menu_controller.menu.action_requested.emit("saves")
	var browser = map.save_browser_controller.browser
	var path: String = catalog.next_manual_slot().path
	check(browser.entries[browser.selected_index].path == path and not browser.back_button.disabled, "system save browser selects writable empty slot")
	var notices: Array[String] = []
	var capture := root.get_node("SavePreviewCapture")
	var on_ready := func(saved_path: String): notices.append(saved_path)
	capture.preview_ready.connect(on_ready)
	var state_before: Dictionary = map.loadout.snapshot()
	check(DirAccess.make_dir_absolute(catalog.index_path + ".tmp") == OK, "block only catalog registration")
	browser.back_button.pressed.emit()
	check(browser.message.visible and browser.message.text.contains("登记失败"), "failure reaches the player")
	check(capture.pending == 1 and not FileAccess.file_exists(path), "capture queued but JSON rolled back before the drawing frame")
	await settle()
	var prefix := path.get_file() + ".preview-"
	var files := Array(DirAccess.get_files_at(dir))
	check(not files.any(func(name: String): return name.begins_with(prefix)) and notices.is_empty(), "finished asynchronous capture leaves no sidecar or ready signal")
	check(not FileAccess.file_exists(catalog.index_path) and not FileAccess.file_exists(path+".bak") and map.loadout.snapshot()==state_before, "registration failure preserves the live model and empty slot")
	check(DirAccess.remove_absolute(catalog.index_path + ".tmp") == OK, "same index writable again")
	browser.back_button.pressed.emit()
	check(capture.pending == 1 and browser.picture.texture == null, "new slot stays empty until its first position screenshot")
	await settle()
	check(catalog.paths().has(path) and FileAccess.file_exists(path) and notices==[path], "retry registers the same slot with exactly one completed capture")
	check(Preview.find(path)==Preview.image_path(path,FileAccess.get_sha256(path)) and FileAccess.file_exists(Preview.find(path)), "WebP matches the committed JSON")
	var first_picture: Texture2D = browser.picture.texture
	check(first_picture is ImageTexture, "registered slot shows the first position screenshot")
	browser.back_button.pressed.emit()
	browser.overwrite_dialog.confirmed.emit()
	check(capture.pending == 1 and browser.picture.texture == first_picture, "overwrite keeps the displayed screenshot while the new capture renders")
	await settle()
	check(browser.picture.texture is ImageTexture and browser.picture.texture != first_picture, "completed overwrite swaps directly to the new screenshot")
	browser.back_button.pressed.emit()
	browser.overwrite_dialog.confirmed.emit()
	browser.select(0)
	var quick_picture: Texture2D = browser.picture.texture
	check(quick_picture != null and quick_picture == browser._texture(browser.entries[0].picture), "switching to the legacy quick slot shows its regional illustration")
	await settle()
	check(browser.picture.texture == quick_picture, "late manual capture leaves the selected quick slot alone")
	capture.preview_ready.disconnect(on_ready)
	map.save_browser_controller.close()
	map.system_menu_controller.close()
	map.deactivate_location()
	map.queue_free()
	current_scene = null
	print("SAVE_REGISTRATION_PREVIEW: %d checks, %d failures" % [checks,failures])
	finish.call_deferred()
