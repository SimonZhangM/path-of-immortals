extends Control
signal enhancement_requested(main_id: String, auxiliary_ids: Array, material_id: String, expected_level: int, quantity: int)
## UI overlay aligned to the user's unmodified 1536x901 blacksmith artwork.
const Model = preload("res://scripts/map/map_enhancement_model.gd")
const Picker = preload("res://scripts/map/map_enhancement_picker.gd")
const Effect = preload("res://scripts/map/map_enhancement_effect.gd")
const FRAME := Rect2(32, 32, 1474, 840)
const START_BUTTON_RECT := Rect2(1191, 722, 236, 66)
const STATUS_SUCCESS_RECT := Rect2(1191, 791, 236, 28)
const STATUS_ERROR_RECT := Rect2(1010, 789, 417, 32)
const SELECTION_SLOT_RECTS := [Rect2(629, 360, 138, 181), Rect2(820, 400, 77, 102), Rect2(906, 400, 77, 102)]
const GOLD := Color("f3d58c")
const ENOUGH := Color("86e79a")
const SHORT := Color("ef8e85")
var model := Model.new()
var state: MapLoadoutState
var service := "blacksmith"
var main_record: Dictionary = {}
var result_record: Dictionary = {}
var result_rows: Array = []
var auxiliaries: Array[Dictionary] = [{}, {}]
var picker: Control
var picker_slot := -1
var selected_material := ""
var material_button: Button
var slot_bodies: Array[VBoxContainer] = []
var slot_backgrounds: Array[TextureRect] = []
var slot_badges: Array[TextureRect] = []
var refresh_buttons: Array[Button] = []
var plus_buttons: Array[Button] = []
var slot_buttons: Array[Button] = []
var stage_label: Label
var attribute_rows: VBoxContainer
var automatic_button: Button
var start_button: TextureButton
var start_label: Label
var material_art: MapItemArtwork
var material_name: Label
var material_quantity: Label
var stone_quantity: Label
var status_label: Label
var _status_error_box: StyleBoxFlat
var second_slot_shade: Panel
var effect: Effect
var animating := false
var _consumption_tween: Tween
var _font: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()
var batch_quantity: SpinBox
var batch_label: Label
var auxiliary_label: Label
var auxiliary_hint: Label
var rule_labels: Array[Label] = []
var last_quantity := 1

