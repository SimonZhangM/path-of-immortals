extends "rim.gd"
## All coordinates in each panel's own source pixels. Only BoardSurface and the
## background receive paint. Retained item sprites are drawn unmodified above them.
const FROST := Color("95e8ff")
const DUSK := Color("8c95ff")
const SUN := Color("ffb057")
const ROSE := Color("ff7357")
const DEW := Color("65ffac")
const STARLIGHT := Color("fff2ac")
const SIDES := [-1.0, 1.0]
const PATHS := {
	2: [Vector2(627, 156), Vector2(344, 156), Vector2(169, 157), Vector2(108, 163), Vector2(83, 217), Vector2(82, 680),
		Vector2(82, 1150), Vector2(89, 1223), Vector2(133, 1267), Vector2(210, 1275), Vector2(627, 1275)],
	3: [Vector2(627, 152), Vector2(548, 130), Vector2(476, 137), Vector2(405, 173), Vector2(190, 157), Vector2(102, 145),
		Vector2(58, 194), Vector2(65, 291), Vector2(64, 600), Vector2(64, 974), Vector2(57, 1044), Vector2(106, 1090),
		Vector2(215, 1095), Vector2(402, 1077), Vector2(533, 1091), Vector2(627, 1091)],
	4: [Vector2(627, 132), Vector2(531, 128), Vector2(440, 170), Vector2(306, 123), Vector2(213, 98), Vector2(110, 172),
		Vector2(61, 230), Vector2(87, 354), Vector2(81, 646), Vector2(89, 926), Vector2(62, 1069), Vector2(89, 1162), Vector2(83, 1236)],
	5: [Vector2(627, 201), Vector2(528, 180), Vector2(435, 220), Vector2(307, 182), Vector2(198, 244), Vector2(87, 282),
		Vector2(62, 365), Vector2(67, 719), Vector2(67, 1099), Vector2(63, 1188), Vector2(125, 1232),
		Vector2(240, 1292), Vector2(349, 1264), Vector2(627, 1256)],
	6: [Vector2(543, 157), Vector2(474, 108), Vector2(422, 115), Vector2(322, 135), Vector2(264, 126), Vector2(144, 174),
		Vector2(61, 192), Vector2(43, 249), Vector2(52, 325), Vector2(91, 409), Vector2(43, 517), Vector2(90, 642), Vector2(59, 713),
		Vector2(85, 780), Vector2(37, 906), Vector2(88, 1038), Vector2(34, 1138), Vector2(72, 1212), Vector2(115, 1258),
		Vector2(176, 1247), Vector2(279, 1293), Vector2(395, 1247), Vector2(465, 1265), Vector2(543, 1232)]
}
const AXIS := [627.0, 627.0, 627.0, 627.0, 627.0, 627.0, 543.0]
const ACCENTS := [THREAD, MINT, FROST, DEW, SUN, ICE, STARLIGHT]
var tier := 0
var course: Curve2D
var dist := 0.0
var half_x := 627.0

func change(id: int) -> void:
	tier = id
	at = -10.0
	half_x = AXIS[id]
	if PATHS.has(id):
		course = curve(PATHS[id])
		dist = course.get_baked_length()

func curve(knots: Array) -> Curve2D:
	var c := Curve2D.new()
	c.bake_interval = 2.0
	for k in knots.size():
		var p: Vector2 = knots[k]
		var handle: Vector2 = (knots[mini(k + 1, knots.size() - 1)] - knots[maxi(k - 1, 0)]) / 6.0
		c.add_point(p, -handle, handle)
	return c

func reflect(p: Vector2, side: float) -> Vector2:
	return Vector2(half_x + side * (half_x - p.x), p.y)

func loc(s: float, side: float, offset := 0.0) -> Vector2:
	var tr := course.sample_baked_with_rotation(clampf(s, 0.0, dist))
	return reflect(tr.origin + tr.y * offset, side)

func flare(p: Vector2, c: Color, r: float, power: float, tilt := 0.0) -> void:
	if power < 0.014: return
	glow(p, 2.42 * r, c, power * 0.47)
	glow(p, 0.88 * r, c, power * 0.64)
	star(p, r, IVORY, power, tilt, 1.18)

