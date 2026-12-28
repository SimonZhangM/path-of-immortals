extends "res://scripts/entry/root_particles/brush.gd"
## Sits on BoardSurface, below the actual item sprites and placement overlay.
const THREAD := Color("ffce91")
const SILK := Color("ffe6a3")
const MINT := Color("69fff0")
const ICE := Color("d3fff2")
const DEEP := Color("0e988d")
const CORNERS := [Vector2(105, 209), Vector2(1148, 209), Vector2(1148, 1034), Vector2(105, 1034)]
const JEWELS := [Vector2(627, 187), Vector2(1174, 609), Vector2(627, 1056), Vector2(78, 609)]
var at := -10.0
var slot := Rect2()
var seams := PackedVector2Array()
var age := -10.0
var jade := false
var rail := Curve2D.new()

func _init() -> void:
	# Trace the centre of the jade inlay and its four rounded cloud finials.
	rail.bake_interval = 2.0
	rail.add_point(Vector2(628, 189))
	rail.add_point(Vector2(1096, 189), Vector2.ZERO, Vector2(38, -4))
	rail.add_point(Vector2(1168, 250), Vector2(0, -60))
	rail.add_point(Vector2(1168, 992), Vector2.ZERO, Vector2(0, 43))
	rail.add_point(Vector2(1097, 1054), Vector2(54, 8))
	rail.add_point(Vector2(154, 1054), Vector2.ZERO, Vector2(-54, 8))
	rail.add_point(Vector2(86, 993), Vector2(0, 50))
	rail.add_point(Vector2(86, 250), Vector2.ZERO, Vector2(0, -60))
	rail.add_point(Vector2(157, 189), Vector2(-38, -4))
	rail.add_point(Vector2(628, 189))

func drop(board: MapLoadoutBoard, cell: Vector2i, dims: Vector2i, now: float) -> void:
	at = now
	var layout := board.layout
	seams.clear()
	if layout.id == "base.board.bag":
		# The raised binding runs 22 source pixels above each cell's lower edge.
		var y := float(layout.y_lines[cell.y + dims.y]) - 22.0
		for x in range(cell.x, cell.x + dims.x):
			var center_x := (float(layout.x_lines[x]) + float(layout.x_lines[x + 1])) * 0.5
			seams.append(Vector2(center_x, y))
		return
	# Both the jade trim and the slot share the source coordinate system.
	var factor := layout.scale_for(board.size)
	var rect := layout.footprint_rect(cell, dims, board.size)
	slot = Rect2((rect.position - layout.art_rect(board.size).position) / factor, rect.size / factor)

func seek(seconds: float, phase: float, on_jade: bool) -> void:
	t = seconds
	age = phase
	jade = on_jade
	visible = jade or seconds - at < 0.29
	if visible: queue_redraw()

func _draw() -> void:
	if jade:
		frame()
		if seams.is_empty() and t - at >= 0.0 and t - at < 1.02: settle_item(t - at)
	else:
		var light := smoothstep(0.03, 0.092, t - at) * (1.0 - smoothstep(0.095, 0.29, t - at))
		var edge := Color(THREAD, 0.0)
		var center := Color(THREAD, 0.53 * light)
		for p in seams:
			draw_polyline_colors([p - Vector2(97, 0), p, p + Vector2(97, 0)], [edge, center, edge], 5.0, true)

func trace(s: float, off: float = 0.0) -> Vector2:
	var loc := fposmod(s, rail.get_baked_length())
	if off == 0.0: return rail.sample_baked(loc)
	var tangent := rail.sample_baked_with_rotation(loc)
	return tangent.origin + tangent.y * off

