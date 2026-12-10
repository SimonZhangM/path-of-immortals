extends SceneTree
func _initialize() -> void: run.call_deferred()
func run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280,680)
	var bg := ColorRect.new()
	bg.color = Color("e9efdf")
	bg.size = Vector2(1280,680)
	root.add_child(bg)
	var texture := load("res://assets/item-faqi-xp-huichunyu.webp") as Texture2D
	for i in 2:
		var art := TextureRect.new()
		art.texture = texture
		art.position = Vector2(i*640,30)
		art.size = Vector2(627,627)
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if i == 1:
			var paint := ShaderMaterial.new()
			paint.shader = load("res://scripts/map/map_board_item_art.gdshader")
			art.material = paint
		root.add_child(art)
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://artifacts/board-item-art-20261210/color-probe.png")
	print("COLOR PROBE COMPLETE")
	quit()
