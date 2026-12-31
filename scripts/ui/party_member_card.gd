class_name PartyMemberCard
extends Control

signal clicked(index: int)
signal portrait_layout_changed

const BAR_WIDTH := 200.0
const PLAYER_FRAMES = preload("res://scripts/presentation/player_portrait_frames.gd")
const ENEMY_FRAMES = preload("res://scripts/presentation/enemy_portrait_frames.gd")
const TEXTURE_METRICS = preload("res://scripts/map/map_texture_metrics.gd")
const ArmorIndicator := preload("res://scripts/ui/armor_type_indicator.gd")
const ElementIndicator := preload("res://scripts/ui/enemy_element_indicator.gd")
const BASE_SIZE := Vector2(410, 236)
const ENEMY_PORTRAIT_CANVAS_SIZE := 272.0
const PLAYER_BASELINE_SCALE := 1.1
const BATTLE_PORTRAIT_SCALE := 0.90
const COMPACT_SCALE := 0.66
const RESOURCE_OFFSET := Vector2(10.25, -3.75)
const RESOURCE_ICON_SIDE := 32.0
const RESOURCE_BAR_HEIGHT := 26.0
const RESOURCE_BAR_START := 17.0
# The three 376×376 resource icons share the same circular frame template.
const RESOURCE_ICON_REGION := Rect2(35, 32, 306, 306)
const DEFEATED_TINT := Color(0.45, 0.45, 0.45)
var member_index: int = -1
var enemy_side := false
var stat_bars: Dictionary = {}
var stat_values: Dictionary = {}
var stat_icons: Dictionary = {}
var resources: VBoxContainer
var defense_resources: VBoxContainer
var armor_status: DefenseResourceRow
var armor_badge: ArmorIndicator
var element_badge: ElementIndicator
var barrier_status: DefenseResourceRow
var _title: Label
var portrait: TextureRect
var portrait_frame: TextureRect
var _portrait_slot: Control
var _portrait_window := Rect2(0, 0, 1, 1)
var _content: HBoxContainer
var _last_values: Array = []
var _last_cultivation_id: String = "uninitialized"
var _last_portrait_gender := ""
var _frame_override: Dictionary = {}
var _separate_enemy_frame := false
var _is_companion := false
const Nameplate := preload("res://scripts/ui/battle_nameplate.gd")
var nameplate: Nameplate
var name_label: Label
var hit_effects: Array[HitFeedback] = []
var battle: BattleSimulation
var _number_layout := HitFeedback.NumberLayout.new()
var _portrait_recoil: HitFeedback.Recoil
var portrait_vertical_offset := 0.0

