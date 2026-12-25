extends Control
## Presentation only. A caller supplies completed story entries; selection is transient.
signal entry_changed(previous_index: int)

const FRAME := Rect2(32, 32, 1474, 840)
const GOLD := Color("e5c985")
const INK := Color("302b20")
var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/tudimiao_chronicle_panel.json"))
var records: Array = []
var selected_index := -1
var first_visible := 0
var row_buttons: Array[Button] = []
var row_icons: Array[TextureRect] = []
var row_titles: Array[Label] = []
var row_phases: Array[Label] = []
var detail_labels: Array[Label] = []
var title_label: Label
var phase_label: Label
var summary_label: Label
var detail_art: TextureRect
var gains_separator: Label
var gain_groups: Array[CenterContainer] = []
var gain_labels: Array[Label] = []
var gain_icons: Array[TextureRect] = []
var memo_label: Label
var empty_label: Label
var list_input: Control
var background_material: ShaderMaterial
var _kai: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()
var _harmony: Font = preload("res://scripts/ui/ui_fonts.gd").harmony()

func _init() -> void:
	name = "ChroniclePage"
	mouse_filter = MOUSE_FILTER_IGNORE
	size = FRAME.size
	_label("HeaderTitle", "header_title_rect", 38, false).text = layout.header_title
	var header_subtitle := _label("HeaderSubtitle", "header_subtitle_rect", 27)
	header_subtitle.text = layout.header_subtitle
	header_subtitle.add_theme_color_override("font_color", Color("17140f"))
	detail_art = _icon("EntryArt")
	_place(detail_art, _rect(layout.detail_art_rect))
	title_label = _label("EntryTitle", "detail_title_rect", 32)
	title_label.add_theme_font_override("font", _harmony)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	phase_label = _label("EntryPhase", "detail_phase_rect", 19, false)
	summary_label = _label("EntrySummary", "detail_summary_rect", 18)
	gains_separator = _label("GainsSeparator", "gains_separator_rect", 24)
	gains_separator.text = "·"
	_build_gain_groups()
	memo_label = _label("EntryMemo", "memo_rect", 19)
	var gains_heading := _label("GainsHeading", "gains_heading_rect", 20, false)
	gains_heading.text = "所得收获"
	var memo_heading := _label("MemoHeading", "memo_heading_rect", 20, false)
	memo_heading.text = "留念小记"
	detail_labels.assign([title_label, phase_label, summary_label, gains_separator, memo_label, gains_heading, memo_heading])
	for label: Label in [summary_label, memo_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_override("font", _harmony)
		label.add_theme_constant_override("line_spacing", 0)
	empty_label = _label("EmptyChronicle", "empty_rect", 23)
	empty_label.text = "行路方始，往后的故事，\n留待一页页记下。"
	list_input = Control.new()
	list_input.name = "ChronicleList"
	list_input.mouse_filter = MOUSE_FILTER_STOP
	var list_rect := _rect(layout.list_rect)
	_place(list_input, list_rect)
	list_input.gui_input.connect(_on_list_input)
	for i in layout.row_rects.size():
		var rect := _rect(layout.row_rects[i])
		var button := Button.new()
		button.name = "ChronicleRow%d" % (i + 1)
		button.focus_mode = FOCUS_NONE
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for style in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		list_input.add_child(button)
		button.position = rect.position - list_rect.position
		button.size = rect.size
		button.pressed.connect(func(): select_entry(first_visible + i))
		button.gui_input.connect(_on_list_input)
		row_buttons.append(button)
		var row_icon := _icon("ChronicleIcon%d" % (i + 1))
		button.add_child(row_icon)
		var icon_rect := _rect(layout.row_icon_rect)
		row_icon.position = icon_rect.position
		row_icon.size = icon_rect.size
		row_icons.append(row_icon)
		var box := VBoxContainer.new()
		button.add_child(box)
		box.position = Vector2(layout.row_text_rect[0], layout.row_text_rect[1])
		box.size = Vector2(layout.row_text_rect[2], layout.row_text_rect[3])
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 0)
		box.mouse_filter = MOUSE_FILTER_IGNORE
		for is_title in [true, false]:
			var label := Label.new()
			label.mouse_filter = MOUSE_FILTER_IGNORE
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_override("font", _harmony if is_title else _kai)
			label.add_theme_font_size_override("font_size", int(layout.row_font_size if is_title else layout.phase_font_size))
			box.add_child(label)
			if is_title: row_titles.append(label)
			else: row_phases.append(label)
	if layout.baked_row_frames:
		background_material = ShaderMaterial.new()
		background_material.shader = preload("res://scripts/map/map_chronicle_background.gdshader")
		var rects := PackedVector4Array()
		for raw: Array in layout.row_rects: rects.append(Vector4(raw[0], raw[1], raw[2], raw[3]))
		background_material.set_shader_parameter("row_rects", rects)
	refresh()

