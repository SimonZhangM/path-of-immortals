extends "res://scripts/entry/start_menu_landscape.gd"
## Moonlit village. The shader handles the sea, vegetation, windows and smoke.
const ASSETS := "res://assets/start_menu_moon/"
const SKY := Color(0.84, 0.942, 1.0)
const STARS := [
	Vector3(455, 56, 2.9), Vector3(324, 103, 3.2), Vector3(508, 99, 2.2),
	Vector3(412, 77, 3.1), Vector3(482, 19, 2.8), Vector3(369, 34, 2.3)
]
const SHORE := Rect2(535, 451, 374, 78)
const GARDEN := Rect2(853, 327, 93, 65)
const SHORE_COUNT := 27
const GARDEN_COUNT := 8
const SHORE_OFFSET := 73
const GARDEN_OFFSET := 6

var _samples: Array[Vector4] = []

func _init() -> void:
	name = "MoonlitVillage"

func _build() -> void:
	_weather.shader = preload("res://scripts/entry/start_menu_moon.gdshader")
	for layer in ["fields", "flex", "tiles", "behind"]:
		_weather.set_shader_parameter(layer, load(ASSETS + layer + ".png"))
	# Reproduce the two groups of fireflies without touching gameplay RNG.
	var rng := RandomNumberGenerator.new()
	rng.seed = 318723
	for i in SHORE_OFFSET + SHORE_COUNT:
		_samples.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

func _draw() -> void:
	if _samples.is_empty(): return
	var cycle := _seconds / PERIOD
	_drift(SHORE_OFFSET, SHORE_COUNT, SHORE, Vector2(31, -43), Color("cfed83"), 1.0, 1.72, cycle)
	_drift(GARDEN_OFFSET, GARDEN_COUNT, GARDEN, Vector2(-26, -40), Color("c6ffb3"), 0.91, 1.38, cycle)
	for i in STARS.size():
		var star: Vector3 = STARS[i]
		var phase := fposmod(_seconds / 6.0 + float(i) / STARS.size() + 0.074 * _samples[i].w, 1.0)
		_blink(Vector2(star.x, star.y), star.z, SKY, pow(maxf(0.0, cos(phase * TAU)), 28.0))

func _drift(offset: int, count: int, place: Rect2, travel: Vector2, tint: Color, opacity: float, radius: float, cycle: float) -> void:
	for i in count:
		var s := _samples[offset + i]
		var turns := 1 + int(s.y > 0.28)
		var h := cycle * turns + s.z
		var u := fposmod(h, 1.0)
		var phase := s.x * 33.0
		var p := place.position + place.size * Vector2(fposmod(s.x + (floori(h) % turns) * 0.382, 1.0), s.w)
		p += travel * u * (0.69 + 0.62 * s.w)
		p += Vector2(sin(phase + cycle * TAU * 2 + 3 * u) * 6 + sin(cycle * TAU * 2 + phase) * 2, cos(phase + cycle * TAU + u * 4) * 4)
		var alpha := sin(PI * u) * (0.78 + 0.22 * cos(cycle * TAU * 3 + phase)) * opacity
		_fleck(p, radius * (0.57 + 0.87 * s.y), tint, alpha)