func configure(index: int, member: RefCounted, frame_override: Dictionary = {}) -> void:
	_is_companion = member is CompanionState
	_frame_override = frame_override.duplicate(true)
	_separate_enemy_frame = member.definition.has("portrait_frame") and not _frame_override.get("player_level_frame", false)
	member_index = index
	name = "PartyMember%d" % (index + 1)
	custom_minimum_size = BASE_SIZE
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_STOP
	_content = HBoxContainer.new()
	_content.custom_minimum_size = BASE_SIZE
	_content.size = BASE_SIZE
	_content.add_theme_constant_override("separation", 8)
	add_child(_content)
	portrait = TextureRect.new()
	portrait.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# refresh() selects the player's battle portrait on creation and on identity changes.
	if not _frame_override.get("player_level_frame", false):
		portrait.texture = load(member.definition["portrait"])
		if member.definition.has("portrait_region"):
			var region: Array = member.definition.portrait_region
			var cropped := AtlasTexture.new()
			cropped.atlas = portrait.texture
			cropped.region = Rect2(region[0], region[1], region[2], region[3])
			portrait.texture = cropped
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var cultivation := _resolved_frame_style(member)
	if member.definition.get("portrait_includes_frame", false) or _separate_enemy_frame: cultivation = {}
	if not cultivation.is_empty():
		_portrait_slot = Control.new()
		_portrait_slot.custom_minimum_size = Vector2(236, 236)
		_portrait_slot.clip_contents = is_zero_approx(portrait_vertical_offset) and not _frame_override.get("player_level_frame", false)
		_content.add_child(_portrait_slot)
		_portrait_slot.add_child(portrait)
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var mask := ShaderMaterial.new()
		mask.shader = preload("res://scripts/ui/portrait_mask.gdshader")
		portrait.material = mask
		portrait_frame = TextureRect.new()
		portrait_frame.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		portrait_frame.texture = _frame_texture(cultivation)
		portrait_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait_frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_portrait_slot.add_child(portrait_frame)
		var window: Array = cultivation["portrait_window"]
		_portrait_window = Rect2(window[0], window[1], window[2], window[3])
		_portrait_slot.resized.connect(_layout_portrait)
		_layout_portrait.call_deferred()
	else:
		var image_slot := Control.new()
		image_slot.custom_minimum_size = Vector2(236, 236)
		_content.add_child(image_slot)
		image_slot.add_child(portrait)
		# Separate frames and their element markers scale as a unit during alignment.
		portrait.size = Vector2.ONE * ENEMY_PORTRAIT_CANVAS_SIZE
		if not _separate_enemy_frame and not _is_companion:
			portrait.size *= BATTLE_PORTRAIT_SCALE
		portrait.position = (image_slot.custom_minimum_size - portrait.size) * 0.5 + Vector2(0, portrait_vertical_offset)
	if _separate_enemy_frame:
		portrait_frame = ENEMY_FRAMES.create_overlay(portrait)
		ENEMY_FRAMES.show_attribute(portrait_frame, member.definition)
	# Fixed resource origin: extra armor/status lines never recenter the bars
	# or enlarge the portrait's HBox minimum height.
	var details := Control.new()
	details.custom_minimum_size.x = 154
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(details)
	if enemy_side: _content.move_child(details, 0)
	var title := Label.new()
	_title = title
	title.text = str(member.definition["name"])
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_size_override("font_size", 19)
	details.add_child(title)
	title.hide()
	nameplate = Nameplate.new()
	add_child(nameplate)
	name_label = nameplate.caption
	_layout_nameplate.call_deferred()
	if _is_companion:
		details.hide()
		custom_minimum_size = Vector2.ONE * (BASE_SIZE.y * 2.0 / 3.0)
		_content.custom_minimum_size = Vector2(236, 236)
		_content.size = Vector2(236, 236)
		_content.scale = Vector2.ONE * (2.0 / 3.0)
		_ignore_mouse(_content)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		refresh(member)
		return
	var offset_x := -RESOURCE_OFFSET.x if enemy_side else RESOURCE_OFFSET.x
	resources = VBoxContainer.new()
	resources.add_theme_constant_override("separation", 3)
	details.add_child(resources)
	resources.anchor_right = 1
	resources.offset_left = offset_x
	resources.offset_right = offset_x
	resources.offset_top = 67 + RESOURCE_OFFSET.y
	resources.offset_bottom = 67 + RESOURCE_OFFSET.y
	defense_resources = VBoxContainer.new()
	defense_resources.name = "DefenseResources"
	defense_resources.add_theme_constant_override("separation",3)
	defense_resources.anchor_right = 1
	defense_resources.offset_left = offset_x
	defense_resources.offset_right = offset_x
	details.add_child(defense_resources)
	defense_resources.minimum_size_changed.connect(_layout_defense_rows)
	var keys := ["hp", "stamina", "spirit"]
	var icons := ["res://assets/UI-player-zhuangtai-qx.webp", "res://assets/UI-player-zhuangtai-tl.webp", "res://assets/UI-player-zhuangtai-ll.webp"]
	var colors := [Color("af3549"), Color("8cd259"), Color("5598eb")]
	for stat_index in keys.size():
		var key: String = keys[stat_index]
		var row := Control.new()
		row.custom_minimum_size = Vector2(154, RESOURCE_ICON_SIDE)
		resources.add_child(row)
		var bar := ResourceBar.new()
		bar.fill_from_right = enemy_side
		bar.anchor_right = 1
		if enemy_side: bar.offset_right = -RESOURCE_BAR_START
		else: bar.offset_left = RESOURCE_BAR_START
		bar.offset_top = (RESOURCE_ICON_SIDE - RESOURCE_BAR_HEIGHT) * 0.5
		bar.offset_bottom = bar.offset_top + RESOURCE_BAR_HEIGHT
		bar.tint = colors[stat_index]
		row.add_child(bar)
		var icon := TextureRect.new()
		var source: Texture2D = load(icons[stat_index])
		var trimmed := AtlasTexture.new()
		trimmed.atlas = source
		trimmed.region = RESOURCE_ICON_REGION
		icon.texture = trimmed
		icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2.ONE * RESOURCE_ICON_SIDE
		if enemy_side:
			icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			icon.offset_left = -RESOURCE_ICON_SIDE
			icon.offset_right = 0
		icon.z_index = 1
		row.add_child(icon)
		stat_icons[key] = icon
		var value := preload("res://scripts/ui/fixed_separator_value.gd").new()
		value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		value.separator_offset = _resource_overlap() * (-0.5 if enemy_side else 0.5)
		value.outlined = true
		value.add_theme_font_size_override("font_size", 16)
		value.add_theme_color_override("font_color", Color("fff9e9"))
		bar.add_child(value)
		stat_bars[key] = bar
		stat_values[key] = value
	barrier_status = DefenseResourceRow.new()
	defense_resources.add_child(barrier_status)
	barrier_status.configure("灵盾", "res://assets/UI-player-status-sheild.webp", HitFeedback.SHIELD_COLOR, enemy_side)
	armor_status = DefenseResourceRow.new()
	defense_resources.add_child(armor_status)
	armor_status.configure("护甲", "res://assets/UI-player-status-armor.webp", Color("c5ae78"), enemy_side)
	_ignore_mouse(_content)
	refresh(member)
	_layout_defense_rows.call_deferred()

