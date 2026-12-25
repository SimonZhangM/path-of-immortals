extends "res://scripts/entry/start_menu_landscape.gd"
## Embers rise from the painted shelves and circle the mouth of the rift.
const TO_FRAME := FRAME / Vector2(2787, 1568)
const COAL := Color(1.0, 0.194, 0.044)
const FLAME := Color(1.0, 0.59, 0.115)
const AMBER := Color(1.0, 0.428, 0.085)
const RIFT := Color(1.0, 0.245, 0.086)
const SPARK := Color(1.0, 0.74, 0.37)
# Centre x and y, horizontal spread, rise. Coordinates are in source pixels.
const SOURCES := [
	[1953, 1234, 48, 140], [2180, 1276, 91, 109], [2364, 1366, 83, 166], [2579, 1451, 89, 197],
	[1907, 1517, 92, 182], [2687, 1227, 68, 150], [2461, 1176, 52, 102], [1743, 1550, 65, 159],
	[1350, 1311, 60, 118], [1394, 1187, 76, 102], [1652, 1080, 30, 114], [1610, 1159, 72, 99],
	[2073, 1032, 84, 95], [2157, 998, 55, 92], [1946, 934, 82, 96], [1653, 854, 74, 86],
	[2201, 624, 39, 81], [2521, 748, 74, 93], [2649, 787, 73, 81], [2119, 796, 65, 92],
	[1724, 888, 121, 83], [1275, 737, 46, 71], [1772, 618, 127, 68], [2003, 677, 106, 72],
]

var _samples: Array[Vector4] = []
var _origins := PackedVector2Array()

func _init() -> void:
	name = "LavaRift"

func _build() -> void:
	_weather.shader = preload("res://scripts/entry/start_menu_lava.gdshader")
	_weather.set_shader_parameter("fields", load("res://assets/start_menu_lava/fields.png"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 318723
	for i in 309:
		_samples.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	for i in 116:
		var s: Array = SOURCES[i % SOURCES.size()]
		var spread := Vector2(s[2] * (_samples[i].z - 0.5) * 1.72, (_samples[i + 134].w - 0.5) * 26.0)
		_origins.append(Vector2(s[0], s[1]) + spread)

func _draw() -> void:
	if _samples.is_empty(): return
	var cycle := _seconds / PERIOD
	_draw_embers(cycle)
	_draw_rift(cycle)
	_draw_shaft(cycle)

func _draw_embers(cycle: float) -> void:
	for i in _origins.size():
		var a := _samples[i]
		var b := _samples[i + 134]
		var s: Array = SOURCES[i % SOURCES.size()]
		var lives := 3 if b.x > 0.42 else 2
		var elapsed := a.x + cycle * lives
		var u := fposmod(elapsed, 1.0)
		# Change the path on each rise, and return to the same path at the loop.
		var lap := floori(elapsed) % lives
		var depth := smoothstep(540.0, 1490.0, float(s[1]))
		var wave := TAU * (a.w + u * (0.61 + 0.53 * b.z)) + lap * 1.97
		var distance := float(s[3]) * (0.63 + 0.71 * a.y)
		var p := _origins[i] + Vector2(
			(10.0 + 41.0 * b.y) * u + (5.0 + 13.0 * depth) * sin(wave) + 3.0 * sin(2.5 * wave),
			-distance * (1.31 * u - 0.31 * u * u) + 4.0 * sin(1.7 * wave))
		var brightness := smoothstep(0.0, 0.17, u) * (1.0 - smoothstep(0.52, 1.0, u))
		brightness *= (0.69 + 0.23 * sin(wave * 3.0) + 0.08 * sin(wave * 7.0)) * (0.64 + 0.36 * depth)
		var radius := (0.65 + 0.91 * pow(b.z, 2.0)) * (0.63 + 0.61 * depth) * (1.1 - 0.33 * u)
		var tone := COAL.lerp(FLAME, (1.0 - u) * (0.41 + 0.58 * b.y))
		_fleck(p * TO_FRAME, radius, tone, brightness, 1.91)
		if i % 7 == 0:
			_light(p * TO_FRAME, radius * 4.2, radius * 5.7, COAL, brightness * 0.33)

func _draw_rift(cycle: float) -> void:
	for i in 68:
		var a := _samples[i + 185]
		var u := fposmod(cycle * (2 if i % 3 else 1) + a.z, 1.0)
		var r := 19.0 + (172.0 + a.w * 43.0) * pow(1.0 - u, 1.4)
		var angle := a.x * TAU + u * (3.4 + a.y * 1.7) + 5.3 * u * u
		var bright := smoothstep(0.01, 0.22, u) * (1.0 - smoothstep(0.74, 0.99, u))
		bright *= (0.69 + 0.25 * sin(angle)) * (0.81 + 0.19 * cos(angle * 5.0 + a.w * 11.0))
		_fleck(_orbit(r, angle), 0.78 + 0.79 * a.w, RIFT, bright)
		if a.w > 0.65:
			for tail in range(1, 4):
				_light(_orbit(r, angle - 0.018 * tail), 2.34, 1.47, COAL, bright * (0.59 - 0.12 * tail))
	var beat := pow(0.5 + 0.5 * cos(cycle * TAU * 3.0 - 0.72), 5.0)
	var centre := Vector2(2204, 499) * TO_FRAME
	_light(centre, 19, 11, AMBER, 0.23 + 0.23 * beat)
	_light(centre, 42, 3.8, COAL, 0.15 + 0.15 * beat)

func _orbit(r: float, angle: float) -> Vector2:
	return Vector2(2204.0 + r * cos(angle), 499.0 - r * 0.133 + 0.355 * r * sin(angle)) * TO_FRAME

func _draw_shaft(cycle: float) -> void:
	# Follow the painted ray and fade below the suspended rock.
	for i in 14:
		var a := _samples[i + 295]
		var u := fposmod(cycle * (3 + i % 2) + a.w, 1.0)
		var h := 494.0 - u * 424.0
		var x := 2202.32 + h * 0.00457 + (5.0 + 7.0 * a.z) * sin(a.x * TAU + u * 5.0) * (1.0 - 0.54 * u)
		var alpha := sin(PI * u) * (0.47 + 0.36 * a.y) * smoothstep(132.0, 153.0, h)
		_light(Vector2(x, h) * TO_FRAME, 1.26, 2.93, SPARK, alpha)
