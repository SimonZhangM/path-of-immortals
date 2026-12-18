extends "brush.gd"
## Key points follow the painted crystals, branches, water and ridgelines of the 1226 x 1400 plate.
const WOOD_TIPS := [Vector2(211, 477), Vector2(292, 421), Vector2(360, 471), Vector2(256, 456), Vector2(298, 488)]
const METAL := [[Vector2(624, 211), Vector2(617, 248), Vector2(607, 308)],
	[Vector2(539, 265), Vector2(559, 294), Vector2(577, 332)],
	[Vector2(702, 278), Vector2(674, 299), Vector2(648, 325)]]
const MOUNT := [[Vector2(896, 805), Vector2(912, 772), Vector2(921, 798)],
	[Vector2(911, 836), Vector2(935, 803), Vector2(945, 784), Vector2(955, 780), Vector2(977, 731)],
	[Vector2(977, 731), Vector2(985, 765), Vector2(1014, 798), Vector2(1023, 792), Vector2(1060, 826)]]
const WAVE := [Vector2(875, 538), Vector2(814, 498), Vector2(882, 398), Vector2(945, 436)]
const GUST := [Vector2(343, 1088), Vector2(313, 1022), Vector2(459, 1033), Vector2(430, 981)]
const BOLT := [Vector2(818, 984), Vector2(790, 1016), Vector2(796, 1017), Vector2(771, 1041), Vector2(780, 1041), Vector2(736, 1081)]
const FORK := [Vector2(790, 1016), Vector2(806, 1023), Vector2(799, 1028), Vector2(827, 1044), Vector2(846, 1059)]

func element(id, c, a) -> void:
	match id:
		"metal": gold_crystals(c, a)
		"wood": foliage(c, a)
		"water": spray(c, a)
		"fire": embers(c, a)
		"earth": ridges(c, a)
		"wind": breeze(c, a)
		"thunder": flash(c, a)

func gold_crystals(c, a) -> void:
	for j in 3:
		var points = METAL[j]
		var q = fposmod(0.29 * t + 0.82 - 0.19 * j, 1.0)
		var hot = bell(q - 0.27, 0.092)
		var f = smoothstep(0.0, 0.29, q)
		var p = points[2].lerp(points[1], f * 2.0) if f < 0.5 else points[1].lerp(points[0], f * 2.0 - 1.0)
		var g = a * smoothstep(0.0, 0.13, q) * (1.0 - smoothstep(0.24, 0.33, q))
		var v = radial(0.24 + j * 0.16) * (8.0 + 4.0 * sin(f * PI))
		silk([p - v, p, p + v], c, g, 1.3)
		glow(p, 30, c, g * 0.86)
		star(points[0], (23.0 - j * 3.0) * sqrt(hot), c, hot * a, -0.18 + q, 1.53)
		var u = fposmod(0.52 * t + 0.31 * j, 1.0)
		var pos = points[1] + Vector2((j - 1) * 19.0 + 15.0 * cos(PI * u), 15.0 - 45.0 * u)
		shard(pos, radial(1.55 + u * 0.4) * 5.0, c, a * sin(PI * u), 0.48)

func foliage(c, a) -> void:
	for j in 5:
		var u = fposmod(t * (0.28 + 0.017 * j) + j * 0.381, 1.0)
		var p = WOOD_TIPS[j] + Vector2(21.0 * sin(u * PI * 1.4 + j * 2.0) - 15.0 * u, 61.0 * u - 13.0 * sin(PI * u))
		var s = sin(PI * u)
		var d = radial(1.2 + u * 3.4 + 2.0 * j) * 8.45
		var w = d.orthogonal() * (0.35 + 0.14 * sin(u * TAU * 1.8 + j))
		var alpha = s * a
		glow(p, 17.0, c, 0.55 * alpha)
		draw_polygon([p - d, p - w - d * 0.19, p - w * 0.71 + d * 0.52, p + d, p + w + d * 0.15, p + w * 0.72 - d * 0.45],
				[Color(c, alpha), Color(c, alpha), Color("c8ff7d", alpha), Color(IVORY, alpha), Color(c, alpha), Color("abff6e", alpha)])
		draw_line(p - d, p + d, Color(IVORY, 0.94 * alpha), 1.0, true)
		mote(WOOD_TIPS[j] + Vector2(12.0 * sin(j + u * TAU), -18.0 * u), 1.78, c, a * s)

func spray(c, a) -> void:
	for i in 2:
		var u = fposmod(t * 0.52 - 0.13 * i, 1.0)
		var points = PackedVector2Array()
		for j in 26:
			var q = clampf(u * 1.4 - (1.0 - j / 25.0) * 0.39, 0.0, 1.0)
			var p = WAVE[0].bezier_interpolate(WAVE[1], WAVE[2], WAVE[3], q)
			points.append(p + Vector2(i * 9.0, 9.0 * i * sin(q * PI)))
		silk(points, c, a * sin(PI * u), 1.45 - i * 0.5, true)
		mote(points[-1], 2.4, c, a * sin(PI * u))
	for j in 9:
		var u = fposmod(t * (0.62 + 0.031 * j) + j * 0.597, 1.0)
		var p = Vector2(900.0 + 30.0 * sin(j * 3.32), 429.0 + 4.0 * sin(j))
		p += Vector2((32.0 + j * 2.0) * u, 25.0 * u - (21.0 + 10.0 * sin(j * 4.0)) * sin(PI * u))
		var alpha = a * pow(sin(PI * u), 0.77)
		mote(p, 1.66 + 0.85 * absf(sin(j * 3.9)), c, alpha)
		if j == 1 or j == 5:
			star(p, 7.0, c, alpha)

