extends "res://scripts/ui/battle_rim.gd"
## Battle-only highlights in native artwork coordinates, below items and combat feedback.
const TIERS := {
	"base.board.qinglan_1": 1, "base.board.qinglan_2": 2, "base.board.qinglan_3": 3,
	"base.board.qinglan_4": 4, "base.board.qinglan_5": 5, "base.board.qinglan_6": 6,
}

const PEARL := Vector2(543, 157)
const JADE := Color("38ffe7")
const SKY := Color("80ccff")
const HONEY := Color("ffb632")
const GEMS := [Vector2(628, 186), Vector2(1176, 610), Vector2(628, 1053), Vector2(77, 610)]
const TIMES := [2.1, 7.3, 12.5, 17.7]
# Follow the gilded S-curve to the pearl setting, never across the pearl.
const TRIM := [Vector2(47, 305), Vector2(53, 344), Vector2(81, 382), Vector2(91, 412),
	Vector2(83, 446), Vector2(50, 486), Vector2(43, 521), Vector2(52, 553),
	Vector2(78, 594), Vector2(89, 628), Vector2(87, 662), Vector2(80, 680)]
const LOWER := [Vector2(75, 752), Vector2(83, 789), Vector2(65, 824), Vector2(42, 863),
	Vector2(36, 910), Vector2(48, 951), Vector2(80, 993), Vector2(89, 1029), Vector2(78, 1067), Vector2(47, 1099)]
const CLOUD := [Vector2(492, 146), Vector2(471, 158), Vector2(442, 185), Vector2(401, 195),
	Vector2(364, 172), Vector2(379, 156), Vector2(410, 161), Vector2(414, 174), Vector2(402, 179)]
const BREEZE := Color("43eaff")
const DEW := Color("55ff95")
const PETAL := Color("ff8c86")
const SUN := Color("ffb143")
const ICE := Color("83caff")
const MOON := Color("eefbff")
const WIND_JADE := [Vector2(627, 154), Vector2(1176, 685), Vector2(627, 1278), Vector2(77, 685)]
const DEW_JADE := [Vector2(627, 152), Vector2(1196, 601), Vector2(628, 1090), Vector2(59, 601)]

var tier: int
var course: Curve2D
var lower: Curve2D
var cloud: Curve2D

func _init(board_tier: int) -> void:
	super()
	tier = board_tier
	match tier:
		2: _build_wind()
		3: _build_dew()
		4: _build_sunset()
		5: _build_clouds()
		6:
			course = _curve(TRIM)
			lower = _curve(LOWER)
			cloud = _curve(CLOUD)

func _draw() -> void:
	match tier:
		1:
			for i in 4:
				_jade_wake(i)
				_facet(i)
		2: _wind()
		3: _dew()
		4: _sunset()
		5: _clouds()
		6:
			_inner_sky()
			_thread(0)
			_thread(1)

func _sample(index: int, u: float, mirror := false) -> Vector2:
	var path := lines[index]
	var p := path.sample_baked(clampf(u, 0.0, 1.0) * path.get_baked_length(), true)
	if mirror: p.x = 1254.0 - p.x
	return p

func _facet_light(p: Vector2, c: Color, age: float, strength := 1.0) -> void:
	var a := strength * bell(age, 0.85)
	if a < 0.012: return
	var core := p + Vector2(sin(age * 1.67) * 9.0, -4.0 * cos(age * 1.8))
	glow(p, 57.0, c, 0.66 * a)
	glow(core, 25.0, c, 0.59 * a)
	star(core, 23.0 + 3.6 * a, c, a, -0.08 + age * 0.38)
	mote(p + Vector2(7.0, 9.0), 2.4, IVORY, a * 0.81)