func streak(s: float, side: float, tail: float, c: Color, gain: float, w: float, drift := 0.0) -> void:
	if gain < 0.02: return
	var head := clampf(s, 0.0, dist)
	var begin := clampf(s - tail, 0.0, dist)
	if absf(head - begin) < 2.0: return
	var line := PackedVector2Array()
	var twin := PackedVector2Array()
	for i in 52:
		var q := i / 51.0
		var u := lerpf(begin, head, q)
		var d := drift * sin(u * 0.016 - age * 2.0)
		line.append(loc(u, side, d))
		twin.append(loc(u, side, d + 12.0 * sin(5.6 * q + age * 2.7) * (1.0 - q)))
	silk(line, c, gain, w * 2.2, true)
	silk(twin, IVORY, gain * 0.85, w * 0.86, true)
	flare(line[-1], c, 11.0 * w, gain)
	for i in 18:
		var q := fposmod(i * 0.3819 + 0.55 * age, 1.0)
		var p := loc(lerpf(head, begin, q), side, (10.0 + 17.0 * q) * sin(i * 17.42 + q * 4.0))
		mote(p, 1.9 + 1.3 * cos(i * 2.4), c, gain * sin(q * PI))

func spark_ring(p: Vector2, r: float, c: Color, energy: float, n: int, phase: float) -> void:
	if energy < 0.025: return
	for i in n:
		var z := i * 12.771
		var q := fposmod(phase + i * 0.382, 1.0)
		var pt := p + radial(i * 2.4 + sin(z) * q * 0.45) * r * (0.2 + 0.78 * q) * (0.73 + 0.24 * sin(z * 4.0))
		var b := energy * sin(PI * q)
		if i % 6 == 0: star(pt, 12.0, c, b, 0.1)
		else: mote(pt, 2.1 + 1.3 * cos(z), c, b)

func ring_slice(p: Vector2, r: Vector2, head: float, span: float, c: Color, power: float, w: float, tilt := 0.0) -> void:
	if power < 0.012: return
	var arc := PackedVector2Array()
	for i in 57:
		var unit := radial(head - (1.0 - i / 56.0) * span)
		arc.append(p + (r * unit).rotated(tilt))
	silk(arc, c, power, w)

func gem(p: Vector2, r: float, c: Color, a: float, angle: float) -> void:
	if a < 0.01: return
	glow(p, r * 2.7, c, 0.34 * a)
	glow(p, r, c, 0.39 * a)
	star(p + radial(angle) * r * 0.57, r * 0.46, IVORY, 0.81 * a, 0.06, 1.26)
	ring_slice(p, Vector2.ONE * r * 0.84, angle, PI * 0.86, IVORY, a * 0.87, 1.49)

func frame() -> void:
	match tier:
		1: super.frame()
		2: wind()
		3: dew()
		4: sunset()
		5: clouds()
		6: heavens()

func settle_item(x: float) -> void:
	super.settle_item(x)
	if tier < 2: return
	var r := slot.grow(-10.0)
	for side: float in SIDES:
		for y: float in SIDES:
			var p := r.get_center() + r.size * Vector2(side, y) * 0.5
			flare(p, ACCENTS[tier], 18.0, bell(x - (0.16 if y > 0 else 0.31), 0.14) * 0.82, 0.12)

# The pole star condenses inside the green jade. Two asymmetric arms stay inside
# the original highlight and bezel, with different periods for the stellar dust.
func galaxy(p: Vector2, r: float, strength: float, phase: float) -> void:
	if strength < 0.01: return
	ParticleDot.draw(self, p, r, Color("102757", strength * 0.45))
	glow(p, r * 1.56, MINT, strength * 0.5)
	for j in 4:
		var pts := PackedVector2Array()
		for i in 35:
			var u := i / 34.0
			var turn := phase + PI * j + 3.7 * u + 0.45 * floorf(j / 2.0)
			pts.append(p + radial(turn) * r * (0.07 + 0.88 * u))
		silk(pts, FROST if j < 2 else DUSK, (0.78 if j < 2 else 0.47) * strength, r * 0.044)
	for i in 28:
		var z := float(i) * 2.39996
		var u := 0.21 + 0.69 * absf(cos(z * 0.37))
		var b := 0.58 + 0.4 * cos(age * 3.0 + z)
		var dot := p + radial(z + phase * (1.18 - 0.36 * u)) * u * r
		ParticleDot.draw(self, dot, 1.03 + b * 0.65, Color(IVORY, strength * b))
	flare(p, STARLIGHT, r * 0.46, strength * (0.81 + 0.18 * sin(age * 2.66)), 0.06)