static func _resource_overlap() -> float:
	# Both circles share a horizontal axis. Measure from the bar's hidden tip
	# to the intersection of its rounded rim and the circular resource icon.
	var icon_radius := RESOURCE_ICON_SIDE * 0.5
	var cap_radius := RESOURCE_BAR_HEIGHT * 0.5
	var distance := RESOURCE_BAR_START + cap_radius - icon_radius
	var chord_x := (icon_radius * icon_radius - cap_radius * cap_radius + distance * distance) / (2.0 * distance)
	return icon_radius + chord_x - RESOURCE_BAR_START

func _layout_defense_rows() -> void:
	# Stack upward from the fixed health row; hide/show never shifts health.
	defense_resources.offset_bottom = resources.position.y - 3
	defense_resources.offset_top = defense_resources.offset_bottom - defense_resources.get_combined_minimum_size().y

func add_portrait_badges(member: PartyMemberState, player_rank: int) -> void:
	armor_badge = ArmorIndicator.new(true, enemy_side)
	portrait.get_parent().add_child(armor_badge)
	if not enemy_side:
		portrait_layout_changed.connect(_position_armor_badge)
		_position_armor_badge()
	elif ElementIndicator.supports(member):
		# Only elemental markers get an interactive diamond. Race icons stay on the frame.
		if _separate_enemy_frame: ENEMY_FRAMES.show_attribute(portrait_frame, {})
		element_badge = ElementIndicator.new()
		portrait.get_parent().add_child(element_badge)
		element_badge.configure(member, player_rank, nameplate)

func _position_armor_badge() -> void:
	# Follow the corrected portrait rim, leaving space for the full pulse above the plaque.
	armor_badge.position = portrait.position + portrait.size * Vector2(0.88, 0.82) - armor_badge.size * 0.5