# Single moving accent, attached to the painted trim. Track width and timing are
# independent of grid pitch, skill cadence and the battle speed control.
func _gleam(index: int, u: float, mirrored: bool, c: Color, gain: float, span: float, width: float, twist := 0.0) -> void:
	gain *= smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.95, 1.14, u))
	if gain < 0.012: return
	var line := PackedVector2Array()
	var thread := PackedVector2Array()
	var reach := span / lines[index].get_baked_length()
	for j in 25:
		var q := j / 24.0
		var v := u + reach * (q - 0.76)
		var p := _sample(index, v, mirrored)
		line.append(p)
		if twist != 0.0:
			var normal := (_sample(index, v + 0.01, mirrored) - _sample(index, v - 0.01, mirrored)).normalized().orthogonal()
			thread.append(p + normal * (twist * sin(6.2 * q + u * 7.6)))
	silk(line, c, gain, width)
	if twist != 0.0: silk(thread, c, gain * 0.71, width * 0.61)
	var head := line[18]
	glow(head, 41.0, c, gain * 0.64)
	star(head, 20.7, c, gain, 0.19 * cos(u * PI))
	mote(head, 3.2, c, gain)
	for j in 5:
		var v := 3 + j * 4
		var pt := line[v] + radial(j * 2.4 + u * 4.4) * (4.5 + j * 1.2)
		mote(pt, 1.8 + j * 0.29, c if j % 2 else IVORY, gain * (0.53 + 0.4 * sin(9.0 * u + j * 1.57)))

# 晓岚
func _facet(i: int) -> void:
	var p: Vector2 = GEMS[i]
	var side := i % 2 == 1
	var w := 14.0 if side else 17.0
	var h := 21.0
	var breath := pow(0.5 + 0.5 * cos(TAU * (t - TIMES[i]) / 10.4), 2.0)
	glow(p, 56.0, JADE, 0.08 + 0.58 * breath)
	glow(p + Vector2(0, 5), 27.0, Color("97fffa"), breath * 0.61)
	# Only one gem catches the light. Other facets stay in a softer phase.
	var age := _age(TIMES[i], 20.8)
	var flash := bell(age, 1.14) * (0.94 if side else 1.0)
	if flash < 0.008: return
	var q := clampf(age / 1.58, -1.0, 1.0)
	var d := Vector2(w * q, -h * q * 0.62)
	var u := p + d
	var top := u + Vector2(-w * 0.46, -h * 0.53) * (1.0 - absf(q) * 0.66)
	var foot := u + Vector2(w * 0.45, h * 0.54) * (1.0 - absf(q) * 0.66)
	var diagonal := Vector2(4, -3)
	draw_polygon([top, u + diagonal, foot, u - diagonal], [Color(WHITE, 0.0), Color(JADE, flash * 0.43), Color(WHITE, 0.0), Color(WHITE, flash * 0.74)])
	silk([top, u, foot], JADE, flash * 0.69, 1.22)
	glow(u, 32.0, JADE, flash * 0.8)
	star(u, 15.0 + 11.5 * flash, JADE, flash, -0.25 + q * 0.40, 1.14)
	mote(u + Vector2(-6, 5), 1.55, IVORY, flash * 0.65)

# A curved glint runs through the darker green inlay, with a lighter echo on the other side.
func _jade_wake(i: int) -> void:
	var age := _age(TIMES[i], 20.8)
	if absf(age) > 3.35: return
	var side := i % 2 == 1
	var axis := Vector2.DOWN if side else Vector2.RIGHT
	var normal := axis.orthogonal()
	var p: Vector2 = GEMS[i]+[Vector2(0, 6), Vector2(-4, 0), Vector2.ZERO, Vector2(5, 0)][i]
	var length := 213.0 if side else 301.0
	for direction in [-1.0, 1.0]:
		var time: float = age - 0.18 * direction
		var a := absf(time)
		var power := (1.0 - smoothstep(1.05, 3.12, a)) * (0.79 if direction < 0 else 1.0)
		if power < 0.012: continue
		var path := PackedVector2Array()
		var echo := PackedVector2Array()
		var center := (42.0 if side else 30.0) + length * pow(a / 3.12, 1.18)
		for j in 29:
			var u := j / 28.0
			var spread := 57.5 if side else 80.5
			var inward := minf(spread, center - (33.0 if side else 22.0))
			var d := center + (u * 2.0 - 1.0) * (inward if u < 0.5 else spread)
			var bend := sin(d * 0.035 + time * 0.79 + i) * 7.7
			var along: Vector2 = p + axis * d * direction
			path.append(along + normal * bend)
			echo.append(along - normal * (bend * 0.6 + 1.4))
		var hue := Color("4df6ef")
		silk(path, hue, 0.96 * power, 1.92)
		silk(echo, hue, 0.59 * power, 0.95)
		glow(path[14], 41.0, JADE, 0.60 * power)
		mote(path[14], 3.6, JADE, power)
		for k in 5:
			var pos := path[5 + k * 5] + normal * (7.0 * sin(time * 2.4 + k * 3.82))
			mote(pos, 2.2 + 0.7 * sin(k * 4.6), IVORY if k == 1 else JADE, power * (0.57 + 0.37 * sin(k * 2.8 + time * 3.1)))
		star(path[14] + normal * 2.0, 13.0, JADE, power * 0.82, 0.34 * time)

