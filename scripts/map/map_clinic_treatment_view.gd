class_name MapClinicTreatmentView
extends Control

signal confirmed

const ORIGIN := Vector2(674,315)
const METRICS = preload("res://scripts/map/map_texture_metrics.gd")
const SimpleTooltip := preload("res://scripts/ui/simple_tooltip.gd")
const INK := Color("f8ecc8")
const RECOVERY := Color("86e79a")
const GOLD := Color("f3d58c")
const ERROR_COLOR := Color("ef8e85")
var busy := false
var confirm_button: TextureButton
var confirm_label: Label
var current_label: RichTextLabel
var after_label: RichTextLabel
var gain_label: Label
var fee_label: Label
var consultation_label: RichTextLabel
var consultation_due: Label
var supplies_label: Label
var care_badge: PanelContainer
var care_label: Label
var message: Label
var tagline: Label
var payment_note: Label
var recovery_note: Label
var payment_notes: VBoxContainer
var description: Label
var motto: Label
var _kai: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()
var _hei: SystemFont = preload("res://scripts/ui/ui_fonts.gd").simhei()
var _harmony: Font = preload("res://scripts/ui/ui_fonts.gd").harmony()
var _state: MapLoadoutState
var _status: MapPlayerStatus
var _config: Dictionary = {}

func _init() -> void:
	name = "TreatmentContent"
	mouse_filter = MOUSE_FILTER_IGNORE
	_label("诊治预览",Rect2(703,319,180,35),27,_hei)
	tagline = _label("",Rect2(960,325,387,25),19,_kai)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for column in [{"name":"当前气血","x":743},{"name":"诊后气血","x":953},{"name":"预计恢复","x":1160}]:
		var heading := _label(column.name,Rect2(column.x,368,160,32),23,_kai)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current_label = _value(Rect2(723,471,200,37))
	after_label = _value(Rect2(953,471,160,37))
	gain_label = _label("",Rect2(1160,408,160,52),38,_kai)
	gain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gain_label.add_theme_color_override("font_color",RECOVERY)
	_label("诊治费用",Rect2(703,663,160,34),24,_hei)
	care_badge = PanelContainer.new()
	care_badge.name = "FamiliarCare"
	care_badge.mouse_filter = MOUSE_FILTER_STOP
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color("133429")
	badge_style.border_color = RECOVERY
	badge_style.set_border_width_all(1)
	badge_style.set_corner_radius_all(4)
	badge_style.content_margin_left = 8
	badge_style.content_margin_right = 8
	care_badge.add_theme_stylebox_override("panel",badge_style)
	SimpleTooltip.apply(care_badge)
	_place(care_badge,Rect2(891,666,110,29))
	care_label = _label("",Rect2(),19,_kai)
	care_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	care_label.add_theme_color_override("font_color",RECOVERY)
	care_label.reparent(care_badge)
	_label("问诊费",Rect2(703,703,100,26),21,_kai)
	consultation_label = _value(Rect2(801,703,80,26))
	consultation_label.add_theme_font_size_override("normal_font_size",21)
	consultation_label.add_theme_color_override("default_color",Color("92958c"))
	consultation_due = _label("",Rect2(909,703,91,26),21,_hei)
	consultation_due.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label("药材及耗材",Rect2(703,730,210,26),21,_kai)
	supplies_label = _label("",Rect2(914,730,86,26),23,_kai)
	supplies_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label("实际支付",Rect2(703,760,150,30),24,_hei)
	var coin := _image("res://assets/tanchuang-jiaoyi-coin.webp",Rect2(932.1,762.45,19.8,26.1))
	coin.name = "TreatmentFeeCoin"
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fee_label = _label("",Rect2(959,760,41,30),26,_kai)
	fee_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	payment_notes = VBoxContainer.new()
	payment_notes.mouse_filter = MOUSE_FILTER_IGNORE
	payment_notes.alignment = BoxContainer.ALIGNMENT_CENTER
	payment_notes.add_theme_constant_override("separation",1)
	_place(payment_notes,Rect2(1136,468,208,37))
	payment_note = _label("",Rect2(),16,_kai)
	recovery_note = _label("",Rect2(),16,_kai)
	payment_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	recovery_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	payment_note.reparent(payment_notes)
	recovery_note.reparent(payment_notes)
	recovery_note.add_theme_color_override("font_color",Color("f3d58c"))
	# Center the entire heading + description block within the painted note panel.
	var note_box := VBoxContainer.new()
	note_box.name = "ClinicNoteContent"
	note_box.mouse_filter = MOUSE_FILTER_IGNORE
	note_box.alignment = BoxContainer.ALIGNMENT_CENTER
	note_box.add_theme_constant_override("separation",4)
	_place(note_box,Rect2(700,533,650,99))
	var note_header := Control.new()
	note_header.mouse_filter = MOUSE_FILTER_IGNORE
	note_header.custom_minimum_size.y = 34
	note_box.add_child(note_header)
	var alert := _image("res://assets/tanchuang-baoxiang-alaet.webp",Rect2(701,536,25,25))
	alert.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	alert.reparent(note_header)
	alert.position = Vector2(1,4)
	var note_title := _label("医馆说明",Rect2(739,532,240,34),27,_hei)
	note_title.reparent(note_header)
	note_title.position = Vector2(39,0)
	description = _label("",Rect2(700,570,650,51),19,_kai)
	description.add_theme_constant_override("line_spacing",5)
	description.reparent(note_box)
	motto = _label("",Rect2(1080,650,300,57),20,_kai)
	motto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	motto.add_theme_constant_override("line_spacing",4)
	confirm_button = TextureButton.new()
	confirm_button.texture_normal = preload("res://assets/tanchuang-baoxiang-dakai1.webp")
	confirm_button.texture_hover = preload("res://assets/tanchuang-baoxiang-dakai2.webp")
	confirm_button.texture_pressed = confirm_button.texture_hover
	confirm_button.texture_disabled = confirm_button.texture_normal
	confirm_button.ignore_texture_size = true
	confirm_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	confirm_button.focus_mode = FOCUS_NONE
	confirm_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(confirm_button,Rect2(1087.5,717.3,285,87.4))
	confirm_label = _label("确认诊治",Rect2(1087.5,717.3,285,87.4),29,_harmony)
	confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_label.add_theme_color_override("font_color",Color.WHITE)
	confirm_button.mouse_entered.connect(func(): _hover(true))
	confirm_button.mouse_exited.connect(func(): _hover(false))
	confirm_button.pressed.connect(func():
		if not busy and not confirm_button.disabled: confirmed.emit()
	)
	message = _label("",Rect2(1136,468,208,37),16,_kai)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_color_override("font_color",GOLD)

