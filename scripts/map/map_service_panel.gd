extends "res://scripts/map/map_large_dialog.gd"
## Presentation only. Eligibility and committed completion must come from a controller.
signal cancelled
signal delivery_requested
signal category_selected(category_id: String)
signal entry_requested(step: int)
signal reward_selected(index: int)

const ShrineEffects = preload("res://scripts/presentation/tudimiao_vfx/shrine.gd")
var _shrine: ShrineEffects
var canvas: Control
var tabs: Dictionary = {}
var reward_slots: Dictionary = {}
var delivery_button: TextureButton
var gift_heading: Label
var layout: Dictionary = {}
var selected_category := "mutual_aid"
var can_deliver := false
var delivered := false
var _presentation: Dictionary = {}
var _kai: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()
var _hei: SystemFont = preload("res://scripts/ui/ui_fonts.gd").simhei()
var _navigation_font: Font = preload("res://scripts/ui/ui_fonts.gd").harmony()
var aid_controls: Array[Control] = []
var reward_buttons: Array[Button] = []
var reward_backgrounds: Array[TextureRect] = []
var entry_counter: Label
var entry_buttons: Dictionary = {}
var requirement_labels: Array[Label] = []
var requirement_marks: Array[TextureRect] = []
var aid_error: Label
var _disabled_material: ShaderMaterial
var prayer_page: Control
var chronicle_page: Control
var _chronicle_entries: Array = []
var _background_view: TextureRect
var _aid_background: Texture2D

func _init() -> void:
	name = "MapServicePanel"
	z_index = 42
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.03, 0.65)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(canvas)
	resized.connect(_layout)

func _rect(raw: Array) -> Rect2:
	return Rect2(raw[0], raw[1], raw[2], raw[3])

func _place(control: Control, rect: Rect2) -> void:
	canvas.add_child(control)
	control.position = rect.position - FRAME.position
	control.size = rect.size

func _image(rect: Rect2, texture: Texture2D) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = MOUSE_FILTER_IGNORE
	_place(image, rect)
	return image

func _label(text: String, rect: Rect2, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", _kai)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("f8ecc8"))
	_place(label, rect)
	return label

func _button(text: String, rect: Rect2, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _hei)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color("e5dcc5"))
	button.add_theme_color_override("font_hover_color", Color("fffbea"))
	for kind in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(kind, StyleBoxEmpty.new())
	_place(button, rect)
	return button

func _build(event: Dictionary) -> void:
	_presentation = event.presentation.duplicate(true)
	layout = JSON.parse_string(FileAccess.get_file_as_string(_presentation.layout))
	var background: Texture2D = load(_presentation.background)
	_aid_background = background
	var atlas := AtlasTexture.new()
	atlas.atlas = background
	atlas.region = FRAME
	_background_view = _image(FRAME, atlas)
	var scene_art := load(_presentation.illustration) as Texture2D
	var scene := _image(framed_illustration_rect(scene_art), scene_art)
	scene.name = "Illustration"
	scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# The silk and smoke masks are registered to this illustration only.
	if _presentation.illustration == "res://assets/tanchuang-qingshizhen-tudimiao.webp":
		_shrine = ShrineEffects.new()
		_shrine.attach(self, scene)
	else:
		var fade := ShaderMaterial.new()
		fade.shader = preload("res://scripts/map/map_rest_illustration.gdshader")
		fade.set_shader_parameter("draw_width", scene.size.x)
		scene.material = fade
	var trim := AtlasTexture.new()
	trim.atlas = load(_presentation.inner_frame)
	trim.region = FRAME
	var frame := _image(FRAME, trim)
	frame.name = "InnerFrame"
	frame.z_index = 1
	# Updated temple backgrounds already contain the gold temple emblem.
	if not layout.get("baked_title_icon", false):
		var logo := _image(_rect(layout.logo_rect), load(_presentation.title_icon))
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var title := _label(event.title, _rect(layout.title_rect), 52)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_override("font", _hei)
	title.add_theme_color_override("font_color", MapGatheringDialog.INK)
	var leave := _button(layout.leave_label, _rect(layout.leave_rect), 27)
	leave.name = "LeaveButton"
	leave.add_theme_color_override("font_color", Color("f8ecc8"))
	leave.add_theme_color_override("font_hover_pressed_color", Color("e5c985"))
	leave.add_theme_color_override("font_pressed_color", Color("e5c985"))
	leave.pressed.connect(func(): cancelled.emit())
	for row: Dictionary in layout.tabs:
		var button := _button(row.label, _rect(row.rect), 28)
		button.name = "Tab_" + row.id
		button.pressed.connect(func(): select_category(row.id))
		tabs[row.id] = button
	# Preserve the source slots shared by reward art, content and input.
	for slot: Dictionary in layout.reward_slots:
		var holder := Control.new()
		holder.name = "RewardSlot_" + slot.id
		holder.mouse_filter = MOUSE_FILTER_IGNORE
		_place(holder, _rect(slot.rect))
		reward_slots[slot.id] = holder
	gift_heading = _label(layout.gift_heading, _rect(layout.gift_heading_rect), 27)
	delivery_button = TextureButton.new()
	delivery_button.name = "DeliveryButton"
	delivery_button.ignore_texture_size = true
	delivery_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	delivery_button.focus_mode = Control.FOCUS_NONE
	delivery_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	canvas.add_child(delivery_button)
	delivery_button.pressed.connect(func():
		if can_deliver and not delivered: delivery_requested.emit())