func _init() -> void:
	name = "EnhancementContent"
	mouse_filter = MOUSE_FILTER_IGNORE
	_label("主装备", Rect2(645, 320, 104, 29), 20, true)
	auxiliary_label = _label("辅材", Rect2(849, 352, 103, 28), 20, true)
	auxiliary_hint = _label("", Rect2(820, 382, 163, 18), 14, true)
	auxiliary_hint.hide()
	_label("强化结果", Rect2(1050, 320, 108, 29), 19, true)
	stage_label = _label("首次强化", Rect2(1261, 319, 163, 36), 26)
	_label("属性变化", Rect2(1238, 383, 174, 31), 23)
	_label("强化消耗", Rect2(691, 584, 450, 29), 23)
	for rect in [Rect2(638, 384, 120, 148), Rect2(827, 420, 64, 77), Rect2(913, 420, 64, 77), Rect2(1044, 384, 120, 148)]:
		var slot_index := slot_bodies.size()
		var backdrop_rect: Rect2 = [Rect2(632, 362, 133, 133), Rect2(822, 403, 73, 73), Rect2(908, 403, 73, 73), Rect2(1038, 362, 133, 133)][slot_index]
		var backdrop := TextureRect.new()
		backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		backdrop.mouse_filter = MOUSE_FILTER_IGNORE
		var fade := ShaderMaterial.new()
		fade.shader = preload("res://scripts/map/map_enhancement_item_background.gdshader")
		backdrop.material = fade
		_place(backdrop, backdrop_rect)
		slot_backgrounds.append(backdrop)
		var body := VBoxContainer.new()
		body.mouse_filter = MOUSE_FILTER_IGNORE
		body.add_theme_constant_override("separation", 3)
		_place(body, rect)
		slot_bodies.append(body)
		var badge := TextureRect.new()
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		var badge_size := 16.0 if slot_index in [1, 2] else 22.4
		_place(badge, Rect2(backdrop_rect.position + Vector2(2, 2), Vector2.ONE * badge_size))
		slot_badges.append(badge)
	# Tint the shop's own frame underneath the unused-slot caption.
	second_slot_shade = Panel.new()
	var inactive_style := StyleBoxFlat.new()
	inactive_style.bg_color = Color(0.04, 0.04, 0.04, 0.65)
	inactive_style.set_corner_radius_all(4)
	second_slot_shade.add_theme_stylebox_override("panel", inactive_style)
	second_slot_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_place(second_slot_shade, Rect2(905, 398, 79, 105))
	move_child(second_slot_shade, slot_bodies[2].get_index())
	second_slot_shade.hide()
	for index in 3:
		var rect: Rect2 = [Rect2(743, 357, 28, 28), Rect2(872, 396, 28, 28), Rect2(958, 396, 28, 28)][index]
		var button := _button("", rect, 18)
		button.name = "RefreshSlot%d" % index
		button.z_index = 10
		var refresh_path := "res://assets/tanchuang-qingshizhen-tiejiangpu3-shuaxin.webp"
		if ResourceLoader.exists(refresh_path):
			var glyph := TextureRect.new()
			glyph.texture = _trimmed(refresh_path)
			glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			glyph.mouse_filter = MOUSE_FILTER_IGNORE
			button.add_child(glyph)
			glyph.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			glyph.offset_left = 3
			glyph.offset_top = 3
			glyph.offset_right = -3
			glyph.offset_bottom = -3
		button.pressed.connect(func(): open_picker(index))
		button.hide()
		refresh_buttons.append(button)
		var hit_area := _button("", SELECTION_SLOT_RECTS[index], 18)
		hit_area.name = "SelectSlotInterior%d" % index
		hit_area.z_index = 5
		hit_area.pressed.connect(func(): open_picker(index))
		slot_buttons.append(hit_area)
		var plus_size := 56.0 if index == 0 else 22.4
		var plus_rect := Rect2(SELECTION_SLOT_RECTS[index].get_center() - Vector2.ONE * plus_size * 0.5, Vector2.ONE * plus_size)
		var plus := _button("", plus_rect, 18)
		plus.name = "SelectEmptySlot%d" % index
		plus.z_index = 10
		var plus_glyph := TextureRect.new()
		plus_glyph.texture = _trimmed("res://assets/tanchuang-qingshizhen-tiejiangpu3-plus.webp")
		plus_glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		plus_glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		plus_glyph.mouse_filter = MOUSE_FILTER_IGNORE
		plus.add_child(plus_glyph)
		plus_glyph.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		plus.pressed.connect(func(): open_picker(index))
		plus_buttons.append(plus)
	automatic_button = _button("自动选择辅材", Rect2(820, 514, 163, 27), 17)
	automatic_button.name = "AutoSelectAuxiliaries"
	automatic_button.add_theme_color_override("font_color", Color("fff0b5"))
	automatic_button.add_theme_color_override("font_disabled_color", Color("a59b83"))
	for mode in ["normal", "hover", "pressed", "disabled"]:
		var tint := StyleBoxFlat.new()
		tint.bg_color = Color(1.0, 0.75, 0.26, 0.0 if mode == "disabled" else 0.19 if mode == "hover" else 0.12)
		tint.set_corner_radius_all(6)
		# Leave room for the circular arrow printed on the shop artwork.
		tint.content_margin_left = 24
		tint.content_margin_right = 2
		automatic_button.add_theme_stylebox_override(mode, tint)
	automatic_button.pressed.connect(auto_select)
	batch_label = _label("数量（最多20张）", Rect2(822, 515, 158, 24), 16, true)
	batch_label.name = "TalismanBatchLabel"
	batch_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var batch_pill := StyleBoxFlat.new()
	batch_pill.bg_color = Color("10181d")
	batch_pill.set_corner_radius_all(4)
	batch_pill.content_margin_left = 4
	batch_pill.content_margin_right = 4
	batch_label.add_theme_stylebox_override("normal", batch_pill)
	batch_quantity = SpinBox.new()
	batch_quantity.name = "TalismanBatchQuantity"
	batch_quantity.min_value = 1
	batch_quantity.max_value = 20
	batch_quantity.step = 1
	batch_quantity.value = 1
	batch_quantity.suffix = "张"
	batch_quantity.get_line_edit().add_theme_font_override("font",_font)
	batch_quantity.get_line_edit().add_theme_font_size_override("font_size",20)
	_place(batch_quantity,Rect2(823,541,160,35))
	batch_quantity.value_changed.connect(func(_value):
		if not animating: refresh())
	batch_quantity.get_line_edit().text_changed.connect(_on_batch_text_changed)
	batch_label.hide()
	batch_quantity.hide()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preload("res://scripts/ui/ui_scrollbars.gd").apply(scroll)
	_place(scroll, Rect2(1202, 428, 215, 178))
	attribute_rows = VBoxContainer.new()
	attribute_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	attribute_rows.add_theme_constant_override("separation", 9)
	scroll.add_child(attribute_rows)
	_label("固有特质保留", Rect2(1201, 614, 216, 27), 19, true)
	# Cost halves share the exact midpoint of the source's 544px-wide frame.
	var divider := ColorRect.new()
	divider.color = Color("9e8857")
	divider.mouse_filter = MOUSE_FILTER_IGNORE
	_place(divider, Rect2(900.5, 627, 1, 64))
	material_art = MapItemArtwork.new()
	_place(material_art, Rect2(650, 632, 65, 59))
	material_name = _label("材料", Rect2(727, 628, 163, 28), 22)
	material_quantity = _label("需求— / —", Rect2(727, 660, 163, 29), 21)
	material_button = _button("", Rect2(645, 625, 248, 72), 18)
	material_button.name = "SelectEnhancementMaterial"
	material_button.pressed.connect(open_material_picker)
	var stone := TextureRect.new()
	stone.texture = _trimmed("res://assets/tanchuang-jiaoyi-coin.webp")
	stone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stone.mouse_filter = MOUSE_FILTER_IGNORE
	_place(stone, Rect2(922, 632, 65, 59))
	_label("灵石", Rect2(999, 628, 163, 28), 22)
	stone_quantity = _label("需求— / —", Rect2(999, 660, 163, 29), 21)
	_label("规则说明", Rect2(670, 722, 83, 29), 18, true)
	var rules := VBoxContainer.new()
	rules.add_theme_constant_override("separation", 5)
	_place(rules, Rect2(773, 724, 409, 83))
	for text in ["辅料需同品阶、同类别、同强化阶段", "材料由玩家提供，灵石为手工费", "辅材与材料将在强化后消耗"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		rules.add_child(row)
		row.add_child(preload("res://scripts/ui/task_heading_diamond.gd").new(Vector2(12, 22), GOLD))
		var label := _make_label(text, 18)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(label)
		rule_labels.append(label)
	start_button = TextureButton.new()
	start_button.name = "StartEnhancement"
	start_button.texture_normal = _trimmed("res://assets/tanchuang-baoxiang-dakai1.webp")
	start_button.texture_hover = _trimmed("res://assets/tanchuang-baoxiang-dakai2.webp")
	start_button.texture_pressed = start_button.texture_hover
	start_button.ignore_texture_size = true
	start_button.stretch_mode = TextureButton.STRETCH_SCALE
	start_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(start_button, START_BUTTON_RECT)
	start_label = _label("开始强化", START_BUTTON_RECT, 31, true)
	start_label.add_theme_color_override("font_color", Color.WHITE)
	start_button.mouse_entered.connect(func():
		if not start_button.disabled: start_label.add_theme_color_override("font_color", Color.BLACK))
	start_button.mouse_exited.connect(func(): start_label.add_theme_color_override("font_color", Color.WHITE))
	start_button.pressed.connect(_on_start)
	status_label = _label("请先选择主装备", STATUS_SUCCESS_RECT, 17, true)
	status_label.name = "EnhancementStatusLabel"
	status_label.z_index = 12
	status_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_status_error_box = StyleBoxFlat.new()
	_status_error_box.bg_color = Color(0.05, 0.08, 0.11, 0.94)
	_status_error_box.border_color = Color(SHORT.r, SHORT.g, SHORT.b, 0.78)
	_status_error_box.set_border_width_all(1)
	_status_error_box.set_corner_radius_all(6)
	_status_error_box.content_margin_left = 10
	_status_error_box.content_margin_right = 10
	status_label.hide()
	effect = Effect.new()
	add_child(effect)
	effect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	effect.revealed.connect(_reveal_enhanced_item)
	picker = Picker.new()
	picker.z_index = 20
	add_child(picker)
	picker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	picker.confirmed.connect(_confirm_selection)
	picker.dismissed.connect(close_picker)
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			_commit_batch_input(true)
			close_picker()
			effect.cancel())

