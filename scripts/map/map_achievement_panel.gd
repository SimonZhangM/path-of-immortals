extends "res://scripts/map/map_large_dialog.gd"
signal cancelled
signal claim_requested(tier_id: String)
signal advance_requested(tier_id: String)
const Achievements = preload("res://scripts/core/game_achievements.gd")
const Card = preload("res://scripts/map/map_achievement_card.gd")
const AncientTree = preload("res://scripts/presentation/achievement_vfx/ancient_tree.gd")
var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/gushu_achievement_panel.json"))
var canvas: Control
var tabs: Dictionary = {}
var cards: Dictionary = {}
var list_scroll: ScrollContainer
var effect_scroll: ScrollContainer
var list: VBoxContainer
var effects: VBoxContainer
var count_label: Label
var error_label: Label
var leave_button: Button
var selected_category := "training"
var view: Dictionary = {}
var busy := false
var _kai: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()
var _hei: SystemFont = preload("res://scripts/ui/ui_fonts.gd").simhei()
var _background: Texture2D
var _tree_effect := AncientTree.new()
var _effect_values: Dictionary[String, Label] = {}

func _init() -> void:
	name = "AncientTreeAchievements"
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
	_background = load(layout.background)
	var atlas := AtlasTexture.new()
	atlas.atlas = _background
	atlas.region = FRAME
	var backing := TextureRect.new()
	backing.texture = atlas
	backing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backing.mouse_filter = MOUSE_FILTER_IGNORE
	var clean := ShaderMaterial.new()
	clean.shader = preload("res://scripts/map/map_achievement_background.gdshader")
	backing.material = clean
	_place(backing, FRAME)
	var illustration := TextureRect.new()
	illustration.name = "AncientTreeIllustration"
	illustration.texture = load(layout.illustration)
	illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	illustration.clip_contents = true
	illustration.mouse_filter = MOUSE_FILTER_IGNORE
	_place(illustration, framed_illustration_rect(illustration.texture))
	var inner_frame := TextureRect.new()
	inner_frame.name = "AncientTreeInnerFrame"
	var frame_atlas := AtlasTexture.new()
	frame_atlas.atlas = load(layout.inner_frame)
	frame_atlas.region = FRAME
	inner_frame.texture = frame_atlas
	inner_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	inner_frame.mouse_filter = MOUSE_FILTER_IGNORE
	inner_frame.z_index = illustration.z_index + 1
	_place(inner_frame, FRAME)
	var title := _label("镇中古树", _rect(layout.title_rect), 52)
	title.name = "PlaceTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_override("font", _hei)
	title.add_theme_color_override("font_color", MapGatheringDialog.INK)
	_label("成就一览", _rect(layout.heading_rect), 40).name = "AchievementHeading"
	leave_button = _button("离开古树", _rect(layout.leave_rect), 27)
	leave_button.pressed.connect(func():
		if not busy: cancelled.emit())
	for tab: Dictionary in layout.tabs:
		var button := _button(tab.label, _rect(tab.rect), 26)
		button.name = "Category_" + str(tab.id)
		button.pressed.connect(func(): select_category(tab.id))
		tabs[tab.id] = button
	count_label = _label("", _rect(layout.count_rect), int(layout.count_font_size))
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	list_scroll = _scroll(_rect(layout.list_rect), "AchievementList")
	list = VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", int(layout.card_gap))
	list_scroll.add_child(list)
	effect_scroll = _scroll(_rect(layout.effects_rect), "CurrentEffects")
	effects = VBoxContainer.new()
	effects.size_flags_horizontal = SIZE_EXPAND_FILL
	effects.add_theme_constant_override("separation", 0)
	effect_scroll.add_child(effects)
	error_label = _label("", Rect2(636, 809, 790, 20), 16)
	error_label.add_theme_color_override("font_color", Color("ffb9a8"))
	_tree_effect.attach(illustration, list_scroll, effect_scroll, _effect_values)
	resized.connect(_layout)

func present(data: Dictionary) -> void:
	view = data.duplicate(true)
	busy = false
	error_label.text = ""
	_refresh_summary()
	select_category("training")
	show()
	_layout()

