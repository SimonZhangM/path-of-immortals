extends RefCounted
const ParticleDot := preload("res://scripts/presentation/particle_dot.gd")
## A single band of light follows the spell's visible frame, then sheds its sparks.
const BURST_SECONDS := 0.72
const GLINT_POINTS := [
	Vector2(0.78, 0), Vector2(0.15, 0.15), Vector2(0, 1), Vector2(-0.15, 0.15),
	Vector2(-0.78, 0), Vector2(-0.15, -0.15), Vector2(0, -1), Vector2(0.15, -0.15),
]
# Local x points away from the frame. Only the larger glints use these silhouettes.
const ELEMENT_GLINTS := {
	"base.element.wood": [Vector2(-.95, .20), Vector2(-.47, -.31), Vector2(.17, -.39), Vector2(1.08, -.19), Vector2(.43, .28), Vector2(-.16, .38)],
	"base.element.water": [Vector2(-1.10, 0), Vector2(-.19, -.38), Vector2(.32, -.46), Vector2(.63, -.28), Vector2(.73, 0), Vector2(.63, .28), Vector2(.32, .46), Vector2(-.19, .38)],
	"base.element.fire": [Vector2(-1.16, -.17), Vector2(-.34, -.12), Vector2(-.60, -.50), Vector2(.37, -.35), Vector2(.77, .01), Vector2(.41, .39), Vector2(-.35, .36)],
	"base.element.earth": [Vector2(-.66, -.15), Vector2(-.31, -.55), Vector2(.39, -.44), Vector2(.72, .02), Vector2(.30, .52), Vector2(-.41, .38)],
	"base.element.wind": [Vector2(-1.30, .05), Vector2(-.54, -.26), Vector2(.26, -.30), Vector2(1.29, -.06), Vector2(.13, -.03), Vector2(-.56, .03), Vector2(-1.17, .23)],
	"base.element.thunder": [Vector2(-1.20, .28), Vector2(-.08, -.42), Vector2(-.17, -.03), Vector2(1.19, -.35), Vector2(.03, .45), Vector2(.13, .06)],
}
class Palette:
	var core: Color
	var glow: Color
	var spark: Color
	var band: GradientTexture1D

	func _init(core_color: Color, glow_color: Color, edge: Color, accent: Color) -> void:
		core = core_color
		glow = glow_color
		spark = accent.lerp(core, 0.42)
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0, .12, .24, .32, .40, .48, .55, .64, .75, .88, 1])
		gradient.colors = PackedColorArray([
			Color(glow, 0), Color(glow, .20), Color(edge, .63), Color(glow, .93),
			accent, core, accent.lerp(core, .66), Color(glow.lerp(accent, .40), .87),
			Color(glow, .53), Color(accent, .21), Color(accent, 0),
		])
		band = GradientTexture1D.new()
		band.gradient = gradient
		band.width = 128

static var _halo: GradientTexture2D
static var _palettes: Dictionary[String, Palette] = {}
static var _silver := Palette.new(Color("f8fbff"), Color("a6b5c8"), Color("656e80"), Color("c3cbd7"))
static var _rim_indices := PackedInt32Array()
static var _rim_uvs := PackedVector2Array()
static var _rim_normals := PackedVector2Array()
const CORNER_STEPS := 8

static func _soft_dot() -> GradientTexture2D:
	if _halo == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.18, 0.55, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, .8), Color(1, 1, 1, .2), Color(1, 1, 1, 0)])
		_halo = GradientTexture2D.new()
		_halo.gradient = gradient
		_halo.width = 32
		_halo.height = 32
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
	return _halo

static func _palette(element: String) -> Palette:
	if _palettes.is_empty():
		var categories: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/technique_categories.json"))
		for category: Dictionary in categories:
			var colors: Dictionary = category.spell_slot
			_palettes[category.element_id] = Palette.new(Color(colors.core), Color(colors.glow), Color(colors.edge), Color(category.color))
		_palettes["base.element.none"] = Palette.new(Color.WHITE, Color("a8b6c0"), Color("636e78"), Color("dde5e8"))
	return _palettes.get(element, _palettes["base.element.none"])

static func _prepare_rim_geometry() -> void:
	var samples := 4 * (CORNER_STEPS + 1)
	for i in samples:
		var corner := floori(float(i) / (CORNER_STEPS + 1))
		var angle := (corner - 1.0 + float(i % (CORNER_STEPS + 1)) / CORNER_STEPS) * PI * 0.5
		_rim_normals.append(Vector2.from_angle(angle))
		_rim_uvs.append(Vector2(0, 0.5))
		_rim_uvs.append(Vector2(1, 0.5))
		var a := 2 * i
		var b := 2 * ((i + 1) % samples)
		_rim_indices.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))

