extends SceneTree

const SAVE := "res://artifacts/map-exit-dialog-test.json"
const EXIT := "base.map.quyu.qingshihewan.point.east_exit"
const NEIGHBOR := "base.map.quyu.qingshihewan.point.n15"
const PADDY := "base.map.quyu.hepandaotian.point."
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)

func _settle() -> void:
	for frame in 6:
		await process_frame

func _click(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)

func _clean() -> void:
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))

func _run() -> void:
	_clean()
	root.size = Vector2i(1920, 1080)
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = SAVE
	root.add_child(map)
	current_scene = map
	map.set_process(false)
	await _settle()
	_check(map.startup_error.is_empty(), "source map initializes")
	_check(map.travel.current_node_id == EXIT and not map.is_exit_open(), "initial arrival does not auto-open exit")
	var point: Vector2 = map.map_to_screen(map.travel.node_positions[EXIT])
	map.travel.request_destination(NEIGHBOR)
	map.travel.advance(1000)
	_check(map.travel.current_node_id == NEIGHBOR, "move to nearby node")
	_click(point)
	await _settle()
	_check(not map.is_exit_open() and map.travel.mode != "idle", "remote click travels rather than opening modal")
	_click(point)
	await _settle()
	_check(not map.is_exit_open(), "moving click cannot open modal")
	map.travel.advance(1000)
	map.player.present(map.travel)
	_check(map.travel.current_node_id == EXIT and map.is_exit_open(), "reaching exit automatically opens confirmation")
	_click(point)
	await _settle()
	var modal = map.exit_dialog
	_check(map.is_exit_open() and map.travel.paused, "stationary repeat click opens and pauses")
	_check(modal.heading.text == "前往 河畔稻田" and modal.message.text == "确定离开这里吗？", "requested title and question")
	_check(modal.error_label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "medium exit error label wraps long lines")
	_check(modal.message.get_rect().end.y <= modal.error_label.get_rect().position.y and modal.error_label.get_rect().end.y < modal.confirm_button.get_rect().position.y, "body, error band and actions do not overlap")
	for dimensions in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = dimensions
		await _settle()
		map.reward_dialog._layout()
		_check(modal.canvas.get_global_rect().get_center().is_equal_approx(map.reward_dialog.canvas.get_global_rect().get_center()), "both modals share screen center")
		_check(modal.message.get_global_rect().end.y < modal.confirm_button.get_global_rect().position.y, "body and actions do not overlap")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			shot.save_png("res://artifacts/map_exit_dialog_%d.png" % dimensions.x)
			if dimensions.x == 1920:
				shot.get_region(Rect2i(modal.canvas.get_global_rect().grow(20))).save_png("res://artifacts/map_exit_dialog_detail.png")
	root.size = Vector2i(1920, 1080)
	await _settle()
	_key(KEY_I)
	_key(KEY_SPACE)
	_click(Vector2(80, 300))
	_check(map.is_exit_open() and not map.is_inventory_open(), "inventory/space/outside clicks cannot bypass modal")
	_click(modal.cancel_button.get_global_rect().get_center())
	await _settle()
	_check(not map.is_exit_open() and not map.travel.paused and current_scene == map, "real cancel click remains at source")
	_click(map.map_to_screen(map.travel.node_positions[EXIT]))
	await _settle()
	_key(KEY_ESCAPE)
	_check(not map.is_exit_open(), "escape cancels")
	map._try_open_exit(EXIT)
	modal.set_busy(true)
	_check(modal.confirm_button.get_meta("cursor_hover").call(Vector2.ZERO) == GameCursorManager.State.NORMAL, "busy exit button shows normal cursor")
	_key(KEY_ESCAPE)
	var busy_outside := InputEventMouseButton.new()
	busy_outside.button_index = MOUSE_BUTTON_RIGHT
	busy_outside.pressed = true
	busy_outside.position = Vector2(80, 300)
	root.push_input(busy_outside, true)
	_check(map.is_exit_open() and modal._busy, "busy exit dialog ignores escape and outside right click")
	map._active_exit.clear()
	map._complete_exit()
	_check(not map.is_exit_open() and not modal._busy and not map.travel.paused, "early exit completion clears busy lock and closes stale dialog")
	map._try_open_exit(EXIT)
	var right_click := InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	right_click.position = modal.confirm_button.get_global_rect().get_center()
	root.push_input(right_click, true)
	_check(map.is_exit_open() and map.travel.paused and current_scene == map, "right click inside medium exit frame does not cancel")
	var outside_right := InputEventMouseButton.new()
	outside_right.button_index = MOUSE_BUTTON_RIGHT
	outside_right.pressed = true
	outside_right.position = Vector2(80, 300)
	root.push_input(outside_right, true)
	_check(not map.is_exit_open() and not map.travel.paused and current_scene == map, "right click outside medium exit frame cancels without leaving")
	await _settle()
	_check(not map.is_exit_open(), "cancel does not reopen while standing on exit")
	_click(map.map_to_screen(map.travel.node_positions[EXIT]))
	await _settle()
	map.inventory_save_path = "res://artifacts/missing-exit-folder/inventory.json"
	map.loadout.revision += 1
	_click(modal.confirm_button.get_global_rect().get_center())
	await _settle()
	_check(map.is_exit_open() and current_scene == map and not modal.error_label.text.is_empty() and not modal.confirm_button.disabled, "failed save keeps modal open and retryable")
	map.inventory_save_path = SAVE
	map._save_loadout()
	var before: Dictionary = map.loadout.snapshot()
	_click(modal.confirm_button.get_global_rect().get_center())
	await _wait_transition()
	await _cross_paddies(["n07","n11","n12","n13","n14","n15","n16","n08"], "青石镇")
	var destination = current_scene
	_check(destination.definition.id == "base.map.quyu.qingshizhen", "real confirm loads town")
	_check(destination.startup_error.is_empty() and destination.travel.current_node_id == "base.map.quyu.qingshizhen.point.n25", "town starts at configured southwest bridge entrance")
	_check(destination.inventory_save_path == SAVE and _same_inventory(destination.loadout.snapshot(), before), "inventory and custom save path survive transition")
	_check(WorldCalendar.current_day(destination.loadout.calendar) == WorldCalendar.current_day(before.calendar) + 2, "each of the two crossings advances one travel day")
	destination.set_process(false)
	if destination.quest_story_controller != null: destination.quest_story_controller.set_process(false)
	if destination.river_story_controller != null: destination.river_story_controller.set_process(false)
	_check(destination.exit_dialog != null and not destination.is_exit_open(), "town has reciprocal exit without automatic opening")
	var unlock_town: Dictionary = destination.loadout.snapshot()
	unlock_town.quests[HerbQuest.ID].accepted_location = "base.map.quyu.qingshizhen"
	_check(destination.loadout.restore(unlock_town).is_empty() and destination._save_loadout().is_empty(), "enable river return exit for reverse transfer checks")
	var town_point := "base.map.quyu.qingshizhen.point.n25"
	var nearby: String = destination.travel.adjacency[town_point][0].to
	destination.travel.request_destination(nearby)
	destination.travel.advance(1000)
	var town_position: Vector2 = destination.map_to_screen(destination.travel.node_positions[town_point])
	_click(town_position)
	await _settle()
	_check(not destination.is_exit_open() and destination.travel.mode != "idle", "remote town exit click travels first")
	destination.travel.advance(1000)
	destination.player.present(destination.travel)
	_check(destination.is_exit_open(), "walking to town exit automatically opens return dialog")
	_click(town_position)
	await _settle()
	var return_modal = destination.exit_dialog
	_check(destination.is_exit_open() and return_modal.heading.text == "前往 河畔稻田", "standing on town node and clicking opens return title")
	_check(return_modal.message.text == "确定离开这里吗？" and return_modal.confirm_button.size.is_equal_approx(load("res://scripts/map/map_reward_dialog.gd").ACTION_SIZE), "same message and buttons in reverse direction")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().get_region(Rect2i(return_modal.canvas.get_global_rect().grow(20))).save_png("res://artifacts/map_return_dialog_detail.png")
	_click(return_modal.cancel_button.get_global_rect().get_center())
	await _settle()
	_check(current_scene == destination and not destination.is_exit_open(), "reverse cancel stays in town")
	_click(town_position)
	await _settle()
	destination._active_exit.target_point = "base.map.quyu.qingshihewan.point.missing"
	_click(return_modal.confirm_button.get_global_rect().get_center())
	await _wait_transition()
	_check(current_scene == destination and destination.is_exit_open() and return_modal.error_label.text == "目的地路径节点不存在。", "invalid arrival node leaves source live and retryable")
	_click(return_modal.cancel_button.get_global_rect().get_center())
	await _settle()
	_click(town_position)
	await _settle()
	_click(return_modal.confirm_button.get_global_rect().get_center())
	await _wait_transition()
	await _cross_paddies(["n08","n16","n15","n14","n13","n12","n11","n07"], "青石河湾")
	var river = current_scene
	river.set_process(false)
	_check(river.definition.id == "base.map.quyu.qingshihewan" and river.travel.current_node_id == EXIT, "reverse confirmation returns exactly to paired river node")
	_check(not river.is_exit_open() and _same_inventory(river.loadout.snapshot(), before), "round trip preserves inventory and does not auto-reopen modal")
	# Temporary second link proves destinations do not depend on the default spawn.
	var links: Array = river.definition.exits.duplicate(true)
	var expected_count := links.size() + 1
	links.append({"point_id": NEIGHBOR, "title": "测试第二出口", "scene": "res://scenes/maps/qingshizhen.tscn", "target_point": "base.map.quyu.qingshizhen.point.n30"})
	_check(river._configure_exits(links).is_empty() and river.exits_by_point.size() == expected_count, "multiple source nodes may have independent links")
	var duplicate := links.duplicate(true)
	duplicate.append(links[0])
	_check(not river._configure_exits(duplicate).is_empty() and river.exits_by_point.size() == expected_count, "duplicate source rejected atomically")
	var missing_target := links.duplicate(true)
	missing_target[0].erase("target_point")
	_check(not river._configure_exits(missing_target).is_empty(), "every link requires explicit target node")
	river.travel.request_destination(NEIGHBOR)
	river.travel.advance(1000)
	_click(river.map_to_screen(river.travel.node_positions[NEIGHBOR]))
	await _settle()
	_check(river.exit_dialog.heading.text == "测试第二出口", "second node selects its own link")
	_click(river.exit_dialog.confirm_button.get_global_rect().get_center())
	await _wait_transition()
	var second_destination = current_scene
	_check(second_destination.travel.current_node_id == "base.map.quyu.qingshizhen.point.n30" and second_destination.definition.start_point == town_point, "explicit arrival overrides default spawn without changing it")
	_check(_same_inventory(second_destination.loadout.snapshot(), before), "second link preserves inventory too")
	second_destination.queue_free()
	await _settle()
	root.get_node("MapPresentation").music.stop()
	MapLoadoutStore.SaveMetadata.stop()
	await _settle()
	_clean()
	print("MAP EXIT DIALOG: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func _cross_paddies(path: Array, destination: String) -> void:
	var field = current_scene
	_check(field.startup_error.is_empty() and field.travel.current_node_id == PADDY + path[0] and not field.is_exit_open(), "arrive at the paired field entrance")
	_check(field.exits_by_point.size() == 2 and not field.exits_by_point.has(PADDY+"n09") and not field.exits_by_point.has(PADDY+"n10"), "southern crossings stay closed")
	for step in path.slice(1):
		_check(field.travel.request_destination(PADDY + step), "revealed next step " + step)
		field.travel.advance(1000)
		_check(field.travel.current_node_id == PADDY + step and not field.event_state.is_active(), "unobstructed field road " + step)
	_check(field.is_exit_open() and field.exit_dialog.heading.text == "前往 " + destination, "field exit destination")
	await field._complete_exit()
	await _settle()

func _same_inventory(a: Dictionary, b: Dictionary) -> bool:
	return a.owned_units == b.owned_units and a.board_id == b.board_id and a.spirit_stones == b.spirit_stones and a.get("learning", {}) == b.get("learning", {})

func _wait_transition() -> void:
	await _settle()
	var deadline := Time.get_ticks_msec() + 6500
	while root.get_node("MapPresentation").transitioning and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
