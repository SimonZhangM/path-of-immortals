extends Control

const FRAME := Rect2(32, 32, 1474, 840)
const REFERENCE_SIZE := Vector2(2560, 1440)
const DISPLAY_SCALE := 1.1

func _ready() -> void:
	# Window stretch can change while the logical control size stays the same.
	get_viewport().size_changed.connect(_layout)

func _frame_scale() -> float:
	var fit := minf(size.x / REFERENCE_SIZE.x, size.y / REFERENCE_SIZE.y) * DISPLAY_SCALE
	if not is_inside_tree(): return fit
	var pixel_scale := get_viewport_transform().get_scale().abs()
	return minf(fit, DISPLAY_SCALE / maxf(pixel_scale.x, pixel_scale.y))

func _layout() -> void:
	pass