func select_category(id: String) -> void:
	if busy or not tabs.has(id): return
	_tree_effect.clear_claims()
	selected_category = id
	for key: String in tabs:
		var button: Button = tabs[key]
		var selected := key == id
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.92, 0.73, 0.35, 0.28)
		style.border_color = Color("ffe4a1")
		style.set_border_width_all(2)
		style.set_corner_radius_all(5)
		style.shadow_color = Color(1.0, 0.78, 0.35, 0.17)
		style.shadow_size = 5
		button.add_theme_color_override("font_color", Color("fff4c9") if selected else Color("e5dcc5"))
		button.add_theme_stylebox_override("normal", style if selected else StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", style)
	_clear(list)
	cards.clear()
	list_scroll.scroll_vertical = 0
	var categories: Array = []
	for tab: Dictionary in layout.tabs:
		if tab.id == id: categories = tab.categories
	for row: Dictionary in view.get("entries", []):
		if row.category not in categories: continue
		var tier := Achievements.current_tier(row)
		if not tier.is_empty():
			var card := Card.new()
			card.setup(row, tier, layout, _background, _kai, cards.size())
			list.add_child(card)
			card.claim_requested.connect(_request_claim)
			card.advance_requested.connect(_request_advance)
			card.set_can_advance(row.tiers.find(tier) < row.tiers.size() - 1)
			cards[tier.id] = card
	if cards.is_empty():
		var empty := Label.new()
		empty.text = "暂无已开放成就"
		empty.custom_minimum_size = Vector2(470, 100)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.add_theme_font_override("font", _kai)
		empty.add_theme_font_size_override("font_size", 24)
		empty.mouse_filter = MOUSE_FILTER_IGNORE
		list.add_child(empty)

func _request_claim(id: String) -> void:
	if busy or not cards.has(id) or not cards[id].tier.get("ready", false): return
	busy = true
	for card in cards.values(): card.ready_button.disabled = true
	claim_requested.emit(id)

func resolve_claim(id: String, error: String, data: Dictionary) -> void:
	var before: Array = view.get("effects", [])
	var claimed: bool = error.is_empty() and cards.has(id) and not cards[id].tier.completed
	view = data.duplicate(true)
	error_label.text = error
	if claimed: cards[id].finish_claim()
	_refresh_summary()
	if claimed: _tree_effect.celebrate(cards[id], before, view.get("effects", []))
	busy = false
	for card in cards.values(): card.ready_button.disabled = card.tier.completed or not card.tier.get("available",false)

func _request_advance(id: String) -> void:
	if busy or not cards.has(id) or not cards[id].tier.completed or cards[id].animating: return
	busy = true
	advance_requested.emit(id)

func resolve_advance(error: String, data: Dictionary) -> void:
	view = data.duplicate(true)
	error_label.text = error
	busy = false
	if not error.is_empty(): return
	var scroll := list_scroll.scroll_vertical
	select_category(selected_category)
	list_scroll.set_deferred("scroll_vertical", scroll)
	_refresh_summary()

func _refresh_summary() -> void:
	count_label.text = "已达成 %d/%d" % [int(view.get("completed", 0)), int(view.get("total", 0))]
	var count_size := int(layout.count_font_size)
	while count_size > 12 and _kai.get_string_size(count_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size).x > float(layout.count_rect[2]):
		count_size -= 1
	count_label.add_theme_font_size_override("font_size", count_size)
	_effect_values.clear()
	_clear(effects)
	for effect: Dictionary in view.get("effects", []):
		if float(effect.get("value", 0)) <= 0.0:
			continue
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(256, 45.6)
		holder.mouse_filter = MOUSE_FILTER_PASS
		effects.add_child(holder)
		var slot := Control.new()
		slot.name = "EffectIcon_" + str(effect.id)
		slot.mouse_filter = MOUSE_FILTER_IGNORE
		holder.add_child(slot)
		slot.position = Vector2(0, 6.7)
		slot.size = Vector2(29, 29)
		slot.clip_contents = true
		var icon_path: String = layout.get("effect_icons", {}).get(effect.id, "")
		if not icon_path.is_empty():
			var icon := TextureRect.new()
			icon.name = "BonusIcon"
			icon.texture = load(icon_path)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = MOUSE_FILTER_IGNORE
			slot.add_child(icon)
			# Compensate for the authored transparent margins, retaining subject scale.
			icon.size = Vector2.ONE * float(layout.get("effect_icon_size", 29))
			icon.position = (slot.size - icon.size) * 0.5
		var caption := Label.new()
		caption.text = effect.label
		caption.add_theme_font_override("font", _kai)
		caption.add_theme_font_size_override("font_size", 22)
		caption.add_theme_color_override("font_color", Color("f8ecc8"))
		caption.mouse_filter = MOUSE_FILTER_IGNORE
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		holder.add_child(caption)
		# Font line boxes include unequal top/bottom whitespace; compensate optically.
		caption.position = Vector2(35, 6.4)
		caption.size = Vector2(140, 32)
		var value := Label.new()
		_effect_values[effect.id] = value
		var unit := str(effect.unit).replace("个百分点", "%")
		value.text = "+" + Card.number(float(effect.value)) + unit
		value.add_theme_font_override("font", _hei)
		value.add_theme_font_size_override("font_size", 21 if unit != "%/秒" else 19)
		value.add_theme_color_override("font_color", AncientTree.VALUE_GOLD)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.mouse_filter = MOUSE_FILTER_IGNORE
		holder.add_child(value)
		value.position = Vector2(173, 5.8)
		value.size = Vector2(82, 32)
		var line := ColorRect.new()
		line.color = Color(0.63, 0.51, 0.28, 0.35)
		line.mouse_filter = MOUSE_FILTER_IGNORE
		holder.add_child(line)
		line.position = Vector2(0, 42.4)
		line.size = Vector2(256, 1)

func _scroll(rect: Rect2, node_name: String) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = node_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_place(scroll, rect)
	return scroll

func _rect(raw: Array) -> Rect2: return Rect2(raw[0], raw[1], raw[2], raw[3])

func _place(control: Control, rect: Rect2) -> void:
	canvas.add_child(control)
	control.position = rect.position - FRAME.position
	control.size = rect.size

func _label(text: String, rect: Rect2, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _kai)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("f8ecc8"))
	_place(label, rect)
	return label

func _button(text: String, rect: Rect2, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _hei)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color("e5dcc5"))
	button.add_theme_color_override("font_hover_color", Color("fffbea"))
	button.add_theme_color_override("font_pressed_color", Color("e5c985"))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_place(button, rect)
	return button

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _layout() -> void:
	if canvas == null: return
	canvas.size = FRAME.size
	canvas.scale = Vector2.ONE * _frame_scale()
	canvas.position = ((size - FRAME.size * canvas.scale) * 0.5).round()

func _gui_input(event: InputEvent) -> void:
	if not busy and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and not contains_frame_point(event.position): cancelled.emit()
	accept_event()
