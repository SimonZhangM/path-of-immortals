extends "res://scripts/entry/root_particles/brush.gd"
## A pair of upper and lower wings hinged about the thorax. Coordinates are
## projected through an oblique view, with independent flap, tilt and heading.
const FORE := [Vector2(1, -2), Vector2(5, -8), Vector2(11, -13), Vector2(17, -16),
	Vector2(20, -16.5), Vector2(21, -15), Vector2(21, -11), Vector2(20, -7),
	Vector2(18, -3), Vector2(15, 0), Vector2(11, 2), Vector2(5, 2)]
const HIND := [Vector2(1, 0), Vector2(12, -1), Vector2(16, 2), Vector2(16, 5),
	Vector2(15, 7), Vector2(14, 7.6), Vector2(13, 10), Vector2(11, 10.8),
	Vector2(8.7, 14.7), Vector2(8, 11.7), Vector2(5.5, 12), Vector2(3, 10), Vector2(1, 6)]
const JADE := Color("55ebe8")
const PEARL := Color("fffad7")
const SUNLIGHT := Color("ffe497")
var spirit := false
var _forward := Vector2.ZERO
var _lateral := Vector2.ZERO
var _center := Vector2.ZERO
var _opacity := 1.0
var _size := 1.0

func _flight_path(s: float, flutter := true) -> Vector2:
	var perch := Vector2(1023, 463.5) if spirit else Vector2(933, 636.5)
	var p: Vector2
	if s < 2.45:
		var u := clampf(s / 2.45, 0.0, 1.0)
		if spirit:
			p = Vector2(1194, 342).bezier_interpolate(Vector2(1160, 246), Vector2(1020, 223), Vector2(1042, 310), u)
		else:
			p = Vector2(1217, 789).bezier_interpolate(Vector2(1118, 758), Vector2(1212, 612), Vector2(1118, 618), u)
	elif s < 5.05:
		var u := (s - 2.45) / 2.6
		u = lerpf(u, 1.0 - pow(1.0 - u, 1.65), 0.5)
		if spirit:
			p = Vector2(1042, 310).bezier_interpolate(Vector2(1060, 386), Vector2(1133, 387), perch, u)
		else:
			p = Vector2(1118, 618).bezier_interpolate(Vector2(1047, 621), Vector2(1019, 524), perch, u)
	elif s < 7.85:
		return perch
	elif s < 10.5:
		var u := (s - 7.85) / 2.65
		if spirit:
			p = perch.bezier_interpolate(Vector2(961, 388), Vector2(915, 360), Vector2(960, 277), u)
		else:
			p = perch.bezier_interpolate(Vector2(902, 549), Vector2(1092, 497), Vector2(1103, 432), u)
	else:
		var u := clampf((s - 10.5) / 2.8, 0.0, 1.0)
		if spirit:
			p = Vector2(960, 277).bezier_interpolate(Vector2(992, 215), Vector2(1113, 226), Vector2(1150, 133), u)
		else:
			p = Vector2(1103, 432).bezier_interpolate(Vector2(1117, 355), Vector2(938, 359), Vector2(909, 242), u)
	if not flutter: return p
	var flying := 1.0 - smoothstep(4.08, 5.05, s) + smoothstep(7.85, 8.48, s)
	return p + flying * Vector2(7.0 * sin(s * 6.41) + 3.0 * cos(s * 9.8), 7.2 * sin(s * 7.2) + 2.2 * cos(s * 13.8))

func _draw() -> void:
	var s := t
	_opacity = smoothstep(0.0, 0.72, s) * (1.0 - smoothstep(12.12, 13.3, s))
	var hold := smoothstep(4.47, 5.05, s) * (1.0 - smoothstep(7.85, 8.48, s))
	_center = _flight_path(s)
	_size = (0.75 + 0.35 * smoothstep(1.6, 4.98, s) - 0.46 * smoothstep(8.3, 13.3, s)) * (1.06 if spirit else 1.0)
	if spirit:
		_dust_trail(s)
	if _opacity < 0.001: return
	var speed := _flight_path(s + 0.31, false) - _flight_path(s - 0.31, false)
	var yaw := lerp_angle(atan2(speed.y / 0.65, speed.x), PI + 0.54, hold)
	var tilt := 0.14 * sin(4.72 * s) * (1.0 - hold)
	var beat := TAU * 4.25 * s + 1.12 * sin(s * 4.11) + 0.37 * sin(s * 9.65)
	var glide := 0.55 * bell(s - 2.53, 0.25) + 0.52 * bell(s - 10.67, 0.32)
	var flap := lerpf(0.51 + 0.79 * (1.0 - glide) * sin(beat), 1.01 + 0.31 * cos(4.97 * s) + 0.092 * sin(s * 8.05), hold)
	_forward = Vector2(cos(yaw), 0.64 * sin(yaw)) * _size
	if hold > 0.0:
		var below := _center + Vector2(0, 5)
		draw_line(below - Vector2(8, 0), below + Vector2(8, 0), Color("693828", hold * 0.30), 2.3, true)
		if spirit:
			glow(below, 26.0, JADE, 0.21 * hold)
			star(below, 9.0, PEARL, 0.76 * bell(s - 5.22, 0.29), 0.0, 1.24)
		for k in [-1, 1]:
			draw_line(_center + _forward * k, _center + Vector2(k * 3.0, 4.4), Color("63391d", 0.74 * hold), 0.71, true)
	var side := 1.0 if cos(yaw) < 0.0 else -1.0
	if spirit:
		glow(_center, 45.0 * _size, JADE, _opacity * (0.21 + 0.12 * hold))
	# Draw the far wing pair first so the near pair can close over the body.
	for sign1: float in [side, -side]:
		var a := flap + sign1 * tilt
		_lateral = (Vector2(-sin(yaw), 0.64 * cos(yaw)) * sign1 * cos(a) + Vector2(0, -0.768 * sin(a))) * _size
		_wing(HIND, false, a)
		_wing(FORE, true, a)
		if sign1 == side:
			_body()

