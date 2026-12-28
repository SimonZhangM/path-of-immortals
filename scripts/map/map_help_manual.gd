extends Control
## The art and all interactive areas share the same design coordinates.
signal closed

const DESIGN_SIZE := Vector2(1384, 762)
const PAGE_DATA := "res://data/ui/help_manual.json"
const Keys = preload("res://scripts/settings/settings_input.gd")
const TAB_Y := 161.0
const TAB_STEP := 97.0
const PAGER_CENTER := Vector2(176, 671)
const ARROW_OFFSET := Vector2(109, 0)
const DOT_STEP := 27.0

class ManualCanvas extends Control:
	const IVORY := Color("faedcf")
	const GOLD := Color("f3ce84")
	const PARCHMENT := Color("e7e1cf")
	const EDGE := Color("a28653")
	const DIM := Color("976f4166")
	const SHOT := "res://assets/UI-game-help-shot-%s.png"
	const ART_AREA := Rect2(386, 211, 508, 382)
	const TYPE_SCALE := 1.5

	var song := UiFonts.bold(UiFonts.simsun(), 0.55)
	var heading := UiFonts.bold(UiFonts.simsun(), 0.68)
	var body := UiFonts.harmony()
	var surface: Texture2D = load("res://assets/UI-game-help-key-surface.webp")
	var backing: Texture2D
	var selected: Texture2D
	var shot: Texture2D
	var detail: Texture2D
	var icons: Array[Texture2D] = []
	var pages: Array = []
	var current := -1
	var page: Dictionary
	var bindings: Dictionary

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = DESIGN_SIZE

	func dot_center(index: int) -> Vector2:
		return PAGER_CENTER + Vector2((index - (pages.size() - 1) * 0.5) * DOT_STEP, 0)

	func configure(index: int) -> void:
		current = index
		page = pages[index]
		selected = load(page.texture)
		shot = load(SHOT % page.shot)
		detail = load(SHOT % page.detail) if page.has("detail") else null
		icons.clear()
		for item: Array in page.get("legend", []):
			icons.append(load("res://assets/" + item[0]))
		# Body and footer may refer to different input contexts even on the same page.
		bindings = page.get("inline_keys", {}).duplicate()
		for item: Array in page["keys"]:
			if not item[0].is_empty():
				bindings[item[0]] = item[1]
		for action: String in bindings:
			var label := Keys.action_label(action)
			if not label.is_empty():
				bindings[action] = label
		queue_redraw()

	func _draw() -> void:
		if current < 0 or backing == null or selected == null or surface == null or body == null:
			return
		_draw_frame()
		_draw_directory()
		_draw_illustration()
		_draw_instructions()
		_draw_shortcuts()

	func _text(value: String, at: Vector2, pixels: int, color: Color, font: Font, width: float, center := false) -> void:
		# Rasterize at the artwork's native resolution even when the window is smaller.
		var px := roundi(pixels * TYPE_SCALE)
		var span := ceilf(width * TYPE_SCALE) + 1.0
		while px > 15 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > span:
			px -= 1
		var pos := (at * TYPE_SCALE).round()
		pos.y += roundf((font.get_ascent(px) - font.get_descent(px)) * 0.5)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE / TYPE_SCALE)
		draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT, span, px, color)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

	func _panel(rect: Rect2, fill: Color, stroke: Color, radius := 5) -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = fill
		box.border_color = stroke
		box.set_border_width_all(1)
		box.set_corner_radius_all(radius)
		draw_style_box(box, rect)

	func _tile(texture: Texture2D, dest: Rect2, crop: Rect2) -> void:
		var ratio := texture.get_size() / DESIGN_SIZE
		draw_texture_rect_region(texture, dest, Rect2(crop.position * ratio, crop.size * ratio))

	func _diamond(p: Vector2, radius: float, color: Color, solid := true) -> void:
		var points := PackedVector2Array([p + Vector2.UP * radius, p + Vector2.RIGHT * radius,
			p + Vector2.DOWN * radius, p + Vector2.LEFT * radius, p + Vector2.UP * radius])
		if solid:
			draw_colored_polygon(points, color)
		draw_polyline(points, color, 1.15, true)

	func _draw_frame() -> void:
		# Keep the title, border and clouds. Fade out the new sidebar above the lower ornament.
		draw_texture_rect(backing, Rect2(Vector2.ZERO, DESIGN_SIZE), false)
		var ink := Color("0b1823")
		var clear := Color(ink, 0.0)
		draw_rect(Rect2(27, 106, 301, 582), ink)
		draw_polygon(PackedVector2Array([Vector2(27, 688), Vector2(328, 688), Vector2(341, 735), Vector2(38, 735)]),
			PackedColorArray([ink, ink, clear, clear]))
		draw_polygon(PackedVector2Array([Vector2(27, 650), Vector2(27, 688), Vector2(38, 735), Vector2(17, 710), Vector2(17, 651)]),
			PackedColorArray([ink, ink, clear, clear, clear]))
		draw_texture_rect_region(surface, Rect2(353, 97, 519, 45), Rect2(0, 0, 770, 64))
		draw_texture_rect_region(surface, Rect2(354, 140, 998, 349), Rect2(0, 0, 1460, 279))
		draw_texture_rect(surface, Rect2(370, 480, 980, 240), false)
		draw_rect(Rect2(381, 120, 4, 34), GOLD)
		_text(page.heading, Vector2(402, 136), 35, IVORY, heading, 790)
		draw_line(Vector2(381, 179), Vector2(1340, 179), DIM)
		draw_line(Vector2(381, 626), Vector2(1340, 626), Color("b69761bb"))

	func _draw_directory() -> void:
		# The current sheet supplies its highlight and every other tab's neutral icon.
		for i in pages.size():
			var y := TAB_Y + TAB_STEP * i
			var source_y := 137.5 + float(pages[i].art_row) * 67.0
			if i == current:
				_tile(selected, Rect2(28, y - 33, 296, 66), Rect2(28, source_y - 30, 296, 60))
				_tile(selected, Rect2(108, y - 22.5, 172, 45), Rect2(108, source_y - 21.2, 172, 1.2))
			else:
				_tile(selected, Rect2(48, y - 26, 54, 52), Rect2(48, source_y - 26, 54, 52))
			_text(pages[i].title, Vector2(113, y), 26, IVORY if i == current else Color("e7d6b6"), song, 182)
			if i < pages.size() - 1:
				draw_line(Vector2(51, y + 48), Vector2(304, y + 48), Color("ad946b50"))
		for side: int in [-1, 1]:
			var mid := PAGER_CENTER + ARROW_OFFSET * side
			var color := GOLD if current + side >= 0 and current + side < pages.size() else Color("786d56")
			draw_polyline(PackedVector2Array([mid + Vector2(-side * 5, -9), mid + Vector2(side * 5, 0),
				mid + Vector2(-side * 5, 9)]), color, 2.4, true)
		for i in pages.size():
			_diamond(dot_center(i), 6.5 if i == current else 4.4, GOLD if i == current else EDGE, i == current)

	func _draw_instructions() -> void:
		for i: int in page.rows.size():
			var y := 264.0 + 137.0 * i
			var row: Array = page.rows[i]
			_diamond(Vector2(944, y - 25), 5, GOLD)
			_text(row[0], Vector2(963, y - 26), 26, GOLD, heading, 377)
			_text(str(row[1]).format(bindings), Vector2(937, y + 23), 22, PARCHMENT, body, 405)
			if i < page.rows.size() - 1:
				draw_line(Vector2(937, y + 69), Vector2(1340, y + 69), Color("b8b69836"))

	func _draw_shortcuts() -> void:
		_text("常用操作", Vector2(385, 677), 23, GOLD, song, 115)
		draw_line(Vector2(504, 664), Vector2(504, 692), DIM, 1.4)
		var items: Array = page["keys"]
		var labels: Array[float] = []
		var chips: Array[float] = []
		var available := 796.0
		var total := 0.0
		for item: Array in items:
			var key: String = bindings.get(item[0], item[1])
			var chip := maxf(46, body.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 24)
			var label := body.get_string_size(item[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 2
			labels.append(label)
			chips.append(chip)
			available -= 12 + label
			total += chip
		# Keep the descriptive labels readable when several bindings have long key names.
		var gaps := maxi(1, items.size() - 1)
		var gap := clampf((available - total) / gaps, 12, 83)
		var chip_scale := minf(1.0, (available - gap * gaps) / total)
		var x := 535.0
		for j in items.size():
			var item: Array = items[j]
			var width := chips[j] * chip_scale
			_panel(Rect2(x, 657, width, 41), Color("142b39"), Color("b39158"))
			_text(bindings.get(item[0], item[1]), Vector2(x + 3, 677), 20, IVORY, body, width - 6, true)
			x += width + 12
			_text(item[2], Vector2(x, 677), 20, PARCHMENT, body, labels[j])
			x += labels[j] + gap

	func _draw_illustration() -> void:
		var r := ART_AREA
		_panel(r.grow(5), Color("081722"), EDGE, 7)
		draw_rect(r.grow(1), Color("5f5641"), false, 1)
		if shot == null:
			return
		match page.id:
			"basic":
				var crop := Rect2(8, 0, 588, 442)
				draw_texture_rect_region(shot, r, crop)
				var p := r.position + Vector2(358, 161) * r.size / crop.size
				draw_arc(p, 22, 0, TAU, 80, Color("593619c0"), 5, true)
				draw_arc(p, 22, 0, TAU, 80, Color("ffdf85"), 2.5, true)
				draw_texture_rect(preload("res://assets/UI-map-cursor-jade-interact.png"), Rect2(p + Vector2(-7, 6), Vector2(69, 69)), false)
			"map":
				draw_texture_rect(shot, r, false, Color(0.8, 0.9, 1.0, 0.135))
				draw_line(r.position + Vector2(26, 191), r.position + Vector2(482, 191), Color("bca3767f"))
				draw_line(r.position + Vector2(254, 22), r.position + Vector2(254, 360), Color("bca3767f"))
				_diamond(r.get_center(), 5, GOLD)
				for i in icons.size():
					var p := r.position + Vector2(127 + 254 * (i % 2), 76 + 191 * floori(i * 0.5))
					var icon_size := Vector2(64, 85) if i == 0 else Vector2(86, 86)
					if icons[i] != null:
						draw_texture_rect(icons[i], Rect2(p - icon_size * 0.5, icon_size), false)
					_text(page.legend[i][1], p + Vector2(-100, 68), 23, IVORY, body, 200, true)
			"bag":
				draw_texture_rect_region(shot, r, Rect2(0, 29, 609, 458))
				var cell := r.position + Vector2(405.5, 190.5)
				_panel(Rect2(cell - Vector2(46.5, 46.5), Vector2(93, 93)), Color("29c8a84f"), Color("008471"), 12)
				_panel(Rect2(cell - Vector2(45.5, 45.5), Vector2(91, 91)), Color.TRANSPARENT, Color("008471"), 11)
				draw_texture_rect(preload("res://assets/item-weapon-xp-chaifu.webp"), Rect2(cell - Vector2(44, 43), Vector2(88, 88)), false)
				draw_texture_rect(preload("res://assets/UI-map-cursor-jade-dragging.png"), Rect2(cell + Vector2(1, 2), Vector2(68, 68)), false)
			"battle":
				draw_texture_rect(shot, Rect2(386, 211, 508, 286), false)
				draw_rect(Rect2(386, 497, 508, 96), Color("102432"))
				draw_line(Vector2(386, 497), Vector2(894, 497), EDGE)
				_text("计时器下方", Vector2(410, 545), 20, IVORY, body, 126)
				if detail != null:
					draw_texture_rect(detail, Rect2(540, 517, 322, 57), false)
			"cultivation":
				draw_texture_rect_region(shot, r, Rect2(234, 93, 449, 338))

var initial_page := "basic"
var page_index := -1
var pages: Array
var canvas := ManualCanvas.new()
var tabs: Array[Button] = []
var dots: Array[Button] = []
var previous_button: Button
var next_button: Button
var close_button: Button
var _touch_start := Vector2.INF

func _ready() -> void:
	name = "HelpManual"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.06, 0.1, 0.68)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(canvas)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PAGE_DATA))
	pages = parsed.get("pages", []) if parsed is Dictionary else []
	canvas.pages = pages
	var start_index := 0
	for i in pages.size():
		var page: Dictionary = pages[i]
		if page.id == "map":
			canvas.backing = load(page.texture)
		if page.id == initial_page:
			start_index = i
		var tab := _hotspot(page.title, Rect2(32, TAB_Y + TAB_STEP * i - 33, 288, 66))
		tab.pressed.connect(show_page.bind(i))
		tabs.append(tab)
		var dot := _hotspot(page.title, Rect2(canvas.dot_center(i) - Vector2(13.5, 22), Vector2(DOT_STEP, 44)))
		dot.pressed.connect(show_page.bind(i))
		dots.append(dot)
	previous_button = _hotspot("上一页", Rect2(PAGER_CENTER - ARROW_OFFSET - Vector2(24, 24), Vector2(48, 48)))
	next_button = _hotspot("下一页", Rect2(PAGER_CENTER + ARROW_OFFSET - Vector2(24, 24), Vector2(48, 48)))
	previous_button.pressed.connect(func(): show_page(page_index - 1))
	next_button.pressed.connect(func(): show_page(page_index + 1))
	close_button = _hotspot("关闭操作说明", Rect2(1307, 14, 59, 55), false)
	close_button.pressed.connect(closed.emit)
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout()
	show_page(start_index)

