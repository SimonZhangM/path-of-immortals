extends Control

# Coordinates are in the original 1386x1135 artwork. Keep these when the baked
# icon and button artwork is replaced with separate textures.
const DESIGN_SIZE := Vector2(1386, 1135)
const ICON_RECTS := [Rect2(196, 548, 158, 154), Rect2(406, 548, 157, 154), Rect2(615, 548, 156, 154), Rect2(823, 548, 158, 154), Rect2(1034, 548, 157, 154)]
const CANCEL_RECT := Rect2(255, 916, 414, 94)
const SAVE_RECT := Rect2(714, 916, 414, 94)
# These names identify saved formation types; their former image files are retired.
const TYPE_ICONS := ["zhen-zhandou", "zhen-fangyu", "zhen-pingheng", "zhen-lianqi", "zhen-xiulian"]
const TYPE_CAPTIONS := ["攻击爆发", "防御守护", "阴阳均衡", "炼丹炼器", "修行恢复"]

var canvas: Control
var choices: Array[Button] = []
var options: Array[Dictionary] = []
var name_input: LineEdit
var save_button: Button
var cancel_button: Button
var message: Label
var replace_layout: CheckBox
var save_note: Label
var title_label: Label
var description_label: Label

func configure(config: Dictionary) -> void:
	name = "FormationCreateDialog"
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_STOP
	var font := preload("res://scripts/ui/ui_fonts.gd").kaiti()
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 30
	var dim := ColorRect.new()
	dim.color = Color("02070bb8")
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.name = "FormationDialogPanel"
	canvas.size = DESIGN_SIZE
	add_child(canvas)
	var art := TextureRect.new()
	art.name = "FormationDialogArtwork"
	art.texture = load("res://assets/UI-chuwudai-left-zhenxing.webp")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_label = _label("新建阵型", Rect2(470, 106, 446, 87), 64, Color("fff0b8"))
	title_label.name = "FormationDialogTitle"
	description_label = _label("将当前阵盘配置保存为快捷阵型", Rect2(392, 249, 602, 58), 32, Color("fff0b8"))
	name_input = LineEdit.new()
	name_input.name = "FormationNameInput"
	name_input.placeholder_text = "例如：雷火爆发阵"
	name_input.max_length = 12
	name_input.clear_button_enabled = true
	name_input.add_theme_font_override("font", preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf"))
	name_input.add_theme_font_size_override("font_size", 32)
	name_input.add_theme_color_override("font_color", Color("fff0bd"))
	var input_style := StyleBoxFlat.new()
	input_style.bg_color = Color("061b26")
	input_style.border_color = Color("609da8")
	input_style.set_border_width_all(2)
	input_style.set_corner_radius_all(16)
	input_style.content_margin_left = 22
	input_style.content_margin_right = 16
	name_input.add_theme_stylebox_override("normal", input_style)
	name_input.add_theme_stylebox_override("focus", input_style)
	_place(name_input, Rect2(405, 350, 820, 64))
	var group := ButtonGroup.new()
	for index in TYPE_ICONS.size():
		var path := "res://assets/%s.webp" % TYPE_ICONS[index]
		for option: Dictionary in config.formation_icons:
			if option.icon == path:
				options.append(option)
		var choice := _target("FormationIcon%d" % index, ICON_RECTS[index])
		choice.toggle_mode = true
		choice.button_group = group
		var selected := StyleBoxFlat.new()
		selected.bg_color = Color(1, 0.8, 0.3, 0.03)
		selected.border_color = Color("ffeb99")
		selected.set_border_width_all(3)
		selected.set_corner_radius_all(12)
		selected.shadow_color = Color(1, 0.75, 0.25, 0.15)
		selected.shadow_size = 6
		choice.add_theme_stylebox_override("pressed", selected)
		choice.add_theme_stylebox_override("hover_pressed", selected)
		var check := _label("✓", Rect2(ICON_RECTS[index].end - Vector2(38, 38), Vector2(34, 34)), 32, Color("fff2ac"))
		check.visible = false
		choice.toggled.connect(func(pressed: bool): check.visible = pressed)
		choices.append(choice)
		_label(TYPE_CAPTIONS[index], Rect2(ICON_RECTS[index].position.x - 25, 710, ICON_RECTS[index].size.x + 50, 48), 29, Color("fff0b8"))
	var hint_center := CenterContainer.new()
	hint_center.name = "FormationHint"
	hint_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(hint_center, Rect2(150, 771, 1086, 42))
	var hint_row := HBoxContainer.new()
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_row.add_theme_constant_override("separation", 10)
	hint_center.add_child(hint_row)
	var hint_icon := TextureRect.new()
	hint_icon.name = "FormationHintIcon"
	hint_icon.texture = BattleActionButton.trimmed_art("res://assets/tanchuang-baoxiang-alaet.webp")
	hint_icon.custom_minimum_size = Vector2(28, 28)
	hint_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hint_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hint_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hint_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_row.add_child(hint_icon)
	var hint_text := _label("可创建多个快捷阵型，且可选择相同的阵型类型。", Rect2(), 28, Color("d5e2df"))
	hint_text.reparent(hint_row)
	save_note = _label("保存后将记录当前阵盘内所有物品及摆放位置。", Rect2(175, 850, 1036, 44), 27, Color("d9c78d"))
	replace_layout = CheckBox.new()
	replace_layout.name = "FormationLayoutChoice"
	replace_layout.text = "用当前阵盘布局更新已保存的道具记录"
	_place(replace_layout, Rect2(250, 850, 900, 44))
	var row_style := replace_layout.get_theme_stylebox("normal")
	for state in ["hover", "pressed", "hover_pressed"]:
		replace_layout.add_theme_stylebox_override(state, row_style)
	replace_layout.pivot_offset = replace_layout.size * 0.5
	replace_layout.scale = Vector2(0.8, 0.8)
	replace_layout.hide()
	message = _label("", Rect2(170, 1020, 1046, 40), 25, Color("ffd19c"))
	message.name = "FormationMessage"
	message.hide()
	cancel_button = _art_button("FormationCancel", CANCEL_RECT, "quxiao")
	save_button = _art_button("FormationCreate", SAVE_RECT, "baocun")
	resized.connect(_layout)
	_layout()

func configure_focus() -> void:
	# Only the name and (when editing) the layout check box take keyboard focus.
	for field: Control in [name_input, replace_layout]:
		var target: Control = replace_layout if field == name_input and replace_layout.visible else name_input
		var path := field.get_path_to(target)
		field.focus_next = path
		field.focus_previous = path
		field.focus_neighbor_top = path
		field.focus_neighbor_bottom = path
		field.focus_neighbor_left = path
		field.focus_neighbor_right = path

func _place(control: Control, rect: Rect2) -> void:
	canvas.add_child(control)
	control.position = rect.position
	control.size = rect.size

func _label(text: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_place(label, rect)
	return label

func _target(node_name: String, rect: Rect2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1, 0.9, 0.65, 0.08)
	hover.set_corner_radius_all(14)
	button.add_theme_stylebox_override("hover", hover)
	_place(button, rect)
	return button

func _art_button(node_name: String, rect: Rect2, asset_name: String) -> Button:
	var button := _target(node_name, rect)
	# All four files share a 994x350 canvas and the same button body. Map that
	# body to the recorded rectangle, leaving room outside it for hover glow.
	var source_body := Rect2(39, 71, 912, 207)
	var scale_factor := rect.size / source_body.size
	var styles: Array[StyleBoxTexture] = []
	for suffix in ["1", "2"]:
		var style := StyleBoxTexture.new()
		style.texture = load("res://assets/UI-chuwudai-left-zhenxing-button-%s%s.webp" % [asset_name, suffix])
		style.expand_margin_left = source_body.position.x * scale_factor.x
		style.expand_margin_top = source_body.position.y * scale_factor.y
		style.expand_margin_right = (994 - source_body.end.x) * scale_factor.x
		style.expand_margin_bottom = (350 - source_body.end.y) * scale_factor.y
		styles.append(style)
	for state in ["normal", "disabled"]:
		button.add_theme_stylebox_override(state, styles[0])
	for state in ["hover", "pressed"]:
		button.add_theme_stylebox_override(state, styles[1])
	return button

func _layout() -> void:
	if canvas == null:
		return
	var factor := minf(size.x / 1920.0, size.y / 1080.0) * 960.0 / DESIGN_SIZE.x
	canvas.scale = Vector2.ONE * factor
	canvas.position = (size - DESIGN_SIZE * factor) * 0.5
