extends SceneTree

func _initialize() -> void: run.call_deferred()
func settle() -> void:
	for i in 5: await process_frame
func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	for map_name: String in ["qingshihewan", "qingshizhen", "xiyuanyaopo", "wumingjiuci", "baishacun", "diecuifeng"]:
		var key := "qshw" if map_name == "qingshihewan" else map_name
		var expected := "res://assets/map-title-" + key + "-complete.webp"
		var map = load("res://scenes/maps/" + map_name + ".tscn").instantiate()
		map.inventory_save_path = ""
		map.defer_map_music = true
		root.add_child(map)
		map.set_process(false)
		await settle()
		assert(map.startup_error.is_empty(), map.startup_error)
		var title: TextureRect = map.status_header.map_title
		var atlas := title.texture as AtlasTexture
		assert(title.is_visible_in_tree())
		assert(title.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
		assert(atlas.atlas.resource_path == expected)
		assert(atlas.atlas.get_size() == Vector2(384, 1024))
		assert(atlas.atlas.get_image().has_mipmaps())
		assert(atlas.region == Rect2(Vector2.ZERO,atlas.atlas.get_size()))
		assert(title.stretch_mode == TextureRect.STRETCH_SCALE)
		for dimensions: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			root.size = dimensions
			await settle()
			var rect: Rect2 = map.status_header.get_map_title_art_rect()
			var factor := float(dimensions.x) / 1920.0
			assert(is_equal_approx(rect.size.y, 371.16 * factor))
			assert(is_equal_approx(rect.size.x, 70.4734177215 * factor))
			assert(is_equal_approx(rect.get_center().x, 60.48 * factor + 3.0))
			assert(is_equal_approx(rect.position.y, 128.0 * factor - 6.0))
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://artifacts/plaque-v2-integration-20261113/%s-%d.png" % [map_name, dimensions.x])
			print("PLAQUE PASS: ", map_name, " ", dimensions, " ", rect)
		map.queue_free()
		await settle()
	for node in root.find_children("*", "AudioStreamPlayer", true, false):
		node.stop()
		node.stream = null
	await settle()
	print("PLAQUE: six maps, two resolutions; calibrated visible bounds, shared size and axis, mipmaps; no interaction or real saves")
	quit()
