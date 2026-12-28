extends Control
## One pass-through overlay for both tours and contextual hints. Only the
## message itself takes mouse input. All focus geometry is in this control.
const Memory = preload("res://scripts/ui/guide_memory.gd")
const FontBody = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
const Gold := Color("ffe091")
const Edge := Color("ebcb82")
signal finished(key: String)
var memory: Memory
var key := ""
var page := 0
var _pages: Array = []
var _areas: Array[Rect2] = []
var _card := PanelContainer.new()
var _top := HBoxContainer.new()
var _column := VBoxContainer.new()
var _title := Label.new()
var _index := Label.new()
var _message := RichTextLabel.new()
var _back := Button.new()
var _forward := Button.new()
var _dots := Label.new()
var _footer := HBoxContainer.new()
var _arrow := PackedVector2Array()
var _tour := false
var _elapsed := 0.0
var _timeout := 0.0
var _ring := false

func _ready() -> void:
	name = "BeginnerGuide"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 180
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	var outer := _frame(Color("071f2c"), Edge, 7, 4)
	outer.shadow_size = 12
	outer.shadow_color = Color(0,0,0,.42)
	_card.add_theme_stylebox_override("panel", outer)
	add_child(_card)
	var inside := PanelContainer.new()
	inside.add_theme_stylebox_override("panel", _frame(Color("092030"), Color("777257"), 3, 17))
	_card.add_child(inside)
	_column.add_theme_constant_override("separation", 12)
	inside.add_child(_column)
	_top.add_theme_constant_override("separation", 12)
	_column.add_child(_top)
	_label(_top, _title, 28)
	_title.add_theme_font_override("font", preload("res://scripts/ui/ui_fonts.gd").kaiti())
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(_top, _index, 19)
	var close := Button.new()
	close.name = "Dismiss"
	close.flat = true
	close.text = "×"
	close.custom_minimum_size = Vector2(42, 40)
	_button_style(close, 28)
	close.pressed.connect(func(): dismiss("closed"))
	_top.add_child(close)
	_message.bbcode_enabled = true
	_message.fit_content = true
	_message.scroll_active = false
	_message.mouse_filter = MOUSE_FILTER_IGNORE
	_message.add_theme_font_override("normal_font", FontBody)
	_message.add_theme_font_size_override("normal_font_size", 22)
	_message.add_theme_constant_override("line_separation", 7)
	_message.add_theme_color_override("default_color", Color("fff7eb"))
	_message.size_flags_vertical = SIZE_SHRINK_CENTER
	_column.add_child(_message)
	_column.add_child(_footer)
	_back.text = "上一处"
	_back.flat = true
	_back.custom_minimum_size = Vector2(100, 48)
	_button_style(_back, 21)
	_back.set_meta(UiButtonAudio.SILENT_CLICK, true)
	_back.pressed.connect(func(): select_page(page-1, true))
	_footer.add_child(_back)
	_label(_footer, _dots, 17)
	_dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dots.size_flags_horizontal = SIZE_EXPAND_FILL
	_button_style(_forward, 21)
	_forward.custom_minimum_size = _back.custom_minimum_size
	_forward.add_theme_stylebox_override("normal", _frame(Color("102c3d"), Color("b49957"), 5, 10))
	_forward.add_theme_stylebox_override("hover", _frame(Color("685031"), Gold, 5, 10))
	_forward.add_theme_stylebox_override("pressed", _frame(Color("49371e"), Gold, 5, 10))
	_forward.set_meta(UiButtonAudio.SILENT_CLICK, true)
	_forward.pressed.connect(_next)
	_footer.add_child(_forward)
	_card.resized.connect(_place)
	resized.connect(_refresh_focus)
	set_process(false)
	set_process_input(false)

func _frame(background: Color, edge: Color, radius: int, margin: int) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = background
	result.border_color = edge
	result.set_border_width_all(1)
	result.set_corner_radius_all(radius)
	result.set_content_margin_all(margin)
	return result

func _label(row: Control, label: Label, pixels: int) -> void:
	label.add_theme_font_override("font", FontBody)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", Gold)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(label)

