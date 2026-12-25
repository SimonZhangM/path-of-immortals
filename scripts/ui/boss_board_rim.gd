extends "res://scripts/ui/battle_rim.gd"
## Each path is measured on a 752-wide reference, preserving the original aspect ratio.
const ART_WIDTH := 752.0
const BOAR := "base.board.qingshihewan_chisong_liaozhu"
const SPIDER := "base.board.yanfu_duzhu"
const HARVEST := "base.board.shouheweng"
const APE := "base.board.yanbilingyuan"
const BADGER := "base.board.tieeyanhuan"
const BOARDS := [BOAR, SPIDER, HARVEST, APE, BADGER]
const FANG := Color("ffce87")
const RUST := Color("ff7542")
const VENOM := Color("baff30")
const STRAW := Color("ffba32")
const SEED := Color("abff6a")
const STONE := Color("fad59c")
const FLINT := Color("ff5824")

var kind: String

func _init(board_id: String) -> void:
	super()
	kind = board_id
	curve_spacing = 1.0
	match kind:
		BOAR:
			_lane([Vector2(92, 496), Vector2(66, 467), Vector2(53, 430), Vector2(48, 399)])
			_lane([Vector2(48, 350), Vector2(46, 317), Vector2(53, 276), Vector2(72, 238)])
			_lane([Vector2(115, 86), Vector2(132, 64), Vector2(161, 21)])
			_lane([Vector2(120, 638), Vector2(134, 659), Vector2(143, 687), Vector2(144, 720)])
		SPIDER:
			_lane([Vector2(79, 35), Vector2(95, 64), Vector2(116, 90), Vector2(128, 120),
				Vector2(131, 161)])
			_lane([Vector2(58, 353), Vector2(70, 384), Vector2(67, 408), Vector2(69, 466)])
			_lane([Vector2(129, 582), Vector2(116, 616), Vector2(97, 647), Vector2(67, 683)])
		HARVEST:
			_lane([Vector2(345, 56), Vector2(299, 49), Vector2(254, 57), Vector2(202, 77)])
			_lane([Vector2(101, 157), Vector2(90, 196), Vector2(74, 232), Vector2(63, 253)])
			_lane([Vector2(93, 298), Vector2(95, 330), Vector2(98, 350), Vector2(102, 369)])
			_lane([Vector2(98, 391), Vector2(89, 408), Vector2(72, 431)])
			_lane([Vector2(132, 496), Vector2(208, 489), Vector2(278, 498), Vector2(352, 489)])
		APE:
			_lane([Vector2(38, 65), Vector2(49, 56), Vector2(65, 50), Vector2(82, 60),
				Vector2(94, 48)])
			_lane([Vector2(82, 60), Vector2(74, 78), Vector2(88, 90), Vector2(112, 70)])
			_lane([Vector2(65, 50), Vector2(74, 35)])
			_lane([Vector2(52, 70), Vector2(64, 80), Vector2(74, 78), Vector2(56, 99)])
		BADGER:
			_lane([Vector2(378, 96), Vector2(377, 75), Vector2(379, 62), Vector2(376, 41)])
			_lane([Vector2(41, 710), Vector2(55, 695), Vector2(61, 686), Vector2(83, 673),
				Vector2(99, 663)])
			_lane([Vector2(55, 634), Vector2(59, 575), Vector2(28, 523), Vector2(49, 478),
				Vector2(91, 438), Vector2(90, 401), Vector2(57, 355), Vector2(30, 310),
				Vector2(57, 275), Vector2(85, 236), Vector2(90, 199), Vector2(57, 152),
				Vector2(38, 133)])

func fit(art_size: Vector2, _source_size: Vector2) -> void:
	scale = Vector2.ONE * art_size.x / ART_WIDTH

func _draw() -> void:
	match kind:
		BOAR: _boar()
		SPIDER: _spider()
		HARVEST: _harvest()
		APE: _ape()
		BADGER: _badger()

func _flip(p: Vector2, right: bool, bottom := false) -> Vector2:
	return Vector2(ART_WIDTH - p.x if right else p.x, ART_WIDTH - p.y if bottom else p.y)

func _at(k: int, u: float, right := false, bottom := false) -> Vector2:
	var path := lines[k]
	return _flip(path.sample_baked(path.get_baked_length() * clampf(u, 0.0, 1.0), true), right, bottom)