func run_light(head: float, distance: float, power: float, tint: Color, w: float) -> void:
	if power < 0.02: return
	var line := PackedVector2Array()
	var second := PackedVector2Array()
	for j in 44:
		var q := j / 43.0
		var s := head - (1.0 - q) * distance
		line.append(trace(s, 8.0 * sin(q * 5.5 + t * 1.33)))
		second.append(trace(s, 10.0 * sin(q * 4.0 + t * 1.33 + 0.45) + 4.0))
	silk(line, tint, power, 3.4 * w, true)
	silk(second, ICE, power * 0.76, 1.62 * w, true)
	var tip := line[-1]
	glow(tip, 54.0 * w, tint, power * 0.58)
	star(tip, 22.0 * w, IVORY, power, 0.0, 0.95)
	for i in 19:
		var z := i * 10.241
		var q := fposmod(i * 0.689 + 0.34 * t, 1.0)
		var p := trace(head - q * distance, 18.0 * sin(q * 5.0 + z) + 4.0 * cos(t + z))
		mote(p, (2.55 + 1.38 * cos(z)) * w, tint, power * (1.0 - q) * (0.73 + 0.26 * sin(t * 3.0 + z)))

func frame() -> void:
	var ignite := smoothstep(0.01, 0.34, age) * (1.0 - smoothstep(0.67, 1.46, age))
	var calm := smoothstep(0.55, 1.6, age)
	var length := rail.get_baked_length()
	# On equip the two streams originate at the lower diamond, meeting at the crown.
	if ignite > 0.012:
		var bottom := length * 0.5
		var along := smoothstep(0.04, 1.0, age) * bottom
		for side: float in [-1.0, 1.0]:
			run_light(bottom + along * side, side * minf(580.0, along + 2.0), ignite, MINT, 1.48)
	var cycle := (age - 1.0) * 0.076
	run_light(cycle * length, 331.0, calm * (0.77 + 0.17 * sin(t * 2.1)), SILK, 0.95)
	run_light((cycle + 0.5) * length, 280.0, calm * (0.69 + 0.13 * cos(t * 1.75)), MINT, 0.88)
	for j in 4:
		var p: Vector2 = JEWELS[j]
		var flash := bell(age - [1.0, 0.57, 0.27, 0.57][j], 0.15)
		var s := 0.5 + 0.5 * sin(age * 1.58 + PI * j * 0.5)
		var shine := flash * 0.82 + calm * (0.16 + 0.46 * s * s * s)
		glow(p, 59.0, MINT, shine * 0.78)
		glow(p, 25.0, ICE, shine * 0.79)
		star(p, 23.0 + 19.0 * flash, SILK, shine, 0.0, 1.23)
		filaments(j, ignite, calm)
	for i in 47:
		var z := 17.533 * i
		var q := fposmod(z + t / (3.86 + 0.95 * sin(z)), 1.0)
		var side := -1.0 if i % 2 else 1.0
		var p := Vector2(627.0 + side * (583.0 + 41.0 * cos(z) + 12.0 * sin(z + t * 1.2)), 319.0 + 747.0 * absf(sin(z * 0.377)) - 126.0 * q)
		var opacity := sin(q * PI) * (0.35 + 0.25 * cos(2.6 * t + z)) * (calm + ignite)
		if i % 8 == 0: star(p, 8.9, MINT, opacity, 0.03, 1.4)
		else: mote(p, 2.3 + 1.25 * sin(z), MINT if i % 3 else SILK, opacity)

func filaments(j: int, ignite: float, calm: float) -> void:
	var p: Vector2 = CORNERS[j]
	var direction := Vector2(1.0 if j in [1, 2] else -1.0, -1.0 if j < 2 else 1.0)
	var phase := age * 1.38 + j * PI * 0.5
	var strength := 0.88 * ignite + calm * (0.21 + 0.54 * pow(0.5 + 0.5 * cos(phase), 2.0))
	glow(p, 89.0, MINT, strength * 0.46)
	# Wisps curl clear of the scrollwork, then dissolve before reaching the headings.
	for k in 2:
		var path := PackedVector2Array()
		for i in 32:
			var q := i / 31.0
			var point := Vector2(5, -7).bezier_interpolate(Vector2(109, -29 + 27 * k),
				Vector2(93.0 + 19.0 * sin(phase + 2.0 * q), 71.0 + 21.0 * cos(phase) + k * 13.0),
				Vector2(9.0 + 17.0 * sin(phase), 94.0 + 13.0 * cos(phase + k)), q)
			point += Vector2(11.0 * sin(q * 5.0 + phase), 7.0 * cos(q * 6.0 + phase + 1.0)) * q
			path.append(p + point * direction)
		silk(path, MINT if k == 0 else ICE, strength * (0.77 if k == 0 else 0.41), 2.2 if k == 0 else 1.46)
		for i in 8:
			var q := fposmod(age * 0.36 + 0.174 * i + j * 0.43 + 0.54 * k, 1.0)
			var index := q * 31.0
			var loc := path[int(index)].lerp(path[mini(31, int(index) + 1)], fposmod(index, 1.0))
			loc += radial(phase + i * 7.08) * q * 18.0
			mote(loc, 2.55 + 1.12 * cos(i * 8.0), ICE if i % 3 else SILK, sin(PI * q) * strength)
	star(p + direction * Vector2(17.0, 16.0), 19.0, IVORY, strength * 0.89, 0.08, 1.08)

