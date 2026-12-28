class_name HitFeedback
extends Control

const HP_COLOR := Color("ff3939")
const MISS_FONT_SIZE := 32
const LOSS_FONT_SIZE := 30
const CRITICAL_FONT_SIZE := int(LOSS_FONT_SIZE * 1.5)
const CRITICAL_MARK_FONT_SIZE := 60
const STATUS_ICON_SCALE := 1.10 * 1.10
const ARMOR_COLOR := Color.WHITE
const SHIELD_COLOR := Color("aebbbd")
const DURATION := 0.8
const SLASH_DURATION := 0.22
const PIERCE_SHEET := preload("res://assets/battle-vfx-pierce-impact.png")
const SLASH_SHEET := preload("res://assets/battle-vfx-slash-impact.png")
const MOON_SLASH := "base.trait.ali.moon_slash"
const MOON_SLASH_SHEET := preload("res://assets/battle-vfx-ali-moon-slash-impact.png")
const BLUNT_SHEET := preload("res://assets/battle-vfx-blunt-impact.png")
const MAGIC_SHEET := preload("res://assets/battle-vfx-magic-impact.png")
# Each sheet uses seven cels and an empty eighth cell.
const IMPACT_SHEETS := {
	"穿刺": PIERCE_SHEET, "斩击": SLASH_SHEET, "钝击": BLUNT_SHEET, "法术型": MAGIC_SHEET,
	MOON_SLASH: MOON_SLASH_SHEET,
}
const ElementImpact := preload("res://scripts/ui/element_impact.gd")
const NumberLayout := preload("res://scripts/ui/damage_number_layout.gd")
const TAIL_START := 0.08
const BifengMoons := preload("res://scripts/ui/bifeng_moons.gd")
var element_impact: ElementImpact
var secondary_impact: ElementImpact
var impact_sprite: Sprite2D
var elapsed: float = 0.0
var damage_label: Label
var status_icon: Texture2D
var damage_labels: Dictionary = {}
var _numbers: VBoxContainer
var _has_guard_moons := false
var _start: Vector2
var show_slash := true
var slot_index: int
var _chase_sim: BattleSimulation
var _chase_start: int

func bind_chase(sim: BattleSimulation, at: int) -> void:
	_chase_sim = sim
	_chase_start = at

func configure(amount: float, slot: int = 0, armor_loss: float = 0.0, shield_loss: float = 0.0, with_slash := true, source_icon: Texture2D = null, critical := false) -> void:
	status_icon = source_icon
	show_slash = with_slash
	_create_labels()
	# One impact animation per settled hit; show only the pools actually depleted.
	if shield_loss > 0: _add_number("shield", shield_loss, SHIELD_COLOR, critical)
	if armor_loss > 0: _add_number("armor", armor_loss, ARMOR_COLOR, critical)
	if amount > 0 or damage_labels.is_empty():
		damage_label = _add_number("hp", amount, HP_COLOR, critical)
	_position_labels(slot)

func place_loss(layout: NumberLayout, others: Array[HitFeedback], blocked: Array[Rect2]) -> void:
	var occupied: Array[Rect2] = []
	for hit in others:
		if hit == self: continue
		occupied.append(hit.number_bounds())
		if impact_sprite != null and hit.impact_sprite != null and hit.elapsed >= TAIL_START:
			hit.impact_sprite.modulate.a = 0.0
		# Same portrait, same presentation frame, either arrival order.
		# A paired water/fire slash is a single authored effect.
		if hit.elapsed != 0.0 or secondary_impact != null or hit.secondary_impact != null: continue
		var other := hit.element_impact
		if element_impact == null or other == null or other.element != element_impact.element: continue
		if other.auxiliary != element_impact.auxiliary:
			(other if other.auxiliary else element_impact).hide()
	_start = layout.pick(size, _numbers.size, occupied, blocked)
	_numbers.position = _start

func number_bounds() -> Rect2:
	var bounds := Rect2(_numbers.position, _numbers.size)
	if _has_guard_moons:
		var padding := maxf(0, (BifengMoons.MIN_SPACING - bounds.size.x) * 0.5)
		bounds = bounds.grow_individual(padding, 0, padding, 0)
	return bounds