func heaven_arc(side: float, power: float) -> void:
	# Concentric celestial tracks only outside the raised frame.
	for j in 3:
		var arc := PackedVector2Array()
		var theta := age * (0.18 + 0.04 * j) + j * 2.34
		var x0 := 594.0 + j * 34.0
		var radius := Vector2(x0, 782.0 + 38.0 * j)
		for i in 89:
			var v := (i / 88.0 - 0.5) * 1.26
			arc.append(Vector2(543.0, 701.0) + Vector2(side, 1.0) * radial(v) * radius)
		var hue := FROST if j != 1 else STARLIGHT
		silk(arc, hue, power * (0.39 if j != 2 else 0.19), 0.62)
		for k in 17:
			var q := fposmod(k * 0.61803 + theta * (0.31 if j != 1 else -0.28) * side, 1.0)
			var v := (q - 0.5) * 1.26
			var star_p := Vector2(543.0, 701.0) + Vector2(side, 1.0) * radial(v) * radius
			var a := sin(q * PI) * power * (0.55 + 0.45 * cos(k * 13.142 + age * 1.98 + j))
			if k % 4 == 0:
				star(star_p, 13.0 + 4.0 * cos(k), hue, a)
			else: mote(star_p, 1.8 + 0.58 * cos(k * 2.0), hue, a)
		var q := fposmod(theta * 0.57 + 0.32 + side * 0.2, 1.0)
		var dir := 1.0 if j != 1 else -1.0
		var head := int(q * 87.0) if dir > 0 else 87 - int(q * 87.0)
		var seg := arc.slice(maxi(0, head - 14), head + 1) if dir > 0 else arc.slice(head, mini(89, head + 15))
		if dir < 0: seg.reverse()
		var shine := power * sin(PI * q)
		if seg.size() >= 2: silk(seg, hue, shine, 1.31, true)
		flare(arc[head], hue, 13.0, shine)

func heavens() -> void:
	var pole := Vector2(543.0, 157.0)
	var base := Vector2(543.0, 1232.0)
	var lit := smoothstep(0.02, 0.26, age)
	var hit := bell(age - 0.61, 0.16)
	var pulse := bell(age - 1.23, 0.16)
	var end := bell(age - 1.86, 0.21)
	var sustain := smoothstep(1.31, 2.25, age)
	var calm := 0.63 + 0.21 * cos(age * 1.26)
	var sky := smoothstep(0.37, 0.92, age) * (0.65 + 0.37 * bell(age - 1.32, 0.51) + 0.1 * cos(age * 1.46))
	var descent := smoothstep(0.135, 0.61, age)
	var north := Vector2(543.0, lerpf(-49.0, 157.0, descent))
	# Converging cold and warm curves under a single brilliant star.
	if age < 0.9:
		var light := lit * (1.0 - smoothstep(0.55, 0.9, age))
		for side: float in SIDES:
			var path := PackedVector2Array()
			for i in 36:
				var q := i / 35.0
				var f := minf(1.0, q * (0.34 + descent))
				path.append(north + Vector2(side * 26.0 * sin(f * 4.2) * f, -(north.y + 54.0) * f))
			path.reverse()
			silk(path, FROST, light, 2.8, true)
		glow(north, 92.0, DUSK, 0.74 * light)
		star(north, 46.0, STARLIGHT, light, 0.0, 1.52)
		star(north, 28.0, FROST, light, 0.785, 1.0)
	for side: float in SIDES:
		heaven_arc(side, sky)
		var ear := reflect(Vector2(59, 713), side)
		var progress := smoothstep(0.53, 1.91, age)
		var length := progress * dist
		var burst := smoothstep(0.53, 0.71, age) * (1.0 - smoothstep(1.77, 2.12, age))
		streak(length, side, 422.0, STARLIGHT, burst, 2.85, 3.0)
		streak(length - 74.0, side, 360.0, FROST, burst * 0.91, 1.91, 12.0)
		gem(ear, 26.0, FROST, 0.96 * pulse + 0.79 * sustain * calm, side * age * 1.17)
		flare(ear, STARLIGHT, 51.0, pulse)
		spark_ring(ear, 93.0, FROST, pulse * 0.91, 27, age * 0.98)
		for p: Vector2 in [Vector2(67.0, 511.0), Vector2(46.0, 135.0), Vector2(98.0, 1252.0)]:
			var a := sky * pow(0.5 + 0.5 * sin(age * 1.81 + side + p.y * 0.02), 2.0)
			flare(reflect(p, side), FROST, 23.0, 0.86 * a)
		for j in 2:
			var q := fposmod((age - 1.96) * 0.14 + j * 0.5 + 0.17 * side, 1.0)
			streak(dist * q, side, 260.0, FROST if j == 0 else STARLIGHT, sustain * sin(q * PI) * 0.86, 1.85, 5.0)
	galaxy(pole, 35.0, smoothstep(0.52, 0.79, age), age * 0.6)
	galaxy(base, 30.0, smoothstep(1.72, 2.04, age) * 0.86, -age * 0.43)
	for j in 2:
		var p := pole if j == 0 else base
		var hot := hit if j == 0 else end
		var offset := age - (0.61 if j == 0 else 1.86)
		flare(p, STARLIGHT, 77.0, hot)
		spark_ring(p, 111.0, STARLIGHT, hot, 37, offset * 1.15)
		var flash := bell(offset - 0.106, 0.16)
		for side: float in SIDES:
			var r := 38.0 + 66.0 * smoothstep(-0.04, 0.4, offset)
			ring_slice(p, Vector2(r, r * 0.62), age * 3.0 + side * PI * 0.5, 2.94, FROST, flash * 0.95, 1.65, side * 0.36)
		var angle := age * 0.85 * (1.0 if j == 0 else -1.0)
		ring_slice(p, Vector2(79.0, 24.0), angle, 4.52, STARLIGHT, calm * sustain, 1.1, 0.28)
	if age > 1.74 and age < 2.33:
		var q := smoothstep(1.78, 2.04, age)
		var dst := base + Vector2(0, 141.0 * q)
		silk([base, base.lerp(dst, 0.5), dst], FROST, bell(age - 1.985, 0.137), 4.5, true)
		flare(dst, STARLIGHT, 28.0, bell(age - 2.0, 0.125))