func _exit_tree() -> void:
	_reset_slot_opacity()

func configure(loadout: MapLoadoutState, enhancement_service := "blacksmith") -> void:
	effect.cancel()
	state = loadout
	service = enhancement_service
	picker.set_categories(Model.categories_for(service))
	main_record = {}
	result_record = {}
	result_rows = []
	selected_material = ""
	auxiliaries = [{}, {}]
	last_quantity = 1
	close_picker()
	refresh()

func refresh(fill_empty_auxiliaries := false) -> void:
	if state == null: return
	var available := Model.bag_units(state, false, service)
	if not main_record.is_empty():
		var found := available.filter(func(row): return row.unit_id == main_record.unit_id)
		main_record = found[0] if not found.is_empty() else {}
	var needed := Model.required_auxiliaries(main_record)
	var batch := Model.is_batch(main_record)
	auxiliary_label.text = "无需辅装" if batch else "辅材"
	batch_label.visible = batch
	batch_quantity.visible = batch
	automatic_button.visible = not batch
	if batch:
		var owned_batch := Model.batch_units(state, main_record).size()
		batch_quantity.set_block_signals(true)
		batch_quantity.max_value = maxi(1, mini(_max_batch_size(main_record), owned_batch))
		batch_quantity.set_value_no_signal(clampi(int(batch_quantity.value), 1, int(batch_quantity.max_value)))
		batch_quantity.set_block_signals(false)
		var batch_text := "数量（随身%d张）" % owned_batch
		var batch_font := 16
		while batch_font > 13 and _font.get_string_size(batch_text, HORIZONTAL_ALIGNMENT_CENTER, -1, batch_font).x > 150.0:
			batch_font -= 1
		batch_label.add_theme_font_size_override("font_size", batch_font)
		batch_label.text = batch_text
		main_record.batch_count = int(batch_quantity.value)
	var rule_texts: Array = ["每批1～20张同名、同强化阶段", "材料和加工费按批扣除", "符箓数量保留，不消耗辅装"] if batch else ["辅料需同品阶、同类别、同强化阶段", "材料由玩家提供，灵石为手工费", "辅材与材料将在强化后消耗"]
	if main_record.get("category") == "armor":
		rule_texts[0] = "辅料需同品阶、同部位、同强化阶段"
	for i in rule_labels.size(): rule_labels[i].text = rule_texts[i]
	var remaining := Model.matching_auxiliaries(state, main_record, service)
	var available_count := remaining.size()
	for index in 2:
		var selected_id: String = auxiliaries[index].get("unit_id", "")
		var found := remaining.find_custom(func(row): return row.unit_id == selected_id)
		auxiliaries[index] = remaining.pop_at(found) if index < needed and found >= 0 else {}
	if fill_empty_auxiliaries:
		for index in needed:
			if auxiliaries[index].is_empty() and not remaining.is_empty():
				auxiliaries[index] = remaining.pop_front()
	var selected_count := available_count - remaining.size()
	stage_label.text = "二次强化" if int(main_record.get("enhancement_level",0)) == 1 else "首次强化"
	if main_record.is_empty() and not result_record.is_empty():
		stage_label.text = "二次强化" if int(result_record.get("enhancement_level", 0)) == 2 else "首次强化"
	var material_options := model.material_candidates(state, main_record)
	if not material_options.any(func(row): return row.id == selected_material):
		selected_material = ""
		for option: Dictionary in material_options:
			if option.owned_count >= option.material_count: selected_material = option.id; break
		if selected_material.is_empty() and not material_options.is_empty(): selected_material = material_options[0].id
	var preview: Dictionary = model.preview(main_record, selected_material)
	var aux_interactive: bool = not main_record.is_empty() and preview.confirmed and not batch
	second_slot_shade.visible = needed == 1
	_render_slot(slot_bodies[0], main_record, false, false)
	plus_buttons[0].visible = main_record.is_empty()
	refresh_buttons[0].visible = not main_record.is_empty()
	for index in 2:
		_render_slot(slot_bodies[index+1], auxiliaries[index], true, false, index >= needed)
		plus_buttons[index+1].visible = index < needed and auxiliaries[index].is_empty()
		plus_buttons[index+1].disabled = not aux_interactive
		plus_buttons[index+1].mouse_default_cursor_shape = CURSOR_ARROW if plus_buttons[index+1].disabled else CURSOR_POINTING_HAND
		slot_buttons[index+1].visible = index < needed
		slot_buttons[index+1].disabled = not aux_interactive
		slot_buttons[index+1].mouse_default_cursor_shape = CURSOR_ARROW if slot_buttons[index+1].disabled else CURSOR_POINTING_HAND
		refresh_buttons[index+1].visible = index < needed and not auxiliaries[index].is_empty()
		refresh_buttons[index+1].disabled = not aux_interactive
		refresh_buttons[index+1].mouse_default_cursor_shape = CURSOR_ARROW if refresh_buttons[index+1].disabled else CURSOR_POINTING_HAND
	_render_result()
	auxiliary_hint.visible = preview.confirmed and needed > 0
	auxiliary_hint.text = "辅材 %d/%d" % [selected_count, needed]
	var missing := maxi(needed - available_count, 0)
	if missing > 0:
		auxiliary_hint.text += " · 还缺%d件" % missing
	auxiliary_hint.add_theme_color_override("font_color", SHORT if missing > 0 else GOLD)
	automatic_button.disabled = not auxiliary_hint.visible or selected_count >= needed or remaining.is_empty()
	automatic_button.mouse_default_cursor_shape = CURSOR_ARROW if automatic_button.disabled else CURSOR_POINTING_HAND
	var material_id: String = preview.material_id
	var material: Dictionary = state.records.get(material_id, {})
	remove_child(material_art)
	material_art.queue_free()
	material_art = MapItemArtwork.new()
	_place(material_art, Rect2(650, 632, 65, 59))
	move_child(material_art, 0)
	if not material.is_empty(): material_art.configure(material)
	var fallback_material := "材料"
	if not main_record.is_empty():
		if int(main_record.get("enhancement_level", 0)) >= 2: fallback_material = "无需材料"
		elif batch and not preview.confirmed: fallback_material = "暂不强化"
		else: fallback_material = "材料待确认"
	material_name.text = material.get("name", fallback_material)
	_set_requirement(material_quantity, preview.material_count, Model.count_material(state, material_id) if not material_id.is_empty() else -1)
	_set_requirement(stone_quantity, preview.fee, state.spirit_stones)
	material_button.disabled = main_record.is_empty() or int(main_record.get("enhancement_level",0)) >= 2 or material_options.is_empty()
	material_button.mouse_default_cursor_shape = CURSOR_ARROW if material_button.disabled else CURSOR_POINTING_HAND
	start_button.disabled = not preview.confirmed or selected_count < needed
	start_button.self_modulate = Color(0.62, 0.62, 0.62, 0.72) if start_button.disabled else Color.WHITE
	start_label.modulate.a = 0.65 if start_button.disabled else 1.0
	start_button.mouse_default_cursor_shape = CURSOR_ARROW if start_button.disabled else CURSOR_POINTING_HAND
	start_label.text = ("强化%d张" % int(batch_quantity.value) if batch else "开始强化") if preview.confirmed or main_record.is_empty() else ("已完成强化" if int(main_record.get("enhancement_level",0)) == 2 else "暂不强化" if batch else "数值待定")
	start_label.add_theme_color_override("font_color", Color.BLACK if not start_button.disabled and start_button.is_hovered() else Color.WHITE)
	if int(main_record.get("enhancement_level", 0)) == 2: stage_label.text = "已完成强化"
	status_label.hide()
	plus_buttons[0].disabled = false
	refresh_buttons[0].disabled = false
	slot_buttons[0].disabled = false
	if animating: _lock_animation_controls()
	else:
		var batch_editable: bool = batch and preview.confirmed
		batch_quantity.editable = batch_editable
		batch_quantity.modulate.a = 1.0 if batch_editable else 0.55
		if not batch_editable and batch_quantity.get_line_edit().has_focus():
			batch_quantity.get_line_edit().release_focus()