static func _paint_band(canvas: Control, rect: Rect2, strength: float, band: GradientTexture1D) -> void:
	if _rim_indices.is_empty(): _prepare_rim_geometry()
	var width := clampf(rect.size[rect.size.min_axis_index()] * 0.085, 5.0, 12.0)
	var inner := rect.grow(-1.20 * width)
	var centers := [Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y), inner.position]
	var points := PackedVector2Array()
	for i in _rim_normals.size():
		var center: Vector2 = centers[floori(float(i) / (CORNER_STEPS + 1))]
		points.append(center + _rim_normals[i] * width * 0.06)
		points.append(center + _rim_normals[i] * width * 2.06)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), _rim_indices, points,
		PackedColorArray([Color(1, 1, 1, strength)]), _rim_uvs, PackedInt32Array(), PackedFloat32Array(), band.get_rid())

static func paint(canvas: Control, rect: Rect2, element: String, time: float, burst_start: float = -1.0, silver := false, particles := true) -> void:
	var releasing := burst_start >= 0.0
	var progress := clampf((time - burst_start) / BURST_SECONDS, 0.0, 1.0) if releasing else 0.0
	var rim_strength := 1.0 - smoothstep(0.30, 0.92, progress) if releasing else 0.87 + 0.09 * sin(time * 3.0)
	var palette := _silver if silver else _palette(element)
	_paint_band(canvas, rect, rim_strength, palette.band)
	if not particles: return
	var glint_points: Array = ELEMENT_GLINTS.get(element, GLINT_POINTS)

	var halo := _soft_dot()
	var travel := (burst_start if releasing else time) * 0.11
	var fade := 1.0 - smoothstep(0.46, 1.0, progress)
	for index in 32:
		var side := index % 4
		var normal := Vector2.from_angle((side - 1) * PI * 0.5)
		var tangent := normal.orthogonal()
		var span := rect.size.x if side % 2 == 0 else rect.size.y
		var depth := rect.size.y if side % 2 == 0 else rect.size.x
		var seed_value := fposmod(index * 0.618034 + 0.23, 1.0)
		var offset := fposmod(travel + (floorf(index / 4.0) + 0.7 * seed_value) / 8.0 + side * 0.19, 1.0)
		var point := rect.get_center() + normal * (depth * 0.5 - 3.0 + seed_value * 4.0) + tangent * ((offset - 0.5) * (span - 12.0))
		var twinkle := 0.5 + 0.5 * sin(time * 4.5 + index * 2.37)
		var direction := normal + tangent * ((seed_value - 0.5) * 0.95)
		if releasing:
			# Let the band catch the eye before the staggered sprays leave it.
			var flight := clampf((progress - 0.10 - 0.18 * seed_value) / 0.72, 0.0, 1.0)
			point += direction * (12.0 + 19.0 * seed_value) * (1.0 - pow(1.0 - flight, 2.0))
			if flight > 0.0 and index % 3 != 0:
				var tail := direction * (2.0 + 7.0 * seed_value) * sin(PI * flight)
				canvas.draw_line(point - tail, point, Color(palette.glow, 0.75 * fade), 1.5, true)
		var alpha := fade * (0.75 + 0.25 * twinkle) if releasing else 0.25 + 0.72 * pow(twinkle, 2.0)
		var radius := (4.5 + 5.5 * seed_value) * (1.0 - 0.35 * progress)
		canvas.draw_texture_rect(halo, Rect2(point - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(palette.glow, alpha))
		ParticleDot.draw(canvas, point, (0.9 + 1.25 * seed_value) * (1.0 - 0.45 * progress), Color(palette.spark, alpha))
		if index % 5 == 0:
			var ray := (3.0 + 4.8 * twinkle) * fade
			if ray > 0.5:
				var glint := PackedVector2Array()
				var facets := PackedColorArray()
				for tip: Vector2 in glint_points:
					glint.append(point + (normal * tip.x + tangent * tip.y) * ray)
					var shine := clampf(0.45 + tip.x * 0.35 - tip.y * 0.42, 0.08, 1.0)
					facets.append(Color(palette.glow.lerp(palette.core, shine), alpha))
				canvas.draw_polygon(glint, facets)
