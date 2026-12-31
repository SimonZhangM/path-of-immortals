class_name MapEncounterDialog
extends "res://scripts/map/map_large_dialog.gd"

signal fight_requested
signal retreat_requested
signal intimidate_requested
signal offer_requested

const INFO_INNER_TOP := 230.0 # Lower edge of the inner gold line on both dialog backgrounds.
const INFO_CONTENT := Rect2(689,240,660,202)
const INFO_TEXT_X := 860.0
const INFO_TEXT_WIDTH := 489.0
const PORTRAIT_SIZE := 132.0 * 1.05
const ILLUSTRATION_FADE := preload("res://scripts/map/map_rest_illustration.gdshader")
const LOOT_OFFSET_Y := -3.0
const CARD_RECTS := [Rect2(627,671,256,134), Rect2(895,671,257,134), Rect2(1165,671,255,134)]
const INK := Color("fbf4bf")
const ENEMY_FRAMES = preload("res://scripts/presentation/enemy_portrait_frames.gd")
const ElementIndicator := preload("res://scripts/ui/enemy_element_indicator.gd")
var options := MapEncounterOptions.new()
var canvas: Control
var backing: TextureRect
var location_illustration: TextureRect
var location_frame: TextureRect
var heading: Label
var later_button: Button
var offer_button: Button
var later_caption: Label
var portrait: TextureRect
var portrait_frame: TextureRect
var element_badge: ElementIndicator
var enemy_name: Label
var rank_label: Label
var category_label: Label
var enemy_description: Label
var loot_heading: Label
var trait_labels: Array[Label] = []
var armor_label: Label
var attack_labels: Array[Label] = []
var loot_slots: Array[MapEncounterItemSlot] = []
var loot_names: Array[Label] = []
var action_cards: Array[Button] = []
var action_descriptions: Array[Label] = []
var training_summary: Label
var _training := false
var action_buttons: Array[TextureButton] = []
var selection_frames: Array[Panel] = []
var disabled_masks: Array[Panel] = []
var fight_button: TextureButton
var retreat_button: TextureButton
var intimidate_button: TextureButton
var error_label: Label
var selected_index := -1
var _busy := false
var _pending_enemy := false
var _can_intimidate := false
var _geometry: Array[Control] = []
var _tag_labels: Array[Label] = []
var _idle_textures: Array[Texture2D] = []
var _selected_textures: Array[Texture2D] = []
var _title_font: SystemFont = preload("res://scripts/ui/ui_fonts.gd").simhei()
var _kai_font: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()
var _tag_layout_font_size := -1

