class_name StorageItemCard
extends PanelContainer

const EnhancementBadge = preload("res://scripts/ui/enhancement_badge.gd")

var manager: GameManager
var target_board: InventoryView
var storage_id: String
var item: ItemData
var _entry: Dictionary
var icon: TextureRect
var quantity: Label
var _art: Control
var _tags: HBoxContainer
var _native_drag_active: bool = false
var quantity_picker: SpinBox

func configure(game: GameManager, entry: Dictionary) -> void:
	manager = game
	storage_id = entry["instance_id"]
	_entry = entry.duplicate(true)
	item = manager.registry.item_for_entry(entry)
	custom_minimum_size = Vector2(144, 186)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var box := StyleBoxFlat.new()
	box.bg_color = Color("16232b")
	box.border_color = Color("45596b")
	box.set_border_width_all(1)
	box.set_corner_radius_all(15)
	for edge in ["left", "right", "top", "bottom"]:
		box.set("content_margin_" + edge, 10)
	add_theme_stylebox_override("panel", box)
	var highlighted := box.duplicate() as StyleBoxFlat
	highlighted.border_color = Color("e3bd70")
	mouse_entered.connect(func(): add_theme_stylebox_override("panel", highlighted))
	mouse_exited.connect(func(): add_theme_stylebox_override("panel", box))
	var layout := Control.new()
	add_child(layout)
	var art := layout
	_art = art
	var level := EquipmentEnhancement.level(entry)
	EnhancementBadge.add_to(layout, level, EnhancementBadge.STORAGE_CARD_EDGE, EnhancementBadge.STORAGE_CARD_INSET)
	var title := Label.new()
	if level > 0:
		title.position.y = 36
	title.text = "\n".join(item.display_name.split("")) if _identified() else "？"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color("9dc9f0"))
	art.add_child(title)
	icon = TextureRect.new()
	if not item.icon_path.is_empty() and ResourceLoader.exists(item.icon_path, "Texture2D"):
		var source: Texture2D = load(item.icon_path)
		if source != null:
			var cropped := AtlasTexture.new()
			cropped.atlas = source
			cropped.region = MapItemArtwork.TextureMetrics.inspect(source).used_rect
			icon.texture = cropped
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.add_child(icon)
	quantity = Label.new()
	quantity.text = "×%d" % entry["units"].size()
	quantity.visible = entry["units"].size() > 1
	quantity.add_theme_font_size_override("font_size", 16)
	quantity.add_theme_color_override("font_color", Color("efd59c"))
	art.add_child(quantity)
	var shape := ItemFootprint.new()
	shape.dimensions = item.grid_size
	shape.anchor_left = 1
	shape.anchor_right = 1
	shape.offset_left = -18
	shape.offset_right = 8
	shape.offset_top = -8
	shape.offset_bottom = 18
	art.add_child(shape)
	var tags := HBoxContainer.new()
	_tags = tags
	tags.alignment = BoxContainer.ALIGNMENT_CENTER
	tags.add_theme_constant_override("separation", 7)
	layout.add_child(tags)
	tags.add_child(ItemTooltip.chip(StoragePanel.CATEGORIES.get(item.category, item.category) if _identified() else "？"))
	tags.add_child(ItemTooltip.chip(item.quality, Color("c6acdf")))
	_ignore(layout)
	if item.is_consumable() and item.rule_version == 1 and entry.units.size() > 1:
		quantity_picker = SpinBox.new()
		quantity_picker.name = "DeployQuantity"
		quantity_picker.min_value = 1
		quantity_picker.max_value = mini(10, entry.units.size())
		quantity_picker.value = 1
		quantity_picker.prefix = "上阵"
		quantity_picker.position = Vector2(25, 35)
		quantity_picker.size = Vector2(100, 30)
		layout.add_child(quantity_picker)
	art.resized.connect(_layout_art)
	_layout_art.call_deferred()

