extends Control

# Display-only snapshot. Never hands out drag payloads or changes the loadout.
var source: MapLoadoutState
var layout: BoardLayout
var entries: Array[Dictionary] = []
var artworks: Array[MapItemArtwork] = []
var surface: TextureRect

func configure(state: MapLoadoutState, formation: Dictionary) -> String:
	source = state
	layout = state.board
	surface = TextureRect.new()
	surface.texture = load(layout.texture_path)
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(surface)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for saved: Dictionary in formation.layout.placements:
		var item := state.registry.get_item(saved.item_id)
		if item == null or not state.records.has(saved.item_id):
			return "此阵型包含当前无法识别的物品，暂不能预览。"
		var cell := Vector2i(int(saved.cell[0]), int(saved.cell[1]))
		if cell.x + item.grid_size.x > layout.grid_size.x or cell.y + item.grid_size.y > layout.grid_size.y:
			return "此阵型超出当前阵盘范围，暂不能预览。"
		var entry := {"instance_id": saved.instance_id, "item_id": saved.item_id, "cell": cell, "units": []}
		for id: String in saved.get("unit_ids", [saved.instance_id]):
			entry.units.append({"id": id, "uses_left": item.uses_per_unit, "enhancement_level": int(state.unit_enhancements.get(id, 0))})
		entries.append(entry)
		var art := MapItemArtwork.new()
		art.configure(state.record_for_entry(entry))
		preload("res://scripts/ui/enhancement_badge.gd").add_to(art, EquipmentEnhancement.level(entry))
		add_child(art)
		artworks.append(art)
	resized.connect(_layout_items)
	_layout_items()
	return ""

func _ready() -> void:
	ItemTooltipHost.bind(self, _tooltip_key_at, build_item_tooltip)

func _layout_items() -> void:
	var rect := layout.art_rect(size)
	surface.position = rect.position
	surface.size = rect.size
	for index in entries.size():
		var entry := entries[index]
		artworks[index].place_on_board(layout.footprint_rect(entry.cell, source.registry.item_for_entry(entry).grid_size, size))

func _tooltip_key_at(point: Vector2) -> String:
	var cell := layout.cell_at(point, size)
	for entry in entries:
		if Rect2i(entry.cell, source.registry.item_for_entry(entry).grid_size).has_point(cell):
			return entry.instance_id
	return ""

func build_item_tooltip(id: String) -> Object:
	for saved in entries:
		if saved.instance_id == id:
			var entry := saved.duplicate(true)
			entry.merge(CultivationDescription.tooltip_context(source.knowledge, entry.item_id, source.registry.item_for_entry(entry)), true)
			var tooltip := ItemTooltip.new()
			tooltip.configure(source.registry.item_for_entry(entry), entry, -1, 0, source.can_use_item(entry.item_id))
			return tooltip
	return null

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		accept_event()

func _can_drop_data(_point: Vector2, _data: Variant) -> bool:
	return false
