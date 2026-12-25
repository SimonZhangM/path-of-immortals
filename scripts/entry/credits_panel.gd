extends Control
## Data-driven start-menu credits and third-party license dialog.
signal closed

const CONFIG_PATH := "res://data/ui/credits.json"
const START_MENU_CONFIG_PATH := "res://data/ui/start_menu.json"
const UiFonts := preload("res://scripts/ui/ui_fonts.gd")
const UiScrollbars := preload("res://scripts/ui/ui_scrollbars.gd")
const GOLD := Color("e5bd6e")
const TITLE_BRIGHT := Color("fff2cc")
const SECTION_CREAM := Color("f8ecca")
const WARM_WHITE := Color("f4ead0")
const MUTED := Color("c5d0d7")

var canvas: Control
var close_button: TextureButton
var return_button: Button
var left_scroll: ScrollContainer
var right_scroll: ScrollContainer
var _config: Dictionary = {}
var _song: SystemFont = UiFonts.simsun()
var _bold_song := FontVariation.new()
var _harmony: Font = UiFonts.harmony()
var _finished := false

func _ready() -> void:
	name = "CreditsPanel"
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 90
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bold_song.base_font = _song
	_bold_song.variation_embolden = 0.8
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	_config = parsed if parsed is Dictionary else {}
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.name = "CreditsCanvas"
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var src_size: Array = _config.get("source_size", [1672, 941])
	canvas.size = Vector2(float(src_size[0]), float(src_size[1]))
	add_child(canvas)
	var art := TextureRect.new()
	art.texture = load(str(_config.get("frame", "res://assets/UI-game-systemsetup.webp")))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.position.y = float(_config.get("frame_offset_y", 20))
	_build_header()
	_build_body()
	_build_footer()
	_build_close()
	resized.connect(_layout)
	_layout()

func _build_header() -> void:
	var title := Label.new()
	title.name = "CreditsTitle"
	title.text = str(_config.get("title", "制作名单"))
	# Vertically center visible Song glyph ink between the top inner border (y=72) and header rule (y=157).
	title.position = Vector2(104, 74)
	title.size = Vector2(1464, 85)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_override("font", _bold_song)
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", TITLE_BRIGHT)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	title.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(title)
	_line(canvas, Vector2(88, 157), 1496)

func _build_body() -> void:
	var left_rect := Rect2(108, 186, 692, 582)
	left_scroll = _make_scroll(left_rect, "LeftCreditsScroll")
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 24)
	left_scroll.add_child(left_col)
	_build_work_banner(left_col)
	var creators: Array = _config.get("creators", [])
	if not creators.is_empty():
		_add_heading(left_col, str(_config.get("creator_heading", "制作与开发")))
		var creator_box := VBoxContainer.new()
		creator_box.add_theme_constant_override("separation", 14)
		left_col.add_child(creator_box)
		for item: Variant in creators:
			if item is Dictionary:
				_add_credit_row(creator_box, str(item.get("role", "")), str(item.get("name", "")), true)
	var tools: Array = _config.get("tools", [])
	if not tools.is_empty():
		_add_heading(left_col, str(_config.get("tools_heading", "创作辅助工具")))
		var tools_box := VBoxContainer.new()
		tools_box.add_theme_constant_override("separation", 14)
		left_col.add_child(tools_box)
		for item: Variant in tools:
			if item is Dictionary:
				_add_credit_row(tools_box, str(item.get("role", "")), str(item.get("name", "")), false)

	var divider := ColorRect.new()
	divider.color = Color(0.9, 0.73, 0.4, 0.42)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.position = Vector2(835.5, 196)
	divider.size = Vector2(1, 558)
	canvas.add_child(divider)

	var right_rect := Rect2(872, 186, 692, 582)
	right_scroll = _make_scroll(right_rect, "RightCreditsScroll")
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 24)
	right_scroll.add_child(right_col)

	var thanks: Array = _config.get("thanks", [])
	if not thanks.is_empty():
		var thanks_section := VBoxContainer.new()
		thanks_section.add_theme_constant_override("separation", 21)
		thanks_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right_col.add_child(thanks_section)
		_add_heading(thanks_section, str(_config.get("thanks_heading", "特别鸣谢")))
		var thanks_wrap := MarginContainer.new()
		thanks_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thanks_wrap.add_theme_constant_override("margin_bottom", 3)
		var thanks_card := PanelContainer.new()
		thanks_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color("0b1c29b8")
		card_style.border_color = Color("c4a45a80")
		card_style.set_border_width_all(1)
		card_style.set_corner_radius_all(8)
		card_style.content_margin_left = 22
		card_style.content_margin_right = 22
		card_style.content_margin_top = 18
		card_style.content_margin_bottom = 18
		thanks_card.add_theme_stylebox_override("panel", card_style)
		var thanks_box := VBoxContainer.new()
		thanks_box.add_theme_constant_override("separation", 10)
		thanks_card.add_child(thanks_box)
		for line_text: Variant in thanks:
			var note := _body_label(str(line_text), 23, Color("f7e8c4"))
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			thanks_box.add_child(note)
		thanks_wrap.add_child(thanks_card)
		thanks_section.add_child(thanks_wrap)

	var licenses: Array = _config.get("licenses", [])
	if not licenses.is_empty():
		_add_heading(right_col, str(_config.get("licenses_heading", "引擎与字体声明")))
		var lic_box := VBoxContainer.new()
		lic_box.add_theme_constant_override("separation", 18)
		right_col.add_child(lic_box)
		for item: Variant in licenses:
			if item is Dictionary:
				_add_license_block(lic_box, str(item.get("name", "")), str(item.get("description", "")))

