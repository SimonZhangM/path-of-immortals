extends "res://scripts/entry/start_menu_landscape.gd"
## Wind response, fixed scenery, water and lanterns are baked by tools/start_menu_market.
const ASSETS := "res://assets/start_menu_market/"
const WARM := Color(1.0, 0.811, 0.39)
const MOTE_COUNT := 15
const MOTE_OFFSET := 73

var _samples: Array[Vector4] = []
var _petal := PackedVector2Array([
	Vector2(-1.2, 0), Vector2(-0.28, -0.49), Vector2(0.54, -0.52), Vector2(0.88, -0.18),
	Vector2(0.56, 0.09), Vector2(0.93, 0.17), Vector2(0.22, 0.51), Vector2(-0.66, 0.32)
])
var _fold := PackedVector2Array([Vector2(-1.2, 0), Vector2(0.89, -0.17), Vector2(0.21, 0.51)])

func _init() -> void:
	name = "RiverMarket"

func _build() -> void:
	_weather.shader = preload("res://scripts/entry/start_menu_market.gdshader")
	_weather.set_shader_parameter("fields", load(ASSETS + "fields.png"))
	_weather.set_shader_parameter("flex", load(ASSETS + "flex.png"))
	_weather.set_shader_parameter("behind", load(ASSETS + "behind.png"))
	# Keep the approved foreground drift without using the game's RNG.
	var rng := RandomNumberGenerator.new()
	rng.seed = 318723
	for i in MOTE_OFFSET + MOTE_COUNT:
		var sample := Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		if i >= MOTE_OFFSET: _samples.append(sample)

func _draw() -> void:
	if _samples.is_empty(): return
	var cycle := _seconds / PERIOD
	_flower(Vector2(923, 399), Vector2(-92, 68), cycle, 0.26, 2.48, Color("ffadc8"))
	_flower(Vector2(953, 377), Vector2(-122, 81), cycle, 0.76, 2.03, Color("f789aa"))
	_flower(Vector2(860, 410), Vector2(-74, 57), cycle, 0.42, 1.66, Color("ffbcd7"))
	for s: Vector4 in _samples:
		var turns := 1 + int(s.y > 0.26)
		var h := cycle * turns + s.z
		var u := fposmod(h, 1.0)
		var ph := s.x * 33.0
		var p := Vector2(535, 489) + Vector2(317, 52) * Vector2(fposmod(s.x + (floori(h) % turns) * 0.382, 1.0), s.w)
		p += Vector2(-25, -39) * u * (0.69 + 0.62 * s.w)
		p += Vector2(sin(ph + cycle * TAU * 2 + 3 * u) * 6 + sin(cycle * TAU * 2 + ph) * 2, cos(ph + cycle * TAU + u * 4) * 4)
		var alpha := sin(PI * u) * (0.78 + 0.22 * cos(cycle * TAU * 3 + ph)) * 0.77
		_fleck(p, 1.28 * (0.57 + 0.87 * s.y), WARM, alpha)

func _flower(origin: Vector2, wind: Vector2, cycle: float, offset: float, radius: float, tint: Color) -> void:
	var h := 2.0 * cycle + offset
	var u := fposmod(h, 1.0)
	var side := float(floori(h) % 2)
	var angle := u * TAU * 1.32 + offset * 12.0 + side * 1.8
	var p := origin + wind * u + Vector2(sin(angle) * 8.0, sin(angle * 1.55) * 3.5)
	p.x -= side * 6.0
	var alpha := smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.69, 1.0, u))
	var fold := 0.35 + 0.68 * absf(sin(1.48 * angle))
	draw_set_transform(p, 0.6 + 1.12 * sin(angle), Vector2(radius, fold * radius) * 1.27)
	draw_colored_polygon(_petal, Color(tint, alpha * 0.95))
	draw_colored_polygon(_fold, Color(PALE, alpha * 0.48))
	draw_set_transform(Vector2.ZERO)
