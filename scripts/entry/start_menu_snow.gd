extends "res://scripts/entry/start_menu_landscape.gd"
## Falling snow in the shared landscape frame. Ice and liquid water have
## separate masks, so drifting snow never moves the frozen banks.
const SKY := Color(0.84, 0.942, 1.0)
const GLINTS := [[631, 154, 3.6], [743, 61, 3.7], [890, 141, 3.1], [669, 488, 2.6], [754, 472, 2.3]]
const COUNT := 348
var _samples: Array[Vector4] = []
var _sizes := PackedVector2Array()
var _proximity := PackedFloat32Array()

func _init() -> void:
	name = "SnowCity"

func _build() -> void:
	_weather.shader = preload("res://scripts/entry/start_menu_snow.gdshader")
	_weather.set_shader_parameter("fields", load("res://assets/start_menu_snow/fields.png"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 318723
	for i in COUNT:
		_samples.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	# The size, softness and depth of a flake stay fixed throughout its life.
	for i in COUNT:
		var depth := _samples[i].z * _samples[i].z
		var close := pow(depth, 9.0)
		var radius := 0.88 + 1.31 * depth + 2.18 * close
		var extra := _samples[(i + 149) % COUNT]
		_sizes.append(Vector2(radius, radius * (1.03 + 0.27 * extra.x)))
		_proximity.append(close)

func _draw() -> void:
	if _samples.is_empty(): return
	var cycle := _seconds / PERIOD
	for i in COUNT:
		var s := _samples[i]
		var extra := _samples[(i + 149) % COUNT]
		var depth := s.z * s.z
		var phase := fposmod(cycle + s.w, 1.0)
		var wind := phase * TAU + extra.y * 17.0
		# Wrap beyond the crop and stagger the fades across the twelve seconds.
		var y := fposmod(s.x * 594 + (phase - 0.5) * (123 + 343 * depth) + 2.8 * sin(wind * 2), 594) - 27
		var x := 130 + fposmod(s.y * 896 - (phase - 0.5) * (72 + 114 * depth)
			+ (4 + 10 * depth) * sin(wind + y * 0.014) + 3.7 * sin(y * 0.035 + wind * 1.6), 896)
		var alpha := smoothstep(0.0, 0.091, phase) * (1.0 - smoothstep(0.876, 1.0, phase))
		alpha *= smoothstep(138, 387, x) * (0.60 + 0.36 * extra.w) * (0.87 + 0.13 * sin(wind * 2))
		if alpha < 0.004: continue
		var half_size := _sizes[i]
		var p := Vector2(x, y)
		var close := _proximity[i]
		draw_texture_rect(_core, Rect2(p - half_size, 2 * half_size), false, Color(SKY, alpha * (1 - 0.54 * close)))
		if close > 0.32:
			_light(p, half_size.x * 1.52, half_size.x * 1.7, SKY, close * 0.29 * alpha)

	for i in GLINTS.size():
		var g: Array = GLINTS[i]
		var phase := cycle + float(i) / GLINTS.size() + 0.052 * _samples[i].x
		_blink(Vector2(g[0], g[1]), g[2], SKY, 0.80 * pow(maxf(0.0, cos(phase * TAU)), 62))
