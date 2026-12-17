extends "res://tests/map_mining_tests.gd"

func animation_profile_path() -> String:
	return "res://data/ui/mining_options.json"

func animation_nodes() -> Array[String]:
	return ["n19", "n22"]

func animation_frame_counts() -> Array[int]:
	return [30, 60, 90]

func animation_fps() -> float:
	return 25.0

func animation_label() -> String:
	return "MINING"

func check_no_shade(map: Node) -> void:
	check(map.gathering_animation.get_child_count() == 1 and map.gathering_animation.get_child(0) == map.gathering_animation.sprite, "playback contains only the actor, no full-screen shade")

func check_layout(map: Node) -> void:
	var view: MapGatheringAnimation = map.gathering_animation
	var sprite := view.sprite
	var local_center := view.content_rect.get_center() - Vector2(256, 256)
	var center := sprite.get_global_transform_with_canvas() * (sprite.offset + local_center)
	var expected: Vector2 = view.get_global_transform_with_canvas() * (view.size * 0.5)
	check(center.distance_to(expected) < 0.1, "fixed motion bounds centered on screen")
	var expected_scale: float = minf(view.size.x / 1920.0, view.size.y / 1080.0) * 384.0 / 512.0
	check(sprite.scale.is_equal_approx(Vector2.ONE * expected_scale) and not sprite.flip_h, "tool size and facing independent of map zoom and player")

func run() -> void:
	create_timer(75).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(2560, 1440)
	MapEventState.session_completed.clear()
	save_path = "res://artifacts/" + animation_label().to_lower() + "-animation-%d.json" % Time.get_ticks_usec()
	var map := await new_map()
	if not map.startup_error.is_empty(): quit(1); return
	var options := MapGatheringOptions.new()
	check(options.load_options(animation_profile_path()).is_empty(), "mining options load")
	check((load(options.gathering_animation.texture) as Texture2D).get_image().has_mipmaps(), "mining sheet imported with mipmaps")
	check(options.gathering_animation.texture.contains("-tools-") and options.gathering_animation.fps == animation_fps(), "approved tool animation uses its selected frame rate")
	if DisplayServer.get_name() != "headless":
		await render_previews(map, options)
		await dispose_map(map)
		print("%s ANIMATION PREVIEW: %d checks, %d failures" % [animation_label(), checks, failures])
		quit(1 if failures else 0)
		return
	await dispose_map(map)
	for tier in 3:
		MapEventState.session_completed.clear()
		save_path = "res://artifacts/" + animation_label().to_lower() + "-animation-tier%d-%d.json" % [tier, Time.get_ticks_usec()]
		map = await new_map()
		# The historical test loadout has over 100 item types; this fixture tests
		# animation/receipt rather than the current 40-type bag capacity.
		check(map.loadout.set_bag_capacity(1000).is_empty(), "isolated fixture has receipt capacity")
		await arrive(map, "base.map.quyu.qingshihewan.point." + animation_nodes()[tier % animation_nodes().size()])
		var event: Dictionary = map.event_state.active_event()
		var forecast := options.forecast(tier)
		var count: int = animation_frame_counts()[tier]
		check(forecast.days == [1, 2, 3][tier], "original day tier retained")
		var day := WorldCalendar.current_day(map.loadout.calendar)
		# Exercise the existing command directly; button/mouse behavior did not change.
		map._begin_gathering(forecast)
		var started := Time.get_ticks_msec()
		var already_played: float = (map.gathering_animation.sprite.frame + map.gathering_animation.sprite.frame_progress) / animation_fps()
		check(map.event_state.phase == "gathering_animation" and map.travel.paused, "confirmed mine enters locked playback")
		var node_position: Vector2 = map.travel.node_positions[event.point_id]
		check(map.player.is_visible_in_tree() and map.player.position.is_equal_approx(node_position) and map.player.animation == &"idle", "idle player visible at gathering node during playback")
		check(map.gathering_animation.visible and not map.gathering_dialog.visible and not map.gathering_result.visible, "centered tool plays before reward")
		check_layout(map)
		check_no_shade(map)
		var view: MapGatheringAnimation = map.gathering_animation
		var frames := view.sprite.sprite_frames
		check(frames.get_frame_count(&"gathering") == count and frames.get_animation_speed(&"gathering") == animation_fps() and not frames.get_animation_loop(&"gathering"), "selected FPS repeated cycle has bounded playback")
		var duration := 0.0
		var cycle_count: int = options.gathering_animation.frame_count
		var columns: int = options.gathering_animation.columns
		for i in count:
			var texture := frames.get_frame_texture(&"gathering", i) as AtlasTexture
			var cycle_index := i % cycle_count
			check(texture.region == Rect2((cycle_index % columns) * 512, (cycle_index / columns) * 512, 512, 512), "repeated approved frame %d" % i)
			duration += frames.get_frame_duration(&"gathering", i) / animation_fps()
		var expected_duration: float = options.methods[tier].animation_duration_seconds
		var complete_cycle_duration := cycle_count * (tier + 1) / animation_fps()
		check(count == cycle_count * (tier + 1) and is_equal_approx(duration, expected_duration) and is_equal_approx(duration, complete_cycle_duration), "each tier plays exactly one, two or three complete cycles")
		var committed: Dictionary = map.loadout.snapshot()
		var offer: Dictionary = MapGatheringRewards.pending(map.loadout, event)
		check(WorldCalendar.current_day(map.loadout.calendar) == day + forecast.days and not map.loadout.has_reward(offer.id), "time and pending result committed, inventory waits for claim")
		map._begin_gathering(forecast)
		map._accept_gathering()
		map._cancel_gathering()
		check(map.event_state.advance().is_empty(), "dialogue advance cannot finish mining")
		check(map.event_state.phase == "gathering_animation" and map.loadout.snapshot() == committed, "duplicate commands cannot skip, claim or charge twice")
		await wait_for_mining(map)
		var elapsed := already_played + (Time.get_ticks_msec() - started) / 1000.0
		# Frame durations above are authoritative. Wall time here also includes
		# synchronous snapshot/restore assertions and is diagnostic only.
		check(view.sprite.frame == count - 1 and not view.visible and map.gathering_result.visible, "inclusive last frame then result")
		check(map.player.is_visible_in_tree() and map.player.position.is_equal_approx(node_position), "player remains at the gathering node after playback")
		check(map.loadout.snapshot() == committed, "animation completion makes no extra state change")
		print("%s TIMING: %d days, %d frames, %.3f seconds" % [animation_label(), forecast.days, count, elapsed])
		var invalid: Dictionary = committed.duplicate(true)
		invalid.gathering_offers[event.id].days = 99
		check(not map.loadout.restore(invalid).is_empty(), "unknown stored duration rejected")
		check(map.loadout.restore(committed).is_empty(), "original duration offer restores")
		map._accept_gathering()
		check(map.loadout.has_reward(offer.id), "result still claims through atomic inventory flow: " + map.gathering_result.error_label.text)
		await dispose_map(map)
	# Closing the app during playback leaves one persisted pending result, with no second charge/replay.
	MapEventState.session_completed.clear()
	save_path = "res://artifacts/" + animation_label().to_lower() + "-animation-interrupted-%d.json" % Time.get_ticks_usec()
	map = await new_map()
	await arrive(map, "base.map.quyu.qingshihewan.point." + animation_nodes()[0])
	map._begin_gathering(options.forecast(0))
	var saved: Dictionary = map.loadout.snapshot()
	await dispose_map(map)
	map = await new_map()
	var interrupted_point: String = "base.map.quyu.qingshihewan.point." + animation_nodes()[0]
	await arrive(map, interrupted_point)
	if not map.gathering_result.visible:
		check(map._try_start_event(interrupted_point, "click", true), "click resumes pending interrupted harvest")
		await settle()
	check(map.event_state.phase == "gathering_reward" and not map.gathering_animation.visible and map.player.visible, "interrupted pending offer resumes directly at result")
	check(map.loadout.gathering_offers == saved.gathering_offers and map.loadout.calendar == saved.calendar, "restart preserves result and date")
	await dispose_map(map)
	stop_audio(root)
	print("%s ANIMATION FLOW: %d checks, %d failures" % [animation_label(), checks, failures])
	quit(1 if failures else 0)