# A folded leaf catches the light on one face while rolling along the breeze.
func leaf(p: Vector2, heading: float, roll: float, len: float, power: float) -> void:
	if power < 0.02: return
	var v := radial(heading) * len
	var w := v.orthogonal() * (0.05 + 0.25 * cos(roll))
	var tip := p + v * 0.94
	var heel := p - v
	var mid := p + 0.26 * w
	var pale := Color("d6ffaf", power)
	var green := Color("48dab7", power)
	glow(p, len * 2.0, MINT, power * 0.43)
	draw_primitive([heel, p - v * 0.26 + w, tip, mid], [green, pale, pale, green], [])
	draw_primitive([heel, mid, tip, p + v * 0.19 - w], [green, green, pale, green], [])
	draw_line(heel, tip, Color(IVORY, 0.83 * power), 0.96, true)

func drift_line(q: float, j: int, phase: float) -> Vector2:
	var p := Vector2(-15.0, 258.0 + j * 13.0).bezier_interpolate(Vector2(216.0, -21.0 + j * 29.0), Vector2(993.0, -2.0 + j * 56.0), Vector2(1294.0, 210.0 - j * 11.0), q)
	p.y += (59.0 + 13.0 * j) * sin(6.28 * q + phase + j * 0.49) * sin(PI * q)
	return p

func veil(line: PackedVector2Array, c: Color, power: float, r: float) -> void:
	if power < 0.012: return
	var base := line[0]
	var last := line[1] - base
	var prev := last.orthogonal().normalized()
	var alpha0 := Color(c, 0.0)
	var center0 := alpha0
	for i in range(1, line.size()):
		var p := line[i]
		var n := (line[mini(i + 1, line.size() - 1)] - line[i - 1]).orthogonal().normalized()
		var strength := sin(PI * i / (line.size() - 1.0))
		var center := Color(c, power * strength)
		for side: float in SIDES:
			draw_primitive([base, p, p + n * r * side, base + prev * r * side], [center0, center, alpha0, alpha0], [])
		base = p
		prev = n
		center0 = center

