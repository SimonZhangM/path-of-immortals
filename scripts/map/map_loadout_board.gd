class_name MapLoadoutBoard
extends TextureRect

signal board_change_requested(data: Dictionary)

var state: MapLoadoutState
var layout: BoardLayout
var _board_art: TextureRect
var _placement_overlay: Control
var _items: Dictionary = {}
var _hover_cell := Vector2i(-1, -1)
var _hover_dimensions := Vector2i.ZERO
var _hover_valid := false
var _hover_swap := false
const SWAP_COLOR := Color(0.55, 0.8, 1.0, 0.32)
var _drag_active := false
const LinkOverlay = preload("res://scripts/ui/board_link_overlay.gd")
var links: LinkOverlay
var links_enabled := true

func configure(model: MapLoadoutState) -> void:
	state = model
	layout = state.board
	_board_art = TextureRect.new()
	_board_art.name = "BoardSurface"
	_board_art.texture = load(layout.texture_path)
	_board_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_board_art.mouse_filter = MOUSE_FILTER_IGNORE
	_board_art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_board_art)
	# Parent drawing is underneath BoardSurface; draw placement above the
	# background/items without intercepting their drag/drop input.
	_placement_overlay = Control.new()
	_placement_overlay.name = "PlacementOverlay"
	_placement_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	_placement_overlay.z_index = 1
	add_child(_placement_overlay)
	_placement_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_placement_overlay.draw.connect(_draw_placement)
	if links_enabled:
		links = LinkOverlay.new()
		links.attach(self)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_STOP
	state.changed.connect(_refresh_items)
	resized.connect(_layout_items)
	mouse_exited.connect(func(): _hover_dimensions = Vector2i.ZERO; queue_redraw())
	_refresh_items()

func _new_board_artwork() -> MapItemArtwork:
	return MapItemArtwork.new()

func _refresh_items() -> void:
	if links_enabled:
		links.sync(state.inventory, state.registry, state.board, not state.inventory.locked)
	if layout != state.board:
		layout = state.board
		_board_art.texture = load(layout.texture_path)
		_hover_dimensions = Vector2i.ZERO
	for art in _items.values():
		art.remove_from_board()
	_items.clear()
	for entry in state.inventory.get_instances():
		var art := _new_board_artwork()
		art.configure(state.record_for_entry(entry))
		add_child(art)
		art.attach_board_badge(EquipmentEnhancement.level(entry))
		_items[entry.instance_id] = art
	_layout_items()

func _layout_items() -> void:
	if state == null:
		return
	var art_rect := layout.art_rect(size)
	_board_art.position = art_rect.position
	_board_art.size = art_rect.size
	for entry in state.inventory.get_instances():
		_items[entry.instance_id].place_on_board(layout.footprint_rect(entry.cell, state.registry.item_for_entry(entry).grid_size, size))
	queue_redraw()

func nearest_cell(point: Vector2, dimensions: Vector2i) -> Vector2i:
	var closest := Vector2i(-1, -1)
	var distance := INF
	for y in range(state.inventory.grid_size.y - dimensions.y + 1):
		for x in range(state.inventory.grid_size.x - dimensions.x + 1):
			var cell := Vector2i(x, y)
			var candidate := layout.footprint_rect(cell, dimensions, size).get_center().distance_squared_to(point)
			if candidate < distance:
				distance = candidate
				closest = cell
	return closest

func make_preview(data: Dictionary) -> Control:
	var entry := state.drag_entry(data)
	if entry.is_empty():
		return null
	var holder := Control.new()
	holder.name = "MapItemDragPreview"
	holder.z_index = 100
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if state.records[entry.item_id].category == "board":
		var preview := TextureRect.new()
		preview.texture = load(state.records[entry.item_id].icon)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		preview.mouse_filter = MOUSE_FILTER_IGNORE
		preview.size = Vector2(180, 180) * get_global_transform().get_scale().abs()
		preview.position = -preview.size * 0.5
		holder.add_child(preview)
		return holder
	var art := MapItemArtwork.new()
	art.configure(state.record_for_entry(entry))
	var dimensions := state.registry.item_for_entry(entry).grid_size
	holder.add_child(art)
	var footprint_size := layout.footprint_rect(Vector2i.ZERO, dimensions, size).size
	art.place_on_board(Rect2(-footprint_size * 0.5, footprint_size))
	holder.scale = get_global_transform().get_scale().abs()
	return holder

func _ready() -> void:
	ItemTooltipHost.bind(self, _tooltip_key_at, build_item_tooltip)

func cursor_hover_state(point: Vector2) -> int:
	if state == null or state.inventory.locked or _tooltip_key_at(point).is_empty():
		return GameCursorManager.State.NORMAL
	return GameCursorManager.State.INTERACT

func cursor_press_feedback_enabled(point: Vector2) -> bool:
	return cursor_hover_state(point) == GameCursorManager.State.INTERACT

func cursor_drag_state() -> int:
	return GameCursorManager.State.DRAGGING

func cursor_drop_state(point: Vector2, data: Variant) -> int:
	return int(_can_drop_data(point, data))

func cursor_drag_is_valid(data: Variant) -> bool:
	return state != null and state.valid_drag(data)