# The tail fades on the actual path, without a flash at either end.
func _glide(k: int, u: float, right: bool, hue: Color, span: float, width: float, power: float) -> void:
	if u < 0.0 or u > 1.0: return
	var gain := smoothstep(0.0, 0.19, u) * (1.0 - smoothstep(0.79, 1.0, u)) * power
	if gain < 0.01: return
	var line := PackedVector2Array()
	for i in 25: line.append(_at(k, u + span * (i / 24.0 - 0.57), right))
	silk(line, hue, gain, width)
	var p := _at(k, u, right)
	glow(p, 28.0, hue, gain * 0.61)
	mote(p, 2.8, hue, gain)
	for i in 4:
		var pt := line[3 + i * 5] + radial(u * 4.1 + i * 2.4) * (4.1 + i)
		mote(pt, 1.42 + 0.31 * i, hue, gain * (0.58 + 0.36 * sin(u * 7.0 + i * 2.1)))

# Boar. An ivory reflection breaks at the rope, leaving russet dust behind.
func _boar() -> void:
	for i in 2:
		var right := i == 1
		var age := _age(1.87 + i * 5.3, 10.6)
		for k in 2:
			var u := 0.5 + (age + 1.06 - k * 1.72) / 1.75
			if u < 0.0 or u > 1.0: continue
			var a := pow(sin(PI * u), 0.79)
			var p := _at(k, u, right)
			var normal := (_at(k, u + 0.02, right) - _at(k, u - 0.02, right)).normalized().orthogonal()
			var diag := normal.rotated(0.54 if right else -0.54) * (9.0 + 9.0 * a)
			glow(p, 32.0, RUST, 0.79 * a)
			_glide(k, u, right, FANG, 0.64, 1.39, 0.83)
			silk([p - diag, p - 0.35 * diag, p, p + 0.35 * diag, p + diag], IVORY, 0.93 * a, 1.18)
			star(p, 18.2, FANG, 0.94 * a, 0.35 * u)
		# A short russet reflection runs from the lacing onto the edge of the hide.
		for edge in 2:
			var q := 0.5 + _age(2.14 + i * 5.3 + edge * 2.75, 10.6) / 3.46
			if q <= 0.0 or q >= 1.0: continue
			var power := sin(PI * q)
			var trail := PackedVector2Array()
			for k in 21:
				var v := clampf(q + (k - 13.0) / 28.0, 0.0, 1.0)
				var pos := Vector2(335.0 - 123.0 * v, 53.0 - 18.0 * v + 3.5 * sin(PI * v))
				if edge == 1: pos.y = 697.0 + 12.0 * v - 6.0 * sin(v * PI)
				trail.append(_flip(pos, right if edge == 0 else not right))
			silk(trail, RUST, power * 0.84, 1.27)
			glow(trail[13], 23.0, RUST, power * 0.69)
			for k in 4:
				var pos := trail[3 + k * 4] + Vector2(2.0, sin(7.7 * q + 2.1 * k) * 7.0)
				mote(pos, 1.65 + k * 0.28, FANG if k == 3 else RUST, power * 0.96)
		var settle := bell(age + 0.14, 0.86)
		for n in 6:
			var q := fposmod(0.44 * t + n * 0.16667, 1.0)
			var dust := _flip(Vector2(40.0 + 21.0 * sin(n * 2.77 + q * 2.5), 414.0 - 100.0 * q), right)
			mote(dust, 2.4 - n * 0.16, RUST, settle * sin(q * PI))
		for k in 2:
			var q := 0.5 + _age(4.19 + i * 5.3 + k * 0.85, 10.6) / 2.35
			var other := right if k == 0 else not right
			_glide(k + 2, q, other, FANG, 0.71, 1.29, 0.89)
			var a := sin(PI * clampf(q, 0.0, 1.0))
			star(_at(k + 2, q, other), 13.0, IVORY, a * 0.96, -0.42 + q * 0.5)

