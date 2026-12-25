extends Control
## UI selection and preview only; does not grant buffs or consume incense.
signal prayer_requested(wish_id: String, quantity: int)
signal incense_changed(count: int)
signal wish_changed
const FRAME := Rect2(32, 32, 1474, 840)
var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/tudimiao_prayer_panel.json"))
var wishes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/tudimiao_prayers.json"))
var selected_index := 0
var incense_count := 1
var wish_title: Label
var wish_summary: Label
var quantity_label: Label
var incense_description: Label
var incense_name: Label
var incense_separator: Label
var duration_value: Label
var blessing_title: Label
var effect_label: Label
var effect_change: Label
var blessing_description: Label
var single_wish: Label
var previous_button: Button
var next_button: Button
var previous_caption: Button
var next_caption: Button
var minus_button: Button
var plus_button: Button
var image_slots: Dictionary = {}
var incense_image: TextureRect
var effect_icon: TextureRect
var description_icon: TextureRect
var _incense_textures: Array[Texture2D] = []
var _wish_icon_textures: Dictionary = {}
var burn_button: TextureButton
var _font: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()
var _harmony: Font = preload("res://scripts/ui/ui_fonts.gd").harmony()

func _init() -> void:
	name = "PrayerPage"
	mouse_filter = MOUSE_FILTER_IGNORE
	size = FRAME.size
	wish_title = _label("WishTitle", "wish_title_rect", 38)
	wish_summary = _label("WishSummary", "wish_summary_rect", 27)
	wish_summary.add_theme_color_override("font_color", Color("302b20"))
	previous_button = _button("PreviousWish", "previous_rect", "", func(): select_wish(-1))
	next_button = _button("NextWish", "next_rect", "", func(): select_wish(1))
	previous_caption = _button("PreviousCaption", "previous_caption_rect", "‹ 上条", func(): select_wish(-1), false, 19)
	next_caption = _button("NextCaption", "next_caption_rect", "下条 ›", func(): select_wish(1), false, 19)
	for button: Button in [previous_caption, next_caption]:
		button.add_theme_font_override("font", _harmony)
		button.add_theme_color_override("font_color", Color("634321"))
		button.add_theme_color_override("font_hover_color", Color("302b20"))
	_build_incense_name()
	incense_description = _label("IncenseDescription", "incense_description_rect", 21)
	quantity_label = _label("IncenseQuantity", "quantity_rect", 29)
	minus_button = _button("DecreaseIncense", "minus_rect", "", func(): set_incense(incense_count - 1), true, 22, 0.8)
	plus_button = _button("IncreaseIncense", "plus_rect", "", func(): set_incense(incense_count + 1), true, 22, 0.8)
	for button: Button in [minus_button, plus_button]:
		button.draw.connect(_draw_quantity_symbol.bind(button, button == plus_button))
	_label("DurationHeading", "duration_label_rect", 25).text = "持续时间"
	duration_value = _label("DurationValue", "duration_value_rect", 27)
	duration_value.add_theme_color_override("font_color", MapGatheringDialog.INK)
	single_wish = _label("SingleWishNotice", "single_wish_rect", 25)
	single_wish.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	single_wish.text = "一次只能祈愿一类"
	_label("PreviewHeading", "preview_heading_rect", 27).text = "祈愿祝福预览"
	blessing_title = _label("BlessingTitle", "blessing_title_rect", 36)
	effect_label = _label("EffectLabel", "effect_label_rect", 25)
	effect_change = _label("EffectChange", "effect_change_rect", 27)
	# Reuse existing UI ink; no new keyword palette is introduced here.
	effect_change.add_theme_color_override("font_color", MapGatheringDialog.INK)
	blessing_description = _label("BlessingDescription", "description_rect", 26)
	for label: Label in [effect_label, effect_change, blessing_description]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for key in ["incense_image", "effect_icon", "description_icon"]:
		var slot := Control.new()
		slot.name = key.to_pascal_case() + "Slot"
		slot.mouse_filter = MOUSE_FILTER_IGNORE
		_place(slot, key + "_rect")
		image_slots[key] = slot
	incense_image = _slot_image("incense_image", "IncenseImage")
	effect_icon = _slot_image("effect_icon", "EffectIcon")
	description_icon = _slot_image("description_icon", "DescriptionIcon")
	_scale_effect_group("EffectGroup", image_slots.effect_icon, [effect_label, effect_change])
	_scale_effect_group("DescriptionGroup", image_slots.description_icon, [blessing_description])
	for path: String in layout.incense_images:
		_incense_textures.append(load(path))
	for wish: Dictionary in wishes:
		for key: String in ["effect_icon", "description_icon"]:
			var path: String = wish[key]
			_wish_icon_textures[path] = load(path)
	# Both full image canvases share the recorded center and scale, including glow padding.
	burn_button = TextureButton.new()
	burn_button.name = "BurnPrayer"
	burn_button.texture_normal = load(layout.burn_button_normal)
	burn_button.texture_hover = load(layout.burn_button_hover)
	burn_button.texture_pressed = burn_button.texture_hover
	burn_button.ignore_texture_size = true
	burn_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	burn_button.focus_mode = FOCUS_NONE
	burn_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(burn_button, "burn_button_rect")
	burn_button.pressed.connect(func(): prayer_requested.emit(wishes[selected_index].id, incense_count))
	refresh()

