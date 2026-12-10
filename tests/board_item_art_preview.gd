extends SceneTree
const OUT := "res://artifacts/board-item-art-20261210/"
func _initialize() -> void: run.call_deferred()
func run() -> void:
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1100,620)
	DirAccess.make_dir_recursive_absolute(OUT)
	var canvas := Control.new()
	root.add_child(canvas)
	var bg := ColorRect.new()
	bg.color = Color("e9efdf")
	bg.size = Vector2(1100,620)
	canvas.add_child(bg)
	var paths := ["item-faqi-xp-wenyupei", "item-faqi-fp-huichunpei", "item-faqi-lp-jiexipei"]
	var variants := ["old outline", "no outline", "no atlas clip", "full source", "linear no mip", "final board"]
	for col in variants.size():
		var label := Label.new()
		label.text = variants[col]
		label.position = Vector2(12 + col*180, 10)
		label.add_theme_color_override("font_color", Color.BLACK)
		label.add_theme_font_size_override("font_size", 15)
		canvas.add_child(label)
		for row in paths.size():
			var art := MapItemArtwork.new()
			art.configure({"icon":"res://assets/"+paths[row]+".webp", "category":"artifact", "art_outline_px":0 if col in [1,5] else 1})
			canvas.add_child(art)
			art.place_on_board(Rect2(12+col*180,48+row*180,150,150))
			if col != 5:
				art.material = null
				var outline := art.get_node_or_null("ItemOutline")
				if outline != null: outline.show()
			if col == 2:
				(art.texture as AtlasTexture).filter_clip = false
			if col == 3:
				var atlas := art.texture as AtlasTexture
				var factor := minf(art.size.x/atlas.get_width(),art.size.y/atlas.get_height())
				var source: Texture2D = atlas.atlas
				var origin := art.position + (art.size-atlas.get_size()*factor)*0.5 - atlas.region.position*factor
				art.texture = source
				art.position = origin
				art.size = source.get_size()*factor
				art.get_node("ItemOutline").hide()
			if col == 4:
				art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+"sampling.png")
	print("BOARD ART SAMPLING COMPLETE")
	canvas.queue_free()
	for i in 4: await process_frame
	quit()