func wind() -> void:
	var calm := smoothstep(0.84, 1.74, age)
	var first := age < 1.55
	var period := age if first else fposmod(age - 2.81, 5.36)
	var gust := clampf((period - 0.023) / (1.24 if first else 2.35), 0.0, 1.0)
	var power := sin(PI * gust) * (0.99 if first else 0.69)
	var lane := -1.0 if not first and int((age - 2.81) / 5.36) % 2 == 0 else 1.0
	if power > 0.01:
		for j in 3:
			var line := PackedVector2Array()
			for k in 46:
				var q := clampf(gust * 1.5 - (1.0 - k / 45.0) * 0.50, 0.0, 1.0)
				line.append(reflect(drift_line(q, j, age * 1.93), -lane))
			silk(line, MINT if j == 0 else (SILK if j == 1 else FROST), power * (1.0 - j * 0.19), 2.63 - 0.48 * j)
			for i in 18:
				var q := fposmod(i * 0.382 + age * 0.42, 1.0)
				var p := line[int(q * 45.0)] + Vector2(0, 22.0 * sin(7.2 * i + q * 3.0))
				mote(p, 2.3 + 0.82 * cos(i), FROST if j != 1 else SILK, power * sin(q * PI))
		for j in 3:
			var q := clampf(1.19 * gust - j * 0.1, 0.0, 1.0)
			var p := reflect(drift_line(q, j, age * 1.93), -lane)
			leaf(p + Vector2(0, 23.0 * sin(j * 3.0 + age * 5.0)), 0.54 * sin(q * 7.0 + j) + j * 0.37, age * 5.0 + j, 23.0 - j * 1.82, power)
	for side: float in SIDES:
		var punch := bell(age - (0.23 if side < 0 else 0.9), 0.18)
		var p := reflect(Vector2(143.0, 166.0), side)
		var drift := calm * (0.53 + 0.46 * sin(age * 1.93 + side * 1.6))
		flare(p, FROST, 37.0, 0.45 * drift + 0.9 * punch)
		var q := smoothstep(0.10 if side < 0 else 0.58, 1.11 if side < 0 else 1.49, age)
		streak(486.0 + (dist - 486.0) * q, side, 349.0, MINT, 0.97 * sin(PI * q), 2.58, 7.0)
		var u1 := fposmod(age * 0.176 + 0.23 * side, 1.0)
		streak(dist * u1, side, 324.0, SILK, 0.79 * calm * smoothstep(0.0, 0.08, u1) * (1.0 - smoothstep(0.93, 1.0, u1)), 1.62, 4.0)
		gem(reflect(Vector2(77.0, 685.0), side), 24.0, MINT, 0.53 * drift + sin(q * PI), side * 1.28 * age)
		# Breaths along alternating side scrolls.
		for j in 2:
			var wisp := PackedVector2Array()
			for k in 40:
				var u := k / 39.0
				var x := Vector2(121.0, 1219.0).bezier_interpolate(Vector2(-142.0, 1349.0), Vector2(-83.0 + 36.0 * cos(age * 2.0 + j), 1021.0 - 53.0 * j), Vector2(81.0, 945.0 - 38.0 * j), u)
				x.x += 20.0 * sin(8.0 * u + age * 1.84 + j)
				wisp.append(reflect(x, side))
			silk(wisp, ICE if j else MINT, 0.66 * drift, 2.45 - 1.11 * j)
			var t0 := fposmod(age * 0.37 + side * 0.22 + j * 0.15, 1.0)
			var u0 := 38.0 * t0
			var point := wisp[int(u0)].lerp(wisp[int(u0) + 1], fposmod(u0, 1.0))
			if j == 0: leaf(point, -1.02 + 0.86 * sin(age * 2.0), age * 3.4, 14.3, sin(PI * t0) * drift)
			else: star(point, 11.0, SILK, sin(PI * t0) * drift)
	flare(Vector2(627.0, 153.0), SILK, 29.0, bell(age - 0.57, 0.17) + 0.37 * calm)
	flare(Vector2(627.0, 1277.0), ICE, 30.0, bell(age - 1.23, 0.17) + 0.35 * calm)

func bead(p: Vector2, r: float, k: float) -> void:
	if k < 0.02 or r < 0.6: return
	glow(p, r * 3.2, DEW, 0.61 * k)
	ParticleDot.draw(self, p, r, Color("087763", 0.72 * k))
	draw_arc(p, r, 0.0, TAU, 36, Color(ICE, k * 0.94), 1.57, true)
	glow(p + Vector2(0.23, 0.29) * r, r * 0.91, DEW, k)
	ring_slice(p, Vector2.ONE * r * 0.8, 2.08, 1.71, MINT, 0.95 * k, 1.4)
	star(p + Vector2(-0.33, -0.44) * r, 0.79 * r, IVORY, k)