func _body() -> void:
	var body := Color("144858" if spirit else "49260f", _opacity)
	var head := _center + _forward * 4.4
	draw_line(_center - _forward * 7.0, head, body, 2.25 * _size, true)
	draw_line(_center - _forward * 5.0, head, Color(PEARL, _opacity * 0.78), 0.73 * _size, true)
	draw_circle(head, 1.65 * _size, body, true, -1, true)
	for j in [-1, 1]:
		var end := head + _forward * 6.2 + _forward.orthogonal() * float(j) * 3.6 + Vector2(0, -2.0)
		draw_line(head, end, body, 0.63, true)
		draw_circle(end, 0.72 * _size, body, true, -1, true)

func _wing(outline: Array, fore: bool, a: float) -> void:
	var rim := Color("1e6479" if spirit else "64330f", _opacity)
	var base := Color("479bae" if spirit else "e18421", _opacity)
	var field := Color("7cfff3" if spirit else "ffce50").lerp(PEARL, 0.28 + 0.23 * cos(a))
	field.a = _opacity
	var inset := 0.89 if fore else 0.92
	var root := _center - _forward * (0.94 if fore else 2.25)
	var prev: Vector2
	for i in outline.size():
		var q: Vector2 = outline[i]
		var tip := root + _lateral * q.x - _forward * q.y
		if i > 0:
			var l := root.lerp(prev, inset)
			var r := root.lerp(tip, inset)
			draw_primitive([root, l, r], [base, field, field], [])
			draw_primitive([l, prev, tip, r], [rim, rim, rim, rim], [])
			draw_line(prev, tip, Color(PEARL, _opacity * (0.94 if spirit else 0.46)), 0.72, true)
			if i % 2 == 1:
				draw_line(root.lerp(l, 0.13), l, Color(rim, 0.41 * _opacity), 0.57, true)
			if i >= 3 and i <= 8:
				draw_circle(root.lerp(prev, 0.935), 0.66 * _size, Color(PEARL, _opacity), true, -1.0, true)
			if i == 5 or i == 7:
				draw_circle(root.lerp(prev, 0.76), 1.07 * _size, Color(rim, _opacity * 0.87), true, -1.0, true)
		prev = tip

func _dust_trail(s: float) -> void:
	for i in 17:
		var u := fposmod(0.69 * s + i * 0.618, 1.0)
		var then := s - u * 1.41
		var a := smoothstep(0.32, 1.3, then) * (1.0 - smoothstep(12.15, 13.38, then))
		a *= sin(PI * u) * (1.0 - 0.78 * smoothstep(5.0, 5.81, then) * (1.0 - smoothstep(7.66, 8.3, then)))
		a *= 1.0 - smoothstep(13.32, 14.0, s)
		var p := _flight_path(then) + Vector2(10.0 * sin(4.7 * i + u * 4.0), 7.0 * cos(2.45 * i) - 11.0 * u)
		mote(p, 1.35 + 0.67 * sin(3.8 * i), JADE if i % 3 else SUNLIGHT, a * 0.91)
		if i % 7 == 0: star(p, 7.0 * a, PEARL, 0.89 * a, 0.15, 1.33)
	# Scales released on takeoff hang above the finger briefly.
	for i in 6:
		var u := clampf((s - 7.84 - 0.07 * i) / 1.46, 0.0, 1.0)
		var p := _flight_path(7.0) + Vector2(24.0 * sin(i * 2.4) * u, -(17.0 + i * 7.0) * u)
		mote(p, 1.38 + 0.44 * cos(3.0 * i), JADE if i % 2 else PEARL, 0.84 * sin(PI * u))
