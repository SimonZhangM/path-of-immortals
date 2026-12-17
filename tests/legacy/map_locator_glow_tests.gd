extends "res://tests/qingheyuan_tests.gd"

func capture_button(button: Button, label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var center := button.get_global_rect().get_center()
	var crop := Rect2i(Vector2i(center) - Vector2i(52, 55), Vector2i(78, 90))
	var frame := root.get_texture().get_image()
	check(Rect2i(Vector2i.ZERO, frame.get_size()).encloses(crop) and frame.get_region(crop).save_png(output + "/" + label + ".png") == OK, label)

func run() -> void:
	output = "res://artifacts/map-locator-glow"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/fixture-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var map := await boot("qingshizhen", TOWN + ".point.n16")
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	map.set_process(true)
	map._zoom_at(1.75, map.size * 0.5)
	map._locate_player()
	await settle()
	var button: Button = map.status_header.locator_button
	var glow: Node2D = button.get_node("OffscreenGlow")
	var animation: AnimationPlayer = glow.get_node("AnimationPlayer")
	check(not glow.is_visible_in_tree() and not animation.is_playing(), "in view")
	await capture_button(button, "in-view")
	var body_center: Vector2 = map.player.transform * map.player.offset
	map.content.position.x = -body_center.x * map.content.scale.x
	map._clamp_position()
	await settle()
	check(not glow.visible, "partially visible body at the viewport edge")
	map.content.position.x -= 180
	map._clamp_position()
	await settle()
	check(glow.is_visible_in_tree() and animation.is_playing(), "camera panned past player")
	check(glow.z_as_relative and glow.z_index > 0 and glow.position == button.size * 0.5, "centered above locator button")
	check(animation.speed_scale == 1.5 and animation.current_animation_length == 4.0, "source cycle at 1.5x")
	var phase := animation.current_animation_position
	await create_timer(0.15).timeout
	check(animation.current_animation_position > phase, "halo animates while offscreen")
	await capture_button(button, "offscreen")
	map._locate_player()
	check(not glow.visible and not animation.is_playing(), "recenter clears hint immediately")
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("MAP LOCATOR GLOW: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
