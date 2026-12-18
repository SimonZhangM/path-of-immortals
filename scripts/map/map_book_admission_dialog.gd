extends ColorRect

signal confirmed(book_id: String)

var panel := preload("res://scripts/map/map_small_interaction_panel.gd").new()
var cancel: Button
var book_id := ""

func _init() -> void:
	hide()
	z_index = 40
	mouse_filter = MOUSE_FILTER_STOP
	color = Color(0,0,0,0.55)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.add_child(panel)
	panel.title.text = "是否领悟该本功法书"
	panel.body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.body.autowrap_mode = TextServer.AUTOWRAP_OFF
	cancel = panel.action.duplicate()
	panel.content.add_child(cancel)
	cancel.text = "取消"
	cancel.pressed.connect(hide)
	panel.action.text = "确认"
	panel.action.add_theme_stylebox_override("disabled",panel.action.get_theme_stylebox("normal"))
	panel.action.add_theme_color_override("font_disabled_color",Color("cccccc"))
	panel.action.pressed.connect(func():
		if is_visible_in_tree() and not panel.action.disabled: confirmed.emit(book_id)
	)
	resized.connect(_layout)

func present(id: String, enabled: bool, matching_root: bool) -> void:
	book_id = id
	panel.body.text = "该本功法需要%d点历练领悟。" % MapLoadoutState.BOOK_ADMISSION_COST
	if not matching_root:
		panel.body.text += "\n缺少对应灵根，法术伤害、增减益层数、\n恢复量和护盾值减半。"
	panel.error_label.hide()
	set_enabled(enabled)
	show()
	_layout()

func set_enabled(enabled: bool) -> void:
	panel.action.disabled = not enabled
	panel.action.modulate = Color.WHITE if enabled else Color(0.52,0.52,0.52)
	panel.action.mouse_default_cursor_shape = CURSOR_POINTING_HAND if enabled else CURSOR_ARROW

func _layout() -> void:
	if not visible or size.x <= 0 or size.y <= 0: return
	var factor := minf(size.x/2560.0,size.y/1440.0)
	panel.layout_for(factor)
	panel.body.position = Vector2(70,179)*factor
	panel.body.size = Vector2(602,190)*factor
	panel.action.offset_left = -252*factor
	panel.action.offset_right = -16*factor
	cancel.add_theme_font_size_override("font_size",panel.action.get_theme_font_size("font_size"))
	cancel.custom_minimum_size = panel.action.custom_minimum_size
	cancel.offset_left = 16*factor
	cancel.offset_right = 252*factor
	cancel.offset_top = panel.action.offset_top
	cancel.offset_bottom = panel.action.offset_bottom