func dew() -> void:
	var calm := smoothstep(1.0, 1.63, age)
	var form := smoothstep(0.02, 0.34, age)
	var converge := smoothstep(0.32, 0.86, age)
	var impact := bell(age - 0.88, 0.168)
	var crown := Vector2(627.0, 152.0)
	for side: float in SIDES:
		var corner := reflect(Vector2(403.0, 176.0), side)
		var dew_pos := loc(238.0 * (1.0 - converge), side, -20.0 * sin(converge * PI))
		var incoming := form * (1.0 - smoothstep(0.76, 0.89, age))
		for i in 17:
			var q := clampf(age * 2.75 - i * 0.013, 0.0, 1.0)
			var p := corner + Vector2(side * (83.0 + 63.0 * sin(i * 0.67)), -138.0 + 73.0 * sin(i * 1.5)) * (1.0 - q)
			mote(p, 2.71 + 1.2 * cos(i), DEW, sin(PI * q))
		streak(238.0 * (1.0 - converge), side, -145.0, DEW, incoming, 2.5, 3.0)
		bead(dew_pos, 17.0 * form, incoming)
		flare(corner, DEW, 28.0, incoming * 0.41 + calm * 0.4)
		var q := smoothstep(0.86, 1.66, age)
		streak(dist * q, side, 520.0, DEW, sin(q * PI), 3.87, 1.0)
		streak(dist * q - 121.0, side, 294.0, ICE, sin(q * PI) * 0.87, 1.7, 2.0)
		# Drops form under the open lower scrolls, then leave a tiny water ring.
		var s := fposmod(age * 0.28 + side * 0.245, 1.0)
		var point := reflect(Vector2(102.0, 1123.0), side)
		var fall := smoothstep(0.42, 0.67, s)
		var drop_p := point + Vector2(side * 12.0 * fall, 14.0 + 112.0 * fall)
		var k := calm * smoothstep(0.03, 0.29, s) * (1.0 - smoothstep(0.62, 0.68, s))
		bead(drop_p, 4.0 + 5.2 * smoothstep(0.03, 0.37, s), k)
		if s > 0.66:
			var size0 := smoothstep(0.66, 0.995, s)
			for j in 2:
				var r := 12.0 + size0 * (80.0 - j * 28.0)
				var b := sin(PI * pow(size0, 0.56)) * calm
				ring_slice(drop_p, Vector2(r, 0.22 * r), 3.9 + j * 2.0, 5.85, DEW, b, 1.45)
			spark_ring(drop_p, 44.0, MINT, calm * bell(s - 0.724, 0.05), 9, age * 0.65)
		var drift := 0.56 + 0.36 * sin(1.69 * age + side * 1.63)
		gem(reflect(Vector2(60.0, 600.0), side), 28.0, DEW, calm * drift + bell(age - 1.23, 0.14), side * age * 1.55)
		var u1 := fposmod(age * 0.131 + 0.25 * side, 1.0)
		streak((1.0 - u1) * dist, side, -310.0, MINT, 0.85 * calm * smoothstep(0.0, 0.08, u1) * (1.0 - smoothstep(0.93, 1.0, u1)), 1.8, 5.0)
		for j in 24:
			var z := j * 8.671
			var u := fposmod(0.194 * age + z, 1.0)
			var x := reflect(Vector2(26.0 + 34.0 * sin(z * 3.0), 242.0 + 784.0 * absf(cos(z)) -u * 103.0), side)
			mote(x, 2.54 + 1.6 * cos(z), DEW if j % 3 else SILK, calm * sin(u * PI) * (0.55 + 0.35 * sin(age * 2.43 + z)))
	gem(crown, 31.0, DEW, 0.53 * calm + 0.49 * form, age * 0.91)
	flare(crown, DEW, 62.0, impact)
	spark_ring(crown, 98.0, ICE, impact, 32, age * 1.1)
	for j in 3:
		var q := smoothstep(0.785 + 0.09 * j, 1.49 + 0.07 * j, age)
		var rad := Vector2(51.0 + 209.0 * q, 16.0 + 43.0 * q)
		for side: float in SIDES:
			ring_slice(crown, rad, PI * 0.5 * side + q * 0.31, PI + 0.53, DEW if j != 1 else ICE, 0.9 * sin(PI * sqrt(q)), 2.5 - 0.54 * j)
	flare(Vector2(627.0, 1090.0), DEW, 38.0, 0.83 * bell(age - 1.58, 0.18) + 0.32 * calm)

