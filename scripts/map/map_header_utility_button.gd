class_name MapHeaderUtilityButton
extends Button

enum Kind {
	SETTINGS,
	TASKS,
	LOCATE_PLAYER,
}

const BACKGROUND := Color("08141f")
const BORDER := Color("263b49")
const ICON := Color("d8e0e5")

var kind := Kind.SETTINGS

func configure(button_kind: Kind, hint: String) -> void:
	kind = button_kind
	tooltip_text = hint
	text = ""
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_stylebox_override("normal", _style(BACKGROUND, BORDER))
	add_theme_stylebox_override("hover", _style(BACKGROUND.lightened(0.08), BORDER.lightened(0.18)))
	add_theme_stylebox_override("pressed", _style(BACKGROUND.darkened(0.08), BORDER.lightened(0.08)))
	add_theme_stylebox_override("disabled", _style(BACKGROUND, BORDER))
	queue_redraw()

func _draw() -> void:
	match kind:
		Kind.SETTINGS: _draw_settings()
		Kind.TASKS: _draw_tasks()
		Kind.LOCATE_PLAYER: _draw_locator()

func _draw_locator() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.21
	draw_arc(center, radius, 0.0, TAU, 48, ICON, 1.8, true)
	draw_circle(center, radius * 0.36, ICON, true, -1.0, true)
	for direction: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		draw_line(center + direction * radius, center + direction * (radius + 3.0), ICON, 2.0, true)

func _draw_settings() -> void:
	var center := size * 0.5
	var ring_radius := minf(size.x, size.y) * 0.16
	var tooth_inner := ring_radius * 1.18
	var tooth_outer := ring_radius * 1.58
	draw_arc(center, ring_radius, 0.0, TAU, 32, ICON, 3.0, true)
	for index in 8:
		var angle := TAU * float(index) / 8.0
		var direction := Vector2.from_angle(angle)
		draw_line(center + direction * tooth_inner, center + direction * tooth_outer, ICON, 3.0, true)
	draw_circle(center, ring_radius * 0.38, BACKGROUND)

func _draw_tasks() -> void:
	var center := size * 0.5
	for offset in [-6.0, 0.0, 6.0]:
		var row := center + Vector2(0, offset)
		draw_circle(row + Vector2(-8, 0), 1.8, ICON, true, -1.0, true)
		draw_line(row + Vector2(-2, 0), row + Vector2(10, 0), ICON, 2.0, true)

func _style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	var radius := 6 if kind == Kind.TASKS else roundi(minf(size.x, size.y) * 0.5)
	style.set_corner_radius_all(radius)
	return style
