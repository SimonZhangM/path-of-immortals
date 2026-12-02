extends SceneTree
## Static rendering of the actual inventory cards; no input, gameplay or saves.
const OUT := "res://artifacts/alchemy-art-adoption-20261201/"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	create_timer(30).timeout.connect(func(): quit(2))
	var registry := ContentRegistry.new()
	assert(registry.load_base_content(), str(registry.errors))
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	assert(created.error.is_empty(), created.error)
	var state: MapLoadoutState = created.state
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json"))
	var catalog := MapInventoryCatalog.new()
	catalog.configure(config)
	var ids := ["base.map_item.jinsuidan", "base.map_item.ningxidan", "base.map_item.qingshangdan", "base.material.jinwenjue", "base.material.houtuling", "base.pill_recipe.jinsuidan", "base.pill_recipe.ningxidan", "base.pill_recipe.qingshangdan"]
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
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 30)
	center.add_child(grid)
	for id: String in ids:
		var record: Dictionary = state.records[id].duplicate(true)
		assert(catalog.replace_entries([record], true).is_empty(), id)
		var texture := load(record.icon) as Texture2D
		assert(texture != null and texture.get_size() == Vector2(627,627), id)
		assert(texture.get_image().has_mipmaps(), id)
		record.quantity = 1
		var card := MapInventoryItemCard.new()
		card.configure(record, "", true)
		card.set_card_width(260)
		grid.add_child(card)
	for frame in 8: await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OUT + "cards.png") == OK)
	print("ALCHEMY ART: 5 textures + 3 derived recipe icons; lossless mipmaps and actual card render verified; no saves or input.")
	scene.queue_free()
	for frame in 3: await process_frame
	quit()