func _place(control: Control, rect: Rect2) -> void:
	add_child(control)
	control.position = rect.position-ORIGIN
	control.size = rect.size

func _label(text: String, rect: Rect2, font_size: int, font: Font) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",INK)
	_place(label,rect)
	return label

func _image(path: String, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	var atlas := AtlasTexture.new()
	if ResourceLoader.exists(path):
		atlas.atlas = load(path) as Texture2D
	if atlas.atlas != null:
		atlas.region = METRICS.inspect(atlas.atlas).visible_rect
		image.texture = atlas
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = MOUSE_FILTER_IGNORE
	_place(image,rect)
	return image

func _value(rect: Rect2) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.scroll_active = false
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("normal_font",_kai)
	label.add_theme_font_size_override("normal_font_size",28)
	label.add_theme_color_override("default_color",INK)
	_place(label,rect)
	return label

func _enter_tree() -> void:
	if _state!=null and not _state.changed.is_connected(_on_state_changed): _state.changed.connect(_on_state_changed)
	if _status!=null and not _status.changed.is_connected(_on_state_changed): _status.changed.connect(_on_state_changed)

func _exit_tree() -> void:
	if _state!=null and _state.changed.is_connected(_on_state_changed): _state.changed.disconnect(_on_state_changed)
	if _status!=null and _status.changed.is_connected(_on_state_changed): _status.changed.disconnect(_on_state_changed)

func configure(config: Dictionary, state: MapLoadoutState, status: MapPlayerStatus) -> void:
	if _state!=null and _state.changed.is_connected(_on_state_changed): _state.changed.disconnect(_on_state_changed)
	if _status!=null and _status.changed.is_connected(_on_state_changed): _status.changed.disconnect(_on_state_changed)
	_config = config
	_state = state
	_status = status
	if _state!=null and not _state.changed.is_connected(_on_state_changed): _state.changed.connect(_on_state_changed)
	if _status!=null and not _status.changed.is_connected(_on_state_changed): _status.changed.connect(_on_state_changed)
	for field in ["tagline","payment_note","recovery_note","description","motto"]:
		get(field).text = str(config.get(field,""))
	care_badge.visible = config.get("waive_consultation",false)
	care_label.text = str(config.get("care_label",""))
	care_badge.tooltip_text = str(config.get("care_tooltip",""))
	busy = false
	refresh()

func _on_state_changed() -> void:
	if is_visible_in_tree(): refresh()

func set_busy(value: bool) -> void:
	busy = value
	refresh()

func _set_message(text: String, color: Color) -> void:
	var font_size := 16
	var flags: int = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND | TextServer.BREAK_TRIM_EDGE_SPACES
	while font_size > 11 and _kai.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, message.size.x - 4.0, font_size, -1, flags).y > message.size.y:
		font_size -= 1
	message.add_theme_font_size_override("font_size", font_size)
	message.add_theme_color_override("font_color", color)
	message.text = text