func _button_style(button: Button, pixels: int) -> void:
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_override("font", FontBody)
	button.add_theme_font_size_override("font_size", pixels)
	button.add_theme_color_override("font_color", Gold)
	button.add_theme_color_override("font_hover_color", Color("fff6dc"))

func bounds(target: Control) -> Rect2:
	if not is_instance_valid(target) or not target.is_visible_in_tree(): return Rect2()
	return (get_global_transform_with_canvas().affine_inverse() * target.get_global_transform_with_canvas()) * Rect2(Vector2.ZERO, target.size)

func section(heading: String, copy: String, targets: Array, at := Vector2(.42,.46)) -> Dictionary:
	return {"title":heading, "copy":copy, "targets":targets, "at":at}

func tour(id: String, pages: Array) -> void:
	if pages.is_empty() or not memory.available(id): return
	_present(id, pages, true, 0.0, false)

func hint(id: String, copy: String, targets: Array, duration := 0.0, ring := false, side := "") -> void:
	if not memory.available(id): return
	var spec := section("",copy,targets)
	spec.side = side
	_present(id, [spec], false, duration, ring)

func _present(id: String, pages: Array, detailed: bool, duration: float, ring: bool) -> void:
	key = id
	_pages = pages
	_tour = detailed
	_timeout = duration
	_elapsed = 0.0
	_ring = ring
	_footer.visible = _tour
	_index.visible = _tour
	var parent: Container = _column if _tour else _top
	if _message.get_parent() != parent:
		_message.reparent(parent,false)
		parent.move_child(_message,1)
	_message.custom_minimum_size.x = 468 if _tour else 340
	_card.custom_minimum_size.x = 510 if _tour else 0
	# Z order alone does not put the buttons in front of lazy-created panels for picking.
	move_to_front()
	show()
	set_process(true)
	set_process_input(_tour)
	select_page(0)

func select_page(i: int, turn := false) -> void:
	if i < 0 or i >= _pages.size(): return
	if turn and page != i and is_visible_in_tree():
		get_node("/root/UiButtonAudio").play_cue(&"page")
	page = i
	var spec: Dictionary = _pages[i]
	_title.text = "◇  " + spec.title if _tour else "◇"
	_index.text = "%d / %d" % [i+1, _pages.size()]
	_message.text = spec.copy.replace("【","[color=#ffe091]").replace("】","[/color]")
	_back.disabled = i == 0
	_back.modulate.a = 0.0 if i == 0 else 1.0
	_forward.text = spec.get("last", "知道了") if i == _pages.size()-1 else "下一处"
	_dots.text = "◇  ".repeat(i) + "◆" + "  ◇".repeat(_pages.size()-1-i)
	_card.reset_size()
	_refresh_focus()
	_place()
	queue_redraw()

func _next() -> void:
	if page+1 < _pages.size():
		select_page(page+1, true)
	else:
		get_node("/root/UiButtonAudio").play_click()
		var completed := key
		dismiss("seen")
		finished.emit(completed)

func dismiss(reason := "") -> void:
	if key.is_empty(): return
	if not reason.is_empty(): memory.remember(key, reason)
	key = ""
	_pages = []
	_areas.clear()
	hide()
	set_process(false)
	set_process_input(false)

func _input(event: InputEvent) -> void:
	if not _tour or not is_visible_in_tree() or not event is InputEventMouseButton: return
	if event.pressed or event.button_index != MOUSE_BUTTON_LEFT or get_viewport().gui_is_dragging(): return
	var pointer: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if bounds(_card).has_point(pointer): return
	# Selection follows the original click. Never consume the underlying action.
	for i in _pages.size():
		if i == page: continue
		for area in _focus_rects(i):
			if area.has_point(pointer):
				_select_if_open.call_deferred(key,i)
				return

func _select_if_open(id: String, index: int) -> void:
	if key == id and _tour: select_page(index)

func _process(delta: float) -> void:
	if not memory.enabled():
		dismiss()
		return
	_elapsed += delta
	if _timeout > 0.0 and _elapsed >= _timeout:
		dismiss("seen")
		return
	_refresh_focus()

