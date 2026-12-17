class_name PlaybackButton
extends Button

var symbol: String = "play"

func _draw() -> void:
	var color := Color("f1dca6") if not disabled else Color("776a54")
	draw_set_transform(Vector2.ZERO, 0, size / 25.0)
	var center := Vector2(12.5, 12.5)
	if symbol == "pause":
		color = Color("e7876c") if not disabled else color
		for x in [-4.0, 2.0]:
			draw_rect(Rect2(center + Vector2(x, -5), Vector2(3, 10)), color)
	elif symbol == "play":
		_draw_play_triangle(center + Vector2.RIGHT, 1.0, color)
	elif symbol == "half_play":
		var caption := "0.5"
		var font := get_theme_font("font")
		var font_size := 9
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var ink := CooldownRing.ink_vertical_bounds(font, caption, font_size)
		# Convert the 2px lift to the button's 25-unit drawing grid.
		var pixels_per_unit := size.y / 25.0 * get_global_transform_with_canvas().y.length()
		var baseline := 8.5 - 2.0 / pixels_per_unit - (ink.x + ink.y) * 0.5
		draw_string(font, Vector2(center.x - width * 0.5, baseline), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		_draw_play_triangle(Vector2(center.x, 17.0), 0.5, color)
	elif symbol == "double":
		for x in [-7.0, 0.0]:
			_draw_triangle(PackedVector2Array([center + Vector2(x, -5), center + Vector2(x + 7, 0), center + Vector2(x, 5)]), color)
	elif symbol == "quad":
		for y in [-7.0, 1.0]:
			for x in [-7.0, 1.0]:
				_draw_triangle(PackedVector2Array([center+Vector2(x,y),center+Vector2(x+6,y+3),center+Vector2(x,y+6)]),color)
	elif symbol == "settings":
		# Solid geometry keeps teeth crisp at the actual button resolution.
		color = Color("f1dca6")
		for tooth in 8:
			var angle := tooth * TAU / 8.0
			var direction := Vector2.from_angle(angle)
			var tangent := direction.orthogonal() * 1.35
			draw_colored_polygon(PackedVector2Array([center + direction * 4.5 - tangent, center + direction * 7.2 - tangent, center + direction * 7.2 + tangent, center + direction * 4.5 + tangent]), color)
		draw_arc(center, 4.3, 0, TAU, 64, color, 2.5, true)

func _draw_play_triangle(center: Vector2, factor: float, color: Color) -> void:
	var points := PackedVector2Array([
		center + Vector2(-5, -6) * factor,
		center + Vector2(5, 0) * factor,
		center + Vector2(-5, 6) * factor,
	])
	_draw_triangle(points, color, factor)

func _draw_triangle(points: PackedVector2Array, color: Color, outline_width := 1.0) -> void:
	draw_colored_polygon(points,color)
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline,color,outline_width,true)
