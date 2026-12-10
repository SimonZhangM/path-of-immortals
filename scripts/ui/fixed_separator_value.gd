extends Control
## Keep the separator at a fixed visual axis, independent of number lengths.
var separator := "/"
var left_inset := 0.0
var separator_offset := 0.0
var gap := 5.0
var baseline_offset := 0.0:
	set(value):
		if is_equal_approx(baseline_offset, value): return
		baseline_offset = value
		queue_redraw()
var text := "":
	set(value):
		if text == value: return
		text = value
		queue_redraw()
var outlined := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func separator_center() -> float:
	return (size.x + left_inset) * .5 + separator_offset

func text_right() -> float:
	var font := get_theme_font("font", "Label")
	var font_size := get_theme_font_size("font_size")
	return separator_center() + font.get_string_size(separator, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * .5 + gap + font.get_string_size(text.get_slice(separator, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x

func _draw() -> void:
	var font := get_theme_font("font", "Label")
	var font_size := get_theme_font_size("font_size")
	var color := get_theme_color("font_color")
	var half := font.get_string_size(separator, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * .5
	var left := text.get_slice(separator, 0).strip_edges()
	var right := text.get_slice(separator, 1).strip_edges()
	var baseline := (size.y - font.get_height(font_size)) * .5 + font.get_ascent(font_size) + baseline_offset
	var positions := [separator_center()-half-gap-font.get_string_size(left,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x, separator_center()-half, separator_center()+half+gap]
	var parts := [left, separator, right]
	var shadow_color := get_theme_color("font_shadow_color", "Label")
	var shadow_offset := Vector2(get_theme_constant("shadow_offset_x", "Label"), get_theme_constant("shadow_offset_y", "Label"))
	for i in 3:
		var at := Vector2(positions[i],baseline)
		if outlined:
			draw_string_outline(font, at + shadow_offset, parts[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 2, shadow_color)
			draw_string_outline(font, at, parts[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 2, Color.BLACK)
		draw_string(font,at,parts[i],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)
