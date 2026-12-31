extends PanelContainer
## The battle and bag themes leave the native popup panel empty.
const GOLD := Color("f1d19a")
const INK := Color("d4e0e4")
var _content := VBoxContainer.new()

func _setup(width: int) -> void:
	custom_minimum_size.x = width
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("0b202e",0.985)
	panel.border_color = Color("e0bf7d")
	panel.set_border_width_all(1)
	panel.set_content_margin_all(16)
	panel.shadow_color = Color(0,0,0,0.56)
	panel.shadow_size = 5
	add_theme_stylebox_override("panel",panel)
	add_child(_content)
	_content.add_theme_constant_override("separation", 10)

# Native tooltips receive their size and default cursor offset after ready.
func anchor_to(anchor: Control, side: Side) -> void:
	ready.connect(_place_popup.bind(anchor, side), CONNECT_DEFERRED | CONNECT_ONE_SHOT)

func _place_popup(anchor: Control, side: Side) -> void:
	if not is_inside_tree() or not is_instance_valid(anchor) or not anchor.is_inside_tree(): return
	var popup := get_window() as PopupPanel
	if popup == null: return
	# Ignore the armor pulse when determining the gap.
	var origin := anchor.get_global_transform_with_canvas() * (anchor.size * 0.5)
	var gap := (anchor.size * 0.5 + Vector2.ONE * 6) * anchor.get_parent_control().get_global_transform_with_canvas().get_scale()
	var bounds := anchor.get_viewport_rect()
	# A small map window may have too little headroom for the extra rank notice.
	if side == SIDE_TOP and origin.y - gap.y - popup.size.y < bounds.position.y:
		side = SIDE_LEFT
	if side == SIDE_TOP or side == SIDE_BOTTOM:
		origin.x -= popup.size.x * 0.5
		origin.y += -gap.y - popup.size.y if side == SIDE_TOP else gap.y
	else:
		origin.x += -gap.x - popup.size.x if side == SIDE_LEFT else gap.x
	popup.position = Vector2i(origin.clamp(bounds.position, bounds.end - Vector2(popup.size)).round())

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size).grow(-3.5), Color("9c875f",0.48), false, 1)
	var diamond := PackedVector2Array([Vector2(0,-5),Vector2(5,0),Vector2(0,5),Vector2(-5,0)])
	for center: Vector2 in [Vector2(4,4),size - Vector2(4,4)]:
		draw_set_transform(center)
		draw_colored_polygon(diamond,Color("f8d791"))

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",7)
	_content.add_child(row)
	return row

func _heading(caption: String) -> void:
	var row := _row()
	_text(row,caption,19,GOLD,true)
	var rule := HSeparator.new()
	rule.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(rule)

func _line() -> void:
	var line := ColorRect.new()
	line.color = Color("c0a675",0.55)
	line.custom_minimum_size.y = 1
	_content.add_child(line)

func _text(parent: Control, caption: String, pixels: int, color: Color, heading := false) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_override("font", UiFonts.kaiti() if heading else UiFonts.harmony())
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

func _icon(parent: Control, image: Texture2D, side: int) -> void:
	var rect := TextureRect.new()
	rect.texture = image
	rect.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2.ONE * side
	rect.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(rect)