# 听风
func _build_wind() -> void:
	_lane([Vector2(234, 160), Vector2(363, 170), Vector2(460, 159), Vector2(561, 172),
		WIND_JADE[0], Vector2(740, 176), Vector2(839, 159), Vector2(984, 171),
		Vector2(1030, 153)])
	_lane([Vector2(1165, 307), Vector2(1171, 419), Vector2(1160, 555), WIND_JADE[1],
		Vector2(1161, 831), Vector2(1172, 959), Vector2(1164, 1096)])
	_lane([Vector2(1010, 1270), Vector2(917, 1282), Vector2(808, 1269), Vector2(696, 1285),
		WIND_JADE[2], Vector2(487, 1266), Vector2(366, 1284), Vector2(220, 1273)])
	_lane([Vector2(88, 1080), Vector2(83, 958), Vector2(92, 839), WIND_JADE[3],
		Vector2(93, 546), Vector2(82, 431), Vector2(90, 291)])

func _wind() -> void:
	for i in 4:
		var age := _age(2.15 + 5.0 * i)
		if absf(age) > 3.1: continue
		var u := 0.5 + age / 6.2
		var a := 1.0 - smoothstep(1.45, 3.1, absf(age))
		_gleam(i, u, false, BREEZE, a, 229.0, 2.34, 9.8)
		_facet_light(WIND_JADE[i], BREEZE, age, 0.87)
		# One leaf lifts along the gust, a smaller one rolls in the wake.
		for j in 2:
			var q := u + 0.056 - j * 0.183
			if q < 0.0 or q > 1.0: continue
			var tangent := (_sample(i, q + 0.012) - _sample(i, q - 0.012)).normalized()
			var lift := sin(13.0 * q + j * 2.4 + i)
			var p := _sample(i, q) + tangent.orthogonal() * 10.0 * lift
			var long_axis := tangent.rotated(0.39 * cos(10.0 * q + i + j)) * (14.8 - j * 3.8)
			var w := long_axis.orthogonal() * (0.12 + 0.32 * cos(q * 15.0 + j))
			var alpha := a * (0.95 - 0.18 * j) * smoothstep(0.0, 0.07, minf(q, 1.0 - q))
			var grass := Color("56ffbf", alpha)
			var light := Color("e7ffba", alpha)
			glow(p, 18.0, JADE, alpha * 0.5)
			draw_primitive([p - long_axis, p + w, p + long_axis, p - 0.18 * w], [grass, light, light, grass], [])
			draw_primitive([p - long_axis, p - 0.18 * w, p + long_axis, p - w], [grass, light, grass, grass], [])
			draw_line(p - long_axis, p + long_axis, Color(WHITE, alpha * 0.79), 1.4, true)

# 凝翠
func _build_dew() -> void:
	_lane([Vector2(405, 176), Vector2(445, 155), Vector2(486, 137), Vector2(526, 131),
		Vector2(562, 143), Vector2(590, 155), Vector2(627, 152)])
	_lane([Vector2(65, 381), Vector2(67, 445), Vector2(80, 484), Vector2(68, 512),
		Vector2(76, 552), Vector2(59, 601)])
	_lane([Vector2(403, 1076), Vector2(445, 1077), Vector2(488, 1085), Vector2(541, 1110),
		Vector2(580, 1105), Vector2(628, 1090)])
	_lane([Vector2(65, 824), Vector2(76, 777), Vector2(65, 724), Vector2(82, 675),
		Vector2(70, 643), Vector2(59, 601)])