func _hotspot(title: String, rect: Rect2, turns_page := true) -> Button:
	var button := Button.new()
	button.set_meta(UiButtonAudio.SILENT_CLICK, turns_page)
	button.accessibility_name = title
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.position = rect.position
	button.size = rect.size
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, empty)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("fae7be10")
	hover.set_corner_radius_all(9)
	button.add_theme_stylebox_override("hover", hover)
	canvas.add_child(button)
	return button

func show_page(index: int) -> void:
	if index < 0 or index >= pages.size() or index == page_index:
		return
	if page_index >= 0 and is_visible_in_tree():
		get_node("/root/UiButtonAudio").play_cue(&"page")
	page_index = index
	canvas.configure(index)
	previous_button.disabled = index == 0
	next_button.disabled = index == pages.size() - 1

func _layout() -> void:
	# The logical viewport can stay at 2560×1440 even in a 720p window.
	var pixels := size * get_viewport().get_screen_transform().get_scale()
	var small := pixels.x < 1550 or pixels.y < 880
	var limits := Vector2(0.93, 0.865) if small else Vector2(0.81, 0.75)
	var fit := size * limits / DESIGN_SIZE
	canvas.scale = Vector2.ONE * minf(fit.x, fit.y)
	canvas.position = (size - DESIGN_SIZE * canvas.scale) * 0.5

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch or event.index != 0:
		return
	var pos: Vector2 = canvas.get_transform().affine_inverse() * event.position
	if event.pressed:
		_touch_start = pos if Rect2(Vector2.ZERO, DESIGN_SIZE).has_point(pos) else Vector2.INF
	elif _touch_start.is_finite():
		var delta := pos - _touch_start
		_touch_start = Vector2.INF
		if not event.canceled and absf(delta.x) > maxf(60, absf(delta.y)):
			show_page(page_index - signi(int(delta.x)))

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	if event.is_action_pressed("ui_cancel"):
		closed.emit()
	else:
		match event.keycode:
			KEY_LEFT: show_page(page_index - 1)
			KEY_RIGHT: show_page(page_index + 1)
			KEY_HOME: show_page(0)
			KEY_END: show_page(pages.size() - 1)