func _layout_portrait() -> void:
	if _frame_override.get("player_level_frame", false):
		# Keep the center established by the original bottom-anchored enlargement.
		var circle_size: float = ENEMY_PORTRAIT_CANVAS_SIZE * ENEMY_FRAMES.geometry.portrait_radius * 2.0 / ENEMY_FRAMES.geometry.portrait_canvas_size
		var base_scale := circle_size / PLAYER_FRAMES.PORTRAIT_SOURCE_SIZE
		var baseline_scale := base_scale * PLAYER_BASELINE_SCALE
		var center := _portrait_slot.size * 0.5 + Vector2(0, portrait_vertical_offset)
		center.y -= (PLAYER_FRAMES.SOURCE_SIZE.y - PLAYER_FRAMES.SOURCE_CENTER.y) * (baseline_scale - base_scale)
		var source_scale := baseline_scale * BATTLE_PORTRAIT_SCALE
		portrait.size = Vector2.ONE * PLAYER_FRAMES.PORTRAIT_SOURCE_SIZE * source_scale
		portrait.position = center - portrait.size * 0.5
		portrait_frame.set_anchors_preset(Control.PRESET_TOP_LEFT)
		portrait_frame.size = PLAYER_FRAMES.SOURCE_SIZE * source_scale
		portrait_frame.position = portrait.position + portrait.size * 0.5 - PLAYER_FRAMES.SOURCE_CENTER * source_scale
		portrait.material.set_shader_parameter("portrait_size", portrait.size)
		_layout_nameplate()
		portrait_layout_changed.emit()
		return
	var source := portrait_frame.texture.get_size()
	var frame_size := source * minf(_portrait_slot.size.x / source.x, _portrait_slot.size.y / source.y)
	var origin := (_portrait_slot.size - frame_size) * 0.5
	portrait.position = origin + _portrait_window.position * frame_size
	portrait.position.y += portrait_vertical_offset
	portrait_frame.offset_top = portrait_vertical_offset
	portrait_frame.offset_bottom = portrait_vertical_offset
	portrait.size = _portrait_window.size * frame_size
	portrait.material.set_shader_parameter("portrait_size", portrait.size)
	_layout_nameplate()
	portrait_layout_changed.emit()

func visible_frame_rect(reference_texture: Texture2D = null) -> Rect2:
	if portrait_frame == null or portrait_frame.texture == null:
		return Rect2()
	var texture := portrait_frame.texture if reference_texture == null else reference_texture
	var source := texture.get_size()
	var factor := minf(portrait_frame.size.x / source.x, portrait_frame.size.y / source.y)
	var bounds := TEXTURE_METRICS.solid_rect(texture)
	var origin := (portrait_frame.size - source * factor) * 0.5
	return portrait_frame.get_global_transform() * Rect2(origin + bounds.position * factor, bounds.size * factor)

func portrait_alignment_rect() -> Rect2:
	# All player frames share one authored canvas. Keep the approved mortal
	# frame baseline; higher-realm ornaments must not enlarge the enemy.
	return visible_frame_rect(load(PLAYER_FRAMES.path_for("base.cultivation.mortal")))

func align_portrait_frame_to(reference: PartyMemberCard) -> void:
	_align_enemy_art(reference)
	if armor_badge != null and reference.armor_badge != null:
		# Mirror the badge center, independent of each portrait's transparent padding.
		var point := reference.armor_badge.get_global_rect().get_center()
		var offset_x := point.x - reference.portrait.get_global_rect().get_center().x
		point.x = portrait.get_global_rect().get_center().x - offset_x
		armor_badge.global_position = point - armor_badge.get_global_rect().size * 0.5
		if element_badge != null:
			point.x = portrait.get_global_rect().get_center().x + offset_x
			element_badge.global_position = point - element_badge.get_global_rect().size * 0.5

