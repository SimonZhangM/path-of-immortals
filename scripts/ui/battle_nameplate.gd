extends TextureRect
## One measured plaque for the two leaders and the smaller support portrait.
const FACE := preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
var caption := Label.new()
var _frame := StyleBoxFlat.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame.bg_color = Color("0b1824")
	_frame.border_color = Color("ecb75e")
	_frame.set_border_width_all(1)
	_frame.set_corner_radius_all(6)
	_frame.shadow_color = Color("160e09bb")
	_frame.shadow_size = 4
	_frame.shadow_offset = Vector2(0, 2)
	caption.add_theme_font_override("font", FACE)
	caption.add_theme_font_size_override("font_size", 19)
	caption.add_theme_color_override("font_color", Color("f1dca6"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	resized.connect(center_text)

func _ready() -> void:
	center_text()

func center_text() -> void:
	var ink := CooldownRing.ink_vertical_bounds(FACE, caption.text, 19)
	caption.size = size
	caption.position = Vector2(0, FACE.get_height(19) * .5 - FACE.get_ascent(19) - (ink.x + ink.y) * .5)

func _draw() -> void:
	draw_style_box(_frame, Rect2(Vector2.ZERO, size))
	for x: float in [1.0, size.x - 1]:
		var center := Vector2(x, size.y * .5)
		var p := PackedVector2Array([center + Vector2.UP*6, center + Vector2.RIGHT*6,
			center + Vector2.DOWN*6, center + Vector2.LEFT*6])
		draw_colored_polygon(p, Color("ffe4a2"))
		p.append(p[0])
		draw_polyline(p, Color("70411b"), 1.2, true)