func present(event: Dictionary) -> void:
	if layout.is_empty(): _build(event)
	if prayer_page != null: prayer_page.reset_selection()
	set_delivery_state(false, false)
	select_category("mutual_aid")
	show()
	_layout()

func select_category(id: String) -> void:
	if not tabs.has(id): return
	selected_category = id
	for key: String in tabs:
		var button: Button = tabs[key]
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.92, 0.73, 0.35, 0.28)
		style.border_color = Color("ffe4a1")
		style.set_border_width_all(2)
		style.set_corner_radius_all(5)
		style.shadow_color = Color(1.0, 0.78, 0.35, 0.17)
		style.shadow_size = 5
		button.add_theme_stylebox_override("normal", style if key == id else StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", style)
		button.add_theme_color_override("font_color", Color("fff4c9") if key == id else Color("e5dcc5"))
	if id == "prayer" and prayer_page == null:
		prayer_page = preload("res://scripts/map/map_prayer_page.gd").new()
		canvas.add_child(prayer_page)
		if _shrine != null:
			prayer_page.incense_changed.connect(_shrine.incense_changed)
			prayer_page.wish_changed.connect(_shrine.wish_changed)
	if prayer_page != null: prayer_page.visible = id == "prayer"
	if id == "memories" and chronicle_page == null:
		chronicle_page = preload("res://scripts/map/map_chronicle_page.gd").new()
		canvas.add_child(chronicle_page)
		chronicle_page.set_entries(_chronicle_entries)
		if _shrine != null:
			chronicle_page.entry_changed.connect(_shrine.entry_changed)
	if chronicle_page != null: chronicle_page.visible = id == "memories"
	var atlas := AtlasTexture.new()
	match id:
		"prayer": atlas.atlas = load(prayer_page.layout.background)
		"memories": atlas.atlas = load(chronicle_page.layout.background)
		_: atlas.atlas = _aid_background
	atlas.region = FRAME
	_background_view.texture = atlas
	_background_view.material = chronicle_page.background_material if id == "memories" else null
	for control: Control in aid_controls:
		control.visible = id == "mutual_aid" and (control != aid_error or not aid_error.text.is_empty())
	gift_heading.visible = id == "mutual_aid"
	delivery_button.visible = id == "mutual_aid"
	category_selected.emit(id)

func set_chronicle_entries(entries: Array) -> void:
	_chronicle_entries = entries.duplicate(true)
	if chronicle_page != null: chronicle_page.set_entries(_chronicle_entries)

func set_delivery_state(eligible: bool, completed: bool) -> void:
	can_deliver = eligible and not completed
	delivered = completed
	var texture: Texture2D = load(_presentation.delivered_image if completed else _presentation.delivery_image)
	delivery_button.texture_normal = texture
	delivery_button.texture_disabled = texture
	# Both full source canvases use the same scale, never normalize each image to a shared width.
	delivery_button.size = texture.get_size() * float(layout.delivery_scale)
	delivery_button.position = Vector2(layout.delivery_center[0], layout.delivery_center[1]) - FRAME.position - delivery_button.size * 0.5
	delivery_button.disabled = not can_deliver
	if _disabled_material == null:
		_disabled_material = ShaderMaterial.new()
		_disabled_material.shader = preload("res://scripts/map/map_disabled_button.gdshader")
	delivery_button.material = null if completed or eligible else _disabled_material
	delivery_button.modulate = Color.WHITE
	delivery_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND if can_deliver else CURSOR_ARROW

func _aid(control: Control) -> Control:
	aid_controls.append(control)
	control.visible = selected_category == "mutual_aid"
	return control

func _aid_text(text: String, rect: Rect2, font_size: int, ink := false) -> Label:
	var label := _label(text, rect, font_size)
	if ink: label.add_theme_color_override("font_color", Color("302b20"))
	_aid(label)
	return label

func _aid_icon(record: Dictionary, rect: Rect2) -> void:
	var icon := _image(rect, load(record.icon))
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_aid(icon)

func show_aid(entry: Dictionary, index: int, count: int) -> void:
	for control: Control in aid_controls:
		canvas.remove_child(control)
		control.queue_free()
	aid_controls.clear()
	reward_buttons.clear()
	reward_backgrounds.clear()
	entry_buttons.clear()
	requirement_labels.clear()
	requirement_marks.clear()
	for step in [-1, 1]:
		var arrow := _button("‹ 上条" if step < 0 else "下条 ›", _rect(layout.previous_entry_rect if step < 0 else layout.next_entry_rect), 19)
		arrow.add_theme_font_override("font", _navigation_font)
		arrow.add_theme_color_override("font_color", Color("634321"))
		arrow.add_theme_color_override("font_hover_color", Color("302b20"))
		arrow.add_theme_color_override("font_pressed_color", Color("302b20"))
		arrow.pressed.connect(func(): entry_requested.emit(step))
		_aid(arrow)
		entry_buttons[step] = arrow
	var request_title := _aid_text(entry.title, _rect(layout.request_title_rect), int(layout.request_title_font_size), true)
	request_title.name = "RequestTitle"
	request_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var bold_title := FontVariation.new()
	bold_title.base_font = preload("res://scripts/ui/ui_fonts.gd").harmony()
	bold_title.variation_embolden = float(layout.request_title_embolden) + 0.45
	request_title.add_theme_font_override("font", bold_title)
	entry_counter = _aid_text("（%d/%d）" % [index + 1, count], _rect(layout.entry_counter_rect), 24, true)
	entry_counter.name = "EntryCounter"
	_aid_icon(entry.requirements[0].record, _rect(layout.request_item_rect))
	var note := _aid_text(entry.note, _rect(layout.request_note_rect), 26, true)
	note.name = "RequestNote"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	note.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_constant_override("line_spacing", 0)
	# Label was created before wrapping; reset the width after its minimum shrinks.
	note.size = _rect(layout.request_note_rect).size
	for i in entry.requirements.size():
		var row: Dictionary = entry.requirements[i]
		var row_rect := _rect(layout.single_requirement_rect if entry.requirements.size() == 1 else layout.multiple_requirement_rect)
		row_rect.position.y += i * float(layout.requirement_row_step)
		var y := row_rect.position.y
		var row_height := row_rect.size.y
		var row_back := Panel.new()
		row_back.mouse_filter = MOUSE_FILTER_IGNORE
		var row_style := StyleBoxFlat.new()
		row_style.bg_color = Color(0.51, 0.55, 0.24, 0.14)
		row_style.set_corner_radius_all(10)
		row_back.add_theme_stylebox_override("panel", row_style)
		_place(row_back, row_rect)
		_aid(row_back)
		_aid_icon(row.record, Rect2(797, y - 3, row_height + 8, row_height + 6))
		var text := _aid_text("%s ×%d（已有：%d）" % [row.record.name, row.quantity, row.owned], Rect2(853, y, 289, row_height), 25 if entry.requirements.size() == 1 else 23, true)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.add_theme_color_override("font_color", Color("283d23"))
		requirement_labels.append(text)
		var mark_size: float = minf(row_height, 43.0)
		var mark := _image(Rect2(1140, y + (row_height - mark_size) * 0.5, mark_size, mark_size), load("res://assets/tanchuang-qingshizhen-tudimiao-xianglihuji-%s.webp" % ("yes" if row.satisfied else "no")))
		_aid(mark)
		requirement_marks.append(mark)
	for i in entry.rewards.size():
		var reward: Dictionary = entry.rewards[i]
		var slot: Dictionary = layout.reward_slots[i]
		var rect := _rect(slot.rect)
		var card_texture: Texture2D = load(layout.reward_card_normal)
		var card_size := card_texture.get_size() * float(layout.reward_card_scale)
		var card := _image(Rect2(rect.get_center() - card_size * 0.5, card_size), card_texture)
		card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if int(entry.choice) == i:
			var highlight := ShaderMaterial.new()
			highlight.shader = preload("res://scripts/map/map_reward_frame_highlight.gdshader")
			card.material = highlight
		_aid(card)
		reward_backgrounds.append(card)
		var button := _button("", rect, 24)
		button.add_theme_stylebox_override("hover_pressed", StyleBoxEmpty.new())
		button.disabled = entry.completed
		button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
		button.pressed.connect(func(): reward_selected.emit(i))
		_aid(button)
		reward_buttons.append(button)
		_aid_icon(reward.record, Rect2(rect.position + Vector2(18, 10), Vector2(125, 106)))
		_aid_text("%s ×%d" % [reward.record.name, reward.quantity], Rect2(rect.position + Vector2(146, 12), Vector2(219, 50)), 29)
		# Short effect label derives from the existing category/effect definition.
		var caption: String = reward.record.get("subcategory", "谢礼")
		if reward.record.category == "talisman":
			var effects: Array = reward.record.get("effects", [])
			if not effects.is_empty(): caption = {"damage_reduction":"减少所受伤害", "stamina_reduction":"减少体力消耗", "spirit_reduction":"减少灵力消耗"}.get(effects[0].get("kind", ""), "战斗中使用")
		else:
			var effects: Array = reward.record.get("effects", [])
			if not effects.is_empty(): caption = {"hp":"恢复气血", "stamina":"恢复体力", "spirit":"恢复灵力"}.get(effects[0].get("resource", ""), "战斗中回复")
		_aid_text(caption, _rect(slot.caption_rect), 21)
	_aid_text(entry.thanks, Rect2(695, 759, 700, 44), 22)
	aid_error = _aid_text("", _rect(layout.aid_error_rect), 17, false)
	aid_error.name = "AidErrorLabel"
	aid_error.z_index = 12
	aid_error.autowrap_mode = TextServer.AUTOWRAP_OFF
	aid_error.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	aid_error.add_theme_color_override("font_color", Color("ef8e85"))
	var err_box := StyleBoxFlat.new()
	err_box.bg_color = Color(0.05, 0.08, 0.11, 0.94)
	err_box.border_color = Color(0.937, 0.557, 0.522, 0.78)
	err_box.set_border_width_all(1)
	err_box.set_corner_radius_all(6)
	err_box.content_margin_left = 10
	err_box.content_margin_right = 10
	aid_error.add_theme_stylebox_override("normal", err_box)
	aid_error.hide()
	gift_heading.text = "本月已取走所选谢礼" if entry.completed else layout.gift_heading
	if entry.get("receipt_conflict", false): gift_heading.text = "本月谢礼记录异常"
	set_delivery_state(entry.eligible, entry.completed)
	if _shrine != null:
		_shrine.show_choice(-1 if entry.completed else int(entry.choice))

func show_aid_error(text: String) -> void:
	if not is_instance_valid(aid_error): return
	if text.is_empty():
		aid_error.text = ""
		aid_error.hide()
		return
	var font_size := 17
	var available := aid_error.size.x - 22.0
	while font_size > 13 and _kai.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x > available:
		font_size -= 1
	aid_error.add_theme_font_size_override("font_size", font_size)
	aid_error.text = text
	aid_error.visible = selected_category == "mutual_aid"

func _layout() -> void:
	if canvas == null: return
	var factor := _frame_scale()
	canvas.size = FRAME.size
	canvas.scale = Vector2.ONE * factor
	canvas.position = ((size - FRAME.size * factor) * 0.5).round()

func _gui_input(_event: InputEvent) -> void:
	accept_event()
