extends Control
## Modal selection is staged locally; only Confirm changes the panel's selection.
signal confirmed(record: Dictionary)
signal dismissed

const Model = preload("res://scripts/map/map_enhancement_model.gd")

var candidates: Array[Dictionary] = []
var selected: Dictionary = {}
var category := "all"
var buttons: Array[Button] = []
var grid: GridContainer
var empty_label: Label
var confirm_button: Button
var cancel_button: Button
var title_label: Label
var tabs: HBoxContainer
var _font := SystemFont.new()

func _init() -> void:
	name = "EnhancementPicker"
	z_index = 10
	mouse_filter = MOUSE_FILTER_STOP
	_font.font_names = PackedStringArray(["KaiTi", "楷体", "Microsoft YaHei"])
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.78)
	shade.mouse_filter = MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.name = "PickerPanel"
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	panel.offset_left = -405
	panel.offset_right = 405
	panel.offset_top = -285
	panel.offset_bottom = 285
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/UI-battle-item-info.webp")
	style.set_texture_margin_all(48)
	style.set_content_margin_all(44)
	style.content_margin_top = 57
	panel.add_theme_stylebox_override("panel", style)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)
	title_label = _label("选择物品", 28)
	layout.add_child(title_label)
	tabs = HBoxContainer.new()
	layout.add_child(tabs)
	set_categories(Model.BLACKSMITH_CATEGORIES)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(grid)
	empty_label = _label("暂无符合条件的物品", 22)
	layout.add_child(empty_label)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 16)
	layout.add_child(footer)
	cancel_button = _action_button("取消", "res://assets/button-quxiao.webp")
	cancel_button.pressed.connect(func(): dismissed.emit())
	footer.add_child(cancel_button)
	confirm_button = _action_button("确定", "res://assets/button-queren.webp")
	confirm_button.name = "ConfirmSelection"
	confirm_button.pressed.connect(func():
		if not selected.is_empty(): confirmed.emit(selected.duplicate(true)))
	footer.add_child(confirm_button)
	hide()

func set_categories(categories: Array) -> void:
	for child in tabs.get_children():
		tabs.remove_child(child)
		child.queue_free()
	if category != "all" and category not in categories:
		category = "all"
	var names := {"all":"全部", "weapon":"武器", "armor":"防具", "throwable":"暗器", "artifact":"法器", "talisman":"符箓"}
	for key: String in ["all"]+categories:
		var filter := _button(names.get(key,key))
		filter.toggle_mode = true
		filter.set_meta("category", key)
		filter.alignment = HORIZONTAL_ALIGNMENT_CENTER
		filter.custom_minimum_size = Vector2(132, 38)
		var button_art := StyleBoxTexture.new()
		button_art.texture = load("res://assets/UI-start-button1.webp")
		for state_name in ["normal", "disabled"]:
			filter.add_theme_stylebox_override(state_name, button_art)
		var active_art := StyleBoxTexture.new()
		active_art.texture = load("res://assets/UI-start-button2.webp")
		for state_name in ["hover", "pressed", "hover_pressed"]:
			filter.add_theme_stylebox_override(state_name, active_art)
			filter.add_theme_color_override("font_" + state_name + "_color", Color.BLACK)
		filter.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		filter.pressed.connect(func(): category = key; _rebuild())
		tabs.add_child(filter)

func present(rows: Array[Dictionary], title: String, allow_categories: bool) -> void:
	candidates = rows.duplicate(true)
	selected = {}
	category = "all"
	title_label.text = title
	tabs.visible = allow_categories
	_rebuild()
	show()

func _rebuild() -> void:
	for filter: Button in tabs.get_children():
		filter.set_pressed_no_signal(filter.get_meta("category") == category)
	if not selected.is_empty() and category != "all" and selected.get("category", "") != category:
		selected = {}
	buttons.clear()
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for record: Dictionary in candidates:
		if category != "all" and record.get("category", "") != category: continue
		var unit_id := str(record.get("unit_id", record.get("id", "")))
		var holder := PanelContainer.new()
		holder.custom_minimum_size = Vector2(165, 166)
		grid.add_child(holder)
		holder.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var content := VBoxContainer.new()
		content.name = "ItemContent"
		content.mouse_filter = MOUSE_FILTER_IGNORE
		holder.add_child(content)
		var thumbnail := MapItemThumbnail.create(content, record, 94, -1, 0.85)
		thumbnail.size_flags_horizontal = SIZE_SHRINK_CENTER
		var item_name := _label(str(record.get("name", "")), 20)
		content.add_child(item_name)
		var need_count := int(record.get("material_count", 0))
		var owned_count := int(record.get("owned_count", 0))
		var caption := "需求%d / %d" % [need_count, owned_count] if record.has("material_count") else preload("res://scripts/map/map_enhancement_model.gd").stage_name(int(record.get("enhancement_level", 0)))
		if record.has("batch_owned"): caption += " · %d张" % int(record.batch_owned)
		var detail := _label(caption, 17)
		if record.has("material_count"): detail.add_theme_color_override("font_color", Color("86e79a") if owned_count >= need_count else Color("ef8e85"))
		content.add_child(detail)
		var button := _button("")
		button.name = "SelectUnit%d" % buttons.size()
		button.set_meta("unit_id", unit_id)
		button.toggle_mode = true
		button.focus_mode = FOCUS_NONE
		for key in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		button.custom_minimum_size = Vector2.ZERO
		holder.add_child(button)
		button.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		button.set_pressed_no_signal(selected.get("unit_id", "") == unit_id)
		item_name.add_theme_color_override("font_color", Color("f3d58c") if button.button_pressed else Color("f8ecc8"))
		button.toggled.connect(func(value: bool): item_name.add_theme_color_override("font_color", Color("f3d58c") if value else Color("f8ecc8")))
		button.pressed.connect(func():
			selected = record.duplicate(true)
			for other: Button in buttons: other.button_pressed = other == button
			confirm_button.disabled = false)
		buttons.append(button)
	if not selected.is_empty() and not buttons.any(func(button): return button.get_meta("unit_id") == selected.get("unit_id", "")):
		selected = {}
	empty_label.visible = buttons.is_empty()
	confirm_button.disabled = selected.is_empty()

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("f8ecc8"))
	return label

func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(110, 38)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", Color("f8ecc8"))
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = Color("c4a567")
	style.set_border_width_all(1)
	button.add_theme_stylebox_override("normal", style if not text.is_empty() else StyleBoxEmpty.new())
	var hover := style.duplicate()
	hover.draw_center = true
	hover.bg_color = Color(0.9, 0.7, 0.25, 0.16)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("hover_pressed", hover)
	return button

func _action_button(text: String, path: String) -> Button:
	var button := _button(text)
	button.focus_mode = FOCUS_NONE
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["SimHei", "黑体", "Microsoft YaHei", "sans-serif"])
	button.add_theme_font_override("font", font)
	var artwork := StyleBoxTexture.new()
	artwork.texture = load(path)
	for key in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(key, artwork)
		button.add_theme_color_override("font_color" if key == "normal" else "font_" + key + "_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("8b8b8b"))
	return button

func _gui_input(_event: InputEvent) -> void:
	accept_event()
