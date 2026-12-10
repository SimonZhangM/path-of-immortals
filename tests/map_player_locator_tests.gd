extends "res://tests/qingheyuan_tests.gd"

func click(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)

func run() -> void:
	output = "res://artifacts/map-player-locator"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/fixture-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false})
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)
	var map := await boot("qingshizhen", TOWN + ".point.n10")
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	var button: Button = map.status_header.locator_button
	var player: MapPlayer = map.player
	map._zoom_at(1.65, map.size * 0.5)
	map.content.position = Vector2.ZERO
	var start := player.position
	click(button)
	var ring := player.get_node_or_null("LocatorRing") as Node2D
	check(ring != null and ring.is_visible_in_tree(), "header click starts locator")
	if ring == null: quit(1); return
	var goal: Vector2 = map.map_viewport.size * 0.5 - (player.transform * player.offset) * map.content.scale
	check(map.content.position.is_equal_approx(Vector2.ZERO), "recenter starts at the current view")
	map._recenter_tween.custom_step(0.30)
	check(map.content.position.distance_to(goal) < goal.length() * 0.25 and not map.content.position.is_equal_approx(goal), "recenter eases out")
	await create_timer(0.32).timeout
	check(map.map_to_screen(player.transform * player.offset).distance_to(map.map_viewport.get_rect().get_center()) < 1.0, "camera centers on the body")
	check(player.position == start and map.travel.mode == "idle" and map.zoom_factor == 1.65, "locating preserves travel and zoom")
	var outer: Sprite2D = ring.get_node("Ring")
	var rotation_before := outer.rotation
	await create_timer(0.2).timeout
	check(not is_equal_approx(rotation_before, outer.rotation), "outer gold ring rotates")
	await capture("locator")
	map.travel.exploration_enabled = false
	check(map.travel.request_destination(TOWN + ".point.n18"), "route started")
	map.travel.advance(0.2)
	player.present(map.travel)
	check(player.position != start and ring.position.is_equal_approx(player.offset), "effect follows a moving player and the new pose")
	click(button)
	var lifetime: Timer = ring.get_node("Lifetime")
	check(lifetime.time_left > 1.95 and lifetime.wait_time == 2.0 and map.travel.mode != "idle", "repeated click restarts two seconds without stopping movement")
	await create_timer(1.7).timeout
	check(ring.visible, "locator still visible shortly before timeout")
	await create_timer(0.4).timeout
	check(not ring.visible and not ring.get_node("AnimationPlayer").is_playing(), "effect ends after two seconds")
	place(map, TOWN + ".point.n15")
	click(button)
	await create_timer(0.62).timeout
	check(is_zero_approx(map.content.position.x), "camera stops at the left edge")
	map.content.position.x -= 200
	click(button)
	map._recenter_tween.custom_step(0.05)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = map.map_viewport.get_rect().get_center()
	root.push_input(press, true)
	var motion := InputEventMouseMotion.new()
	motion.position = press.position + Vector2(-30, 0)
	motion.relative = Vector2(-30, 0)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	var hand_position: Vector2 = map.content.position
	await create_timer(0.32).timeout
	check(map._dragging and map.content.position == hand_position, "drag takes over the recenter")
	press.position = motion.position
	press.pressed = false
	root.push_input(press, true)
	map._open_system_menu()
	map.content.position.x -= 100
	var camera_before: Vector2 = map.content.position
	map.status_header.locator_button.pressed.emit()
	check(map.is_system_menu_open() and camera_before == map.content.position, "system menu blocks map commands")
	map.system_menu_controller.close()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("MAP PLAYER LOCATOR: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