func _align_enemy_art(reference: PartyMemberCard) -> void:
	# Transform only the enemy artwork. Its child frame follows; sibling bars
	# and the independently positioned nameplate retain their existing layout.
	if not _separate_enemy_frame:
		return
	var target := reference.portrait_alignment_rect()
	var current := visible_frame_rect()
	if target.size.y <= 0 or current.size.y <= 0:
		return
	var horizontal_center := portrait.get_global_rect().get_center().x
	var ratio := target.size.y / current.size.y
	if not is_equal_approx(ratio, 1.0):
		portrait.scale *= ratio
	current = visible_frame_rect()
	# Uneven ornaments offset each visible frame from its portrait center.
	# Recover the original center separation before the shared 90% scaling.
	var center := portrait.get_global_rect().get_center()
	var reference_y := reference.portrait.get_global_rect().get_center().y
	var offset := (target.get_center().y - reference_y) - (current.get_center().y - center.y)
	var delta := Vector2(horizontal_center, reference_y + offset / BATTLE_PORTRAIT_SCALE) - center
	if not delta.is_zero_approx():
		portrait.global_position += delta

func _resolved_frame_style(member: RefCounted) -> Dictionary:
	if _frame_override.is_empty():
		return {} if member.cultivation.is_empty() else PLAYER_FRAMES.style_for(member.cultivation_rank_id)
	return PLAYER_FRAMES.style_for(member.cultivation_rank_id) if _frame_override.get("player_level_frame", false) else _frame_override

func _frame_texture(style: Dictionary) -> Texture2D:
	var source: Texture2D = load(style.portrait_frame)
	if not style.has("portrait_frame_region"):
		return source
	var region: Array = style.portrait_frame_region
	var atlas := AtlasTexture.new()
	atlas.atlas = source
	atlas.region = Rect2(region[0], region[1], region[2], region[3])
	return atlas

func _layout_nameplate() -> void:
	if nameplate != null:
		var display_scale := _content.scale.x
		var width := Nameplate.FACE.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		nameplate.size = Vector2(maxf(144, width + 24), 32)
		nameplate.position = Vector2(portrait.position.x + portrait.size.x * 0.5, portrait.position.y + portrait.size.y - 7) * display_scale - Vector2(nameplate.size.x * 0.5, 0)
		if enemy_side:
			nameplate.position.x = (_content.size.x - BASE_SIZE.y * 0.5) * display_scale - nameplate.size.x * 0.5
		elif _frame_override.get("player_level_frame", false):
			nameplate.position.x += 2.25 * display_scale # 3 px at native 2560×1440.
		if _is_companion:
			nameplate.position.y = (portrait.position.y + portrait.size.y) * display_scale - nameplate.size.y
		elif _frame_override.is_empty() or _frame_override.get("player_level_frame", false):
			nameplate.position.y = 208 + portrait_vertical_offset * display_scale
		nameplate.center_text()

func _nameplate_art_rect() -> Rect2:
	return Rect2(Vector2.ZERO, nameplate.size)

func nameplate_bottom_center() -> Vector2:
	var art := _nameplate_art_rect()
	return nameplate.get_global_transform_with_canvas() * Vector2(art.get_center().x, art.end.y)

func nameplate_top_center() -> Vector2:
	var art := _nameplate_art_rect()
	return nameplate.get_global_transform_with_canvas() * Vector2(art.get_center().x, art.position.y)

func _draw() -> void:
	if resources != null:
		# Fade the strip toward the arena without mirroring the card's artwork.
		var strip := Rect2(Vector2(110, 64) + RESOURCE_OFFSET, Vector2(_content.size.x - 102, 108))
		if enemy_side:
			strip.position.x = _content.size.x - strip.end.x
			strip.size.x *= -1
		draw_texture_rect(preload("res://scripts/ui/resource_strip.tres"), strip, false)

