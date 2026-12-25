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
	directory = preload("res://tests/fixtures/isolated_save.gd").begin()
	if directory.is_empty():
		quit(1)
		return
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
	for resolution: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await settle()
		check(page.size==Vector2(resolution),"character canvas fills viewport")
		check(header.z_index>page.z_index,"header draws above character artwork")
		check(not page._has_point(Vector2(500,20)) and page._has_point(page.size*0.5),"page excludes header and blocks body")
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
	map._ensure_event_views()
	map.chest_observation_dialog.show()
	await key(KEY_C)
	map._open_shortcut("map_character")
	check(not map.is_character_open(), "visible modal without an active event blocks C and shortcut alike")
	map.chest_observation_dialog.hide()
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
	_test_progress(map)
	await _test_read_retry(map)
	Meta.stop()
	root.size = Vector2i(1920,1080)
	await settle()
	await _test_primary_jump(map)
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("CHARACTER_PANEL: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _test_progress(map: Node) -> void:
	var actor: MapPlayerStatus = map.player_status
	var header: MapStatusHeader = map.status_header
	var bar: Control = map.character_screen.rank_progress
	var original := actor.growth
	var growth := CultivationGrowth.initial(0)
	growth.progress = 9999
	actor.apply_growth(growth)
	check(header.cultivation_caption.text == "修为 99%" and header.values.cultivation.text == "99.99/100", "not full at the last hundredth")
	check(bar.tooltip_text.begins_with("本境进度 99%") and bar.tooltip_text.contains("引气准备") and bar.tooltip_text.contains("还需 0.01"), "mortal tooltip agrees")
	growth.progress += 1
	actor.apply_growth(growth)
	check(header.cultivation_caption.text == "修为 100%" and bar.tooltip_text.contains("100%"), "full only at the threshold")
	growth.realm = 1
	growth.layer = 10
	growth.progress = 0
	actor.apply_growth(growth)
	check(bar.tooltip_text.contains("100%") and bar.tooltip_text.contains("突破准备") and header.cultivation_caption.text == "修为 0%", "realm completion and breakthrough preparation are separate")
	growth.realm = 5
	actor.apply_growth(growth)
	check(actor.cultivation_required == 0 and header.values.cultivation.text == "已圆满" and bar.tooltip_text.contains("修为已圆满"), "terminal realm has no target")
	var session := MapCultivationSession.new()
	session.player = actor
	session.loadout = map.loadout
	session.refresh_records()
	check(session.cultivation_progress.target == 0 and session.cultivation_progress.ratio == 1.0 and session.cultivation_progress.caption == "修为已圆满", "terminal training readout stays full without a fabricated target")
	actor.apply_growth(original)

func _test_read_retry(map: Node) -> void:
	var snapshot: Dictionary = map.loadout.snapshot()
	var id := "base.map_shortcut.character"
	snapshot.map_shortcuts.unlocked.erase(id)
	snapshot.map_shortcuts.unread.erase(id)
	var path: String = map.inventory_save_path
	check(map.loadout.restore(snapshot).is_empty() and id in map.loadout.map_shortcuts.unread and map._save_loadout(true).is_empty(), "legacy shortcut is newly available")
	var before := FileAccess.get_sha256(path)
	var blocker := ProjectSettings.globalize_path(path + ".tmp")
	if DirAccess.make_dir_absolute(blocker) != OK:
		check(false, "create write blocker")
		return
	await key(KEY_C)
	check(map.is_character_open() and map.status_header._save_notice.is_visible_in_tree() and map.status_header._save_notice.text == map.SHORTCUT_SAVE_WARNING, "read failure is visible and nonblocking")
	check(before == FileAccess.get_sha256(path) and map.loadout.revision != map._saved_loadout_revision, "failed read marker stays dirty")
	await key(KEY_ESCAPE)
	check(DirAccess.remove_absolute(blocker) == OK, "restore write access")
	await key(KEY_C)
	check(map._saved_loadout_revision == map.loadout.revision and id not in Files.read(path).map_shortcuts.unread, "reopen retries the read marker")
	check(not map.status_header._save_notice.is_visible_in_tree(), "retry clears warning")
	await key(KEY_ESCAPE)

func _test_primary_jump(map: Node) -> void:
	const Memory = preload("res://scripts/map/map_technique_view_memory.gd")
	const PRIMARY := "base.cultivation_book.metal_01"
	const BROWSED := "base.cultivation_book.water_02"
	const GUIDE := "base.map_item.training_guide_stone"
	var state: MapLoadoutState = map.loadout
	var raw := state.snapshot()
	raw.growth = CultivationGrowth.initial(1)
	raw.growth.roots = ["metal", "water"]
	raw.board_id = "base.board.bag"
	raw.owned_units = {"metal":PRIMARY, "water":BROWSED, "guide":GUIDE}
	raw.unit_enhancements = {}
	raw.placements = [{"instance_id":"guide", "item_id":GUIDE, "cell":[0,0]}]
	raw.learning = {"version":1, "learned":{}, "practice":{}, "primary_book_id":PRIMARY}
	for id in [PRIMARY,BROWSED]:
		raw.learning.learned[id] = {"level":0, "admitted":true, "branches":{}}
	raw.narrative.flags[RiverQuest.CULTIVATION_UNLOCKED_FLAG] = true
	check(state.restore(raw).is_empty(), "restore two learned books")
	map.player_status.apply_growth(state.growth)
	var path := directory + "jump.json"
	map.inventory_save_path = path
	check(map._save_loadout(true).is_empty(), "isolated book preference fixture")
	await key(KEY_G)
	var screen = map.technique_screen
	check(map.is_technique_open() and screen.focus_book(BROWSED), "choose non-primary book")
	check(Memory.read_book(path,state.registry.library)==BROWSED, "explicit browsing persists")
	await key(KEY_ESCAPE)
	var point: String = map.event_registry.events["base.map_event.qingshihewan.cultivation_n32"].point_id
	map.travel.current_node_id = point
	check(map._start_registered_event(point, "arrival", true), "enter N32")
	map.cultivation_dialog.mode_buttons[1].pressed.emit()
	await settle()
	map.cultivation_dialog.start_button.pressed.emit()
	await settle()
	var session = map.cultivation_session
	check(session != null and session.active, "training starts")
	if session == null: return
	map.cultivation_progress_dialog.board_button.pressed.emit()
	await settle()
	await key(KEY_C)
	var jump: Button = map.character_screen.technique_jump_button
	check(jump.is_visible_in_tree() and not jump.disabled, "character exposes primary jump")
	await click(jump)
	await settle()
	check(map.is_technique_open() and not map.is_character_open() and map._cultivation_adjusting, "jump keeps training parent")
	check(session.paused and not map.cultivation_progress_dialog.visible, "training stays suspended behind book")
	check(screen.selected_book_id==PRIMARY and screen.overview.selected_book_id==PRIMARY and screen.selected_element_id=="base.element.metal", "primary book, overview and filter agree")
	check(Memory.read_book(path,state.registry.library)==BROWSED, "temporary focus leaves browsing preference alone")
	await key(KEY_ESCAPE)
	check(map.cultivation_progress_dialog.visible and not map._cultivation_adjusting and session.active, "Escape restores training once")
	await key(KEY_ESCAPE)
	await key(KEY_G)
	check(map.is_technique_open() and screen.selected_book_id==BROWSED and screen.selected_element_id=="base.element.water", "G reopens previous book and filter")
	await key(KEY_C)
	jump.pressed.emit()
	check(map.is_technique_open() and screen.selected_book_id==PRIMARY, "ordinary character jump also opens primary")
	await key(KEY_C)
	var no_primary := state.snapshot()
	no_primary.learning.primary_book_id = ""
	check(state.restore(no_primary).is_empty(), "load without a primary")
	jump.pressed.emit()
	check(map.is_technique_open() and screen.selected_book_id==BROWSED, "unassigned primary keeps previous book")
	await key(KEY_ESCAPE)