func _max_batch_size(record: Dictionary) -> int:
	return maxi(1, int(EquipmentEnhancement.recipe(str(record.get("id", ""))).get("max_batch_size", 20)))

func _commit_batch_input(release_focus := false) -> void:
	if batch_quantity == null: return
	if batch_quantity.visible and batch_quantity.editable:
		batch_quantity.apply()
	if release_focus and batch_quantity.get_line_edit().has_focus():
		batch_quantity.get_line_edit().release_focus()

func _on_batch_text_changed(raw: String) -> void:
	if animating or not batch_quantity.visible or not batch_quantity.editable or not Model.is_batch(main_record): return
	var cleaned := raw.strip_edges().trim_suffix(batch_quantity.suffix).strip_edges()
	if not cleaned.is_valid_int(): return
	var typed := clampi(int(cleaned), 1, int(batch_quantity.max_value))
	main_record.batch_count = typed
	_render_slot(slot_bodies[0], main_record, false, false)
	if not start_button.disabled:
		start_label.text = "强化%d张" % typed

func open_material_picker() -> void:
	if animating or state == null or main_record.is_empty() or int(main_record.get("enhancement_level", 0)) >= 2: return
	_commit_batch_input(true)
	var options := model.material_candidates(state, main_record)
	if options.is_empty(): return
	picker_slot = 3
	picker.present(options, "选择强化材料（每次只用一种）", false)

