extends "res://scripts/entry/start_menu_landscape.gd"
## The map of moving branches, water edges and cascade mesh are baked offline.
const ASSETS := "res://assets/start_menu_peak/"
const SKY := Color(0.84, 0.942, 1.0)
const SAMPLE_COUNT := 350

var _water: ShaderMaterial
var _samples: Array[Vector4] = []
var _petal := PackedVector2Array([
	Vector2(-1.2, 0), Vector2(-0.28, -0.49), Vector2(0.54, -0.52), Vector2(0.88, -0.18),
	Vector2(0.56, 0.09), Vector2(0.93, 0.17), Vector2(0.22, 0.51), Vector2(-0.66, 0.32)
])
var _fold := PackedVector2Array([Vector2(-1.2, 0), Vector2(0.89, -0.17), Vector2(0.21, 0.51)])

func _init() -> void:
	name = "MistyPeak"

func _build() -> void:
	_weather.shader = preload("res://scripts/entry/start_menu_peak.gdshader")
	for layer in ["fields", "flex", "tiles", "behind"]:
		_weather.set_shader_parameter(layer, load(ASSETS + layer + ".png"))
	_water = ShaderMaterial.new()
	_water.shader = preload("res://scripts/entry/start_menu_peak_stream.gdshader")
	_water.set_shader_parameter("randoms", load("res://assets/start_menu_coast/noise.png"))
	var falls := MeshInstance2D.new()
	falls.name = "Falls"
	falls.mesh = load(ASSETS + "stream.res")
	falls.texture = _photo.texture
	falls.material = _water
	# Source-pixel mesh coordinates share the landscape's 960 x 540 frame.
	falls.scale = FRAME / _photo.texture.get_size()
	falls.show_behind_parent = true
	add_child(falls)
	var rng := RandomNumberGenerator.new()
	rng.seed = 318723
	for i in SAMPLE_COUNT:
		_samples.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

func _process(delta: float) -> void:
	super._process(delta)
	_water.set_shader_parameter("seconds", _seconds)

func _draw() -> void:
	if _samples.is_empty(): return
	var cycle := _seconds / PERIOD
	_flower(Vector2(942, 307), Vector2(-116, 89), cycle, 0.1, 2.66, Color("ff8faf"))
	_flower(Vector2(900, 330), Vector2(-137, 87), cycle, 0.72, 2.25, Color("ff98b4"))
	_flower(Vector2(598, 243), Vector2(-82, 91), cycle, 0.45, 1.82, Color("ffb0c3"))
	_foam(642, 363, 57, 7.0, 26, cycle)
	_foam(694, 301, 32, 4.2, 12, cycle)
	_foam(754, 477, 43, 4.0, 12, cycle)
	_foam(823, 502, 56, 3.8, 14, cycle)
	_bubbles(642, 364, 55, Vector2(0, 8), 26, cycle)
	_bubbles(754, 478, 39, Vector2(17, 7), 24, cycle)
	_bubbles(823, 504, 58, Vector2(33, 13), 34, cycle)
	for i in 14:
		var s := _samples[i + 68]
		var turns := 1 + int(s.y > 0.64)
		var h := cycle * turns + s.z
		var u := fposmod(h, 1.0)
		var ph := s.x * 33.0
		var p := Vector2(376, 451) + Vector2(338, 87) * Vector2(fposmod(s.x + (floori(h) % turns) * 0.382, 1.0), s.w)
		p += Vector2(-41, -27) * u * (0.69 + 0.62 * s.w)
		p += Vector2(sin(ph + cycle * TAU * 2 + 3 * u) * 6 + sin(cycle * TAU * 2 + ph) * 2, cos(ph + cycle * TAU + u * 4) * 4)
		var alpha := sin(PI * u) * (0.78 + 0.22 * cos(cycle * TAU * 3 + ph)) * 0.85
		_fleck(p, 1.64 * (0.57 + 0.87 * s.y), PALE, alpha)

func _foam(x: int, y: int, w: float, h: float, n: int, cycle: float) -> void:
	var downstream := y > 440
	for i in n:
		var s := _samples[(x + i) % 330]
		var repeats := 10 + floori(7.0 * s.x)
		var phase := s.z + cycle * repeats
		var k := fposmod(phase, 1.0)
		var birth := _samples[(i * 23 + x + 17 * (floori(phase) % repeats)) % SAMPLE_COUNT]
		var spread := (birth.y - 0.5) * w
		var drift := (birth.w - 0.5) * 7.0 + (4.0 if downstream else 0.0)
		var p := Vector2(x + spread + drift * k, y + 1.6 * k - h * 4 * k * (1.0 - k) * (0.34 + 0.74 * birth.x))
		p.y += spread * (-0.21 if downstream else 0.045)
		var alpha := sin(k * PI) * (0.62 if downstream else 0.8)
		_light(p, 3.0 + k * h * 0.56, 2.0 + k * h * 0.42, SKY, 0.23 * alpha)
		_fleck(p, 0.43 + 0.48 * s.x, SKY, 0.59 * alpha)

func _bubbles(x: int, y: int, w: float, current: Vector2, n: int, cycle: float) -> void:
	# Spread from the impact on the pond, but follow the channel below the bridge.
	var pool := y < 440
	for i in n:
		var s := _samples[(x + 13 * i) % SAMPLE_COUNT]
		var repeats := (5 if pool else 8) + floori(s.x * 4.0)
		var age := cycle * repeats + s.w
		var u := fposmod(age, 1.0)
		var b := _samples[(x + 31 * i + (floori(age) % repeats) * 17) % SAMPLE_COUNT]
		var spread := (b.y - 0.5) * w
		var drift := current * (0.72 + 0.45 * b.x)
		if pool:
			var direction := Vector2(spread, 7.0 + b.w * 15.0).normalized()
			drift = Vector2(direction.x * 24.0, direction.y * 6.4) * (0.74 + 0.46 * b.x)
		var p := Vector2(x + spread, y + spread * (0.05 if pool else -0.21)) + drift * u
		p.y += sin(u * 6.1 + b.z * TAU) * 0.67
		var alpha := smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.36, 1.0, u))
		var half_size := Vector2(0.76 + 1.62 * s.z, 0.39 + 0.26 * b.w) * (1.0 - u * 0.35)
		draw_texture_rect(_core, Rect2(p - half_size, 2.0 * half_size), false, Color(SKY, alpha * (0.45 + 0.47 * b.w)))

func _flower(origin: Vector2, wind: Vector2, cycle: float, offset: float, radius: float, tint: Color) -> void:
	var h := cycle * (2.0 if radius > 2.5 else 1.0) + offset
	var u := fposmod(h, 1.0)
	var side := float(floori(h) % 2) if radius > 2.5 else 0.0
	var angle := u * TAU * 1.32 + offset * 12.0 + side * 1.8
	var p := origin + wind * u + Vector2(sin(angle) * 8.0, sin(angle * 1.55) * 3.5)
	p.x -= side * 6.0
	var alpha := smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.69, 1.0, u))
	var fold := 0.35 + 0.68 * absf(sin(1.48 * angle))
	draw_set_transform(p, 0.6 + 1.12 * sin(angle), Vector2(radius, fold * radius) * 1.27)
	draw_colored_polygon(_petal, Color(tint, alpha * 0.95))
	draw_colored_polygon(_fold, Color(PALE, alpha * 0.48))
	draw_set_transform(Vector2.ZERO)
