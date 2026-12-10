class_name HitFeedback
extends Control

const HP_COLOR := Color("ff654d")
const ARMOR_COLOR := Color.WHITE
const SHIELD_COLOR := Color("aebbbd")
const DURATION := 0.8
const SLASH_DURATION := 0.22
var elapsed: float = 0.0
var damage_label: Label
var damage_labels: Dictionary = {}
var _numbers: VBoxContainer
var _start: Vector2
var show_slash := true

func configure(amount: float, slot: int = 0, armor_loss: float = 0.0, shield_loss: float = 0.0, with_slash := true) -> void:
	show_slash = with_slash
	_create_labels()
	# One impact animation per settled hit; show only the pools actually depleted.
	if shield_loss > 0: _add_number("shield", shield_loss, SHIELD_COLOR)
	if armor_loss > 0: _add_number("armor", armor_loss, ARMOR_COLOR)
	if amount > 0 or damage_labels.is_empty():
		damage_label = _add_number("hp", amount, HP_COLOR)
	_position_labels(slot)

func configure_miss(slot: int) -> void:
	show_slash = false
	_create_labels()
	_add_label("miss", Color.WHITE)
	_position_labels(slot)

func _create_labels() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10
	_numbers = VBoxContainer.new()
	_numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_numbers.add_theme_constant_override("separation", 2)
	add_child(_numbers)

func _position_labels(slot: int) -> void:
	_numbers.size = _numbers.get_combined_minimum_size()
	var column: int = [0, -1, 1][slot % 3]
	var spacing := maxf(96, _numbers.size.x + 12)
	# Reserve a full three-line height for concurrent mixed/single-pool hits.
	var row_height := maxf(152, _numbers.size.y + 8)
	_start = size * Vector2(0.5, 0.44) - _numbers.size * 0.5 + Vector2(column * spacing, -(slot / 3) * row_height)
	_numbers.position = _start
	queue_redraw()

func _add_number(resource: String, amount: float, color: Color) -> Label:
	var value := str(ceili(amount)) if resource == "hp" else EffectSystem.number_text(amount)
	var label := _add_label("-" + value, color)
	damage_labels[resource] = label
	return label

func _add_label(caption: String, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 32)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("21151b"))
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_shadow_color", Color("000000", 0.8))
	label.add_theme_constant_override("shadow_offset_y", 2)
	_numbers.add_child(label)
	return label

func _process(delta: float) -> void:
	elapsed += delta
	var progress := clampf(elapsed / DURATION, 0, 1)
	_numbers.position = _start + Vector2(0, 45 * progress)
	_numbers.modulate.a = 1.0 - progress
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