func open_picker(slot: int) -> void:
	if animating or state == null or slot < 0 or slot > 2: return
	_commit_batch_input(true)
	if slot > 0 and (main_record.is_empty() or int(main_record.get("enhancement_level", 0)) >= 2 or not model.preview(main_record, selected_material).confirmed): return
	if slot > 0 and Model.is_batch(main_record): return
	if slot == 2 and int(main_record.get("enhancement_level", 0)) == 1: return
	picker_slot = slot
	var rows: Array[Dictionary]
	if slot == 0:
		rows = Model.grouped_candidates(Model.bag_units(state, false, service))
	else:
		var other: String = auxiliaries[1 if slot == 1 else 0].get("unit_id", "")
		rows = Model.matching_auxiliaries(state, main_record, service).filter(func(row): return row.unit_id != other)
	picker.present(rows, "选择主装备" if slot == 0 else "选择辅材", slot == 0)

func _confirm_selection(record: Dictionary) -> void:
	if animating: return
	if state == null or record.is_empty():
		close_picker()
		return
	if picker_slot == 3:
		var mat_id := str(record.get("id", ""))
		if not mat_id.is_empty() and model.material_candidates(state, main_record).any(func(row): return row.id == mat_id): selected_material = mat_id
		close_picker()
		refresh()
		return
	# Revalidate against live inventory after a picker has been open.
	var picked_unit_id := str(record.get("unit_id", ""))
	var rows := Model.bag_units(state, picker_slot > 0, service)
	var valid := rows.filter(func(row): return row.unit_id == picked_unit_id)
	if valid.is_empty(): close_picker(); refresh(); return
	if picker_slot == 0:
		main_record = valid[0]
		result_record = {}
		result_rows = []
		selected_material = ""
		auxiliaries = [{}, {}]
		var available_count := mini(_max_batch_size(main_record), Model.batch_units(state, main_record).size()) if Model.is_batch(main_record) else 1
		batch_quantity.set_block_signals(true)
		batch_quantity.max_value = maxi(1,available_count)
		batch_quantity.set_value_no_signal(maxi(1,available_count))
		batch_quantity.set_block_signals(false)
	elif picker_slot > 0:
		var other: String = auxiliaries[1 if picker_slot == 1 else 0].get("unit_id", "")
		if picked_unit_id == main_record.get("unit_id") or picked_unit_id == other or not Model.matches(main_record, valid[0]):
			close_picker()
			refresh()
			return
		auxiliaries[picker_slot-1] = valid[0]
	close_picker()
	refresh()