func _drop(p: Vector2, r: float, a: float) -> void:
	if a < 0.012: return
	glow(p, r * 4.2, DEW, 0.82 * a)
	ParticleDot.draw(self, p, r, Color("00835d", 0.73 * a))
	draw_arc(p, r, 0.0, TAU, 27, Color("acffca", 0.9 * a), 1.55, true)
	glow(p + Vector2(0.25, 0.33) * r, r * 1.24, DEW, a)
	draw_arc(p, r * 0.74, 0.60, 2.50, 15, Color("a1ff96", a), 1.75, true)
	mote(p + Vector2(-0.31, -0.41) * r, 2.86, WHITE, a)

func _dew() -> void:
	for i in 4:
		var age := _age(2.78 + 5.0 * i)
		if age < -3.4 or age > 2.48: continue
		var center: Vector2 = DEW_JADE[i]
		for j in 2:
			var path := i if i % 2 == 0 else (1 if j == 0 else 3)
			var mirror := j == 1 if i % 2 == 0 else i == 1
			var q := clampf((age + 3.33 - 0.18 * j) / (3.20 + 0.17 * j), 0.0, 1.0)
			var u := q * q * (2.0 - q)
			var a := smoothstep(0.0, 0.26, q) * (1.0 - smoothstep(0.88, 1.0, q))
			if a < 0.01: continue
			var pos := _sample(path, u, mirror)
			var start := _sample(path, 0.0, mirror)
			_facet_light(start, DEW, age + 2.55, 0.65)
			var trail := PackedVector2Array()
			for k in 21: trail.append(_sample(path, u - (20 - k) * 0.019, mirror))
			silk(trail, DEW, 0.89 * a, 2.04, true)
			for k in 4:
				var pt := trail[4 + k * 4] + radial(k * 2.46 + age) * 8.2
				mote(pt, 2.92 - k * 0.17, DEW, 0.9 * a)
			_drop(pos, 7.1 + 4.5 * u, a)
		_facet_light(center, DEW, age - 0.25)
		var spread := clampf((age + 0.11) / 2.32, 0.0, 1.0)
		var warmth := sin(PI * pow(spread, 0.64))
		if warmth < 0.01: continue
		var along := Vector2.RIGHT if i % 2 == 0 else Vector2.DOWN
		for j in 2:
			var dir := along * (1.0 - 2.0 * j)
			var end := center + dir * (24.0 + 87.0 * spread)
			var arc := PackedVector2Array()
			for k in 21:
				var u := k / 20.0
				arc.append(center.lerp(end, u) + dir.orthogonal() * sin(u * PI) * (10.0 + 6.0 * spread))
			silk(arc, DEW, warmth * 0.84, 1.55)
			for k in 4:
				var p := center.lerp(end, 0.5 + k * 0.17) + dir.orthogonal() * sin(k * 4.0 + i + spread * 3.0) * 16.0
				mote(p, 3.7 - k * 0.34, IVORY if k == 2 else DEW, warmth * 0.94)

# 流霞
func _build_sunset() -> void:
	_lane([Vector2(109, 171), Vector2(151, 155), Vector2(218, 128), Vector2(270, 120),
		Vector2(338, 140), Vector2(409, 176), Vector2(499, 155), Vector2(551, 176),
		Vector2(596, 149)])
	_lane([Vector2(84, 1237), Vector2(149, 1228), Vector2(179, 1248), Vector2(222, 1280),
		Vector2(293, 1279), Vector2(431, 1285), Vector2(497, 1270), Vector2(571, 1295),
		Vector2(629, 1272)])
	_lane([Vector2(88, 352), Vector2(92, 463), Vector2(78, 539), Vector2(81, 646),
		Vector2(74, 750), Vector2(94, 820), Vector2(82, 956)])