func _layout_art() -> void:
	if icon.texture == null:
		quantity.size = quantity.get_combined_minimum_size()
		quantity.position = Vector2(_art.size.x - quantity.size.x, _art.size.y * 0.5)
		_tags.size = _tags.get_combined_minimum_size()
		_tags.position = Vector2((_art.size.x - _tags.size.x) * 0.5, _art.size.y - _tags.size.y)
		return
	var available := Vector2(maxf(1, _art.size.x - 34), maxf(1, _art.size.y - 58))
	var source := icon.texture.get_size()
	icon.size = source * minf(available.x / source.x, available.y / source.y)
	icon.position = (_art.size - icon.size) * 0.5
	quantity.size = quantity.get_combined_minimum_size()
	quantity.position = icon.position + icon.size - Vector2(-3, quantity.size.y)
	quantity.position.x = minf(quantity.position.x, _art.size.x - quantity.size.x)
	_tags.size = _tags.get_combined_minimum_size()
	_tags.position = Vector2((_art.size.x - _tags.size.x) * 0.5, _art.size.y - _tags.size.y)

func _ready() -> void:
	ItemTooltipHost.bind(self, func(_point: Vector2): return storage_id if not storage_id.is_empty() else item.id, build_item_tooltip)

func _get_tooltip(_point: Vector2) -> String:
	return ""

func build_item_tooltip(_for_text: String) -> Object:
	var panel := ItemTooltip.new()
	var context := _entry.duplicate(true)
	context.merge(CultivationDescription.tooltip_context(manager.party[0].knowledge, item.id, item), true)
	panel.configure(item, context, -1, 0, _identified())
	return panel

func _identified() -> bool:
	return not manager.party.is_empty() and manager.party[0].can_use_item(item)

func _ignore(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore(child)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not drag_data().is_empty():
		manager.inventory_interaction.emit("pick")
		# Start after Godot finishes dispatching the press, avoiding native
		# pointer-state cleanup canceling a drag created inside the same event.
		_begin_drag.call_deferred(drag_data())
		accept_event()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		manager.equip_random(storage_id, selected_quantity())
		accept_event()

func drag_data() -> Dictionary:
	if not manager.can_edit_inventory() or manager.storage.get_entry(storage_id).is_empty() or not manager.party[manager.selected_member_index].can_use_item(item):
		return {}
	return {"kind": "storage", "storage_id": storage_id, "epoch": manager.interaction_epoch, "quantity": selected_quantity()}

func selected_quantity() -> int:
	return int(quantity_picker.value) if quantity_picker != null else 1

func cursor_hover_state(_point: Vector2) -> int:
	return GameCursorManager.State.INTERACT if not drag_data().is_empty() else GameCursorManager.State.NORMAL

func cursor_drag_state() -> int:
	return GameCursorManager.State.DRAGGING

func cursor_drag_is_valid(data: Variant) -> bool:
	return data is Dictionary and data.get("epoch") == manager.interaction_epoch and not drag_data().is_empty()

func _get_drag_data(_point: Vector2) -> Variant:
	var data := drag_data()
	if data.is_empty():
		return null
	var preview := _make_drag_preview()
	if preview == null:
		return null
	_native_drag_active = true
	set_drag_preview(preview)
	var cursor := get_node_or_null("/root/CursorManager")
	if cursor != null:
		cursor.begin_drag(self)
	return data

func _make_drag_preview() -> Control:
	if not is_instance_valid(target_board):
		return null
	return target_board.make_drag_preview(item, manager.storage.peek_units(storage_id, selected_quantity()))

func _begin_drag(data: Dictionary) -> void:
	if data.get("epoch") != manager.interaction_epoch or drag_data().is_empty() or get_viewport().gui_is_dragging():
		return
	var preview := _make_drag_preview()
	if preview != null:
		_native_drag_active = true
		force_drag(data, preview)
		var cursor := get_node_or_null("/root/CursorManager")
		if cursor != null:
			cursor.begin_drag(self)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _native_drag_active:
		_native_drag_active = false
		if not get_viewport().gui_is_drag_successful():
			manager.inventory_interaction.emit("invalid")
