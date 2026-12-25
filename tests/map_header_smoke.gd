extends SceneTree

var checks := 0
var failures := 0
var screen: Control
var directory: String

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	directory = preload("res://tests/fixtures/isolated_save.gd").begin()
	if directory.is_empty():
		quit(1)
		return
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	root.get_node("GameSettings").set_application_focus(true)
	root.get_node("SavePlaytime").set_process(false)
	MapEventState.session_completed.clear()
	var registry := ContentRegistry.new()
	_check(registry.load_base_content(), "load formal starter content")
	var made := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"张辰宇", "gender":"male", "root_selection":{"elements":["metal","water"]}}, registry)
	_check(made.error.is_empty(), "create mortal hero")
	var actor: MapLoadoutState = made.state
	QuestStory.story(actor).wake_pending = false
	screen = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	screen.inventory_save_path = directory + "header.json"
	screen.defer_map_music = true
	screen.arrival_point_id = "base.map.quyu.qingshihewan.point.n30"
	_check(MapLoadoutStore.save(actor, screen.inventory_save_path).is_empty(), "seed header save")
	root.add_child(screen)
	await _settle()
	screen.set_process(false)
	_check(screen.startup_error.is_empty(), "map header initializes without starting battle")
	var header: MapStatusHeader = screen.status_header
	var board: BoardLayout = screen.loadout.registry.get_board("base.board.bag")
	var character: Dictionary = screen.loadout.registry.get_character("base.character.chen_yu")
	_check(character.max_hp == 50 and character.max_stamina == 50 and board.resource_bonus("hp") == 5 and board.resource_bonus("stamina") == 5 and board.resource_bonus("spirit") == 0, "board bonuses do not rewrite character base attributes")
	var member := PartyMemberState.new(screen.player_status.character_definition, screen.loadout.registry)
	member.hp = 1
	member.reset_resources()
	member.reset_resources()
	_check(member.hp == 55 and member.stamina == 55 and member.spirit == 0 and member.maximum("hp") == 55, "battle initialization and repeated resets apply board bonuses once")
	var board_raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/boards/bag.json"))
	board_raw.resource_bonuses.hp = -1
	_check(not BoardLayout.validate(board_raw), "board rejects invalid bonus amounts")
	board_raw.erase("resource_bonuses")
	_check(BoardLayout.validate(board_raw) and BoardLayout.new(board_raw).resource_bonus("hp") == 0, "older boards without bonuses remain valid and default to zero")
	_check(header.get_parent() == screen and header.is_visible_in_tree(), "header is persistent outside map transform")
	_check(header.hero_name.text == "张辰宇" and header.hero_rank.text == "凡人", "map identity uses actual character cultivation rank")
	_check(header.calendar_readout.caption.text == "青鹿年·正月·初一", "new game header separates year, month and day")
	_check(header.spirit_stones.text == "灵石" and header.experience.text == "历练" and header.spirit_stones_value.text == "0" and header.experience_value.text == "0", "currency and experience display configured zero values")
	_check(header.settings_button != null and header.settings_button.tooltip_text == "系统菜单" and header.settings_button.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "left header edge exposes the system menu button with a simple hint")
	_check(header.tasks_button != null and header.tasks_button.tooltip_text == "任务追踪（F）" and header.tasks_button.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "right header edge exposes the task tracker button with a simple hint")
	for pair in [[0,"0"], [999,"999"], [1000,"0.1万"], [9999,"0.9万"], [10000,"1万"], [123456,"12.3万"], [9999999,"999万"], [10000000,"0.1亿"], [100000000,"1亿"], [99900000000,"999亿"], [MapLoadoutState.MAX_INTEGER,"999亿"]]:
		screen.player_status.spirit_stones = pair[0]
		header.refresh()
		_check(header.spirit_stones_value.text == pair[1] and header.spirit_stones_value.tooltip_text == "灵石 " + str(pair[0]), "compact stones and exact tooltip " + str(pair[0]))
	screen.player_status.experience = CultivationGrowth.MAX_EXPERIENCE
	header.refresh()
	await _settle()
	for label: Label in [header.spirit_stones_value, header.experience_value]:
		_motion(label.get_global_rect().get_center(), Vector2.ZERO, 0)
		await process_frame
		_check(root.gui_get_hovered_control() == label and label.get_global_rect().end.x < header.tasks_button.get_global_rect().position.x, "balance hover clear of adjacent buttons")
	_check(header.experience_value.tooltip_text == "历练 100000000000", "exact experience available")
	screen.player_status.spirit_stones = 0
	screen.player_status.experience = 0
	header.refresh()
	_motion(header.settings_button.get_global_rect().get_center(), Vector2.ZERO, 0)
	await process_frame
	_check(root.gui_get_hovered_control() == header.settings_button, "settings button receives hover directly")
	_motion(header.tasks_button.get_global_rect().get_center(), Vector2.ZERO, 0)
	await process_frame
	_check(root.gui_get_hovered_control() == header.tasks_button, "task-list button receives hover directly")
	for key in ["hp", "stamina", "spirit"]:
		_check(header.values[key].text == ("0/0" if key == "spirit" else "55/55"), "initial resource from character plus equipped board: " + key)
	screen.player_status.set_resource("spirit", 5)
	_check(header.values.spirit.text == "0/0" and header.bars.spirit.ratio == 0, "mortal zero spirit cap remains empty even after attempted restoration")
	_check(header.values.cultivation.text == "0/100" and header.bars.cultivation.value == 0, "authored cultivation preview has no automatic progress")
	_check(header.cultivation_caption.text == "修为 0%", "cultivation percentage follows caption with one space")
	screen.player_status.cultivation_progress = 25
	screen.player_status.changed.emit()
	_check(header.cultivation_caption.text == "修为 25%" and header.values.cultivation.text == "25/100" and header.bars.cultivation.value == 25, "cultivation percentage, value and bar refresh from the same state")
	screen.player_status.cultivation_progress = 0
	screen.player_status.changed.emit()
	screen.player_status.set_resource("hp", 23)
	_check(header.values.hp.text == "23/55" and header.bars.hp.value == 23, "state changes refresh label and fill together")
	screen.player_status.set_resource("hp", 200)
	_check(header.values.hp.text == "55/55", "resource updates respect authoritative maximum")
	var original_camera: Vector2 = screen.content.position
	var original_zoom: float = screen.zoom_factor
	var original_destination: String = screen.travel.destination_id
	_button(MOUSE_BUTTON_LEFT, true, Vector2(600, 35))
	_motion(Vector2(680, 40), Vector2(80, 5), MOUSE_BUTTON_MASK_LEFT)
	_button(MOUSE_BUTTON_LEFT, false, Vector2(680, 40))
	_button(MOUSE_BUTTON_WHEEL_UP, true, Vector2(600, 35))
	_check(screen.content.position == original_camera and screen.zoom_factor == original_zoom and screen.travel.destination_id == original_destination, "header clicks, drags and wheel cannot operate map underneath")
	var header_position := header.get_global_rect()
	var title_position := header.map_title.get_global_rect()
	_button(MOUSE_BUTTON_LEFT, true, Vector2(900, 500))
	_motion(Vector2(940, 530), Vector2(40, 30), MOUSE_BUTTON_MASK_LEFT)
	_button(MOUSE_BUTTON_LEFT, false, Vector2(940, 530))
	_button(MOUSE_BUTTON_WHEEL_UP, true, Vector2(900, 500))
	_check(screen.zoom_factor > original_zoom and screen.content.position != original_camera, "ordinary map pan and zoom still work")
	_check(header.get_global_rect() == header_position, "map pan and zoom never move or scale header")
	_check(header.map_title.get_global_rect() == title_position, "hanging map title stays fixed during pan and zoom")
	for dimensions in [Vector2i(1920, 1080), Vector2i(1280, 800)]:
		root.size = dimensions
		await _settle()
		var view: Control = screen.map_viewport
		_check(header.map_title.is_visible_in_tree() and is_equal_approx(header.get_map_title_art_rect().size.aspect(), 180.0 / 948.0), "hanging map title uses normalized visible artwork size")
		_check(view.clip_contents and screen.content.get_parent() == view, "map renders only inside its independent clipped viewport")
		_check(is_equal_approx(view.position.y, header.size.y) and view.get_rect().end.is_equal_approx(screen.size), "map starts immediately below gold rule and reaches screen bottom")
		_check(is_equal_approx(view.position.y, header.CONNECTION_Y * header.content.scale.y), "map boundary uses gold rule, not protruding head3 ornament")
		var below_line := Vector2(2, header.CONNECTION_Y + 8)
		_check(not Geometry2D.is_point_in_polygon(below_line, header.fill.polygon) and not Geometry2D.is_point_in_polygon(Vector2(1900, below_line.y), header.fill.polygon), "no added background below gold rule, including head3 lower left")
		_check(screen._node_at(Vector2(900, view.position.y - 1)).is_empty(), "reserved header region has no selectable map nodes")
		var start: Vector2 = header.left_art.position + header.LEFT_TIP * header.left_art.size.x / header.LEFT_REGION.size.x
		_check(header._has_point(Vector2(1918, start.y - 2) * header.content.scale), "header fills lower right gaps through straight baseline")
		_check(header.settings_button.get_global_rect().end.y <= header.get_global_rect().end.y + 0.01 and header.tasks_button.get_global_rect().end.x <= header.get_global_rect().end.x + 0.01, "utility buttons stay inside the header edges at supported sizes")
		await _capture("map_header_%dx%d" % [dimensions.x, dimensions.y])
	root.size = Vector2i(1920, 1080)
	await _settle()
	# The bridge no longer starts dialogue. Exercise the modal itself without changing world progress.
	var sample := DeerRestQuest.event("deer")
	sample.id = "test.header.dialogue"
	sample.erase("illustration")
	sample.lines = sample.lines.slice(0, 2)
	sample.line_speakers = sample.line_speakers.slice(0, 2)
	var events := MapEventRegistry.new()
	events.events[sample.id] = sample
	_check(screen.dialogue.prepare(events).is_empty(), "prepare two-line modal")
	screen.event_state._active_snapshot = sample
	screen.event_state.active_id = sample.id
	screen.event_state.phase = "dialogue"
	screen._present_event_progress()
	await _settle()
	_check(screen.dialogue.visible and header.is_visible_in_tree() and header.z_index > screen.dialogue.z_index, "header stays visible above dialogue overlay")
	screen.dialogue.playback.finish_reveal()
	var dialogue_line_before_header_click: int = screen.event_state.line_index
	_click(header.spirit_stones_value.get_global_rect().get_center())
	_check(screen.event_state.line_index == dialogue_line_before_header_click + 1, "click on visible header advances active modal dialogue")
	await _capture("map_header_dialogue")
	screen.dialogue.playback.finish_reveal()
	_click(header.experience_value.get_global_rect().get_center())
	await _settle()
	_check(not screen.dialogue.visible and header.is_visible_in_tree(), "header remains after dialogue completion")
	var camera_after: Vector2 = screen.content.position
	_button(MOUSE_BUTTON_WHEEL_UP, true, Vector2(600, 35))
	_check(screen.content.position == camera_after, "header map input guard resumes after modal closes")
	screen.queue_free()
	await process_frame
	MapEventState.session_completed.clear()
	print("MAP HEADER RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _settle() -> void:
	for i in 4:
		await process_frame

func _capture(file_name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(directory + file_name + ".png") == OK, "capture " + file_name)

func _click(point: Vector2) -> void:
	_button(MOUSE_BUTTON_LEFT, true, point)
	_button(MOUSE_BUTTON_LEFT, false, point)

func _button(index: MouseButton, pressed: bool, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.pressed = pressed
	event.position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and index == MOUSE_BUTTON_LEFT else 0
	root.push_input(event, true)
	if pressed and index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		event.pressed = false
		root.push_input(event, true)

func _motion(point: Vector2, relative: Vector2, buttons: int) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.relative = relative
	event.button_mask = buttons
	root.push_input(event, true)

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
