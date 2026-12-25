extends RefCounted
## Small soft discs only. Reuse one alpha atlas instead of tessellating a new
## antialiased circumference for each glint, petal and droplet on every frame.
const TILE := 32
const STEPS := 24
const FEATHER := 1.25
static var _atlas: ImageTexture

static func _build() -> ImageTexture:
	var image := Image.create(TILE * STEPS, TILE, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	var center := Vector2.ONE * ((TILE - 1) * 0.5)
	for index in STEPS:
		var edge := (index + 1) * 0.25 + FEATHER * 0.75
		for y in TILE:
			for x in TILE:
				var d := Vector2(x, y).distance_to(center) / (TILE * 0.5 - 1.0)
				var a := clampf((1.0 - d) * edge / FEATHER, 0.0, 1.0)
				image.set_pixel(index * TILE + x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(image)

static func draw(canvas: CanvasItem, point: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.0 or color.a <= 0.0: return
	if radius > STEPS * 0.25:
		canvas.draw_circle(point, radius, color, true, -1.0, true)
		return
	if _atlas == null: _atlas = _build()
	var tile := clampi(roundi(radius * 4.0) - 1, 0, STEPS - 1)
	var extent := Vector2.ONE * (radius + FEATHER * 0.75)
	canvas.draw_texture_rect_region(_atlas, Rect2(point - extent, extent * 2.0),
			Rect2(tile * TILE + 1, 1, TILE - 2, TILE - 2), color)
