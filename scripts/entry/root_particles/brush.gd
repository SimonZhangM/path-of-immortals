extends Node2D
const ParticleDot := preload("res://scripts/presentation/particle_dot.gd")
## Drawing primitives shared by the elemental wheel and the result orbs.
const GOLD := Color("ffb443")
const IVORY := Color("fff5ce")
const WHITE := Color("fffef7")
const PALETTE := {
	"metal": Color("ffb626"), "wood": Color("42ff91"), "water": Color("13b6ff"),
	"fire": Color("ff5222"), "earth": Color("eb9237"), "wind": Color("6eeaff"),
	"thunder": Color("b64aff"), "pseudo_four": Color("ffd581"), "pseudo_five": IVORY,
}
static var glow_map: Texture2D
var t := 0.0

func _ready() -> void:
	if glow_map != null:
		return
	var texture := GradientTexture2D.new()
	texture.width = 96
	texture.height = 96
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.offsets = [0.0, 0.12, 0.28, 0.53, 0.8, 1.0]
	g.colors = [Color.WHITE, Color(1, 1, 1, 0.92), Color(1, 1, 1, 0.53), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.03), Color(1, 1, 1, 0)]
	texture.gradient = g
	glow_map = texture

func radial(a: float) -> Vector2:
	return Vector2.from_angle(a)

func bell(x: float, duration: float) -> float:
	return exp(-pow(x / duration, 2.0))

func glow(p: Vector2, r: float, c: Color, a: float) -> void:
	if a < 0.005 or r < 0.1:
		return
	var h := Vector2.ONE * r
	draw_texture_rect(glow_map, Rect2(p - h, 2.0 * h), false, Color(c, a))

func mote(p: Vector2, r: float, c: Color, a: float) -> void:
	if a < 0.015:
		return
	glow(p, 6.1 * r, c, a * 0.69)
	glow(p, 2.2 * r, c, a * 0.94)
	ParticleDot.draw(self, p, r * 0.86, Color(c.lerp(WHITE, 0.94), a))

func star(p: Vector2, r: float, c: Color, a: float, roll = 0.0, tall = 1.1) -> void:
	if a < 0.018 or r < 0.4:
		return
	glow(p, 1.7 * r, c, 0.72 * a)
	glow(p, 0.60 * r, IVORY, 0.95 * a)
	if r < 3.8:
		ParticleDot.draw(self, p, r * 0.32, Color(WHITE, a))
		return
	for i in 4:
		var axis = radial(roll + i * PI / 4.0)
		var tip = axis * r * (0.39 if i % 2 else tall if i == 2 else 1.0)
		var w = axis.orthogonal() * clampf(r * 0.11, 0.72, 2.75) * (0.5 if i % 2 else 1.0)
		var hot = Color(WHITE, a * (0.66 if i % 2 else 1.0))
		for sign1 in [-1.0, 1.0]:
			draw_primitive([p - w, p + tip * sign1, p + w], [hot, Color(IVORY, 0.0), hot], [])
	var s = minf(3.2, r * 0.205)
	ParticleDot.draw(self, p, s * 0.76, Color(WHITE, a))

# Taper light down to a fine tip and let a transparent veil follow it.
func silk(pts: PackedVector2Array, c: Color, power: float, width = 1.0, tail = false) -> void:
	if power < 0.01 or pts.size() < 2:
		return
	var shades = [c, c.lerp(WHITE, 0.22), c.lerp(WHITE, 0.87)]
	const POWER := [0.15, 0.43, 1.0]
	const WIDTH := [11.0, 4.6, 1.72]
	for j in 3:
		var colors = PackedColorArray()
		var shade = shades[j]
		for k in pts.size():
			var q = float(k) / (pts.size() - 1)
			var w = pow(q, 1.46) if tail else sin(PI * q)
			colors.append(Color(shade, power * POWER[j] * w))
		draw_polyline_colors(pts, colors, WIDTH[j] * width, true)

func comet(center, r, theta, trail, c, a, w = 1.0, curve = 0.0) -> void:
	if a < 0.02:
		return
	var line = PackedVector2Array()
	for j in 30:
		var q = j / 29.0
		var v = theta - trail * (1.0 - q)
		line.append(center + radial(v) * (r + curve * sin(q * PI)))
	silk(line, c, a, w, true)
	mote(line[-1], 2.15 * w, c, a)

func shard(p: Vector2, d: Vector2, hue, a, ratio = 0.49) -> void:
	if a < 0.025:
		return
	var half_w = d.orthogonal() * ratio
	draw_polygon([p - d, p - half_w, p + d, p + half_w], [Color(hue, a), Color(hue.lightened(0.45), a), Color(WHITE, a), Color(hue, a)])
	draw_line(p - d, p + d, Color(WHITE, a * 0.72), 0.8, true)