func _rect(raw: Array) -> Rect2:
	return Rect2(raw[0], raw[1], raw[2], raw[3])

func _icon(node_name: String) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = node_name
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return icon

func _set_icon(icon: TextureRect, path: String) -> void:
	icon.texture = load(path) if not path.is_empty() else null
	icon.visible = icon.texture != null

func _build_gain_groups() -> void:
	for i in layout.gain_group_rects.size():
		var group := CenterContainer.new()
		group.name = "GainGroup%d" % (i + 1)
		group.mouse_filter = MOUSE_FILTER_IGNORE
		_place(group, _rect(layout.gain_group_rects[i]))
		gain_groups.append(group)
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", int(layout.gain_icon_gap))
		group.add_child(row)
		var icon := TextureRect.new()
		icon.name = "GainIcon%d" % (i + 1)
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2.ONE * float(layout.gain_icon_size)
		icon.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(icon)
		gain_icons.append(icon)
		var label := Label.new()
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", _kai)
		label.add_theme_font_size_override("font_size", 24)
		label.add_theme_color_override("font_color", INK)
		row.add_child(label)
		gain_labels.append(label)

func _place(control: Control, rect: Rect2) -> void:
	add_child(control)
	control.position = rect.position - FRAME.position
	control.size = rect.size

func _label(node_name: String, key: String, font_size: int, ink := true) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", _kai)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK if ink else Color("f8ecc8"))
	_place(label, _rect(layout[key]))
	return label

func set_entries(entries: Array) -> void:
	records = entries.duplicate(true)
	first_visible = 0
	selected_index = 0 if not records.is_empty() else -1
	refresh()
	entry_changed.emit(-1)

func visible_count() -> int:
	return mini(layout.row_rects.size(), records.size() - first_visible)

func select_entry(index: int) -> void:
	if index < 0 or index >= records.size(): return
	var previous := selected_index
	selected_index = index
	if index < first_visible: first_visible = index
	elif index >= first_visible + row_buttons.size(): first_visible = index - row_buttons.size() + 1
	refresh()
	if previous != selected_index: entry_changed.emit(previous)

func scroll_entries(step: int) -> void:
	if records.is_empty(): return
	var previous := selected_index
	first_visible = clampi(first_visible + step, 0, maxi(0, records.size() - layout.row_rects.size()))
	# Keep the displayed detail and selected frame visible together.
	selected_index = clampi(selected_index, first_visible, first_visible + visible_count() - 1)
	refresh()
	if previous != selected_index: entry_changed.emit(previous)