func _build_work_banner(parent: VBoxContainer) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 16)
	box.add_child(title_row)
	var work := Label.new()
	work.text = str(_config.get("work_title", "苍澜界"))
	work.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work.add_theme_font_override("font", _bold_song)
	work.add_theme_font_size_override("font_size", 36)
	work.add_theme_color_override("font_color", Color("f7e4b2"))
	title_row.add_child(work)
	var version_text := _read_version()
	if not version_text.is_empty():
		var ver_pill := PanelContainer.new()
		ver_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ver_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ps := StyleBoxFlat.new()
		ps.bg_color = Color("0c202ecc")
		ps.border_color = Color("b6975499")
		ps.set_border_width_all(1)
		ps.set_corner_radius_all(6)
		ps.content_margin_left = 12
		ps.content_margin_right = 12
		ps.content_margin_top = 3
		ps.content_margin_bottom = 3
		ver_pill.add_theme_stylebox_override("panel", ps)
		var ver_label := _body_label(version_text, 19, GOLD)
		ver_pill.add_child(ver_label)
		title_row.add_child(ver_pill)
	var subtitle := str(_config.get("subtitle", "")).strip_edges()
	if not subtitle.is_empty():
		box.add_child(_body_label(subtitle, 20, Color("b9b09a")))
	var studio := str(_config.get("studio", "")).strip_edges()
	if not studio.is_empty():
		box.add_child(_body_label("%s：%s" % [str(_config.get("studio_label", "出品")), studio], 22, WARM_WHITE))

func _read_version() -> String:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(START_MENU_CONFIG_PATH))
	if raw is Dictionary:
		return str(raw.get("version", "")).strip_edges()
	return ""

func _make_scroll(rect: Rect2, node_name: String) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = node_name
	scroll.position = rect.position
	scroll.size = rect.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiScrollbars.apply(scroll)
	canvas.add_child(scroll)
	return scroll

func _add_heading(parent: VBoxContainer, title: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 44
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var icon := TextureRect.new()
	icon.texture = load(str(_config.get("heading_icon", "res://assets/UI-map-scrollstar.webp")))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(28, 32)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.text = title
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _bold_song)
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", SECTION_CREAM)
	row.add_child(label)
	var rule := HSeparator.new()
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := StyleBoxLine.new()
	line.color = Color(0.9, 0.73, 0.4, 0.42)
	line.thickness = 1
	rule.add_theme_stylebox_override("separator", line)
	row.add_child(rule)

func _add_credit_row(parent: VBoxContainer, role: String, person: String, highlight: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var role_lbl := _body_label(role, 23, MUTED)
	role_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(role_lbl)
	var name_lbl := _body_label(person, 26 if highlight else 23, Color("ffe4a0") if highlight else WARM_WHITE)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(name_lbl)

func _add_license_block(parent: VBoxContainer, title: String, desc: String) -> void:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 6)
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(block)
	var head := _body_label(title, 23, Color("f5dc99"))
	block.add_child(head)
	var body := _body_label(desc, 20, MUTED)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	block.add_child(body)

func _body_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _harmony)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label

func _build_footer() -> void:
	_line(canvas, Vector2(88, 793), 1496)
	return_button = Button.new()
	return_button.name = "CreditsReturnButton"
	return_button.text = "返回"
	return_button.position = Vector2(721, 824)
	return_button.size = Vector2(230, 58)
	return_button.focus_mode = Control.FOCUS_NONE
	return_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return_button.add_theme_font_override("font", _bold_song)
	return_button.add_theme_font_size_override("font_size", 28)
	return_button.add_theme_color_override("font_color", Color.WHITE)
	return_button.add_theme_color_override("font_hover_color", Color.BLACK)
	return_button.add_theme_color_override("font_pressed_color", Color.BLACK)
	var normal := StyleBoxTexture.new()
	normal.texture = load(str(_config.get("button_normal", "res://assets/UI-start-button3.webp")))
	var hover := StyleBoxTexture.new()
	hover.texture = load(str(_config.get("button_hover", "res://assets/UI-start-button2.webp")))
	for kind in ["normal", "disabled"]:
		return_button.add_theme_stylebox_override(kind, normal)
	for kind in ["hover", "pressed", "hover_pressed"]:
		return_button.add_theme_stylebox_override(kind, hover)
	return_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return_button.pressed.connect(close)
	canvas.add_child(return_button)

func _build_close() -> void:
	close_button = TextureButton.new()
	close_button.name = "CloseCredits"
	close_button.texture_normal = load(str(_config.get("close_icon", "res://assets/UI-battle-record-close.webp")))
	close_button.ignore_texture_size = true
	close_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	close_button.position = Vector2(1590, 26)
	close_button.size = Vector2(64, 64)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var mask := BitMap.new()
	mask.create_from_image_alpha(close_button.texture_normal.get_image(), 0.1)
	close_button.texture_click_mask = mask
	close_button.pressed.connect(close)
	canvas.add_child(close_button)

func _line(parent: Control, at: Vector2, width: float) -> void:
	var rule := ColorRect.new()
	rule.color = Color(0.9, 0.73, 0.4, 0.48)
	rule.position = at
	rule.size = Vector2(width, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)

func _layout() -> void:
	if canvas == null or _config.is_empty():
		return
	var frac: Array = _config.get("viewport_fraction", [0.94, 0.84])
	var factor := minf(size.x * float(frac[0]) / canvas.size.x, size.y * float(frac[1]) / canvas.size.y)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (size - canvas.size * factor) * 0.5

func close() -> void:
	if _finished:
		return
	_finished = true
	closed.emit()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _finished:
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close()