func auto_select() -> void:
	if not animating and not automatic_button.disabled:
		refresh(true)

func close_picker() -> void:
	if is_instance_valid(picker): picker.hide()
	picker_slot = -1

func handle_modal_input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not picker.visible: return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		var panel: Control = picker.get_node("PickerPanel")
		var point: Vector2 = panel.get_global_transform_with_canvas().affine_inverse()*event.position
		if event.pressed and not Rect2(Vector2.ZERO,panel.size).has_point(point): close_picker()
		return true
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		if event.pressed and not event.echo: close_picker()
		return true
	return false

func _on_start() -> void:
	if animating: return
	_commit_batch_input(true)
	refresh()
	if main_record.is_empty() or start_button.disabled: return
	var ids: Array = []
	for record: Dictionary in auxiliaries:
		if not record.is_empty(): ids.append(record.unit_id)
	last_quantity = int(batch_quantity.value) if Model.is_batch(main_record) else 1
	enhancement_requested.emit(main_record.unit_id, ids, selected_material, int(main_record.enhancement_level), last_quantity)

func show_result(error: String) -> void:
	if error.is_empty() and not main_record.is_empty():
		result_record = {}
		result_rows = model.preview(main_record, selected_material).rows.duplicate(true)
		if is_visible_in_tree():
			_render_result()
			animating = true
			close_picker()
			_lock_animation_controls()
			var sources: Array[Rect2] = [slot_backgrounds[0].get_rect()]
			for index in 2:
				if auxiliaries[index].is_empty(): continue
				if not is_instance_valid(_consumption_tween): _consumption_tween = create_tween().set_parallel(true)
				sources.append(slot_backgrounds[index + 1].get_rect())
				for item: CanvasItem in [slot_bodies[index + 1], slot_backgrounds[index + 1], slot_badges[index + 1]]:
					_consumption_tween.tween_property(item, "modulate:a", 0.0, 0.4).set_delay(0.18)
			effect.play(sources, slot_backgrounds[3].get_rect())
			await effect.finished
			animating = false
			_reset_slot_opacity()
			if effect.exiting: return
			if result_record.is_empty(): _reveal_enhanced_item()
		else:
			close_picker()
			_reveal_enhanced_item()
	refresh()
	var text := ("强化成功：%d张" % last_quantity if Model.is_batch(result_record) else "强化成功") if error.is_empty() else error
	_show_status(text, not error.is_empty())

