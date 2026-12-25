extends "res://scripts/entry/start_menu_landscape.gd"
## The flag mesh uses source pixels, the armillary and spray use the shared frame.
const ASSETS := "res://assets/start_menu_ruins/"
const WARM := Color(1.0, 0.811, 0.39)
const COOL := Color(0.41, 0.92, 1.0)
const SKY := Color(0.84, 0.942, 1.0)
const GLINTS := [
	[676, 205, 8], [751, 82, 5], [590, 230, 5], [784, 279, 6],
	[674, 172, 7], [904, 181, 5], [729, 265, 6], [633, 210, 5],
]

var _cloth: ShaderMaterial
var _flags: MeshInstance2D
var _samples: Array[Vector4] = []

func _init() -> void:
	name = "CloudSeaRuins"

func _build() -> void:
	_weather.shader = preload("res://scripts/entry/start_menu_ruins.gdshader")
	_weather.set_shader_parameter("fields", load(ASSETS + "fields.png"))
	_cloth = ShaderMaterial.new()
	_cloth.shader = preload("res://scripts/entry/start_menu_ruins_flags.gdshader")
	_flags = MeshInstance2D.new()
	_flags.name = "Flags"
	_flags.mesh = load(ASSETS + "flags.res")
	_flags.texture = load(ASSETS + "flags.png")
	_flags.material = _cloth
	_flags.show_behind_parent = true
	add_child(_flags)
	var rng := RandomNumberGenerator.new()
	rng.seed = 318723
	for i in 330:
		_samples.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

func _fit() -> void:
	super._fit()
	if _flags == null or scale.x <= 0.0 or scale.y <= 0.0: return
	# Match the covered image in source pixels before converting to local
	# space. Rounding in frame space first shifts the fine gold threads.
	var covered := scale * FRAME
	var source_scale := covered / _photo.texture.get_size()
	_flags.scale = source_scale / scale

func _process(delta: float) -> void:
	super._process(delta)
	_cloth.set_shader_parameter("seconds", _seconds)

func _draw() -> void:
	if _samples.is_empty(): return
	var cycle := _seconds / PERIOD
	var theta := cycle * TAU
	_draw_armillary(theta)
	_draw_dust(cycle, theta)
	_foam(Vector2(514, 410), 31, 12, 21, cycle)
	_foam(Vector2(649, 314), 36, 8, 14, cycle)
	_foam(Vector2(426, 335), 19, 8, 9, cycle)

func _draw_armillary(theta: float) -> void:
	# Fade the far side of each inclined orbit behind the globe.
	for i in 54:
		var s := _samples[i]
		var a := s.x * TAU + theta + 0.07 * sin(theta + s.y * TAU)
		var v := Vector2(44 * cos(a), 15 * sin(a)).rotated(-0.27 if i % 2 == 0 else 1.23)
		var p := Vector2(675, 216) + v + Vector2(s.z - 0.5, s.w - 0.5) * 4
		var alpha := (0.53 + 0.36 * sin(a)) * (0.63 + 0.34 * sin(a * 3 + s.y * 61))
		_fleck(p, 1.08 + s.w * 1.36, COOL if i % 2 == 0 else WARM, alpha)
	_light(Vector2(675, 216), 24, 24, COOL, 0.39 + 0.2 * sin(theta * 3))
	for i in GLINTS.size():
		var g: Array = GLINTS[i]
		var phase := fposmod(_seconds / PERIOD + float(i) / GLINTS.size() + 0.074 * _samples[i].w, 1.0)
		_blink(Vector2(g[0], g[1]), g[2], WARM, pow(maxf(0.0, cos(phase * TAU)), 28.0))

func _draw_dust(cycle: float, theta: float) -> void:
	for i in 49:
		var s := _samples[111 + i]
		var near_ground := i >= 25
		var u := fposmod(s.w + cycle * (1 + floori(s.y * 2.8)), 1.0)
		var p := Vector2(743 + s.x * 222, 453 + s.z * 96) if near_ground else Vector2(553 + s.x * 245, 216 + s.z * 79)
		p += Vector2(-45, -43) * u if near_ground else Vector2(6, -62) * u
		p += Vector2(5 * sin(s.z * 34 + u * 5 + theta), 2 * cos(theta + s.w * 23))
		_fleck(p, 0.81 + 1.23 * s.y, WARM, 0.86 * sin(PI * u) * (0.81 + 0.19 * cos(3 * theta + s.x * 58)))

func _foam(at: Vector2, w: float, h: float, count: int, cycle: float) -> void:
	for i in count:
		var s := _samples[(int(at.x) + i) % _samples.size()]
		var k := fposmod(s.z + cycle * (8 + floori(s.x * 7)), 1.0)
		var p := at + Vector2((s.y - 0.5) * w + (s.w - 0.5) * k * 12, -h * k * (0.48 + s.w))
		_light(p, 3 + k * h * 0.56, 2 + k * h * 0.42, SKY, 0.25 * sin(PI * k))
		_fleck(p, 0.47 + 0.5 * s.x, SKY, 0.63 * sin(k * PI))
