extends "res://scripts/entry/start_menu_landscape.gd"
## The positions below use the shared 960 x 540 reference frame.
const ASSETS := "res://assets/start_menu_tree/"
const COOL := Color(0.41, 0.92, 1.0)
const SKY := Color(0.84, 0.942, 1.0)
const VEIN := [
	Vector2(762, 61), Vector2(782, 75), Vector2(797, 81), Vector2(806, 86),
	Vector2(811, 97), Vector2(816, 108), Vector2(814, 117), Vector2(808, 128),
	Vector2(807, 140), Vector2(802, 149), Vector2(797, 159), Vector2(793, 171),
	Vector2(784, 184), Vector2(775, 193), Vector2(766, 203), Vector2(755, 210),
	Vector2(744, 215), Vector2(751, 221), Vector2(761, 231),
]
const GLINTS := [[801, 158, 7], [750, 217, 7], [919, 415, 6], [897, 461, 5], [633, 489, 6], [473, 389, 5]]
# x, y, width, height and droplet count at the foot of each waterfall.
const SPRAY := [[619, 354, 67, 19, 33], [771, 354, 38, 11, 18], [473, 494, 91, 17, 30], [745, 258, 33, 9, 13]]
var _samples: Array[Vector4] = []

func _init() -> void:
	name = "SpiritTree"

func _build() -> void:
	_weather.shader = preload("res://scripts/entry/start_menu_tree.gdshader")
	_weather.set_shader_parameter("fields", load(ASSETS + "fields.png"))
	_weather.set_shader_parameter("willow", load(ASSETS + "willows.png"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 318723
	for i in 330:
		_samples.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

func _draw() -> void:
	if _samples.is_empty(): return
	var cycle := _seconds / PERIOD
	for i in 45:
		var s := _samples[i]
		var phase := fposmod(cycle * (1 if s.y < 0.35 else 2) + s.z, 1.0)
		var u := phase * (VEIN.size() - 1)
		var j := mini(floori(u), VEIN.size() - 2)
		var point: Vector2 = VEIN[j].lerp(VEIN[j + 1], u - j)
		point += Vector2(2.93 * sin(s.x * 47 + cycle * TAU * 3), s.w * 5 - 2.5)
		var alpha := sin(PI * phase)
		_light(point, 6, 9, COOL, 0.14 * alpha)
		_fleck(point, 0.68 + 0.92 * s.w, COOL, alpha * 0.98)

	# Keep the quiet space around the deer's faces and antlers.
	for i in 54:
		var s := _samples[i + 86]
		var phase := fposmod(cycle * (2 if s.y > 0.23 else 3) + s.z, 1.0)
		var p := Vector2(533 + s.x * 424, 452 + s.w * 98) if i >= 26 else Vector2(758 + s.x * 200, 356 + s.w * 78)
		p += Vector2(-22 * phase + 4 * sin(s.x * 31 + phase * TAU), -54 * phase)
		var clear := smoothstep(34, 58, p.distance_to(Vector2(852, 317))) * smoothstep(21, 39, p.distance_to(Vector2(923, 342)))
		var alpha := sin(phase * PI) * (0.69 + 0.28 * cos(s.w * 21 + cycle * TAU * 3))
		_fleck(p, 1 + 0.93 * s.y, COOL, alpha * clear)

	for i in GLINTS.size():
		var p := Vector2(GLINTS[i][0], GLINTS[i][1])
		var phase := cycle * 2 + float(i) / GLINTS.size() + 0.074 * _samples[i].w
		_blink(p, GLINTS[i][2], COOL, pow(maxf(0.0, cos(phase * TAU)), 28))

	for jet in SPRAY:
		for i in jet[4]:
			var s := _samples[(int(jet[0]) + i) % _samples.size()]
			var phase := fposmod(s.z + cycle * (9 + roundi(s.x * 7)), 1.0)
			var p := Vector2(jet[0] + (s.y - 0.5) * jet[2] + (s.w - 0.5) * phase * 10,
				jet[1] - jet[3] * phase * (0.48 + s.w))
			var alpha := sin(phase * PI)
			_light(p, 3 + phase * jet[3] * 0.56, 2 + phase * jet[3] * 0.42, SKY, 0.22 * alpha)
			_fleck(p, 0.47 + 0.5 * s.x, SKY, 0.58 * alpha)
