extends SceneTree
## Static preview of adopted throwable art; no inputs or save-file access.
const OUT := "res://artifacts/throwable-art-adoption-20261202/"
const ADOPTION := "res://docs/sources/throwable-art-adoption-20261202.json"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	create_timer(30).timeout.connect(func(): quit(2))
	var registry := ContentRegistry.new()
	assert(registry.load_base_content(), str(registry.errors))
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	assert(created.error.is_empty(), created.error)
	var state: MapLoadoutState = created.state
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(ADOPTION))
	assert(rows.size() == 9)
	var scene := Control.new()
	root.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("182329")
	scene.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	scene.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 45)
	grid.add_theme_constant_override("v_separation", 20)
	center.add_child(grid)
	for row: Dictionary in rows:
		var record: Dictionary = state.records[row.id].duplicate(true)
		assert(record.icon == row.icon, row.id)
		var texture := load(record.icon) as Texture2D
		assert(texture != null and texture.get_size() == Vector2(627, 627), row.id)
		assert(texture.get_image().has_mipmaps(), row.id)
		var imported := ConfigFile.new()
		assert(imported.load(record.icon + ".import") == OK)
		assert(imported.get_value("params", "compress/mode") == 0)
		record.quantity = 1
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 14)
		grid.add_child(pair)
		var card := MapInventoryItemCard.new()
		card.configure(record, "", true)
		card.set_card_width(210)
		pair.add_child(card)
		var art := MapItemArtwork.new()
		art.configure(record)
		art.custom_minimum_size = Vector2(96, 96)
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pair.add_child(art)
		assert(art.texture is AtlasTexture and art.texture.atlas == texture, row.id)
	for frame in 8: await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OUT + "cards.png") == OK)
	print("THROWABLE ART: 9 adopted textures; lossless mipmaps, actual inventory cards and shared board artwork verified.")
	scene.queue_free()
	for frame in 3: await process_frame
	quit()
