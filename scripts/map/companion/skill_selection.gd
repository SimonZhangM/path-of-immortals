extends Control
## Draw behind the selected skill so the icon masks the ends of the gold trails.

const GOLD := Color("ffbf58")
const LIGHT := Color("fff1b9")
const RADIUS := 74.0
var age := 0.0
var animated := true

func sample_time(seconds: float) -> void:
	age = seconds
	queue_redraw()

func _draw() -> void:
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * (size.x / 163.0))
	var pulse := 0.80 + 0.16 * sin(age * TAU / 3.2) + 0.36 * exp(-age * 3.0) if animated else 0.8
	var diamond := PackedVector2Array([Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT])
	for i in 11:
		var edge := PackedVector2Array()
		for v in diamond:
			edge.append(v * (RADIUS + i * 1.35))
		draw_polyline(edge, Color(GOLD, pulse * 0.23 * exp(-i * 0.29)), 5.0, true)
	if not animated: return
	for direction: float in [-1.0, 1.0]:
		var t := age + (1.18 if direction < 0 else 0.0)
		_sweep(direction, t, 0)
		_sweep(direction, t, 1)
		_dust(direction, t)
	if age < 1.0:
		_first_sparks()

func _point(u: float, lane: int, t: float) -> Vector2:
	var lift := 2.5 * sin(t * 1.9 + lane)
	return Vector2(-94 + lane * 9, -24 - lane * 18).bezier_interpolate(
		Vector2(-72, -52 - lane * 8 + lift), Vector2(-31, -49 - lane * 13 + lift),
		Vector2(-4, -55 - lane * 8), u)

func _sweep(direction: float, t: float, lane: int) -> void:
	var head := fposmod(t / (2.85 + 0.35 * lane) + lane * 0.41, 1.0)
	var pos := PackedVector2Array()
	var haze := PackedColorArray()
	var core := PackedColorArray()
	for i in 29:
		var u := i / 28.0
		var tail := exp(-absf(u - head) * (6.0 if u < head else 36.0))
		var a := sin(PI * u) * (0.27 + 0.65 * tail) * (1.0 - lane * 0.35)
		pos.append(direction * _point(u, lane, t))
		haze.append(Color(GOLD, a * 0.14))
		core.append(Color(LIGHT, a))
	draw_polyline_colors(pos, haze, 5.0, true)
	draw_polyline_colors(pos, core, 1.0, true)
	_spark(direction * _point(head, lane, t), sin(PI * head), 1.55 - lane * 0.45)

func _dust(direction: float, t: float) -> void:
	for i in 10:
		var seed := fposmod(i * 0.618 + direction * 0.15, 1.0)
		var life := fposmod(t / (1.35 + seed * 1.45) + i * 0.327, 1.0)
		var p := _point(0.10 + seed * 0.6, i % 2, t)
		p.x += 16.0 * life + sin(life * PI + i) * 4.0
		if i % 3 == 0:
			p.y = 26.0 + seed * 23.0
		p.y -= 17.0 * life
		_spark(direction * p, pow(sin(PI * life), 2.0), 0.72 + seed * 0.68)

func _first_sparks() -> void:
	for i in 16:
		var life := clampf((age - 0.11 - (i % 3) * 0.06) / 0.77, 0.0, 1.0)
		var v := Vector2.from_angle(i * TAU / 16.0 + 0.11)
		var r := RADIUS / (absf(v.x) + absf(v.y))
		_spark(v * (r + (1.0 - pow(1.0 - life, 2.0)) * (13 + i % 4 * 4)), sin(PI * life), 1.3)

func _spark(p: Vector2, opacity: float, radius: float) -> void:
	if opacity < 0.04: return
	for j in range(4, 0, -1):
		draw_circle(p, radius * (1.0 + j * 1.35), Color(GOLD, opacity * 0.14 / j), true, -1, true)
	draw_circle(p, radius, Color(LIGHT, opacity), true, -1, true)
