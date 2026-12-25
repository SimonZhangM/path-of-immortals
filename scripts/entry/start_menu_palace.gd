extends "res://scripts/entry/start_menu_landscape.gd"
## The cloud mask and 43 waterfall strips are baked by tools/start_menu_palace.
const ASSETS := "res://assets/start_menu_palace/"
const WARM := Color(1.0, 0.811, 0.39)
const GLINTS := [[680, 277, 7], [622, 94, 8], [747, 140, 4], [880, 344, 4], [560, 210, 4], [841, 244, 4]]

var _falls: MeshInstance2D
var _water: ShaderMaterial
var _samples: Array[Vector4] = []

func _init() -> void:
	name = "CloudPalace"

func _build() -> void:
	_weather.shader = preload("res://scripts/entry/start_menu_palace.gdshader")
	_weather.set_shader_parameter("fields", load(ASSETS + "fields.png"))
	_water = ShaderMaterial.new()
	_water.shader = preload("res://scripts/entry/start_menu_palace_falls.gdshader")
	_water.set_shader_parameter("randoms", load("res://assets/start_menu_coast/noise.png"))
	_falls = MeshInstance2D.new()
	_falls.name = "Falls"
	_falls.mesh = load(ASSETS + "falls.res")
	_falls.texture = _photo.texture
	_falls.material = _water
	_falls.show_behind_parent = true
	add_child(_falls)
	var rng := RandomNumberGenerator.new()
	rng.seed = 318723
	for i in 125:
		_samples.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

func _fit() -> void:
	super._fit()
	if _falls == null or scale.x <= 0.0 or scale.y <= 0.0: return
	# Fit each lip to its exact source pixels before converting to local space.
	var covered := scale * FRAME
	var source_scale := covered / _photo.texture.get_size()
	_falls.scale = source_scale / scale

func _process(delta: float) -> void:
	super._process(delta)
	_water.set_shader_parameter("seconds", _seconds)

func _draw() -> void:
	if _samples.is_empty(): return
	var cycle := _seconds / PERIOD
	var phase := cycle * TAU
	_gold(48, Rect2(582, 61, 69, 96), Vector2(0, -74), 0.96, 1.92, cycle, 2)
	_gold(33, Rect2(579, 290, 186, 71), Vector2(20, -77), 0.97, 1.9, cycle, 2)
	_gold(34, Rect2(678, 402, 255, 141), Vector2(-33, -83), 0.95, 2.16, cycle, 1)
	_light(Vector2(622, 113), 43, 32, WARM, 0.22 + 0.09 * cos(phase * 4))
	_light(Vector2(679, 307), 17, 30, WARM, 0.32 + 0.12 * sin(phase * 3))
	for i in GLINTS.size():
		var g: Array = GLINTS[i]
		var u := fposmod(cycle + float(i) / GLINTS.size() + 0.074 * _samples[i].w, 1.0)
		_blink(Vector2(g[0], g[1]), g[2], PALE, pow(maxf(0.0, cos(u * TAU)), 28.0))

func _gold(n: int, box: Rect2, wind: Vector2, opacity: float, radius: float, cycle: float, turns: int) -> void:
	var offset := int(box.position.x) % 77
	for i in n:
		var s := _samples[i + offset]
		var count := turns + int(s.y > 0.57)
		var h := cycle * count + s.z
		var u := fposmod(h, 1.0)
		var p := box.position + box.size * Vector2(fposmod(s.x + (floori(h) % count) * 0.382, 1.0), s.w)
		p += wind * u * (0.69 + 0.62 * s.w)
		var ph := s.x * 33
		p += Vector2(sin(ph + cycle * TAU * 2 + 3 * u) * 6 + sin(cycle * TAU * 2 + ph) * 2, cos(ph + cycle * TAU + u * 4) * 4)
		var alpha := sin(PI * u) * (0.78 + 0.22 * cos(cycle * TAU * 3 + ph)) * opacity
		_fleck(p, radius * (0.57 + 0.87 * s.y), WARM, alpha)
