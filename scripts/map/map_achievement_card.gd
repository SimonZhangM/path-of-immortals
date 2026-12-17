extends Control
## One current tier; ready claims rewards, completed explicitly advances the series.
signal claim_requested(tier_id: String)
signal advance_requested(tier_id: String)
const Progress = preload("res://scripts/ui/cultivation_progress_bar.gd")
var tier: Dictionary
var ready_group: Control
var ready_button: TextureButton
var completed_image: TextureRect
var completed_button: Button
var can_advance := false
var progress_bar: Control
var reward_box: PanelContainer
var reward_label: Label
var level_icons: Array[TextureRect] = []
var animating := false
var _tween: Tween
var _font: Font

func setup(row: Dictionary, item: Dictionary, layout: Dictionary, background: Texture2D, font: Font, skin_index := 0) -> void:
	tier = item.duplicate(true)
	_font = font
	mouse_filter = MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(470, layout.card_height)
	size = custom_minimum_size
	var atlas := AtlasTexture.new()
	atlas.atlas = background
	var r: Array = layout.card_sources[skin_index % layout.card_sources.size()]
	atlas.region = Rect2(r[0], r[1], r[2], r[3])
	# Draw each authored card intact, including its icon frame and mountain detail.
	var frame := _image(self, atlas, Rect2(Vector2.ZERO, size))
	frame.name = "AuthoredCardBackground"
	# The authored frame stays intact; centered transparent art fills its interior.
	var icon_slot := Control.new()
	icon_slot.name = "AchievementIconSlot"
	icon_slot.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(icon_slot)
	icon_slot.position = Vector2(16, 15)
	icon_slot.size = Vector2(67, 67)
	icon_slot.clip_contents = true
	var icon_path: String = layout.get("series_icons", {}).get(row.id, "")
	if not icon_path.is_empty():
		var icon_size := Vector2.ONE * float(layout.get("series_icon_size", 67))
		var series_icon := _image(icon_slot, load(icon_path), Rect2((icon_slot.size - icon_size) * 0.5, icon_size))
		series_icon.name = "SeriesIcon"
		series_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var title_text := str(item.title).split("·")[0]
	var title := _label(self, title_text, Rect2(98, 5, 225, 27), 23)
	title.name = "AchievementName"
	var title_font := FontVariation.new()
	title_font.base_font = font
	title_font.variation_embolden = 0.2
	title.add_theme_font_override("font", title_font)
	title.add_theme_color_override("font_color", Color("edd591"))
	var badge_count: int = int(item.tier_number) if int(item.tier_count) > 1 else 0
	var name_width := 225.0 - badge_count * 14.0
	_fit(title, name_width, 23)
	var start := 98.0 + font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x + 5
	for i in badge_count:
		var icon := _image(self, load(layout.level_icon), Rect2(start + i * 14, 11, 12, 16))
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		level_icons.append(icon)
	var condition := _label(self, item.condition, Rect2(98, 36, 355, 24), 20)
	condition.name = "AchievementCondition"
	_fit(condition, 355, 20)
	reward_box = PanelContainer.new()
	reward_box.name = "RewardBox"
	reward_box.mouse_filter = MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.12, 0.06, 0.55)
	style.border_color = Color("6d5a30")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 6
	style.content_margin_right = 7
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	reward_box.add_theme_stylebox_override("panel", style)
	add_child(reward_box)
	reward_box.position = Vector2(98, 65)
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 4)
	reward_box.add_child(line)
	var gift := TextureRect.new()
	gift.texture = load(layout.gift_icon)
	gift.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gift.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gift.custom_minimum_size = Vector2(20, 20)
	gift.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_child(gift)
	var reward_caption := _label(line, "成就奖励：" if item.available else "开放后奖励：", Rect2(), 18)
	reward_label = _label(line, reward_text(item.reward), Rect2(), 18)
	var reward_size := 18
	while reward_size > 13 and font.get_string_size(reward_caption.text + reward_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, reward_size).x > 319:
		reward_size -= 1
	for label: Label in [reward_caption, reward_label]:
		label.add_theme_font_size_override("font_size", reward_size)
	reward_caption.add_theme_color_override("font_color", Color("ddc999"))
	reward_label.add_theme_color_override("font_color", Color("e9ce45"))
	ready_group = Control.new()
	ready_group.name = "ProgressAndReady"
	ready_group.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(ready_group)
	ready_group.position = Vector2(335, 31)
	ready_group.size = Vector2(119, 36)
	ready_button = TextureButton.new()
	ready_button.name = "ReadyButton"
	ready_button.texture_normal = load(layout.ready_image)
	ready_button.ignore_texture_size = true
	ready_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	ready_button.focus_mode = FOCUS_NONE
	ready_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	ready_group.add_child(ready_button)
	ready_button.position = Vector2(0, -5)
	ready_button.size = Vector2(119, 29)
	ready_button.visible = item.get("ready", false)
	ready_button.disabled = not item.available
	ready_button.pressed.connect(func(): claim_requested.emit(str(tier.id)))
	var numbers := _label(ready_group, number(item.display_progress) + " / " + number(item.display_target), Rect2(0, 0, 119, 23), 18)
	numbers.name = "ProgressNumbers"
	numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numbers.visible = not item.get("ready", false)
	# Binary story/realm milestones have a condition, but no artificial counter bar.
	var has_progress: bool = row.metric not in ["realm", "river", "prologue", "trial", "quick_ape"]
	progress_bar = Progress.new()
	progress_bar.name = "AchievementProgress"
	ready_group.add_child(progress_bar)
	progress_bar.position = Vector2(0, 26)
	progress_bar.size = Vector2(119, 10)
	progress_bar.start_color = Color("b67c28")
	progress_bar.end_color = Color("ffe095")
	progress_bar.ratio = float(item.progress) / maxf(1, float(item.target))
	progress_bar.visible = has_progress
	if not has_progress:
		ready_button.position.y = 1
		ready_button.size.y = 34
	numbers.visible = numbers.visible and has_progress
	completed_image = _image(self, load(layout.completed_image), Rect2(335, 32, 119, 34))
	completed_image.name = "CompletedBadge"
	completed_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	completed_button = Button.new()
	completed_button.name = "AdvanceTierButton"
	completed_button.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	completed_button.focus_mode = FOCUS_NONE
	completed_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		completed_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	completed_image.add_child(completed_button)
	completed_button.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	completed_button.disabled = true
	completed_button.pressed.connect(func():
		if can_advance and tier.completed and not animating: advance_requested.emit(str(tier.id)))
	completed_image.visible = item.completed
	ready_group.visible = not item.completed
	if not item.available and not item.completed:
		ready_group.hide()
		var future := _label(self, "后续开放", Rect2(335, 36.5, 119, 25), 18)
		future.name = "FutureAvailability"
		future.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		future.add_theme_color_override("font_color", Color("c5c1b8"))