func show_impact(kind: String, direction: Vector2) -> void:
	show_slash = false
	impact_sprite = Sprite2D.new()
	impact_sprite.texture = IMPACT_SHEETS[kind]
	impact_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	impact_sprite.hframes = 4
	impact_sprite.vframes = 2
	impact_sprite.position = size * 0.5
	# Scale by painted length, not the transparent cell dimensions.
	match kind:
		"穿刺":
			impact_sprite.scale = Vector2.ONE * (size.x * 0.83 / 430.0)
			impact_sprite.rotation = direction.angle()
		"斩击":
			impact_sprite.scale = Vector2.ONE * (size.x * 0.88 / 454.0)
			impact_sprite.flip_h = direction.x < 0
			impact_sprite.rotation = deg_to_rad(13.0 if impact_sprite.flip_h else -13.0)
		MOON_SLASH:
			# All three crescents are already angled around the contact point.
			impact_sprite.scale = Vector2.ONE * (size.x * 0.88 * (2.0 / 3.0) / 421.0)
		"钝击":
			# Pin the bottom of the downstroke (192,304) to the portrait center.
			impact_sprite.offset = Vector2(0, -128)
			impact_sprite.scale = Vector2.ONE * (size.x * 0.47 / 364.0)
			impact_sprite.flip_h = direction.x < 0
		"法术型":
			# Centered, direction-independent flash at the approved portrait scale.
			impact_sprite.scale = Vector2.ONE * (size.x / 540.0)
	add_child(impact_sprite)
	move_child(impact_sprite, 0)

func show_element(element: String, kind: String, direction: Vector2) -> void:
	if not ElementImpact.supports(element) or element_impact != null: return
	element_impact = _add_element(element, kind, direction)

func show_water_fire_slash(direction: Vector2) -> void:
	if element_impact != null: return
	element_impact = _add_element("base.element.water", "斩击", direction)
	secondary_impact = _add_element("base.element.fire", "斩击", direction)
	element_impact.place_on_split_slash(direction, size.x)
	secondary_impact.place_on_split_slash(direction, size.x)

func _add_element(element: String, kind: String, direction: Vector2) -> ElementImpact:
	var layer := ElementImpact.new()
	layer.position = size * 0.5
	layer.setup(element, kind, direction, size.x)
	add_child(layer)
	move_child(layer, 0)
	return layer

func configure_drain(resource: String, amount: float, color: Color, slot: int, source_icon: Texture2D = null) -> void:
	status_icon = source_icon
	show_slash = false
	_create_labels()
	_add_number(resource, amount, color)
	_position_labels(slot)

func configure_miss(slot: int, talisman_blocked := false) -> void:
	show_slash = false
	_create_labels()
	var label := _add_label("miss", Color.WHITE, MISS_FONT_SIZE)
	_position_labels(slot, BifengMoons.MIN_SPACING if talisman_blocked else 96.0)
	if talisman_blocked:
		_has_guard_moons = true
		label.add_child(BifengMoons.new(_numbers.size))

func _create_labels() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10
	_numbers = VBoxContainer.new()
	_numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_numbers.add_theme_constant_override("separation", 2)
	add_child(_numbers)

func _position_labels(slot: int, min_spacing := 96.0) -> void:
	slot_index = slot
	_numbers.size = _numbers.get_combined_minimum_size()
	var column: int = [0, -1, 1][slot % 3]
	var spacing := maxf(min_spacing, _numbers.size.x + 12)
	# Reserve a full three-line height for concurrent mixed/single-pool hits.
	var row_height := maxf(152, _numbers.size.y + 8)
	_start = size * Vector2(0.5, 0.44) - _numbers.size * 0.5 + Vector2(column * spacing, -(slot / 3) * row_height)
	_numbers.position = _start
	queue_redraw()