# Spider. A bead clings to the tip, stretches under gravity and detaches outside the grid.
func _venom_drop(p: Vector2, r: float, power: float, stretch: float) -> void:
	if power < 0.015: return
	glow(p, r * 4.7, VENOM, power * 0.87)
	draw_set_transform(p, 0.0, Vector2(1.0, stretch))
	ParticleDot.draw(self, Vector2.ZERO, r, Color("588219", 0.9 * power))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 25, Color("d1ff53", power), 1.22, true)
	glow(Vector2(0.08, 0.38) * r, r * 1.24, VENOM, power)
	mote(Vector2(-0.33, -0.46) * r, 1.62, IVORY, power)
	draw_set_transform(Vector2.ZERO)

func _spider() -> void:
	for i in 2:
		var right := i == 1
		var a := _age(2.18 + i * 5.5, 11.0)
		_glide(0, 0.5 + (a + 1.13) / 2.45, right, VENOM, 0.69, 1.54, 1.0)
		var poison := bell(a, 1.02)
		var tip := _at(0, 1.0, right)
		_venom_drop(tip + Vector2(0, 4.0 * poison), 3.0 + 2.7 * poison, poison, 1.24)
		for n in 5:
			var p := _flip(Vector2(85.0 + 8.0 * n, 51.0 + n * 13.0 + 3.0 * sin(a * 1.6 + n)), right)
			mote(p, 1.76, VENOM, 0.9 * bell(a + 1.65 - 0.16 * n, 0.67))
		var veil := _age(0.84 + i * 5.5, 11.0)
		for j in 2:
			var strength := bell(veil - 1.26 * j, 1.08)
			var p := _flip(Vector2(169, 93), right, j == 1)
			if j == 1: p.y-=23.0
			var d := Vector2(22.0 if not right else -22.0, 10.0 if j == 0 else -10.0)
			silk([p - d, p - d * 0.54 + Vector2(0, 2), p, p + d * 0.56 - Vector2(0, 3), p + d], Color("e8ff97"), 0.94 * strength, 0.91)
			star(p, 11.0, VENOM, strength, 0.2 * veil)
			var origin := _flip(Vector2(66, 274), right, j == 1)
			var age := _age(3.3 + i * 5.5 + 1.18 * j, 11.0)
			var g := bell(age, 0.82)
			glow(origin, 28.0, VENOM, 0.58 * g)
			for k in 4:
				var pos := origin + radial(1.56 * k + 0.22 * sin(age * 2.0)) * (10.0 + 5.0 * cos(k + age))
				mote(pos, 2.58 - k * 0.25, VENOM, 0.9 * g)
		var sec := _age(4.54 + i * 5.5, 11.0)
		_glide(1, (sec + 2.33) / 1.77, right, VENOM, 0.64, 1.69, 0.99)
		var begin := _at(1, 1.0, right)
		var fill := smoothstep(-1.48, -0.13, sec)
		if sec > -1.48 and sec < 0.83:
			var drop := maxf(sec, 0.0)
			var away := Vector2(2.8 * sin(drop * 2.2), 6.0 * fill + 118.0 * drop * drop)
			var gain := fill * (1.0 - smoothstep(0.35, 0.8, sec))
			if sec < 0.24:
				silk([begin - Vector2(0, 21), begin, begin + away], VENOM, gain * (1.0 - smoothstep(0.0, 0.24, sec)), 1.46)
			_venom_drop(begin + away, 3.0 + 3.5 * fill, gain, 1.14 + 0.45 * bell(sec, 0.24))
			for j in 3:
				var small := maxf(sec - 0.15 * j, 0.0)
				mote(begin + Vector2(sin(j * 5.0) * 8.0, 110.0 * small * small), 2.0 - j * 0.26, VENOM, 0.78 * gain * smoothstep(0.0, 0.29, small))
		_glide(2, (sec + 0.1) / 2.5, right, VENOM, 0.64, 1.15, 0.88)
		# A fine signal travels the existing silk well outside the square slots.
		for j in 2:
			var q := bell(sec + 1.93 - 2.65 * j, 0.91)
			var p := _flip(Vector2(72, 213) if j == 0 else Vector2(76, 522), right)
			for spoke in 3:
				var d := Vector2.from_angle(spoke * PI / 3.0 + 0.9) * 26.0
				silk([p - d, p - d * 0.3, p, p + d * 0.3, p + d], Color("dfed91"), 0.7 * q, 0.56)
			star(p, 11.0, VENOM, q * 0.8, sec * 0.19)
	var breath := 0.5 + 0.5 * cos(t * 1.26)
	glow(Vector2(379, 108), 23.0, VENOM, 0.47 * breath)
	mote(Vector2(379, 124), 2.83, VENOM, 0.21 + 0.77 * breath)

