extends "res://scripts/entry/start_menu_landscape.gd"
## Only the valley background loads these maps. All fields use the menu clock.
const ASSETS := "res://assets/start_menu_valley/"
const MOTE_COUNT := 33
const MOTE_OFFSET := 8
const GLINTS := [
	Vector3(471, 318, 3.5), Vector3(602, 304, 4.1),
	Vector3(529, 399, 3.5), Vector3(807, 390, 3.4)
]

var _samples: Array[Vector4] = []
var _petal := PackedVector2Array([
	Vector2(-1.2, 0), Vector2(-0.28, -0.49), Vector2(0.54, -0.52), Vector2(0.88, -0.18),
	Vector2(0.56, 0.09), Vector2(0.93, 0.17), Vector2(0.22, 0.51), Vector2(-0.66, 0.32)
])
var _fold := PackedVector2Array([Vector2(-1.2, 0), Vector2(0.89, -0.17), Vector2(0.21, 0.51)])

func _init() -> void:
	name = "RiverValley"

func _build() -> void:
	_weather.shader = preload("res://scripts/entry/start_menu_valley.gdshader")
	for layer in ["fields", "harvest", "flex", "tiles", "behind"]:
		_weather.set_shader_parameter(layer, load(ASSETS + layer + ".png"))
	# Keep the glints and airborne pollen independent of gameplay randomness.
	var rng := RandomNumberGenerator.new()
	rng.seed = 318723
	for i in MOTE_OFFSET + MOTE_COUNT:
		_samples.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

func _draw() -> void:
	if _samples.is_empty(): return
	var cycle := _seconds / PERIOD
	for i in MOTE_COUNT:
		var s := _samples[MOTE_OFFSET + i]
		var turns := 1 + int(s.y > 0.28)
		var h := cycle * turns + s.z
		var u := fposmod(h, 1.0)
		var phase := s.x * 33.0
		var p := Vector2(470, 384) + Vector2(469, 172) * Vector2(fposmod(s.x + (floori(h) % turns) * 0.382, 1.0), s.w)
		p += Vector2(-74, -45) * u * (0.69 + 0.62 * s.w)
		p += Vector2(sin(phase + cycle * TAU * 2 + 3 * u) * 6 + sin(cycle * TAU * 2 + phase) * 2, cos(phase + cycle * TAU + u * 4) * 4)
		var alpha := sin(PI * u) * (0.78 + 0.22 * cos(cycle * TAU * 3 + phase)) * 0.97
		_fleck(p, 2.06 * (0.57 + 0.87 * s.y), PALE, alpha)
	_flower(Vector2(799, 466), Vector2(-145, -45), cycle, 0.17, 2.2)
	_flower(Vector2(831, 470), Vector2(-131, -73), cycle, 0.59, 2.45)
	_flower(Vector2(652, 516), Vector2(-92, -63), cycle, 0.99, 1.87)
	for i in GLINTS.size():
		var point: Vector3 = GLINTS[i]
		var phase := fposmod(_seconds / 6.0 + float(i) / GLINTS.size() + 0.074 * _samples[i].w, 1.0)
		_blink(Vector2(point.x, point.y), point.z, PALE, pow(maxf(0.0, cos(phase * TAU)), 28.0))

func _flower(origin: Vector2, wind: Vector2, cycle: float, offset: float, radius: float) -> void:
	var u := fposmod(cycle + offset, 1.0)
	var angle := u * TAU * 1.32 + offset * 12.0
	var p := origin + wind * u + Vector2(sin(angle) * 8.0, sin(angle * 1.55) * 3.5)
	var alpha := smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.69, 1.0, u))
	var fold := 0.35 + 0.68 * absf(sin(1.48 * angle))
	draw_set_transform(p, 0.6 + 1.12 * sin(angle), Vector2(radius, fold * radius) * 1.27)
	draw_colored_polygon(_petal, Color(PALE, alpha * 0.95))
	draw_colored_polygon(_fold, Color(PALE, alpha * 0.48))
	draw_set_transform(Vector2.ZERO)