func _show_status(text: String, is_error: bool) -> void:
	var rect := STATUS_ERROR_RECT if is_error else STATUS_SUCCESS_RECT
	_set_rect_anchors(status_label, rect)
	var font_size := 17
	var available := rect.size.x - (22.0 if is_error else 6.0)
	while font_size > 13 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x > available:
		font_size -= 1
	status_label.add_theme_font_size_override("font_size", font_size)
	status_label.add_theme_color_override("font_color", SHORT if is_error else ENOUGH)
	status_label.add_theme_stylebox_override("normal", _status_error_box if is_error else StyleBoxEmpty.new())
	status_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	status_label.text = text
	status_label.show()

func _lock_animation_controls() -> void:
	batch_quantity.editable = false
	batch_quantity.modulate.a = 0.55
	for button: Button in plus_buttons + refresh_buttons + slot_buttons:
		button.disabled = true
	for button: BaseButton in [automatic_button, material_button, start_button]:
		button.disabled = true
	start_label.text = "强化中"

func _reset_slot_opacity() -> void:
	if is_instance_valid(_consumption_tween): _consumption_tween.kill()
	_consumption_tween = null
	for slots: Array in [slot_bodies, slot_backgrounds, slot_badges]:
		for item: CanvasItem in slots:
			item.modulate = Color.WHITE

func _reveal_enhanced_item() -> void:
	_reset_slot_opacity()
	# Read the committed product before clearing the three input selections.
	# The result is presentation state; it must never auto-select the next main item.
	var completed := Model.bag_units(state, false, service).filter(func(row): return row.unit_id == main_record.get("unit_id", ""))
	if not completed.is_empty():
		result_record = completed[0].duplicate(true)
		if service == "blacksmith" and is_visible_in_tree():
			get_node("/root/UiButtonAudio").play_cue(&"quench")
	if Model.is_batch(result_record): result_record.batch_count = last_quantity
	main_record = {}
	auxiliaries = [{}, {}]
	selected_material = ""
	refresh()
	_show_status("强化成功：%d张" % last_quantity if Model.is_batch(result_record) else "强化成功", false)

func _render_result() -> void:
	_render_slot(slot_bodies[3], result_record, false, true)
	_clear(attribute_rows)
	var rows: Array = result_rows if animating or not result_record.is_empty() else model.preview(main_record, selected_material).rows
	if rows.is_empty():
		attribute_rows.add_child(_make_label("选择主装备后显示属性变化" if main_record.is_empty() else "强化数值待定", 17))
		return
	_add_attribute_row("属性", "原值", "强化后", true)
	for row: Dictionary in rows: _add_attribute_row(row.label, row.before, row.after, false, str(row.get("key", "")))