func _fit_number(label: Control, text: String, size_key: String, preferred: int, width: int) -> void:
	var pixels := preferred
	while pixels > 16 and _kai.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > width:
		pixels -= 1
	label.add_theme_font_size_override(size_key, pixels)

func _hp_fraction(label: RichTextLabel, current: String, maximum: String, color: String) -> void:
	var separator := " / "
	if _kai.get_string_size(current + separator + maximum, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x > label.size.x:
		separator = "/"
	_fit_number(label, current + separator + maximum, "normal_font_size", 28, int(label.size.x))
	label.text = "[center][color=#%s]%s[/color]%s%s[/center]" % [color, current, separator, maximum]

func refresh(notice := "", is_error := false) -> void:
	if _state==null or _status==null or _config.is_empty():
		confirm_button.disabled = true
		confirm_button.mouse_default_cursor_shape = CURSOR_ARROW
		_hover(false)
		return
	var preview := MapClinicTreatment.preview(_state,_status,_config)
	if not preview.has("current"):
		_set_message(preview.error, ERROR_COLOR)
		message.show()
		payment_notes.hide()
		confirm_button.disabled = true
		confirm_button.mouse_default_cursor_shape = CURSOR_ARROW
		_hover(false)
		return
	var maximum := EffectSystem.number_text(preview.maximum)
	var current_color := "86e79a" if preview.gain<=0 else "ff756b"
	_hp_fraction(current_label, EffectSystem.number_text(preview.current), maximum, current_color)
	_hp_fraction(after_label, maximum, maximum, "86e79a")
	var gain_text := "+" + EffectSystem.number_text(preview.gain)
	_fit_number(gain_label, gain_text, "font_size", 38, 160)
	gain_label.text = gain_text
	fee_label.text = str(preview.fee)
	var waived: bool = _config.get("waive_consultation", false)
	consultation_label.visible = waived
	consultation_label.text = "[s]%d[/s]" % preview.consultation_fee
	consultation_due.text = "免收" if waived else str(preview.consultation_fee)
	consultation_due.add_theme_color_override("font_color",RECOVERY if waived else INK)
	supplies_label.text = str(preview.supplies_fee)
	confirm_button.disabled = busy or not preview.error.is_empty()
	confirm_label.text = "无需诊治" if preview.gain<=0 else "确认诊治"
	confirm_button.mouse_default_cursor_shape = CURSOR_ARROW if confirm_button.disabled else CURSOR_POINTING_HAND
	if not notice.is_empty():
		_set_message(notice, ERROR_COLOR if is_error else RECOVERY)
	elif not preview.error.is_empty():
		_set_message(preview.error, GOLD if preview.gain <= 0 else ERROR_COLOR)
	else:
		message.text = ""
	message.visible = not message.text.is_empty()
	payment_notes.visible = message.text.is_empty()
	_hover(confirm_button.is_hovered())

func _hover(hovered: bool) -> void:
	confirm_label.add_theme_color_override("font_color",Color.BLACK if hovered and not confirm_button.disabled else Color.WHITE)