func render_previews(map: Node, options: MapGatheringOptions) -> void:
	var cases: Array = []
	cases.append([Vector2i(2560, 1440), 1.25, animation_nodes()[0]])
	cases.append([Vector2i(1920, 1080), 1.75, animation_nodes()[-1]])
	for entry: Array in cases:
		root.size = entry[0]
		await settle()
		var point_id: String = "base.map.quyu.qingshihewan.point." + entry[2]
		map.travel.current_node_id = point_id
		map.travel.map_position = map.travel.node_positions[point_id]
		map._visit_exploration(point_id)
		map.player.present(map.travel)
		map._zoom_at(entry[1], map.size * 0.5)
		# Keep the event node off-center to verify the tool stays screen-centered.
		map.content.position = map.map_viewport.size * Vector2(0.66, 0.6) - map.player.position * map.content.scale
		map._clamp_position()
		var camera_position: Vector2 = map.content.position
		var player_position: Vector2 = map.player.position
		check(map.gathering_animation.prepare(options, options.methods[2].id).is_empty(), "render animation prepared")
		map.gathering_animation.play_prepared()
		map.gathering_animation.sprite.pause()
		map.gathering_animation.sprite.frame = 26 if animation_label() == "HERBALISM" else 18
		await settle()
		check_layout(map)
		check_no_shade(map)
		check(map.content.position == camera_position and map.player.is_visible_in_tree() and map.player.position == player_position, "animation keeps camera still and map player visible at node")
		check(map.map_to_screen(player_position).distance_to(map.size * 0.5) > 50, "preview node is not the viewport center")
		# Presentation-only pan, no mouse path or gameplay transaction is exercised.
		map.content.position += Vector2(-74, 23)
		await settle()
		check_layout(map)
		check_no_shade(map)
		await capture("res://artifacts/" + animation_label().to_lower() + "-node-%s-%d.png" % [entry[2], root.size.x])
	# Resize while visible preserves screen centering and UI-relative size.
	root.size = Vector2i(2560, 1440)
	await settle()
	check_layout(map)