func _get_tooltip(_at_position: Vector2) -> String:
	return ""

func _tooltip_key_at(at_position: Vector2) -> String:
	if state == null:
		return ""
	return state.inventory.item_at(layout.cell_at(at_position, size))

func build_item_tooltip(for_text: String) -> Object:
	var entry := state.inventory.get_instance(for_text)
	if entry.is_empty():
		return null
	var tooltip := ItemTooltip.new()
	tooltip.inventory_readout = true
	entry.merge(CultivationDescription.tooltip_context(state.knowledge, entry.item_id, state.registry.item_for_entry(entry)), true)
	tooltip.configure(state.registry.item_for_entry(entry), entry, -1, 0, state.can_use_item(entry.item_id))
	if links_enabled and not state.inventory.locked: links.watch(tooltip, for_text)
	return tooltip

func _gui_input(event: InputEvent) -> void:
	if state == null or not event is InputEventMouseButton or not event.pressed:
		return
	var id := state.inventory.item_at(layout.cell_at(event.position, size))
	if id.is_empty():
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		state.take_back(state.drag_data("board", id))
		accept_event()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if not state.inventory.locked:
			_begin_drag.call_deferred(state.drag_data("board", id))
		accept_event()

func _begin_drag(data: Dictionary) -> void:
	if state == null or state.inventory.locked or not is_visible_in_tree() or not state.valid_drag(data) or get_viewport().gui_is_dragging():
		return
	_drag_active = true
	state.interaction.emit("pick")
	force_drag(data, make_preview(data))
	get_node("/root/CursorManager").begin_drag(self)
	if _items.has(data.id):
		_items[data.id].set_board_opacity(0.25)

func _can_drop_data(point: Vector2, data: Variant) -> bool:
	_hover_dimensions = Vector2i.ZERO
	_hover_valid = false
	_hover_swap = false
	var entry := state.drag_entry(data)
	if not entry.is_empty() and state.records[entry.item_id].category == "board":
		queue_redraw()
		return Rect2(Vector2.ZERO, size).has_point(point) and can_request_board_change(data)
	if entry.is_empty() or not layout.footprint_rect(Vector2i.ZERO, state.inventory.grid_size, size).has_point(point):
		links.leave_grid()
		queue_redraw()
		return false
	_hover_dimensions = state.registry.item_for_entry(entry).grid_size
	_hover_cell = nearest_cell(point, _hover_dimensions)
	var kind := state.placement_kind(data, _hover_cell)
	if kind == "stack":
		var match_id := state.inventory.matching_stack(entry.item_id, EquipmentEnhancement.level(entry))
		if not match_id.is_empty():
			_hover_cell = state.inventory.get_instance(match_id).cell
	_hover_valid = kind != "invalid"
	_hover_swap = kind == "swap"
	links.preview(_hover_cell, kind)
	queue_redraw()
	return _hover_valid

func _drop_data(point: Vector2, data: Variant) -> void:
	if _can_drop_data(point, data):
		if state.records[state.drag_entry(data).item_id].category == "board":
			request_board_change(data)
		else:
			state.place(data, _hover_cell)
	_hover_dimensions = Vector2i.ZERO
	queue_redraw()

func can_request_board_change(data: Variant) -> bool:
	if state == null or state.inventory.locked or not state.valid_drag(data) or data.source != "storage": return false
	var entry := state.drag_entry(data)
	var record: Dictionary = state.records.get(entry.item_id, {})
	return record.get("category") == "board" and state.can_use_item(entry.item_id) and record.board_layout != state.board.id

func request_board_change(data: Dictionary) -> void:
	if can_request_board_change(data):
		board_change_requested.emit(data.duplicate(true))
	else:
		state.interaction.emit("invalid")

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN and links_enabled and state != null and is_visible_in_tree():
		var data: Variant = get_viewport().gui_get_drag_data()
		var entry := state.drag_entry(data)
		if not entry.is_empty() and state.records[entry.item_id].category != "board":
			links.begin(entry, data.source == "board")
	if what == NOTIFICATION_DRAG_END:
		if links_enabled and state != null and is_visible_in_tree(): links.finish(get_viewport().gui_is_drag_successful())
		if _drag_active and not get_viewport().gui_is_drag_successful():
			state.interaction.emit("invalid")
		_drag_active = false
		_hover_dimensions = Vector2i.ZERO
		for art in _items.values():
			art.set_board_opacity(1.0)
		queue_redraw()

func _draw() -> void:
	if _placement_overlay != null:
		_placement_overlay.queue_redraw()

func _draw_placement() -> void:
	if _hover_dimensions == Vector2i.ZERO or not get_viewport().gui_is_dragging():
		return
	for y in _hover_dimensions.y:
		for x in _hover_dimensions.x:
			var rect := layout.footprint_rect(_hover_cell + Vector2i(x, y), Vector2i.ONE, size).grow(-3)
			var color := Color(0.3, 0.85, 0.55, 0.25) if _hover_valid else Color(0.9, 0.25, 0.3, 0.3)
			if _hover_swap:
				color = SWAP_COLOR
			_placement_overlay.draw_rect(rect, color)
			_placement_overlay.draw_rect(rect, Color(color, 0.7), false, 1.0)