func _init() -> void:
	name = "MapEncounterDialog"
	z_index = 40
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()
	var error := options.load_options()
	if not error.is_empty():
		push_error(error)
		return
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.03, 0.65)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(canvas)
	backing = _image(FRAME)
	var atlas := AtlasTexture.new()
	atlas.atlas = load(options.background)
	atlas.region = FRAME
	backing.texture = atlas
	backing.stretch_mode = TextureRect.STRETCH_SCALE
	location_illustration = _image(Rect2())
	location_illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	location_illustration.clip_contents = true
	var fade := ShaderMaterial.new()
	fade.shader = ILLUSTRATION_FADE
	location_illustration.material = fade
	location_frame = _image(FRAME)
	location_frame.stretch_mode = TextureRect.STRETCH_SCALE
	var inner_atlas := AtlasTexture.new()
	inner_atlas.atlas = load(options.illustration_frame)
	inner_atlas.region = FRAME
	location_frame.texture = inner_atlas
	location_frame.z_index = location_illustration.z_index+1
	heading = _label("", Rect2(715,100,475,81), 50, true)
	later_button = Button.new()
	later_button.name = "Later"
	later_button.focus_mode = FOCUS_NONE
	later_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled"]:
		later_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	_place(later_button,Rect2(1216,110,204,58))
	later_button.pressed.connect(func():
		if visible and not _busy: retreat_requested.emit()
	)
	later_caption = _label("稍后再说",Rect2(1216,110,178,58),27,true,true)
	# Keep the old horizontal portrait center; its overlay follows the same 5% growth.
	portrait = _image(Rect2(Vector2(768,INFO_CONTENT.get_center().y)-Vector2.ONE*PORTRAIT_SIZE*0.5,Vector2.ONE*PORTRAIT_SIZE))
	portrait_frame = ENEMY_FRAMES.create_overlay(portrait)
	enemy_name = _label("", Rect2(860,299,489,38), 32, true)
	rank_label = _tag()
	category_label = _tag()
	for index in 2: trait_labels.append(_tag())
	armor_label = _tag()
	for index in 4: attack_labels.append(_tag())
	enemy_description = _label("", Rect2(860,386,489,65), 22)
	enemy_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	enemy_description.clip_text = true
	loot_heading = _label("可能掉落", Rect2(931,480,187,42), 27, true, true)
	offer_button = Button.new()
	offer_button.name = "OfferFruit"
	offer_button.focus_mode = FOCUS_NONE
	offer_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	offer_button.add_theme_font_override("font",_title_font)
	offer_button.add_theme_color_override("font_color",INK)
	offer_button.set_meta("source_font_size",27)
	for state in ["normal","hover","pressed","disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("385b4b") if state=="hover" else Color("19352ee8")
		box.border_color = Color("cfb478")
		box.set_border_width_all(1)
		box.set_corner_radius_all(5)
		offer_button.add_theme_stylebox_override(state,box)
	_place(offer_button,Rect2(1000,110,190,58))
	offer_button.pressed.connect(func():
		if visible and offer_button.visible and not _busy: offer_requested.emit()
	)
	offer_button.hide()
	training_summary = _label("",Rect2(641.5,536,766,85),26,false,true)
	for index in 3: _build_action(index)
	retreat_button = action_buttons[0]
	fight_button = action_buttons[1]
	intimidate_button = action_buttons[2]
	error_label = _label("", Rect2(624,CARD_RECTS[0].end.y+2,796,27), 16, false, true)
	error_label.add_theme_color_override("font_color", Color("ffb9a8"))
	resized.connect(_layout)

func _place(control: Control, rect: Rect2) -> void:
	control.set_meta("source_rect", rect)
	_geometry.append(control)
	canvas.add_child(control)

func _image(rect: Rect2) -> TextureRect:
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = MOUSE_FILTER_IGNORE
	_place(art, rect)
	return art

func _label(text: String, rect: Rect2, font_size: int, title := false, centered := false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_override("font", _title_font if title else _kai_font)
	label.add_theme_color_override("font_color", INK)
	label.set_meta("source_font_size", font_size)
	_place(label, rect)
	return label

func _tag() -> Label:
	var label := _label("", Rect2(), 16, false, true)
	# Same typography, fill and rounded rim as herb/card tags.
	label.remove_theme_font_override("font")
	label.add_theme_color_override("font_color", Color("c5d0d6"))
	var box := StyleBoxFlat.new()
	box.bg_color = Color("12212ac0")
	box.border_color = Color("61727a")
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = 7
	box.content_margin_right = 7
	box.content_margin_top = 1
	box.content_margin_bottom = 3
	label.add_theme_stylebox_override("normal", box)
	_tag_labels.append(label)
	return label

func _build_action(index: int) -> void:
	var first := _geometry.size()
	var action := options.actions[index]
	var rect: Rect2 = CARD_RECTS[index]
	var card := Button.new()
	card.name = "ActionCard%d" % index
	card.focus_mode = FOCUS_NONE
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var cursor_provider := func(_point: Vector2) -> int:
		if not _action_enabled(index): return GameCursorManager.State.FORBIDDEN
		return GameCursorManager.State.NORMAL if _busy else GameCursorManager.State.INTERACT
	card.set_meta("cursor_hover", cursor_provider)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_place(card, rect)
	card.pressed.connect(func(): select_action(index))
	action_cards.append(card)
	var highlight := Panel.new()
	highlight.mouse_filter = MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color.TRANSPARENT
	box.border_color = Color(action.color)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.shadow_color = Color(action.color, 0.3)
	box.shadow_size = 7
	highlight.add_theme_stylebox_override("panel", box)
	_place(highlight, rect.grow(2))
	highlight.hide()
	selection_frames.append(highlight)
	action_descriptions.append(_label(action.description, Rect2(rect.position.x+70,rect.position.y+19,rect.size.x-80,34), 24, false, true))
	var button := TextureButton.new()
	button.name = action.id.capitalize()
	_idle_textures.append(load(action.button_idle))
	_selected_textures.append(load(action.button_selected))
	button.texture_normal = _idle_textures[index]
	button.texture_hover = _idle_textures[index]
	button.texture_pressed = _idle_textures[index]
	button.texture_disabled = _idle_textures[index]
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.set_meta("cursor_hover", cursor_provider)
	_place(button, Rect2(rect.get_center().x-85,rect.position.y+60,170,66))
	button.pressed.connect(func(): activate_action(index))
	action_buttons.append(button)
	# Cover the entire unavailable card, including its baked-in frame and icon.
	var mask := Panel.new()
	mask.name = "DisabledMask%d" % index
	mask.mouse_filter = MOUSE_FILTER_IGNORE
	var mask_style := StyleBoxFlat.new()
	mask_style.bg_color = Color(0.09, 0.09, 0.09, 0.68)
	mask_style.set_corner_radius_all(8)
	mask.add_theme_stylebox_override("panel", mask_style)
	_place(mask, rect.grow(2))
	disabled_masks.append(mask)
	mask.visible = not _action_enabled(index)
	for i in range(first,_geometry.size()): _geometry[i].set_meta("action_index",index)

func _action_enabled(index: int) -> bool:
	if index == 2 and (_training or not _can_intimidate): return false
	return options.actions[index].get("enabled", true) and (not _pending_enemy or options.actions[index].id == "retreat")

func _show_loot(enemy: PartyMemberState) -> void:
	for control in loot_slots + loot_names:
		_geometry.erase(control)
		canvas.remove_child(control)
		control.queue_free()
	loot_slots.clear()
	loot_names.clear()
	if enemy == null: return
	var items: Array[ItemData] = []
	var seen: Dictionary = {}
	# Display material drops, not combat organs, including first-victory rewards.
	for drop: Dictionary in enemy.definition.get("loot", []):
		if drop.get("chance", 0) <= 0 and not drop.get("first_victory_guaranteed", false): continue
		if seen.has(drop.item_id): continue
		var item := enemy._registry.get_item(drop.item_id)
		if item != null:
			items.append(item)
			seen[drop.item_id] = true
	var step := minf(138, 732.0 / maxi(items.size(), 1))
	for index in items.size():
		var center_x := 1024.0 + (index-(items.size()-1)*0.5)*step
		var slot := MapEncounterItemSlot.new()
		var border := StyleBoxFlat.new()
		border.bg_color = Color("0b161cb0")
		border.border_color = Color("d9bb72")
		border.set_border_width_all(1)
		border.set_corner_radius_all(3)
		slot.add_theme_stylebox_override("panel", border)
		slot.mouse_filter = MOUSE_FILTER_PASS
		_place(slot, Rect2(center_x-42,531+LOOT_OFFSET_Y,84,84))
		slot.show_item(items[index])
		loot_slots.append(slot)
		var label := _label(items[index].display_name, Rect2(center_x-step*0.5,616+LOOT_OFFSET_Y,step,27), 20, false, true)
		loot_names.append(label)

func present(event: Dictionary, enemy: PartyMemberState, intimidation: Dictionary = {}, player_rank := 0) -> void:
	offer_button.visible = event.get("direct_offer",false)
	if offer_button.visible: offer_button.text = event.offering.choices[0]
	_training = event.presentation.has("training_background")
	var atlas := backing.texture as AtlasTexture
	atlas.atlas = load(event.presentation.get("training_background",options.background))
	loot_heading.text = "练功收益" if _training else "可能掉落"
	training_summary.visible = _training
	if _training:
		var full := int(QinglanDepartureQuest.data.trial_rules.training_reward)
		training_summary.text = "击败木傀可得 %d 点修为。\n中途撤退时，每打掉满 10%% 气血可得 %d 点修为。"%[full,floori(full/10.0)]
	action_descriptions[0].text = "以后再来" if _training else options.actions[0].description
	action_descriptions[1].text = "与木傀切磋" if _training else options.actions[1].description
	for control: Control in [action_cards[2],action_buttons[2],action_descriptions[2]]: control.visible = not _training
	_can_intimidate = intimidation.get("available", false)
	for index in options.actions.size():
		var reason: String = options.actions[index].get("unavailable_reason", "")
		if index == 2 and not intimidation.is_empty():
			var rank := "境界已满足" if intimidation.higher else "境界须高出至少一个阶段"
			reason = "战胜同种敌人 %d/%d 次，%s。\n逼退视为胜利，修为、历练减半，无掉落。" % [intimidation.wins, intimidation.required, rank]
		action_cards[index].tooltip_text = reason
		action_buttons[index].tooltip_text = reason
	_pending_enemy = event.get("pending_enemy", false)
	if _pending_enemy:
		action_descriptions[0].text = "绕行继续探索"
		action_descriptions[1].text = "暂不可应战"
	bind_framed_illustration(location_illustration, null if event.presentation.illustration.is_empty() else load(event.presentation.illustration))
	heading.text = event.title
	portrait.visible = not _pending_enemy
	if element_badge != null: element_badge.hide()
	enemy_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _pending_enemy else HORIZONTAL_ALIGNMENT_LEFT
	enemy_description.horizontal_alignment = enemy_name.horizontal_alignment
	if _pending_enemy:
		loot_heading.text = "行动提示"
		training_summary.visible = true
		training_summary.text = "暂时无法与它交战。绕行后可从此处继续探索。"
		portrait.texture = null
		portrait_frame.hide()
		enemy_name.text = event.get("pending_enemy_name", "动静未明")
		rank_label.text = ""
		category_label.text = ""
		enemy_description.text = event.get("description", "暂且离开，继续探索。")
		for label in trait_labels: label.text = ""
		armor_label.text = ""
		for label in attack_labels: label.text = ""
		_show_loot(null)
		error_label.text = ""
		selected_index = -1
		set_busy(false)
		show()
		_layout()
		return
	portrait.texture = load(enemy.definition.portrait)
	ENEMY_FRAMES.show_definition(portrait_frame, enemy.definition)
	if ElementIndicator.supports(enemy):
		if element_badge == null:
			element_badge = ElementIndicator.new()
			portrait_frame.get_node("EnemyAttribute").add_child(element_badge)
		element_badge.configure(enemy, player_rank)
		element_badge.show()
	enemy_name.text = enemy.definition.name
	var art: Dictionary = enemy.definition.get("presentation", {})
	rank_label.text = art.get("rank_label", "")
	category_label.text = art.get("category_label", "")
	enemy_description.text = event.get("enemy_description_override", art.get("description", ""))
	if _training: enemy_description.text += "\n自由练功不限时。"
	var traits: Array = art.get("traits", [])
	for index in trait_labels.size():
		trait_labels[index].text = traits[index] if index < traits.size() else ""
	var combat := EnemyPresentation.combat_tags(enemy)
	armor_label.text = combat.armor
	for index in attack_labels.size():
		attack_labels[index].text = combat.attacks[index] if index < combat.attacks.size() else ""
	_show_loot(enemy)
	error_label.text = ""
	selected_index = -1
	set_busy(false)
	_refresh_selection()
	show()
	_layout()

func select_action(index: int) -> void:
	if _busy or not visible or index < 0 or index >= action_buttons.size(): return
	if not _action_enabled(index): return
	selected_index = index
	error_label.text = ""
	_refresh_selection()

func activate_action(index: int) -> void:
	if _busy or not visible or index < 0 or index >= action_buttons.size(): return
	if not _action_enabled(index): return
	if selected_index != index and not _training:
		select_action(index)
		return
	# MapScreen owns busy/lifecycle state; failed saves restore the controls there.
	match options.actions[index].id:
		"retreat": retreat_requested.emit()
		"fight": fight_requested.emit()
		"intimidate": intimidate_requested.emit()

func _refresh_selection() -> void:
	for index in action_buttons.size():
		var selected := index == selected_index and _action_enabled(index)
		selection_frames[index].visible = selected
		var texture := _selected_textures[index] if selected else _idle_textures[index]
		action_buttons[index].texture_normal = texture
		action_buttons[index].texture_hover = texture
		action_buttons[index].texture_pressed = texture
		action_buttons[index].texture_disabled = texture

func set_busy(value: bool) -> void:
	_busy = value
	later_button.disabled = value
	offer_button.disabled = value
	later_button.mouse_default_cursor_shape = CURSOR_ARROW if value else CURSOR_POINTING_HAND
	for index in action_buttons.size():
		var available := _action_enabled(index)
		action_cards[index].disabled = value or not available
		action_buttons[index].disabled = value or not available
		action_cards[index].mouse_default_cursor_shape = CURSOR_POINTING_HAND if (not value and available) else CURSOR_ARROW
		action_buttons[index].mouse_default_cursor_shape = action_cards[index].mouse_default_cursor_shape
		disabled_masks[index].visible = not available and not (_training and index==2)
		if not available and selected_index == index: selected_index = -1
	_refresh_selection()

func _layout() -> void:
	if canvas == null: return
	var factor := _frame_scale()
	var tag_font_size := maxi(1,roundi(16*factor))
	if _tag_layout_font_size != tag_font_size:
		_tag_layout_font_size = tag_font_size
		# Label minimum sizes invalidate after a font-size change on resize.
		_layout.call_deferred()
	canvas.size = (FRAME.size*factor).round()
	canvas.position = ((size-canvas.size)*0.5).round()
	# Native pixel sizes avoid scaling an already-rasterized text surface.
	for control in _geometry:
		var rect: Rect2 = control.get_meta("source_rect")
		if _training and control.has_meta("action_index"): rect.position.x += 138
		if control.has_meta("source_font_size"):
			control.add_theme_font_size_override("font_size", maxi(1,roundi(float(control.get_meta("source_font_size"))*factor)))
		control.position = ((rect.position-FRAME.position)*factor).round()
		control.size = (rect.size*factor).round()
	location_illustration.material.set_shader_parameter("draw_width",location_illustration.size.x)
	center_visible_text(heading)
	center_visible_text(later_caption)
	_layout_information(factor)

func _layout_information(factor: float) -> void:
	# Reserve the name row before laying out wrapped tags and prose.
	var text_width := roundf((INFO_CONTENT.size.x - 48 if _pending_enemy else INFO_TEXT_WIDTH)*factor)
	var cursor := Vector2.ZERO
	var tag_height := 0.0
	var tag_positions: Dictionary = {}
	for label in _tag_labels:
		label.visible = not label.text.is_empty()
		if not label.visible: continue
		label.size = label.get_combined_minimum_size()
		if cursor.x > 0 and cursor.x+label.size.x > text_width:
			cursor = Vector2(0,tag_height+roundf(4*factor))
		tag_positions[label] = cursor
		tag_height = maxf(tag_height,cursor.y+label.size.y)
		cursor.x += label.size.x+roundf(7*factor)
	var name_height := maxf(roundf(38*factor),enemy_name.get_combined_minimum_size().y)
	var available_height := roundf(INFO_CONTENT.size.y*factor)
	enemy_description.size = Vector2(text_width,maxf(0,available_height-name_height-tag_height-32*factor))
	var prose_height := _fit_prose(enemy_description,22,16,factor)
	var block_count := 1+int(tag_height>0)+int(prose_height>0)
	var gap := maxf(0,(available_height-name_height-tag_height-prose_height)/(block_count+1))
	var text_x := INFO_CONTENT.position.x + 24 if _pending_enemy else INFO_TEXT_X
	var origin := (Vector2(text_x,INFO_CONTENT.position.y)-FRAME.position)*factor
	var y := name_height+2*gap
	var tag_origin := (origin+Vector2(0,y)).round()
	enemy_name.size = Vector2(text_width,name_height)
	enemy_name.position = (origin+Vector2(0,gap)).round()
	if tag_height > 0:
		var inner_top := roundf((INFO_INNER_TOP-FRAME.position.y)*factor)
		enemy_name.position.y = roundf((inner_top+tag_origin.y-name_height)*0.5)
		center_visible_text(enemy_name)
		for label: Label in tag_positions:
			label.position = tag_origin+tag_positions[label]
		y += tag_height+gap
	enemy_description.position = (origin+Vector2(0,y)).round()
	enemy_description.size = Vector2(text_width,prose_height)

func _fit_prose(label: Label, maximum: int, minimum: int, factor: float) -> float:
	if label.text.is_empty(): return 0.0
	# Use the actual wrapped Label. KaiTi rows can be taller than a TextParagraph.
	var minimum_size := maxi(1,roundi(minimum*factor))
	var height := 0.0
	for font_size in range(maxi(minimum_size,roundi(maximum*factor)), minimum_size-1, -1):
		label.add_theme_font_size_override("font_size",font_size)
		var lines := label.get_line_count()
		height = lines * label.get_line_height() + maxi(0,lines-1) * label.get_theme_constant("line_spacing")
		if height <= label.size.y: break
	return height

func _gui_input(_event: InputEvent) -> void:
	accept_event()