func set_primary(primary: bool) -> void:
	var display_scale := 1.0 if primary else COMPACT_SCALE
	var content_size := BASE_SIZE if primary else Vector2(424, BASE_SIZE.y)
	custom_minimum_size = content_size * display_scale
	_content.custom_minimum_size = content_size
	_content.size = content_size
	_content.set_deferred("size", content_size)
	_content.scale = Vector2.ONE * display_scale
	size_flags_horizontal = Control.SIZE_SHRINK_END if primary else Control.SIZE_SHRINK_BEGIN
	_title.add_theme_color_override("font_color", Color("f4d48e") if primary else Color("ece4cd"))

func refresh(member: RefCounted) -> void:
	var caption := "队友 · %s" % member.definition["name"] if member is CompanionState else str(member.definition["name"])
	if member is not CompanionState and not member.cultivation.is_empty() and not member.definition.get("portrait_includes_frame", false) and not _separate_enemy_frame and not _frame_override.get("player_level_frame", false):
		caption += " · %s" % member.cultivation["name"]
	if caption != name_label.text:
		name_label.text = caption
		_layout_nameplate()
	var gender: String = member.definition.get("gender", "male")
	if _frame_override.get("player_level_frame", false) and (member.cultivation_rank_id != _last_cultivation_id or gender != _last_portrait_gender):
		portrait.texture = PLAYER_FRAMES.battle_portrait_for(member.cultivation_rank_id, gender)
		_last_portrait_gender = gender
	if member.cultivation_rank_id != _last_cultivation_id:
		_last_cultivation_id = member.cultivation_rank_id
		if _separate_enemy_frame:
			ENEMY_FRAMES.show_rim(portrait_frame, member.definition, member.cultivation_rank_id, enemy_side)
		var cultivation: Dictionary = member.cultivation
		_title.text = str(member.definition["name"])
		if not cultivation.is_empty():
			_title.text += "（%s）" % cultivation["name"]
			if portrait_frame != null and not _separate_enemy_frame:
				var frame_style := _resolved_frame_style(member)
				portrait_frame.texture = _frame_texture(frame_style)
				var window: Array = frame_style["portrait_window"]
				_portrait_window = Rect2(window[0], window[1], window[2], window[3])
				_layout_portrait()
	if member is CompanionState:
		return
	barrier_status.refresh(member.barrier, T01CombatRules.barrier_capacity(member), member.has_defense_item("barrier"))
	armor_status.refresh(member.armor, member.maximum("armor"), member.has_defense_item("armor"))
	var values := [member.hp, member.stamina, member.spirit, member.maximum("hp")]
	if values == _last_values:
		return
	_last_values = values
	portrait.modulate = DEFEATED_TINT if member.hp <= 0 else Color.WHITE
	var keys := ["hp", "stamina", "spirit"]
	for index in keys.size():
		var key: String = keys[index]
		var maximum: int = member.maximum(key)
		stat_bars[key].max_value = maxi(maximum, 1)
		stat_bars[key].step = 0.0
		stat_bars[key].value = values[index]
		var current := str(ceili(member.hp)) if key == "hp" else EffectSystem.number_text(values[index])
		stat_values[key].text = "%s / %d" % [current, maximum]

func set_replay_defeated(defeated: bool) -> void:
	var tint := DEFEATED_TINT if defeated else Color.WHITE
	resources.modulate = tint
	defense_resources.modulate = tint
	if armor_badge != null and not armor_badge.is_pulsing():
		armor_badge.modulate = tint
	if element_badge != null: element_badge.modulate = tint

func fit_primary_width(width: float) -> void:
	custom_minimum_size.x = width
	_content.custom_minimum_size.x = width
	_content.set_deferred("size", Vector2(width, BASE_SIZE.y))