func _focus_rects(index: int) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for group in _pages[index].targets:
		var area := Rect2()
		for target in (group if group is Array else [group]):
			if target is Callable: target = target.call()
			if not target is Rect2 and not is_instance_valid(target): continue
			var r: Rect2 = target if target is Rect2 else bounds(target)
			if not r.has_area(): continue
			area = area.merge(r) if area.has_area() else r
		if not area.has_area(): continue
		area = area.grow(5.0).intersection(Rect2(Vector2.ZERO,size).grow(-2.0))
		if area.has_area(): rects.append(area)
	return rects

func _refresh_focus() -> void:
	if key.is_empty(): return
	var rects := _focus_rects(page)
	var factor := clampf(minf(size.x/1920.0, size.y/1080.0), .8, 1.65)
	if _areas == rects and _card.scale.x == factor and _card.visible: return
	_areas = rects
	_card.visible = not rects.is_empty()
	_card.scale = Vector2.ONE * factor
	_place()
	queue_redraw()

func _place() -> void:
	if _areas.is_empty() or key.is_empty(): return
	var extent := _card.size * _card.scale
	var edge := Vector2.ONE * 12.0
	var last := size - extent - edge
	_arrow.clear()
	var target := _areas[0]
	var pos: Vector2 = size * _pages[page].at - extent * .5
	if not _tour:
		var side: String = _pages[page].side
		var left := side == "left" or target.position.x > size.x - target.end.x
		pos.x = target.position.x - extent.x - 24 if left else target.end.x + 24
		pos.y = target.get_center().y - extent.y * .5
		if side == "above" or pos.x < edge.x or pos.x > last.x:
			pos.x = target.get_center().x - extent.x * .5
			var above := target.position.y > extent.y + 32.0
			pos.y = target.position.y-extent.y-16 if above else target.end.y+16
			var center := Vector2(clampf(target.get_center().x,edge.x+18,size.x-edge.x-18),pos.y + (extent.y if above else 0.0))
			_arrow = PackedVector2Array([center-Vector2(10,0),center+Vector2(0,11 if above else -11),center+Vector2(10,0)])
		else:
			var base := Vector2(pos.x + (extent.x if left else 0), clampf(target.get_center().y,clampf(pos.y,edge.y,last.y)+16,clampf(pos.y,edge.y,last.y)+extent.y-16))
			_arrow = PackedVector2Array([base-Vector2(0,10),base+Vector2(11 if left else -11,0),base+Vector2(0,10)])
	_card.position = pos.clamp(edge,last).round()
	queue_redraw()

func _draw() -> void:
	if _areas.is_empty(): return
	if _tour:
		# Subtract the highlighted rectangles without darkening overlaps twice.
		var pieces: Array[Rect2] = [Rect2(Vector2.ZERO,size)]
		for area in _areas:
			var next: Array[Rect2] = []
			for piece in pieces:
				var cut := piece.intersection(area)
				if not cut.has_area():
					next.append(piece)
					continue
				next.append(Rect2(piece.position,Vector2(piece.size.x,cut.position.y-piece.position.y)))
				next.append(Rect2(Vector2(piece.position.x,cut.end.y),Vector2(piece.size.x,piece.end.y-cut.end.y)))
				next.append(Rect2(Vector2(piece.position.x,cut.position.y),Vector2(cut.position.x-piece.position.x,cut.size.y)))
				next.append(Rect2(Vector2(cut.end.x,cut.position.y),Vector2(piece.end.x-cut.end.x,cut.size.y)))
			pieces = next
		for piece in pieces:
			if piece.has_area(): draw_rect(piece, Color("030d1864"))
	for area in _areas:
		if _ring:
			draw_arc(area.get_center(),area.size.x*.5,0,TAU,64,Color("092030"),6,true)
			draw_arc(area.get_center(),area.size.x*.5,0,TAU,64,Gold,3,true)
		else:
			draw_rect(area.grow(1),Color("08192cb0"),false,5)
			draw_rect(area,Gold,false,2)
	if not _arrow.is_empty():
		draw_colored_polygon(_arrow,Color("071f2c"))
		draw_polyline(_arrow,Edge,1.5,true)