func sunset() -> void:
	var crown := Vector2(627.0, 131.0)
	var light := bell(age - 0.35, 0.227)
	var calm := smoothstep(0.99, 1.87, age)
	var sunset_glow := 0.56 + 0.39 * cos(0.92 * age)
	# Long low rays as the last light catches the raised golden ridges.
	for j in 23:
		var z := j * 1.731
		var a := -PI * (0.078 + 0.844 * j / 22.0)
		var v := radial(a)
		var w := v.orthogonal() * (4.0 + 2.25 * sin(z))
		var foot := crown + 47.0 * v
		var tip := foot + v * (85.0 + 29.0 * cos(z)) * Vector2(1.64, 0.95) * (0.77 + 0.32 * smoothstep(0.04, 0.59, age))
		var c := Color(SUN.lerp(ROSE, 0.49 + 0.44 * sin(z)), (0.21 + 0.11 * sin(z + age * 5.0)) * (light + 0.31 * calm * sunset_glow))
		draw_primitive([foot - w, foot + w, tip + w * 2.34, tip - w * 2.34], [c, c, Color(c, 0), Color(c, 0)], [])
	# Glowing wing-shaped gradients form behind the diadem and sweep to the corners.
	for side: float in SIDES:
		var top := reflect(Vector2(110.0, 172.0), side)
		var base := reflect(Vector2(83.0, 1236.0), side)
		var q := smoothstep(0.27, 1.42, age)
		var moving := smoothstep(0.26, 0.44, age) * (1.0 - smoothstep(1.28, 1.68, age))
		var shift := 0.51 + 0.42 * sin(1.28 * age + side)
		for j in 3:
			var upper := PackedVector2Array()
			var lower := PackedVector2Array()
			var phase := age * 0.92 + side + j * 0.53
			for i in 44:
				var u := i / 43.0
				var delta := sin(u * PI) * (31.0 * sin(8.0 * u + phase) + 15.0 * sin(4.0 * u + phase * 0.77))
				var v := Vector2(573.0, 130.0).bezier_interpolate(Vector2(448.0, -43.0 + 25.0 * j), Vector2(205.0, 209.0 - 57.0 * j), Vector2(-85.0, 41.0 + 24.0 * j), u)
				v.y += delta
				upper.append(reflect(v, side))
				lower.append(reflect(v + Vector2(0, 9.0 + 17.0 * sin(u * PI)), side))
			var f := (bell(age - 0.53, 0.31) + calm * shift * 0.59) * (1.0 - 0.21 * j)
			veil(upper, ROSE, 0.33 * f, 59.0 - 5.0 * j)
			veil(lower, SUN, 0.27 * f, 25.0 - 3.0 * j)
			silk(upper, STARLIGHT, 0.81 * f, 1.8 - j * 0.27)
		streak(q * dist, side, 544.0, ROSE, moving * 0.85, 6.5, 2.0)
		streak(q * dist, side, 413.0, SUN, moving, 3.4, 3.0)
		streak(q * dist - 53.0, side, 294.0, SILK, moving * 0.89, 1.89, 12.0)
		gem(top, 26.0, SUN, bell(age - 0.682, 0.159) + shift * calm, 0.976 * age + side * 2.0)
		flare(top, STARLIGHT, 39.0, bell(age - 0.68, 0.155))
		flare(reflect(Vector2(81.0, 646.0), side), SUN, 45.0, bell(age - 0.992, 0.16) + 0.42 * calm * shift)
		var strike := bell(age - 1.414, 0.193)
		gem(base, 33.0, SUN, strike + 0.65 * calm, age * 1.12 - side * 2.0)
		flare(base, SUN, 61.0, strike)
		spark_ring(base, 122.0, STARLIGHT, strike, 37, age * 0.988)
		# Occasional amber reflections on different lengths of each inlay.
		var u := fposmod(age * 0.156 + 0.25 * side, 1.0)
		streak(dist * u, side, 392.0, SUN, sin(PI * u) * calm * 0.94, 2.76, 4.0)
		streak(dist * u - 64.0, side, 211.0, SILK, sin(PI * u) * calm * 0.82, 1.57, 9.0)
		for k in 42:
			var z := k * 8.731
			var h := fposmod(z + age * (0.21 + 0.08 * sin(z)), 1.0)
			var p := Vector2(29.0 + 52.0 * cos(z * 3.0) + 17.0 * sin(4.0 * h + z), 270.0 + 1021.0 * absf(sin(z * 4.0)) - h * 156.0)
			var b := (0.41 + 0.29 * sin(z + age * 1.78)) * sin(h * PI) * (0.48 * moving + calm)
			if k % 5 == 0: star(reflect(p, side), 11.0, SILK, b)
			else: mote(reflect(p, side), 2.62 + 1.17 * cos(z), SUN if k % 3 else ROSE, b)
		var trail := PackedVector2Array()
		for j in 25:
			var frac := j / 24.0
			var p := Vector2(83.0, 1236.0).bezier_interpolate(Vector2(138.0, 1377.0), Vector2(422.0, 1221.0), Vector2(627.0, 1271.0), frac)
			trail.append(reflect(p, side))
		silk(trail, SUN, bell(age - 1.51, 0.18) + 0.42 * shift * calm, 2.78)
	glow(crown, 148.0, ROSE, 0.54 * light + 0.27 * sunset_glow * calm)
	gem(crown, 44.0, SUN, light + 0.82 * calm, 0.79 * age)
	flare(crown, STARLIGHT, 67.0, light)
	flare(Vector2(627.0, 1270.0), SUN, 37.0, bell(age - 1.62, 0.11) + 0.39 * calm * sunset_glow)