func show_hit(amount: float, armor_loss: float = 0.0, shield_loss: float = 0.0, with_slash := true, side_numbers := false, impact_kind := "", direction := Vector2.ZERO, element := "", critical := false) -> HitFeedback:
	var effect := _add_hit_feedback()
	var prefer_left := (impact_kind == "穿刺" and direction.x > 0) or (impact_kind in ["斩击", "钝击"] and direction.x < 0)
	var slot := _hit_slot(effect, side_numbers, prefer_left)
	effect.configure(amount, slot, armor_loss, shield_loss, with_slash, null, critical)
	if not impact_kind.is_empty():
		effect.show_impact(impact_kind, direction)
	if not element.is_empty():
		effect.show_element(element, impact_kind, direction)
	return effect

func react_to_hit(effect: HitFeedback, kind: String, direction: Vector2, critical: bool) -> void:
	if not _separate_enemy_frame and not _frame_override.get("player_level_frame", false): return
	if _portrait_recoil == null:
		_portrait_recoil = HitFeedback.Recoil.new(portrait, _separate_enemy_frame)
	effect.bind_recoil(_portrait_recoil, kind, direction, critical)

func place_loss(effect: HitFeedback) -> void:
	var to_local_space := effect.get_global_transform().affine_inverse()
	var blocked: Array[Rect2] = []
	# The status grid is inside resources. Reserve its whole column, including
	# the next row when a status is added by this same event batch.
	for region: Control in [name_label, resources, defense_resources, armor_badge, element_badge]:
		if region == null or not region.visible: continue
		var rect := to_local_space * region.get_global_transform() * Rect2(Vector2.ZERO, region.size)
		if region == resources: rect.size.y = maxf(rect.size.y, effect.size.y)
		blocked.append(rect)
	effect.place_loss(_number_layout, hit_effects, blocked)

func show_status_loss(icon: Texture2D, hp: float, armor := 0.0, shield := 0.0) -> void:
	if hp <= 0 and armor <= 0 and shield <= 0: return
	var effect := _add_hit_feedback()
	effect.configure(hp, _hit_slot(effect), armor, shield, false, icon)
	place_loss(effect)

func show_drain(resource: String, amount: float, icon: Texture2D = null, on_arc := false) -> void:
	if amount <= 0 or resource not in ["stamina", "spirit"] or not stat_bars.has(resource):
		return
	var effect := _add_hit_feedback()
	effect.configure_drain(resource, amount, stat_bars[resource].tint, _hit_slot(effect), icon)
	if on_arc or icon != null: place_loss(effect)

func show_miss(side_numbers := false, talisman_blocked := false) -> void:
	var effect := _add_hit_feedback()
	effect.configure_miss(_hit_slot(effect, side_numbers), talisman_blocked)

func _hit_slot(effect: HitFeedback, side_numbers := false, prefer_left := false) -> int:
	# Keep the contact point clear for small bursts. Never reuse an occupied
	# column when another hit, miss or resource loss follows in the same batch.
	var occupied := {}
	for other in hit_effects:
		if other != effect: occupied[other.slot_index] = true
	# A simultaneous resource loss can take the opposite side of a side hit.
	if prefer_left and not occupied.has(1): return 1
	if side_numbers or ((occupied.has(2) or occupied.has(1)) and not occupied.has(0)):
		if not occupied.has(2): return 2
		if not occupied.has(1): return 1
	var slot := 0
	while occupied.has(slot): slot += 1
	return slot

func _add_hit_feedback() -> HitFeedback:
	hit_effects = hit_effects.filter(func(effect): return is_instance_valid(effect) and not effect.is_queued_for_deletion())
	var effect := HitFeedback.new()
	effect.battle = battle
	# Keep feedback independent of portrait clipping and the death tint.
	add_child(effect)
	effect.position = get_global_transform().affine_inverse() * portrait.global_position
	effect.scale = portrait.get_global_transform().get_scale() / get_global_transform().get_scale()
	effect.size = portrait.size
	hit_effects.append(effect)
	return effect

func _ignore_mouse(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		clicked.emit(member_index)
		accept_event()