func _amber(p: Vector2, r: float, age: float, gain: float) -> void:
	var warm := bell(age, 1.12) * gain
	if warm < 0.01: return
	glow(p, r * 1.80, Color("ff603b"), warm * 0.95)
	var yaw := sin(1.26 * age) * 0.43
	var band := PackedVector2Array()
	for j in 27:
		var a := j * PI / 26.0
		band.append(p + Vector2(cos(a) * 0.86, sin(a) * 0.31 + yaw * 0.42).rotated(-0.35) * r)
	silk(band, PETAL, warm, 2.18)
	var hot := p + r * Vector2(yaw, 0.19 - yaw * 0.4)
	glow(hot, r * 0.88, SUN, warm)
	star(hot, 0.57 * r + 4.0, IVORY, warm, 0.3 * age)
	for j in 4:
		var pos := p + Vector2(0.63 * sin(age + j * 3.9), 0.46 * cos(1.08 * age + j * 2.14)) * r
		mote(pos, 2.54, SUN, warm * (0.76 + 0.23 * sin(3.0 * age + j * 1.83)))

func _sunset() -> void:
	var crown := Vector2(627, 131)
	glow(crown, 48.0, PETAL, 0.11 + 0.08 * sin(t * 1.46))
	for i in 2:
		var right := i == 1
		var age := _age(3.18 + 10.0 * i)
		var foot := _age(8.12 + 10.0 * i)
		var a := 1.0 - smoothstep(1.82, 2.89, absf(age))
		# Corner pearl catches the sun first. The amber crest and coral wake reach the center together.
		_amber(Vector2(1146 if right else 109, 171), 27.0, age + 2.22, 0.93)
		_amber(crown, 45.0, age - 2.05, 0.98)
		var q := (age + 2.69) / 5.38
		_gleam(0, q, right, SUN, a, 165.0, 2.42, 10.0)
		_gleam(0, q - 0.15, right, PETAL, a * 0.82, 112.0, 1.68)
		var b := 1.0 - smoothstep(1.42, 2.61, absf(foot))
		_amber(Vector2(1174 if right else 84, 1237), 34.0, foot + 2.24, 0.95)
		_gleam(1, 0.5 + foot / 5.18, right, PETAL, b, 166.0, 2.28, -11.0)
		_gleam(1, 0.405 + foot / 5.18, right, SUN, b * 0.82, 89.0, 1.31)
		_facet_light(Vector2(629, 1272), SUN, foot - 2.38, 0.84)
		# A smaller, staggered reflection in the side stones.
		var glint := _age(5.54 + i * 10.0)
		_facet_light(Vector2(1176 if right else 81, 646), PETAL, glint, 0.85)
		if absf(glint) < 2.56:
			var energy := (1.0 - smoothstep(0.46, 2.56, absf(glint))) * 0.69
			_gleam(2, 0.5 + glint / 5.12, right, SUN, energy, 126.0, 1.57)

# 凌霄
func _build_clouds() -> void:
	_lane([Vector2(576, 252), Vector2(537, 278), Vector2(482, 275), Vector2(401, 239),
		Vector2(359, 210), Vector2(276, 176), Vector2(217, 203), Vector2(184, 239),
		Vector2(109, 265)])
	_lane([Vector2(77, 351), Vector2(47, 385), Vector2(42, 419), Vector2(65, 443),
		Vector2(51, 463), Vector2(25, 479), Vector2(31, 506), Vector2(55, 538),
		Vector2(51, 557), Vector2(26, 568)])
	_lane([Vector2(40, 1154), Vector2(97, 1145), Vector2(123, 1186), Vector2(171, 1234),
		Vector2(213, 1286), Vector2(260, 1305), Vector2(354, 1296), Vector2(380, 1315)])
	_lane([Vector2(586, 1254), Vector2(517, 1242), Vector2(453, 1257), Vector2(391, 1266),
		Vector2(317, 1253)])
	_lane([Vector2(62, 601), Vector2(74, 655), Vector2(64, 722), Vector2(72, 789),
		Vector2(75, 873), Vector2(66, 960), Vector2(72, 1060)])