func settle_item(x: float) -> void:
	# Draw two countertraces along the OUTSIDE of a single- or multi-cell item.
	var a := smoothstep(0.015, 0.12, x) * (1.0 - smoothstep(0.29, 0.87, x))
	var flash := bell(x - 0.155, 0.113)
	var r := slot.grow(-6.0)
	var turn := 22.0
	var mid := r.get_center()
	glow(mid, minf(r.size.x, r.size.y) * 0.96, DEEP, flash * 0.19)
	if a > 0.009:
		var head := smoothstep(0.01, 0.32, x)
		var tail := smoothstep(0.235, 0.655, x)
		for side: float in [-1.0, 1.0]:
			var line := PackedVector2Array()
			for j in 68:
				var q := lerpf(tail, head, j / 67.0)
				var v := Vector2(r.size.x * 0.5, r.size.y * 0.5)
				var d := q * (v.x + v.y) * 2.0
				var h := clampf(d, 0.0, v.x)
				var y := clampf(d - v.x, 0.0, 2.0 * v.y)
				var f := clampf(d - v.x - 2.0 * v.y, 0.0, v.x)
				var knot := Vector2(h - f, v.y - y)
				var inner := v - Vector2.ONE * turn
				var close := knot.clamp(-inner, inner)
				knot = close + (knot - close).normalized() * turn
				line.append(mid + Vector2(knot.x * side, knot.y))
			if head > tail + 0.002:
				draw_polyline(line, Color(DEEP, 0.62 * a), 8.0, true)
				silk(line, MINT, 0.96 * a, 6.0)
				silk(line, ICE, a, 2.54)
				mote(line[-1], 5.0, ICE, a)
		for j in 4:
			var p := mid + Vector2(1.0 if j % 2 else -1.0, 1.0 if j < 2 else -1.0) * (r.size * 0.5 - Vector2.ONE * 6.0)
			var pulse := bell(x - (0.17 if j < 2 else 0.32), 0.109)
			glow(p, 43.0, MINT, 0.72 * pulse)
			star(p, 24.0, ICE, pulse, 0.21, 1.15)
	for i in 29:
		var z := 11.37 * i
		var q := (x - 0.061 - 0.16 * absf(cos(z))) / (0.63 + 0.15 * sin(z))
		if q < 0.0 or q >= 1.0: continue
		var normal := Vector2(1.0 if i % 2 else -1.0, 0.0)
		if i % 3 == 0: normal = Vector2(0.0, 1.0 if i % 2 else -1.0)
		var p := mid + (normal + normal.orthogonal() * 0.86 * sin(z)) * r.size * 0.48
		p += (normal * (26.0 + 18.0 * cos(z * 0.62)) + normal.orthogonal() * 22.0 * cos(z)) * q
		p.y -= 81.0 * q
		var opacity := sin(PI * sqrt(q))
		glow(p, 11.0, DEEP, opacity * 0.55)
		if i % 7 == 0: star(p, 10.0, ICE, opacity, 0.17)
		else: mote(p, 2.64 + 1.29 * sin(z * 0.91), MINT if i % 3 else ICE, opacity)