func _render_slot(body: VBoxContainer, record: Dictionary, small: bool, result: bool, unused := false) -> void:
	_clear(body)
	var index := slot_bodies.find(body)
	if index < 0: return
	var backdrop := slot_backgrounds[index]
	var badge := slot_badges[index]
	backdrop.visible = not record.is_empty() and not unused
	badge.hide()
	if backdrop.visible:
		var bg_path := MapItemQuality.small_background_path(record)
		backdrop.texture = load(bg_path) as Texture2D if ResourceLoader.exists(bg_path) else null
		var level := mini(2, int(record.get("enhancement_level", 0)))
		if level in [1, 2]:
			badge.texture = _trimmed("res://assets/ui-item-upgrade-level%d.webp" % level)
			badge.show()
	if record.is_empty():
		if not unused and not result: return
		var text := "无需放入" if unused else "强化后显示"
		var label := _make_label(text, 13 if small else 18, true)
		label.size_flags_vertical = SIZE_EXPAND_FILL
		body.add_child(label)
		return
	var art := MapItemArtwork.new()
	art.configure(record)
	if small:
		art.size_flags_vertical = SIZE_EXPAND_FILL
		art.custom_minimum_size.y = 33
		body.add_child(art)
	else:
		# Keep the text layout and original image area, inset only the artwork 20%.
		var art_area := Control.new()
		art_area.mouse_filter = MOUSE_FILTER_IGNORE
		art_area.size_flags_vertical = SIZE_EXPAND_FILL
		art_area.custom_minimum_size.y = 86
		body.add_child(art_area)
		art_area.add_child(art)
		art.anchor_left = 0.1
		art.anchor_top = 0.1
		art.anchor_right = 0.9
		art.anchor_bottom = 0.9
	var stage_level := int(record.get("enhancement_level", 0))
	body.add_child(_make_label(str(record.get("name", "")), 14 if small else 20, true))
	var caption := Model.stage_name(stage_level)
	if record.has("batch_count"):
		caption = ("未强化" if stage_level==0 else "强化%d" % stage_level)+" · %d张" % int(record.batch_count)
	body.add_child(_make_label(caption,12 if small else 14 if record.has("batch_count") else 17,true))

func _set_requirement(label: Label, required: Variant, owned: int) -> void:
	label.text = "需求%s / %s" % ["—" if required == null else str(int(required)), "—" if owned < 0 else str(owned)]
	label.add_theme_color_override("font_color", GOLD if required == null or owned < 0 else (ENOUGH if owned >= int(required) else SHORT))

func _add_attribute_row(title: String, before: String, after: String, header := false, key := "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	attribute_rows.add_child(row)
	var widths := [96, 46, 15, 52]
	for index in 4:
		var text: String = [title, before, "" if header else "→", after][index]
		var font_size := 16
		var label := _make_label(text, font_size, index > 0)
		label.custom_minimum_size.x = widths[index]
		label.size_flags_horizontal = SIZE_EXPAND_FILL if index == 0 else SIZE_FILL
		label.size_flags_vertical = SIZE_EXPAND_FILL
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		if index == 0 and not header:
			if _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > widths[0]:
				font_size = 15
				label.add_theme_font_size_override("font_size", font_size)
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		elif index in [1, 3]:
			while font_size > 13 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x > widths[index]:
				font_size -= 1
			if font_size != 16: label.add_theme_font_size_override("font_size", font_size)
		var color := GOLD if header else Color("f8ecc8")
		if not header and index == 3 and after not in ["待定", "待确认", "已满阶", "—"] and after != before:
			var cost_up: bool = key in ["spirit_cost", "base_stamina_cost"] and before.is_valid_float() and after.is_valid_float() and float(after) > float(before)
			color = GOLD if cost_up else ENOUGH
		label.add_theme_color_override("font_color", color)
		row.add_child(label)

func _set_rect_anchors(control: Control, rect: Rect2) -> void:
	control.anchor_left = (rect.position.x-FRAME.position.x)/FRAME.size.x
	control.anchor_top = (rect.position.y-FRAME.position.y)/FRAME.size.y
	control.anchor_right = (rect.end.x-FRAME.position.x)/FRAME.size.x
	control.anchor_bottom = (rect.end.y-FRAME.position.y)/FRAME.size.y

func _place(control: Control, rect: Rect2) -> void:
	add_child(control)
	_set_rect_anchors(control, rect)

func _make_label(text: String, font_size: int, centered := false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("f8ecc8"))
	return label

func _label(text: String, rect: Rect2, font_size: int, centered := false) -> Label:
	var label := _make_label(text, font_size, centered)
	_place(label, rect)
	return label

func _button(text: String, rect: Rect2, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", GOLD)
	for key in ["normal", "hover", "pressed", "focus", "disabled"]: button.add_theme_stylebox_override(key, StyleBoxEmpty.new())
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	_place(button, rect)
	return button

func _trimmed(path: String) -> AtlasTexture:
	var source: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	var texture := AtlasTexture.new()
	texture.atlas = source
	if source != null:
		texture.region = preload("res://scripts/map/map_texture_metrics.gd").inspect(source).visible_rect
	return texture

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