func _build_incense_name() -> void:
	incense_name = _label("IncenseName", "incense_name_rect", 29)
	incense_separator = _label("IncenseSeparator", "incense_name_rect", 29)
	incense_name.text = "清香"
	incense_separator.text = "·"
	var original_width := _font.get_string_size("清香 ·", HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x
	var name_width := _font.get_string_size("清香", HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x
	var dot_width := _font.get_string_size("·", HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x
	var gap := _font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x + dot_width * 0.5
	# Preserve the name's former position; only draw the separator closer to it.
	incense_name.position.x += (float(layout.incense_name_rect[2]) - original_width) * 0.5
	incense_separator.position.x = incense_name.position.x + name_width + gap * float(layout.incense_name_gap_scale) - dot_width * 0.5
	for label: Label in [incense_name, incense_separator]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.size.x = label.get_minimum_size().x

func _scale_effect_group(node_name: String, icon_slot: Control, labels: Array) -> void:
	var group := Control.new()
	group.name = node_name
	group.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(group)
	group.position = icon_slot.position + icon_slot.size * 0.5
	group.scale = Vector2.ONE * float(layout.effect_group_scale)
	# Scale the entire group about the original icon center, keeping that center fixed.
	for child: Control in [icon_slot] + labels:
		var original_position := child.position
		child.reparent(group, false)
		child.position = original_position - group.position

func _slot_image(key: String, node_name: String) -> TextureRect:
	var image := TextureRect.new()
	image.name = node_name
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image_slots[key].add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return image

func _place(control: Control, key: String) -> void:
	var raw: Array = layout[key]
	add_child(control)
	control.position = Vector2(raw[0], raw[1]) - FRAME.position
	control.size = Vector2(raw[2], raw[3])

func _label(node_name: String, key: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("f8ecc8"))
	_place(label, key)
	return label

func _button(node_name: String, key: String, text: String, action: Callable, outlined := false, font_size := 28, draw_scale := 1.0) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color("f8ecc8"))
	button.add_theme_color_override("font_hover_color", Color("fffbea"))
	button.add_theme_color_override("font_disabled_color", Color("81796b"))
	for state in ["normal", "pressed", "hover", "hover_pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(1, 0.83, 0.44, 0.12 if state in ["hover", "hover_pressed"] else 0)
		style.border_color = Color("81796b") if state == "disabled" else Color("bca66a")
		style.set_border_width_all(1 if outlined else 0)
		style.set_corner_radius_all(5)
		button.add_theme_stylebox_override(state, style)
	_place(button, key)
	# Scale the whole button so font/theme minimums cannot stretch the requested visual bounds.
	if draw_scale != 1.0:
		button.scale = Vector2.ONE * draw_scale
		button.size = Vector2(layout[key][2], layout[key][3]) / draw_scale
	button.pressed.connect(action)
	return button

func select_wish(step: int) -> void:
	var previous := selected_index
	selected_index = posmod(selected_index + step, wishes.size())
	refresh()
	if previous != selected_index: wish_changed.emit()

func _draw_quantity_symbol(button: Button, is_plus: bool) -> void:
	# Geometry is centered in the actual frame, independent of font bearings/fallback.
	var center := button.size * 0.5
	var ink := button.get_theme_color("font_disabled_color" if button.disabled else "font_color")
	button.draw_line(center - Vector2(6, 0), center + Vector2(6, 0), ink, 1.5, true)
	if is_plus:
		button.draw_line(center - Vector2(0, 6), center + Vector2(0, 6), ink, 1.5, true)

func set_incense(value: int) -> void:
	var previous := incense_count
	incense_count = clampi(value, int(layout.incense_min), int(layout.incense_max))
	refresh()
	if previous != incense_count: incense_changed.emit(incense_count)

func reset_selection() -> void:
	selected_index = 0
	incense_count = int(layout.incense_min)
	refresh()

func refresh() -> void:
	var wish: Dictionary = wishes[selected_index]
	wish_title.text = wish.name
	wish_summary.text = wish.summary
	effect_label.text = wish.effect_label
	effect_change.text = wish.change
	blessing_description.text = wish.description
	effect_icon.texture = _wish_icon_textures[wish.effect_icon]
	description_icon.texture = _wish_icon_textures[wish.description_icon]
	quantity_label.text = "%d支" % incense_count
	incense_description.text = layout.incense_descriptions[incense_count - int(layout.incense_min)]
	incense_image.texture = _incense_textures[incense_count - int(layout.incense_min)]
	duration_value.text = "%d天" % (incense_count * int(layout.days_per_incense))
	blessing_title.text = layout.blessing_titles[incense_count - int(layout.incense_min)]
	minus_button.disabled = incense_count == int(layout.incense_min)
	plus_button.disabled = incense_count == int(layout.incense_max)
	minus_button.mouse_default_cursor_shape = CURSOR_ARROW if minus_button.disabled else CURSOR_POINTING_HAND
	plus_button.mouse_default_cursor_shape = CURSOR_ARROW if plus_button.disabled else CURSOR_POINTING_HAND