func embers(c, a) -> void:
	for j in 18:
		var u = fposmod(t * (0.61 + 0.24 * sin(j * 6.8)) + j * 0.591, 1.0)
		var x = 54.0 * sin(j * 3.91)
		var p = Vector2(239.0 + x * (1.0 - u * 0.27) + 9.0 * sin(7.2 * u + 3.0 * j), 820.0 + 15.0 * cos(j * 3.0) - u * (84.0 + 30.0 * cos(3.8 * j)))
		var r = 1.2 + 1.34 * absf(sin(j * 4.3))
		var alpha = a * sin(PI * u)
		var tint = c.lerp(GOLD, 0.45 + 0.35 * sin(u * PI))
		if j % 3 == 0:
			shard(p, Vector2(2.1 * sin(4.0 * u + j), -r * 3.2), tint, alpha, 0.27)
		mote(p, r, tint, alpha)
	for j in 3:
		var q = fposmod(t * 0.72 + 0.38 * j, 1.0)
		var pts = PackedVector2Array()
		for k in 19:
			var u = q * 0.7 + 0.3 * k / 18.0
			pts.append(Vector2(239.0 + (j - 1) * 35.0 + 8.0 * sin(10.0 * u - 4.0 * q + j), 835.0 - (82.0 if j != 1 else 110.0) * u))
		silk(pts, Color("ff8529"), a * sin(q * PI), 1.3, true)

func ridges(c, a) -> void:
	for j in 3:
		var q = fposmod(0.325 * t + 0.79 - 0.17 * j, 1.0)
		var hot = bell(q - 0.24, 0.148) * a
		silk(MOUNT[j], c, hot, 1.43)
		var pts = MOUNT[j]
		var n = clampf(q / 0.41, 0.0, 0.999) * (pts.size() - 1)
		var p = pts[int(n)].lerp(pts[int(n) + 1], fposmod(n, 1.0))
		star(p, 15.0, GOLD, hot * smoothstep(0.0, 0.1, q) * (1.0 - smoothstep(0.33, 0.41, q)), 0.13)
	for j in 7:
		var u = fposmod(t * 0.34 + j * 0.277, 1.0)
		var p = Vector2(966.0 + 65.0 * sin(2.62 * j), 822.0 - 27.0 * cos(j * 2.8) - u * 64.0)
		var f = a * sin(u * PI)
		shard(p, radial(0.6 + u * 0.77 + 0.4 * j) * 4.7, c, f, 0.86)
		glow(p, 13.0, GOLD, 0.41 * f)

func breeze(c, a) -> void:
	for i in 3:
		var u = fposmod(0.42 * t + 0.33 * i, 1.0)
		var pts = PackedVector2Array()
		for k in 35:
			var q = clampf(1.35 * u - (1.0 - k / 34.0) * 0.40, 0.0, 1.0)
			var p = GUST[0].bezier_interpolate(GUST[1], GUST[2], GUST[3], q)
			p += Vector2(11.0 * i, 8.0 * i * cos(q * PI))
			pts.append(p)
		var f = a * sin(PI * u)
		silk(pts, c, f, 1.47, true)
		mote(pts[-1], 2.2, c, f)
		for k in 4:
			mote(pts[31 - k * 7] + Vector2(7.0 * sin(u * 9.0 + k), 9.0 * cos(9.0 * u + i + k)), 1.73, c, 0.88 * f)
	var q = fposmod(t * 0.39, 1.0)
	comet(Vector2(494, 1052), 22.0 + 11.0 * q, -q * TAU, -2.9, c, sin(PI * q) * a, 0.92, 3.0)

func flash(c, a) -> void:
	var u = fposmod(t + 0.39, 3.98)
	var strike = bell(u - 0.35, 0.125) + 0.64 * bell(u - 0.68, 0.18)
	var energy = strike * a
	glow(Vector2(798, 1020), 85.0, c, energy * 0.65)
	if energy > 0.01:
		silk(BOLT, c, energy, 1.41)
		silk(FORK, c, energy * 0.82, 0.75)
		star(BOLT[1], 15.0, c, energy * 1.09, 0.39)
	for j in 6:
		var q = fposmod(t * 0.55 + j * 0.31, 1.0)
		var p = Vector2(786.0 + 60.0 * sin(4.21 * j) + 9.0 * cos(j + q * 6.0), 1074.0 - q * 70.0)
		mote(p, 1.78, c, a * sin(q * PI) * (0.69 + strike * 0.3))