func _silver(path: int, q: float, right: bool, width: float, gain: float) -> void:
	if gain < 0.012 or q < 0.0 or q > 1.0: return
	# The stone ribbons are almost white. A cool blue half-tone makes the moving silver edge readable.
	var p := _sample(path, q, right)
	glow(p, 42.0, Color("166adb"), 0.76 * gain)
	_gleam(path, q, right, ICE, gain, width, 2.39, 9.2)
	var stream := PackedVector2Array()
	for j in 23:
		var u := q - (22.0 - j) * 0.0115
		var axis := (_sample(path, u + 0.015, right) - _sample(path, u - 0.015, right)).normalized()
		stream.append(_sample(path, u, right) + axis.orthogonal() * sin(u * 13.0 - t * 1.8) * 10.8)
	silk(stream, MOON, 0.82 * gain, 1.31, true)
	for j in 3:
		var s := stream[6 + j * 6] + radial(t * 0.88 + j * 2.14) * 7.4
		shard(s, Vector2(sin(t + j) * 1.32, 7.4 - j * 0.7), MOON, gain * 0.88, 0.42)

func _pearl_point(center: Vector2, u: float, wave: float, layer: int) -> Vector2:
	var x := 2.0 * u - 1.0
	var y := 9.0 * sin(5.0 * u + wave) + 8.0 * (1.0 - x * x) - 1.0 + layer * 9.0
	return center + Vector2(x * 40.0, y).rotated(-0.18)

func _clouds() -> void:
	var center := Vector2(627, 204)
	var phase := t * TAU / 9.8
	# A low crescent in the pearl follows the upward arc printed in the stone.
	glow(center, 55.0, Color("4a91e0"), 0.43 + 0.15 * cos(phase))
	for i in 2:
		var curve := PackedVector2Array()
		var sine := phase + i * 1.52
		for j in 25:
			curve.append(_pearl_point(center, j / 24.0, sine, i))
		silk(curve, ICE if i == 0 else MOON, 0.54 + 0.32 * cos(sine), 1.55)
		# Keep the glint on the continuous arc between the 25 stroke vertices.
		var u := 0.5 + 0.375 * sin(sine)
		mote(_pearl_point(center, u, sine, i), 3.24, MOON, 0.77)
		var right := i == 1
		var crest := _age(2.6 + 10.0 * i)
		var side := _age(5.41 + 10.0 * i)
		var base := _age(8.35 + 10.0 * i)
		_facet_light(center, MOON, crest + 1.48, 0.97)
		_silver(0, 0.5 + crest / 5.34, right, 172.0, 1.0 - smoothstep(1.43, 2.66, absf(crest)))
		_silver(1, 0.5 + side / 3.8, right, 118.0, 0.95 * (1.0 - smoothstep(0.74, 1.9, absf(side))))
		_facet_light(Vector2(1212 if right else 42, 410), ICE, side + 1.11, 0.81)
		_silver(2, 0.5 + base / 4.96, right, 162.0, 1.0 - smoothstep(1.31, 2.48, absf(base)))
		_gleam(3, 0.5 - base / 4.94, right, ICE, 0.65 * bell(base, 1.34), 103.0, 1.7)
		_facet_light(Vector2(627, 1255), ICE, base - 1.84, 0.77)
		# A quiet reflection on the opposite upright echoes the silver stream.
		_gleam(4, 0.5 + crest / 5.9, not right, MOON, 0.66 * bell(crest, 1.68), 159.0, 1.63, 5.4)
		_facet_light(Vector2(63 if right else 1191, 722), ICE, crest + 1.34, 0.73)