func _on_list_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		scroll_entries(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()

func _fit_text(label: Label, text: String, key: String, maximum: int) -> void:
	var rect := _rect(layout[key])
	label.text = text
	for font_size in range(maximum, 14, -1):
		label.add_theme_font_size_override("font_size", font_size)
		label.size.x = rect.size.x
		# Use the actual Label's wrapping and font metrics (including fallback fonts).
		if label.get_minimum_size().y <= rect.size.y: break
	label.size = rect.size

func refresh() -> void:
	var count := visible_count()
	for i in row_buttons.size():
		row_buttons[i].visible = i < count
		if i >= count:
			_set_icon(row_icons[i], "")
			continue
		var record: Dictionary = records[first_visible + i]
		_set_icon(row_icons[i], record.get("list_icon", ""))
		row_titles[i].text = record.title
		row_phases[i].text = "·\u2009%s\u2009·" % record.phase
		var selected := first_visible + i == selected_index
		row_titles[i].add_theme_color_override("font_color", Color("fff9df") if selected else Color("f8ecc8"))
		row_phases[i].add_theme_color_override("font_color", Color("f8ecc8") if selected else Color("c7b68e"))
	if background_material != null:
		background_material.set_shader_parameter("visible_rows", count)
		background_material.set_shader_parameter("selected_row", selected_index - first_visible)
	empty_label.visible = records.is_empty()
	for label: Label in detail_labels: label.visible = not records.is_empty()
	for group: CenterContainer in gain_groups: group.visible = not records.is_empty()
	if records.is_empty():
		_set_icon(detail_art, "")
		for icon: TextureRect in gain_icons: _set_icon(icon, "")
	if selected_index >= 0 and selected_index < records.size():
		var record: Dictionary = records[selected_index]
		_set_icon(detail_art, record.get("detail_art", ""))
		title_label.text = record.title
		phase_label.text = "%s·%s" % [record.phase, ("%d岁" % int(record.completed_age)) if record.has("completed_age") else "年龄未记"]
		# Preserve the inset beside the two ornaments, including legacy unknown ages.
		for font_size in range(19, 14, -1):
			phase_label.add_theme_font_size_override("font_size", font_size)
			if phase_label.get_minimum_size().x <= float(layout.detail_phase_rect[2]) - 16.0: break
		phase_label.size = _rect(layout.detail_phase_rect).size
		var gains: Array = record.get("gains", [])
		var icons: Array = record.get("gain_icons", [])
		gains_separator.visible = gains.size() > 1
		for i in gain_labels.size():
			var has_gain := i < gains.size()
			gain_groups[i].visible = has_gain
			gain_labels[i].text = str(gains[i]) if has_gain else ""
			var path: String = icons[i] if has_gain and i < icons.size() else ""
			_set_icon(gain_icons[i], path)
		_fit_text(summary_label, record.summary, "detail_summary_rect", 18)
		_fit_text(memo_label, record.memo, "memo_rect", 19)
	queue_redraw()

func ellipsis_centers() -> PackedVector2Array:
	var result := PackedVector2Array()
	if visible_count() == 0: return result
	var last := _rect(layout.row_rects[visible_count() - 1])
	for i in 3:
		result.append(Vector2(last.get_center().x, last.end.y + float(layout.ellipsis_first_offset) + i * float(layout.ellipsis_step)) - FRAME.position)
	return result

func _draw() -> void:
	var count := visible_count()
	if count == 0: return
	var x := float(layout.timeline_x) - FRAME.position.x
	var centers := PackedVector2Array()
	for i in count:
		centers.append(Vector2(x, _rect(layout.row_rects[i]).get_center().y - FRAME.position.y))
	if count > 1: draw_line(centers[0], centers[count - 1], GOLD, float(layout.timeline_width), true)
	var tail_end := ellipsis_centers()[2].y
	var tail_start := centers[count - 1].y + float(layout.timeline_radius) + 3.0
	var y := tail_start
	while y < tail_end:
		var alpha := 0.85 * pow(1.0 - (y - tail_start) / (tail_end - tail_start), 1.5)
		draw_line(Vector2(x, y), Vector2(x, minf(y + float(layout.timeline_tail_dash), tail_end)), Color(GOLD, alpha), float(layout.timeline_width), true)
		y += float(layout.timeline_tail_dash) + float(layout.timeline_tail_gap)
	for i in count:
		var center := centers[i]
		var selected := first_visible + i == selected_index
		draw_circle(center, float(layout.timeline_radius) + 3.0, Color(GOLD, 0.14 if selected else 0.06), true, -1.0, true)
		draw_circle(center, float(layout.timeline_radius), Color("f8d879"), true, -1.0, true)
		draw_arc(center, float(layout.timeline_radius), 0, TAU, 32, Color("fff4c9"), 1.4 if selected else 0.8, true)
		if not layout.baked_row_frames:
			draw_style_box(_row_style(selected), Rect2(_rect(layout.row_rects[i]).position - FRAME.position, _rect(layout.row_rects[i]).size))
	for point in ellipsis_centers(): draw_circle(point, float(layout.ellipsis_radius), GOLD, true, -1.0, true)

func _row_style(selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.12, 0.12, 0.8)
	style.border_color = Color("ffe4a1") if selected else GOLD
	style.set_border_width_all(2 if selected else 1)
	style.set_corner_radius_all(8)
	return style