func clouds() -> void:
	var open := smoothstep(0.0, 0.51, age)
	var rise := bell(age - 0.52, 0.41)
	var calm := smoothstep(0.91, 1.81, age)
	var crown := Vector2(627.0, 204.0)
	flare(crown, FROST, 61.0, rise)
	gem(crown, 44.0, ICE, 0.63 * calm + rise, age * 0.74)
	for side: float in SIDES:
		var p := reflect(Vector2(45.0, 410.0), side)
		var q := smoothstep(0.21, 1.53, age)
		var drift := 0.58 + 0.39 * cos(age * 1.43 + side * 1.61)
		var v := fposmod(age * 0.128 + side * 0.25, 1.0)
		streak(q * dist, side, 460.0, FROST, sin(PI * q), 3.97, 4.0)
		streak(q * dist - 81.0, side, 372.0, STARLIGHT, sin(PI * q), 1.98, 8.0)
		streak(v * dist, side, 376.0, ICE, calm * sin(PI * v), 2.0, 3.0)
		gem(reflect(Vector2(63.0, 722.0), side), 27.0, FROST, calm * drift + bell(age - 0.89, 0.16), side * age)
		flare(p, ICE, 31.0, 0.9 * bell(age - 0.66, 0.21) + 0.6 * drift * calm)
		# A pair of long silken tails tracks each painted white cloud on the crown.
		for j in 2:
			var c := PackedVector2Array()
			for k in 43:
				var s := k / 42.0
				var d := Vector2(535.0, 168.0).bezier_interpolate(Vector2(407.0, 364.0), Vector2(301.0, -24.0), Vector2(58.0, 273.0), s)
				d.y += sin(s * PI) * (29.0 * cos(7.0 * s + age * 1.47 + j) + 12.0 * j)
				c.append(reflect(d, side))
			veil(c, ICE, (rise + 0.51 * drift * calm) * 0.62, 31.0 - j * 8.0)
			silk(c, IVORY, (rise + 0.61 * drift * calm) * 0.84, 1.9 - 0.63 * j)
		# Two soft currents curl below the hanging jade, clear of all six columns.
		for j in 3:
			var track := PackedVector2Array()
			var phase := age * 0.97 + j * 1.09 + side * 1.77
			for k in 62:
				var u := k / 61.0
				var d := Vector2(42.0, 409.0).bezier_interpolate(Vector2(-168.0, 483.0 + 83.0 * j), Vector2(62.0, 759.0 + 37.0 * j), Vector2(-81.0, 1243.0), u)
				d.x += sin(PI * u) * (38.0 * sin(9.0 * u - phase) + 21.0 * cos(13.0 * u - phase * 1.5) + 19.0 * j)
				track.append(reflect(d, side))
			var b := 0.95 * bell(age - 0.82, 0.41) + (0.27 + 0.14 * sin(phase)) * calm
			veil(track, FROST, b * 0.44, 34.0 - 4.0 * j)
			silk(track, ICE, b * 0.74, 1.85 - 0.31 * j)
			for k in 12:
				var u := fposmod(age * (0.155 + 0.036 * j) + k * 0.3819, 1.0)
				var h := u * 60.0
				var pt := track[int(h)].lerp(track[int(h) + 1], fposmod(h, 1.0))
				var opacity := sin(PI * u) * (0.36 + 0.56 * b) * open
				if k % 5 == 0: star(pt, 11.0, IVORY, opacity)
				else: mote(pt, 2.34 + 1.1 * sin(k * 1.6), ICE if j != 1 else STARLIGHT, opacity)
		var base := reflect(Vector2(89.0, 1216.0), side)
		flare(base, ICE, 39.0, bell(age - 1.31, 0.25) + calm * 0.57 * drift)
		spark_ring(base, 107.0, FROST, 0.76 * bell(age - 1.4, 0.23), 26, age * 0.84)
	flare(Vector2(627.0, 1256.0), IVORY, 46.0, bell(age - 1.55, 0.19) + 0.33 * calm)