# Straw keeper. Green kernels in the knot and wind-shaken flecks of husk.
func _husk(p: Vector2, angle: float, size: float, power: float) -> void:
	if power < 0.015: return
	var axis := radial(angle) * size
	var side := axis.orthogonal() * (0.24 + 0.12 * cos(angle * 2.0))
	glow(p, 2.7 * size, STRAW, power * 0.51)
	draw_polygon([p - axis, p + side, p + axis, p - side], [Color(STRAW, power), Color(IVORY, power), Color("ffdc78", power), Color("c17522", power)])
	draw_line(p - axis * 0.56, p + axis * 1.48, Color(IVORY, power * 0.91), 0.86, true)

func _harvest() -> void:
	for i in 2:
		var right := i == 1
		var age := _age(1.55 + i * 5.4, 10.8)
		var pulse := bell(age + 0.62, 1.27)
		var knot := _flip(Vector2(367, 61), right)
		glow(knot, 32.0, Color("61b226"), 0.72 * pulse)
		shard(knot, Vector2(2.5 if right else -2.5, 6.0), SEED, 0.98 * pulse, 0.59)
		star(knot, 13.0, SEED, pulse, age * 0.27)
		for j in 2:
			var path := PackedVector2Array()
			for k in 19:
				var u := k / 18.0
				path.append(_flip(Vector2(355.0 - u * (64.0 - j * 19.0), 45.0 - u * 17.0 - sin(u * PI * 0.92) * (17.0 - j * 4.0)), right))
			silk(path, SEED, pulse * 0.79, 1.07)
		_glide(0, 0.5 + age / 2.84, right, STRAW, 0.71, 1.51, 0.97)
		for j in 3:
			var q := (age + 0.42 - 0.26 * j) / 2.31
			if q < 0.0 or q > 1.0: continue
			var p := Vector2(268.0 - 25.0 * j - 78.0 * q, 54.0 + j * 5.0 - sin(q * PI) * 24.0 + 13.0 * q)
			_husk(_flip(p, right), q * 4.6 + j * 1.4, 7.6 - j * 0.69, sin(PI * q))
		var side := _age(3.87 + i * 5.4, 10.8)
		for j in 3:
			_glide(j + 1, 0.5 + (side + 0.92 - j * 0.96) / 1.84, right, STRAW if j != 1 else SEED, 0.81, 1.39, 0.97)
		for j in 4:
			var q := (side + 1.47 - 0.72 * j) / 2.69
			if q < 0.0 or q > 1.0: continue
			var p := Vector2(82.0 - 48.0 * q + 13.0 * sin(q * 7.8 + j * 3.0), 178.0 + j * 54.0 + (81.0 + j * 8.0) * q + 10.0 * q * q)
			_husk(_flip(p, right), q * 5.3 + j * 2.3, 7.2 - 0.5 * sin(j), sin(PI * q))
			mote(_flip(p + Vector2(4.0 * cos(q * 7.0), -16.0), right), 1.92, IVORY, sin(PI * q) * 0.92)
		_glide(4, 0.5 + _age(6.32 + i * 5.4, 10.8) / 2.89, right, STRAW, 0.6, 1.39, 0.96)