func _number_row(gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", gap)
	_numbers.add_child(row)
	return row

func _add_number(resource: String, amount: float, color: Color, critical := false) -> Label:
	var value := str(ceili(amount)) if resource == "hp" else EffectSystem.number_text(amount)
	var label: Label
	if critical and status_icon == null:
		var row := _number_row(0)
		label = _add_label(value, color, CRITICAL_FONT_SIZE, row)
		var mark := CriticalMark.new(label)
		row.add_child(mark)
		row.move_child(mark, 0)
	elif status_icon == null:
		label = _add_label("-" + value, color, LOSS_FONT_SIZE)
	else:
		var row := _number_row(3)
		var minus := _add_label("-", color, LOSS_FONT_SIZE, row)
		var font := minus.get_theme_font("font")
		# Preserve the approved artwork size independently of the loss font.
		var reference_size := 32 if resource in ["armor", "shield"] else 35
		var ink := CooldownRing.ink_vertical_bounds(font, value, reference_size)
		var side := ceilf(ink.y - ink.x) * STATUS_ICON_SCALE
		var dash := CooldownRing.ink_vertical_bounds(font, "-", LOSS_FONT_SIZE)
		var digits := CooldownRing.ink_vertical_bounds(font, value, LOSS_FONT_SIZE)
		var ascent := font.get_ascent(LOSS_FONT_SIZE)
		var dash_center := ascent + (dash.x + dash.y) * .5
		var digit_center := ascent + (digits.x + digits.y) * .5
		var icon := TextureRect.new()
		icon.name = "StatusIcon"
		icon.texture = status_icon
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.custom_minimum_size = Vector2.ONE * side
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		label = _add_label(value, color, LOSS_FONT_SIZE, row)
		# Center the painted glyphs and the cropped texture on one horizontal axis.
		row.sort_children.connect(func():
			var mid := row.size.y * .5
			minus.position.y = mid - dash_center
			icon.position.y = mid - icon.size.y * .5
			label.position.y = mid - digit_center)
	damage_labels[resource] = label
	return label

class CriticalMark extends Control:
	var width: float
	var center_y: float

	func _init(digits: Label) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var font := digits.get_theme_font("font")
		var fs := digits.get_theme_font_size("font_size")
		# Keep the 60-size minus as the mark reference independently of the digits.
		width = font.get_string_size("-", HORIZONTAL_ALIGNMENT_LEFT, -1, CRITICAL_MARK_FONT_SIZE).x
		custom_minimum_size.x = width
		var ink := CooldownRing.ink_vertical_bounds(font, digits.text, fs)
		center_y = font.get_ascent(fs) + (ink.x + ink.y) * 0.5

	func _draw() -> void:
		# Bevel the tips so the outline stays inside the original minus slot.
		var shape := PackedVector2Array([
			Vector2(1.2, 17.3), Vector2(5.8, 13.4), Vector2(1, 9), Vector2(1.3, 8.2),
			Vector2(7.1, 9.3), Vector2(3.5, 1.8), Vector2(4.1, 1.2), Vector2(12.6, 6.5),
			Vector2(15.1, 1.3), Vector2(15.9, 1.5), Vector2(18, 17.6), Vector2(17.6, 18),
			Vector2(1.5, 18)])
		var origin := Vector2((size.x - width) * 0.5, center_y - width * 0.5)
		draw_set_transform(origin, 0.0, Vector2.ONE * (width / 19.0))
		draw_colored_polygon(shape, Color("ff492b"))
		shape.append(shape[0])
		draw_polyline(shape, Color("21151b"), 1.8, true)

func _add_label(caption: String, color: Color, font_size: int, row: HBoxContainer = null) -> Label:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("21151b"))
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_shadow_color", Color("000000", 0.8))
	label.add_theme_constant_override("shadow_offset_y", 2)
	if row != null: row.add_child(label)
	else: _numbers.add_child(label)
	return label

func _process(delta: float) -> void:
	elapsed += delta
	var progress := clampf(elapsed / DURATION, 0, 1)
	_numbers.position = _start + NumberLayout.FALL * progress
	_numbers.modulate.a = 1.0 - progress
	var action_age := elapsed
	if _chase_sim != null:
		# Match both contacts to simulation time. Floaters keep their normal lifetime.
		var age := _chase_sim.presentation_time_usec() - _chase_start
		if _chase_sim.state.is_finished():
			_chase_start -= roundi(delta * _chase_sim.clock.speed_multiplier * 1_000_000)
		action_age = maxf(0, age) * SLASH_DURATION / CultivationCombat.FOLLOWUP_STEP_USEC
	if element_impact != null: element_impact.sample(action_age)
	if secondary_impact != null: secondary_impact.sample(action_age)
	if impact_sprite != null:
		impact_sprite.visible = action_age < SLASH_DURATION
		if impact_sprite.visible:
			impact_sprite.frame = floori(action_age * 30.0)
	elif show_slash:
		queue_redraw()
	if elapsed >= DURATION:
		queue_free()

func _draw() -> void:
	if not show_slash or elapsed >= SLASH_DURATION:
		return
	var fade := 1.0 - elapsed / SLASH_DURATION
	var center := size * 0.5
	var extent := minf(size.x, size.y) * 0.34
	var direction := Vector2(0.76, -0.65)
	var normal := Vector2(0.65, 0.76)
	var points := PackedVector2Array([center - direction * extent, center + normal * 6, center + direction * extent, center - normal * 6])
	draw_colored_polygon(points, Color("f9cf8d", fade * 0.45))
	draw_line(center - direction * extent, center + direction * extent, Color("fff4d8", fade), 2.5, true)
	for index in 5:
		var angle := index * TAU / 5.0 + 0.25
		var ray := Vector2.from_angle(angle)
		draw_line(center + ray * 10, center + ray * (22 + elapsed * 80), Color("f1c37a", fade * 0.8), 1.5, true)