# 太虚
func _inner_sky() -> void:
	# A cool crescent, pinpoints at different depths, and one soft moving highlight.
	var c := PEARL + Vector2(1.0, 4.0)
	var angle := TAU * t / 9.8
	glow(c, 49.0, Color("112d80"), 0.76)
	glow(c + Vector2(5, 3), 30.0, Color("2964c8"), 0.44)
	var line := PackedVector2Array()
	for j in 32:
		var v := lerpf(-2.69, 1.57, j / 31.0) + 0.41 * sin(angle)
		line.append(c + Vector2(29.0 * sin(v), 18.0 * cos(v)).rotated(-0.46))
	silk(line, SKY, 0.76 + 0.12 * cos(angle), 1.45)
	for i in 3:
		var phase := angle - i * TAU / 3.0 - 0.94
		var pos: Vector2 = c+[Vector2(10, -11), Vector2(-11, 6), Vector2(9, 11)][i]
		pos += Vector2(6.2 * sin(phase), 4.3 * cos(phase + 0.7))
		var pulse := pow(0.5 + 0.5 * cos(phase), 3.2)
		var hue := SKY if i != 1 else IVORY
		glow(pos, 21.0, hue, 0.23 + 0.53 * pulse)
		star(pos, 4.8 + pulse * 13.8, hue, 0.42 + 0.58 * pulse, 0.24 * sin(phase), 1.23)
	for j in 5:
		var u := fposmod(t / 6.1 + j * 0.2, 1.0)
		var d := u * (line.size() - 1)
		var pos := line[int(d)].lerp(line[mini(int(d) + 1, line.size() - 1)], d - int(d))
		mote(pos + Vector2(0, 2.6 * sin(angle + j)), 1.76, SKY, sin(u * PI) * 0.82)
	for i in 2:
		_star_mist(i)

func _star_mist(i: int) -> void:
	var age := _age(2.2 + 4.9 * i, 9.8)
	if absf(age) > 3.25: return
	var power := 1.0 - smoothstep(1.1, 3.25, absf(age))
	var path := PackedVector2Array()
	var dust := PackedVector2Array()
	for j in 27:
		var u := clampf(0.5 + age / 6.5 + (j - 13.0) / 49.0, 0.0, 1.0)
		var pt := cloud.sample_baked(u * cloud.get_baked_length(), true)
		if i == 1: pt.x = 1086.0 - pt.x
		path.append(pt)
		dust.append(pt + Vector2(4.0 * cos(u * 14.0 + age), 7.0 * sin(u * 13.0 - age)))
	silk(path, SKY, power * 0.88, 1.86)
	silk(dust, JADE, power * 0.59, 1.05)
	glow(path[13], 41.0, Color("2aacef"), power * 0.51)
	for j in 6:
		var pos := dust[3 + j * 4] + Vector2(sin(j), cos(j * 2.7 + age)) * 7.0
		mote(pos, 2.43, SKY if j % 2 else IVORY, power * (0.63 + 0.34 * cos(2.6 * age + j * 4.0)))
	star(path[13], 16.6, SKY, power * 0.98, age * 0.19)

func _thread(i: int) -> void:
	var age := _age(3.1 + 10.1 * i, 20.2)
	_gild(course, age, i)
	_gild(lower, age - 4.75, i)
	var pulse := bell(age - 2.4, 0.76)
	var pearl := Vector2(59 if i == 0 else 1027, 713)
	glow(pearl, 47.0, HONEY, 0.57 * pulse)
	star(pearl + Vector2(-4, -4), 24.0, HONEY, pulse, 0.22 * age)
	var bottom := Vector2(543, 1232)
	var light := bell(age - 6.5, 1.24)
	glow(bottom, 54.0, Color("44eaff"), 0.54 * light)
	star(bottom + Vector2(11 * sin(age), 5.0), 19.0, SKY, 0.92 * light, -0.25 * age)

func _gild(strip: Curve2D, age: float, i: int) -> void:
	if absf(age) > 2.53: return
	var power := 1.0 - smoothstep(1.2, 2.53, absf(age))
	var path := PackedVector2Array()
	for j in 29:
		var dist := strip.get_baked_length() * (0.5 + age / 5.06) + (j - 24) * 5.0
		var point := strip.sample_baked(maxf(0.0, dist), true)
		if i == 1: point.x = 1086.0 - point.x
		path.append(point)
	silk(path, HONEY, power, 2.42, true)
	var head := path[25]
	glow(head, 43.0, HONEY, power * 0.84)
	mote(head, 4.5, HONEY, power)
	star(head, 22.5, HONEY, power, age * 0.26)
	for j in 6:
		var pt := path[22 - j * 3] + Vector2(8.0 * sin(age * 2.0 + j * 2.0), -2.0)
		mote(pt, 2.86 - j * 0.18, HONEY, power * (0.86 - j * 0.1))