# Ape. A pale mineral seam lights up on the different faces of a stone.
func _ape() -> void:
	for i in 4:
		var right := i == 1 or i == 2
		var bottom := i >= 2
		var age := _age(1.42 + 2.88 * i, 11.52)
		if absf(age) > 2.42: continue
		var core := _flip(Vector2(74, 70), right, bottom)
		var dust := bell(age, 1.27)
		glow(core, 51.0, Color("ae804b"), 0.48 * dust)
		for j in 4:
			var energy := bell(age + 0.51 - 0.31 * j, 0.74)
			var path := PackedVector2Array()
			for k in 22:
				path.append(_at(j, k / 21.0, right, bottom))
			silk(path, STONE, energy * 0.91, 1.06)
			var v := clampf((age + 1.36 - 0.32 * j) / 1.79, 0.0, 1.0)
			mote(_at(j, v, right, bottom), 2.67, IVORY, energy)
		var q := clampf(0.5 + age / 2.38, 0.0, 1.0)
		var shine := _flip(Vector2(49.0 + 46.0 * q, 54.0 + 26.0 * q), right, bottom)
		var axis := Vector2(-9 if right == bottom else 9, 14) * dust
		silk([shine - axis, shine, shine + axis], IVORY, dust, 1.46)
		star(shine, 17.0, IVORY, 0.9 * dust, -0.28 + q * 0.65)
		for j in 7:
			var progress := (age + 1.05 - 0.18 * j) / 1.8
			if progress < 0.0 or progress > 1.0: continue
			var start := _flip(Vector2(47.0 + 6.0 * j, 57.0 + 14.0 * sin(1.67 * j)), right, bottom)
			var p := start + Vector2((-1.0 if not right else 1.0) * (9.0 + 15.0 * sin(1.87 * j)) * progress, -27.0 * progress + 54.0 * progress * progress)
			var amount := pow(sin(PI * progress), 1.32)
			shard(p, radial(2.8 * progress + j * 1.1) * (2.6 + j * 0.36), STONE, amount * 0.93, 0.68)
	# A small secondary reflection moves down the upright before the next corner.
	for side in 2:
		var offset := _age(3.0 + 5.76 * side, 11.52)
		if absf(offset) > 2.0: continue
		var p := _flip(Vector2(69.0 + 9.0 * sin(2.0 * offset), 280.0 + offset * 20.0), side == 1)
		var energy := bell(offset, 0.98)
		glow(p, 27.0, STONE, energy * 0.58)
		star(p, 12.0, IVORY, 0.87 * energy, offset * 0.37)

# Badger. Red light lives inside existing fissures, with a few embers drifting upwards.
func _ember_vent(k: int, right: bool, age: float, strength: float) -> void:
	var heat := bell(age, 1.21) * strength
	if heat < 0.008: return
	var line := PackedVector2Array()
	for j in 20:
		line.append(_at(k, j / 19.0, right))
	silk(line, Color("f62a08"), heat, 2.52)
	silk(line, Color("ffc547"), heat, 0.82)
	var center := _at(k, 0.5 + 0.19 * sin(2.0 * age), right)
	glow(center, 38.0, Color("ff380f"), heat * 0.84)
	mote(center, 2.63, STRAW, 0.88 * heat)
	for j in 8:
		var q := (age + 1.42 - 0.29 * j) / (1.18 + 0.3 * cos(j))
		if q <= 0.0 or q >= 1.0: continue
		var p := _at(k, 0.25 + 0.5 * fposmod(0.38 * j, 1.0), right)
		p += Vector2((14.0 * sin(2.41 * j) + 8.0 * sin(5.0 * q + j)) * q, -(29.0 + 13.0 * sin(j * 3.75)) * pow(q, 0.86))
		var a := sin(PI * q) * strength
		var flame := STRAW.lerp(FLINT, q)
		glow(p, 10.0, FLINT, a * 0.77)
		shard(p, Vector2(1.33 * cos(4.0 * q + j), 2.31 + j * 0.18), flame, a, 0.44)
		mote(p, 1.91 - q, flame, a)

func _badger() -> void:
	_ember_vent(0, false, _age(1.28, 5.75), 1.0)
	for i in 2:
		var right := i == 1
		var heat := _age(2.71 + 5.75 * i, 11.5)
		_ember_vent(1, right, heat, 1.0)
		var u := 0.5 + _age(5.35 + 5.75 * i, 11.5) / 4.83
		_glide(2, u, right, FLINT, 0.24, 1.71, 0.92)
		if u < 0.0 or u > 1.0: continue
		var gain := smoothstep(0.0, 0.21, u) * (1.0 - smoothstep(0.79, 1.0, u))
		for j in 6:
			var v := u - 0.022 * j
			var p := _at(2, v, right) + Vector2(sin(u * 13.0 + j * 2.6) * 12.0, 6.0 * cos(u * 14.0 + 1.82 * j))
			mote(p, 2.22 - j * 0.14, STRAW if j % 3 == 0 else FLINT, gain * (0.64 + 0.31 * sin(10.0 * u + j)))
