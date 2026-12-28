extends Control

const FRAME := Rect2(32, 32, 1474, 840)
const REFERENCE_SIZE := Vector2(2560, 1440)
const DISPLAY_SCALE := 1.1

# Gold centerlines measured on the shared 1536 x 901 inner-frame texture.
const ILLUSTRATION_ORIGIN := Vector2(76,82)
const ILLUSTRATION_HEIGHT := 747.0

var scenery_preview: Callable

static func framed_illustration_rect(texture: Texture2D) -> Rect2:
	var width := ILLUSTRATION_HEIGHT * texture.get_size().aspect() if texture != null else 0.0
	return Rect2(ILLUSTRATION_ORIGIN, Vector2(width, ILLUSTRATION_HEIGHT))

# Responsive panels read this source rectangle again on each viewport resize.
func bind_framed_illustration(image: TextureRect, texture: Texture2D) -> void:
	if texture == null and scenery_preview.is_valid():
		texture = scenery_preview.call()
	image.texture = texture
	image.set_meta("source_rect", framed_illustration_rect(texture))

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

static func frame_contains(dialog: Control, viewport_point: Vector2) -> bool:
	# The full-screen shade is not part of the popup. Respect nested/scaled canvases.
	var frame: Control = dialog.get("backing")
	if not is_instance_valid(frame): frame = dialog.get("canvas")
	if not is_instance_valid(frame): return false
	var local := frame.get_global_transform_with_canvas().affine_inverse()*viewport_point
	return Rect2(Vector2.ZERO,frame.size).has_point(local)

func contains_frame_point(viewport_point: Vector2) -> bool:
	return frame_contains(self,viewport_point)

static func center_visible_text(label: Label) -> void:
	# Center visible glyphs rather than unequal font ascent/descent whitespace.
	var font:=label.get_theme_font("font")
	var font_size:=label.get_theme_font_size("font_size")
	var ink:=CooldownRing.ink_vertical_bounds(font,label.text,font_size)
	# Residual raster padding is calibrated in display pixels at 1080p and 2K.
	label.position.y+=roundf(font.get_height(font_size)*0.5-font.get_ascent(font_size)-(ink.x+ink.y)*0.5)+float(label.get_meta("ink_center_offset",0.0))