func set_can_advance(value: bool) -> void:
	can_advance = value
	completed_button.disabled = not value or not tier.completed or animating
	completed_button.mouse_filter = MOUSE_FILTER_STOP if value else MOUSE_FILTER_IGNORE

func finish_claim() -> void:
	if animating or tier.completed: return
	tier.completed = true
	tier.ready = false
	animating = true
	ready_button.disabled = true
	completed_image.modulate.a = 0
	completed_image.show()
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_property(ready_group, "modulate:a", 0.0, 0.25)
	_tween.tween_callback(ready_group.hide)
	_tween.tween_property(completed_image, "modulate:a", 1.0, 0.3)
	_tween.tween_callback(func():
		animating = false
		set_can_advance(can_advance))

func _label(parent: Node, text: String, rect: Rect2, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("f8ecc8"))
	parent.add_child(label)
	label.position = rect.position
	label.size = rect.size
	return label

func _fit(label: Label, width: float, preferred: int) -> void:
	var pixels := preferred
	while pixels > 13 and _font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > width:
		pixels -= 1
	label.add_theme_font_size_override("font_size", pixels)
	label.size.x = _font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x

func _image(parent: Node, texture: Texture2D, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(image)
	image.position = rect.position
	image.size = rect.size
	return image

static func number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else ("%.1f" % value)

static func reward_text(reward: Dictionary) -> String:
	var names := {"hp_flat":"气血上限", "stamina_flat":"体力上限", "spirit_flat":"灵力上限", "resource_bp":"三项上限", "cultivation_bp":"修为获取", "experience_bp":"历练获取", "damage_bp":"所有攻击伤害", "crit_bp":"武器暴击率", "evasion_bp":"闪避率", "alchemy_bp":"额外出丹概率", "hp_regen_bp":"地图气血恢复", "stamina_regen_bp":"地图体力恢复", "spirit_regen_bp":"地图灵力恢复"}
	var parts := PackedStringArray()
	var flat_keys := ["hp_flat", "stamina_flat", "spirit_flat"]
	var combined: bool = float(reward.get("hp_flat",0))>0 and reward.get("hp_flat")==reward.get("stamina_flat") and reward.get("hp_flat")==reward.get("spirit_flat")
	if combined: parts.append("三项上限+"+number(float(reward.hp_flat)))
	for key: String in reward:
		if combined and key in flat_keys: continue
		var value := float(reward[key]) / (100.0 if key.ends_with("_bp") else 1.0)
		parts.append(str(names[key]) + "+" + number(value) + ("%/秒" if key.ends_with("regen_bp") else "%" if key.ends_with("_bp") else ""))
	return "；".join(parts)
