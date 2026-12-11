extends SceneTree
const OUT := "res://artifacts/board-item-art-20261210/"
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)
func settle() -> void:
	for i in 8: await process_frame
func capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + name + ".png")
func check_art(art: MapItemArtwork, entry: Dictionary, layout: BoardLayout, parent: Control) -> void:
	check(art.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "retain minification antialiasing")
	check(art.texture.atlas.get_image().has_mipmaps(), "source imported with mipmaps")
	check(art.material is ShaderMaterial and art.material.shader.resource_path.ends_with("map_board_item_art.gdshader"), "board detail sampler")
	var outline := art.get_node_or_null("ItemOutline")
	check(outline == null or not outline.visible, "no stacked silhouette cutting translucent edges")
	var badge := art.board_badge
	check((badge != null) == (EquipmentEnhancement.level(entry) > 0), "enhancement visibility")
	if badge != null:
		var corner := layout.footprint_rect(entry.cell, Vector2i.ONE, parent.size).position
		check(badge.get_parent() == parent and badge.position.is_equal_approx(corner + Vector2(8,5)), "badge aligned to occupied cell")
func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DirAccess.make_dir_recursive_absolute(OUT)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "content registry")
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.qinglan_1"))
	check(made.error.is_empty(), "loadout model")
	var state: MapLoadoutState = made.state
	check(MapLoadoutStore.load_into(state, "").is_empty(), "initialize isolated state")
	var raw := state.snapshot()
	raw.board_id = "base.board.qinglan_1"
	raw.placements = []
	var ids := ["base.map_item.t01_0020", "base.map_item.t01_0019", "base.map_item.warm_jade"]
	for i in 6:
		var unit := "preview.jade.%d" % i
		var id: String = ids[i / 2]
		raw.owned_units[unit] = id
		if not raw.has("unit_enhancements"): raw.unit_enhancements = {}
		raw.unit_enhancements[unit] = i % 3
		raw.placements.append({"instance_id":unit,"item_id":id,"cell":[i%2,i/2],"unit_ids":[unit]})
	var axe_id := "base.map_item.t01_0003"
	raw.owned_units["preview.axe"] = axe_id
	raw.unit_enhancements["preview.axe"] = 2
	raw.placements.append({"instance_id":"preview.axe","item_id":axe_id,"cell":[2,0],"unit_ids":["preview.axe"]})
	check(state.restore(raw).is_empty(), "single-cell jades and two-cell axe")
	check(MapLoadoutStore.save(state, OUT+"fixture.json").is_empty(), "isolated fixture saved")
	var scene = load("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.use_saved_loadout = true
	game.loadout_save_path = OUT+"fixture.json"
	game.enemy_id = "base.enemy.shilianmukui"
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	var ui = scene.get_node("MainUI")
	ui.defer_battle_music = true
	root.add_child(scene)
	check(game.startup_error.is_empty(), "actual battle scene startup: " + game.startup_error)
	if not game.startup_error.is_empty(): quit(1); return
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await settle()
		var board: InventoryView = ui.ally_panel.bags[0]
		board._refresh_artworks()
		await settle()
		check(board._artworks.size() == 7, "six jades and a two-cell axe")
		for entry in board.inventory.get_instances():
			check_art(board._artworks[entry.instance_id], entry, board.board_layout, board)
		await capture("battle-after-%d" % resolution.x)
		var materials := {}
		for art: MapItemArtwork in board._artworks.values():
			materials[art] = art.material
			art.material = null
			var outline := art.get_node_or_null("ItemOutline")
			if outline != null: outline.show()
			if art.board_badge != null: art.board_badge.position = art.position + Vector2(1,3)
		await settle()
		await capture("battle-before-%d" % resolution.x)
		for art: MapItemArtwork in board._artworks.values():
			art.material = materials[art]
			var outline := art.get_node_or_null("ItemOutline")
			if outline != null: outline.hide()
		board._refresh_artworks()
	scene.queue_free()
	await settle()
	var board := MapLoadoutBoard.new()
	root.add_child(board)
	board.configure(state)
	board.size = Vector2(650,650)
	await settle()
	for entry in state.inventory.get_instances():
		check_art(board._items[entry.instance_id], entry, board.layout, board)
	var preview := preload("res://scripts/map/map_formation_preview.gd").new()
	root.add_child(preview)
	check(preview.configure(state,{"layout":state.layout_snapshot()}).is_empty(), "saved-formation preview")
	preview.size = Vector2(650,650)
	preview.position.x = 660
	await settle()
	for i in preview.entries.size():
		check_art(preview.artworks[i], preview.entries[i], preview.layout, preview)
	await capture("loadout-and-formation")
	var card := MapInventoryItemCard.new()
	root.add_child(card)
	var record: Dictionary = state.records[axe_id].duplicate(true)
	record.enhancement_level = 2
	card.configure(record, "武器", true)
	card.position = Vector2(1350, 100)
	for width: float in [132, 190, 240]:
		card.set_card_width(width)
		card.size = Vector2(width, width * card.STORAGE_ASPECT)
		await settle()
		var badge := card.find_child("EnhancementBadge", true, false) as Control
		var ratio := width / 240.0
		check((badge.global_position - card.global_position).is_equal_approx(Vector2(6,8) * ratio) and badge.size.is_equal_approx(Vector2.ONE * 38.016 * ratio), "enlarged enhancement follows reference card proportions")
		check(card.footprint_marker.position.is_equal_approx(Vector2(width,0) + Vector2(8,-8) * ratio), "footprint inset follows reference card proportions")
		check(card.footprint_cells.size() == 2 and card.footprint_cells[1].end.x == -22, "two cells extend inward")
	await capture("board-and-card-corners")
	board.queue_free()
	preview.queue_free()
	card.queue_free()
	await settle()
	print("BOARD ITEM RENDER: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
