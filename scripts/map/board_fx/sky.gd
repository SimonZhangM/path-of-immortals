extends "res://scripts/entry/root_particles/brush.gd"
## Coordinates are measured on the original 1254px panel painting, below the grid.
const CORE := Vector2(638, 1044)
const PEARL := Color("fff5be")
const PENDANT := Vector2(637.5, 187)
const STARS := [Vector2(462.5, 194), Vector2(559, 235), Vector2(949, 326),
	Vector2(567, 84), Vector2(476, 244), Vector2(734, 163), Vector2(814, 133), Vector2(506, 147)]
const MIST := Color("77eeef")
const SKY := Color("6fcfff")
# Painted ellipses sit progressively lower as their radii increase.
const RINGS := [Vector4(638.3, 1044.7, 111.2, 19.1), Vector4(634.8, 1049.8, 240.9, 45.9),
	Vector4(628.5, 1068.4, 355.2, 70.7), Vector4(629, 1070.2, 399, 83.5), Vector4(630.5, 1080.9, 454.4, 91.6)]
var age := -10.0

var tier := 0
var sheet: ColorRect

func fit(backdrop: TextureRect, panel: Control) -> void:
	var crop := (backdrop.texture as AtlasTexture).region
	if backdrop.size.x <= 0 or backdrop.size.y <= 0: return
	scale = backdrop.size / crop.size
	position = -crop.position * scale
	if tier != 5: return
	if sheet == null:
		sheet = ColorRect.new()
		sheet.name = "LingxiaoMist"
		sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheet.size = Vector2(1254, 1254)
		sheet.show_behind_parent = true
		var fx := ShaderMaterial.new()
		fx.shader = preload("clouds.gdshader")
		sheet.material = fx
		add_child(sheet)
	# The sky painting extends past the panel. Stop at the gold stroke, even
	# when the artwork is zoomed or cropped asymmetrically.
	var painting := get_global_transform()
	if is_zero_approx(painting.determinant()): return
	var bounds := painting.affine_inverse() * panel.get_global_rect()
	sheet.material.set_shader_parameter("frame_x", Vector2(bounds.position.x, bounds.end.x))

func seek(seconds: float, phase: float) -> void:
	t = seconds
	age = phase
	if sheet != null: sheet.material.set_shader_parameter("seconds", age)
	queue_redraw()

# The lowest point on the outer painted ellipse touches the gold frame.
# Fade the head, the trailing filament and each reflection at its own height.
func floor_gain(p: Vector2) -> float:
	return 1.0 - smoothstep(1144.0, 1167.0, p.y)

func star(p: Vector2, r: float, c: Color, a: float, roll = 0.0, tall = 1.1) -> void:
	super.star(p, r, c, a * floor_gain(p), roll, tall)

func mote(p: Vector2, r: float, c: Color, a: float) -> void:
	super.mote(p, r, c, a * floor_gain(p))

func orbit(ring: Vector4, a: float) -> Vector2:
	return Vector2(ring.x + ring.z * cos(a), ring.y + ring.w * sin(a))

func brush_arc(ring: Vector4, a: float, span: float, c: Color, light: float, w: float) -> void:
	if light < 0.012: return
	var line := PackedVector2Array()
	for i in 39: line.append(orbit(ring, a - span * (1.0 - i / 38.0)))
	if ring.z < 395.0:
		silk(line, c, light, w, true)
	else:
		for k in 3:
			var shades := PackedColorArray()
			var hue := c.lerp(IVORY, [0.0, 0.22, 0.87][k])
			for j in line.size():
				var alpha: float = light * [0.15, 0.43, 1.0][k] * pow(j / 38.0, 1.46) * floor_gain(line[j])
				shades.append(Color(hue, alpha))
			draw_polyline_colors(line, shades, w * [11.0, 4.6, 1.72][k], true)
	var end := line[-1]
	var glow_gain := 1.0 if ring.z < 395.0 else 1.0 - smoothstep(1132.0, 1159.0, end.y)
	glow(end, 24.0 * w, c, 0.44 * light * glow_gain)
	mote(end, 2.3 * w, c, 0.93 * light)
	for i in 7:
		var k := fposmod(t * 0.45 + i * 7.147, 1.0)
		var p := orbit(ring, a - span * k) + Vector2(1.0, 6.0 * sin(11.7 * i + t * 2.9) * k)
		mote(p, 1.3 + 0.48 * sin(i * 4.0), c, light * sin(PI * k) * 0.83)

func _draw() -> void:
	if tier == 1:
		dawn()
		return
	var fade := smoothstep(0.0, 0.41, age)
	var impact: float = [0.0, 0.0, 0.51, 0.91, 1.36, 1.37, 2.03][tier]
	var burst := bell(age - impact, 0.26)
	var accent: Color = [MIST, MIST, MIST, Color("72ffbe"), Color("ffc071"), Color("caeaff"), SKY][tier]
	if tier == 6:
		# Let the real stars recede in the sky behind the panel, never over the text.
		glow(Vector2(637.0, 287.0), 747.0, Color("030e2d"), 0.62 * bell(age - 0.34, 0.44))
		sky(0.55 * fade * smoothstep(0.4, 1.1, age))
	else:
		sky(0.8 * fade)
	var power := fade * (0.72 + 0.18 * cos(age * 1.9) + 0.42 * burst)
	for i in RINGS.size():
		var r: Vector4 = RINGS[i]
		var angle: float = [0.72, -0.45, 0.34, -0.17, 0.195][i] * (age + 1.65 * smoothstep(impact - 0.27, impact + 0.95, age))
		for j in 2:
			var a := angle + PI * j + i * 1.21
			var color := accent if i % 2 == 0 else PEARL
			brush_arc(r, a, (1.1 if i % 2 == 0 else -0.93) * (1.0 - i * 0.11), color, power * (0.81 if i != 3 else 0.58), 1.79)
			star(orbit(r, a), 13.0, color, 0.78 * power, 0.0, 0.65)
	if tier == 6:
		for side: float in [-1.0, 1.0]:
			for j in 3:
				var q := smoothstep(1.91 + 0.07 * j, 2.56 + 0.074 * j, age)
				var bright := sin(PI * q)
				var r: Vector4 = RINGS[j + 2]
				if bright > 0.001:
					brush_arc(r, PI * 0.5 + side * 1.67 * q, side * 0.76, PEARL, bright, 2.8)
	glow(CORE, 102.0, accent, 0.26 * power + 0.56 * burst)
	star(CORE, 26.0 + 34.0 * burst, PEARL, power, 0.0, 1.35)
	for i in 42:
		var z := i * 21.727
		var q := fposmod(0.29 * age + z, 1.0)
		var p := orbit(RINGS[2 + i % 3], z + 0.079 * age)
		p += Vector2(12.0 * sin(z + q * 4.0), -(49.0 + 89.0 * cos(z) * cos(z)) * q)
		mote(p, 1.99 + 0.9 * cos(z * 2.0), accent if i % 2 else PEARL, power * sin(PI * q) * (0.43 + 0.23 * cos(z + age * 3.0)))

func dawn() -> void:
	var show := smoothstep(-0.52, 0.17, age)
	var bloom := bell(age - 0.08, 0.36)
	var pulse := 0.5 + 0.5 * sin((age + 0.43) * 1.72)
	var strength := show * (0.65 + 0.25 * pulse) + 0.4 * bloom
	if strength < 0.001: return
	if age > 0.55: sky(smoothstep(0.55, 1.36, age))
	var sweep := smoothstep(-0.34, 1.1, age)
	# Gold runs clockwise and the blue outer wake slowly counter-rotates.
	for i in RINGS.size():
		var r: Vector4 = RINGS[i]
		var v: float = [0.92, -0.47, 0.31, 0.21, -0.19][i]
		var tilt: float = [0.94, 1.28, 0.97, 0.62, 0.59][i]
		var brightness: float = [0.84, 0.68, 0.84, 0.49, 0.74][i]
		var c := SKY if i == 4 else (MIST if i == 1 else PEARL)
		for j in 2:
			var a := v * (age + 1.23 * sweep) + i * 2.52 + PI * j
			var light := strength * brightness * (0.85 + 0.15 * cos(t * 2.8 + i))
			brush_arc(r, a, signf(v) * tilt, c, light, 1.92 if i < 2 else 1.56)
			star(orbit(r, a), 11.8, c, light * (0.61 + 0.35 * cos(a * 4.0 + i)), 0.02, 0.68)
	# Only the reflections move; the distant bank stays perfectly still.
	glow(CORE, 107.0, MIST, 0.105 * strength + 0.38 * bloom)
	glow(CORE, 52.0, PEARL, 0.33 * strength + 0.59 * bloom)
	star(CORE, 26.0 + 12.0 * pulse + 31.0 * bloom, PEARL, 0.76 * strength, 0.0, 1.45)
	for i in 37:
		var z := float(i) * 11.387
		var q := fposmod(t / (3.2 + 0.8 * sin(z)) + 0.67 * z, 1.0)
		var p := orbit(RINGS[1 + i % 3], z + age * 0.071)
		p += Vector2(12.0 * sin(z + q * 6.0), -q * (38.0 + 100.0 * cos(z) * cos(z)))
		var b := strength * sin(PI * q) * (0.44 + 0.21 * cos(z * 0.49 + t * 2.6))
		mote(p, 1.95 + 0.79 * sin(z), PEARL if i % 3 == 0 else MIST, b)
	if age < 1.85: wake()

func sky(fade: float) -> void:
	# Reflect the light of the upper jade in the existing pendant and stars.
	# A stationary glint is distinct from a star falling into the board.
	var beat := fposmod(age - 0.62, 5.4)
	var gleam := fade * bell(beat - 1.13, 0.61)
	star(PENDANT, 21.0, PEARL, 0.84 * gleam, 0.0, 1.62)
	glow(PENDANT, 44.0, SKY, 0.32 * gleam)
	mote(Vector2(637.5, 130.5), 1.72, PEARL, fade * 0.62 * bell(beat - 1.47, 0.42))
	mote(Vector2(637.5, 247.0), 2.05, PEARL, fade * 0.68 * bell(beat - 1.68, 0.36))
	for i in STARS.size():
		var q := 0.5 + 0.5 * cos((age - 1.3 - i * 1.76) * TAU / (4.61 + 1.16 * sin(i * 7.13)))
		var glint := fade * pow(q, 5.0)
		if i < 3:
			star(STARS[i], 15.5, PEARL, 0.72 * glint, 0.0, 1.26)
		else:
			star(STARS[i], 9.2, SKY, 0.63 * glint, 0.10, 1.2)
	# One short reflection at a time, just on the outer painted arc.
	var q := (beat - 1.46) / 2.52
	if q <= 0.0 or q >= 1.0: return
	var side := -1.0 if int((age - 0.62) / 5.4) % 2 == 0 else 1.0
	var points := PackedVector2Array()
	for i in 24:
		var x := side * (4.0 + 151.0 * q + 54.0 * i / 23.0)
		points.append(Vector2(637.5 + x, 571.8 - sqrt(335.0 * 335.0 - x * x)))
	var strength := fade * sin(PI * q)
	silk(points, PEARL, 0.61 * strength, 0.93)
	mote(points[14], 2.16, PEARL, 0.76 * strength)

func wake() -> void:
	var h := smoothstep(-0.45, 0.43, age)
	var light := smoothstep(-0.49, -0.06, age) * (1.0 - smoothstep(0.24, 1.12, age))
	# Shafts widen from the central star and terminate behind the lifted board.
	for i in 17:
		var z := float(i) * 7.84
		var p := CORE + Vector2(54.0 * sin(z), 0.0)
		var tip := p + Vector2(147.0 * h * sin(z), -h * (134.0 + 105.0 * absf(cos(z))))
		var w := Vector2(3.9 + 2.3 * cos(z), 0.0)
		var c := Color(MIST.lerp(PEARL, 0.47 + 0.46 * sin(z)), light * (0.18 + 0.10 * cos(z + age * 5.0)))
		var clear := Color(c, 0.0)
		draw_primitive([p - w, p + w, tip + 4.0 * w, tip - 4.0 * w], [c, c, clear, clear], [])
	for side: float in [-1.0, 1.0]:
		for j in 3:
			var q := smoothstep(-0.35 + j * 0.077, 0.63 + j * 0.088, age)
			if q <= 0.0: continue
			var path := PackedVector2Array()
			for i in 44:
				var x := q * i / 43.0
				var d := Vector2(0, 2).bezier_interpolate(Vector2(224 + 20 * j, 2), Vector2(389 - 42 * j, -61), Vector2(265 + 33 * j, -274), x)
				path.append(CORE + Vector2(side * d.x, d.y))
			var c := PEARL if j == 1 else MIST
			silk(path, c, light * (0.8 - 0.13 * j), 2.3 - j * 0.31, true)
			star(path[-1], 14.0, c, light, 0.05)
	for i in 83:
		var z := float(i) * 7.31
		var q := (age + 0.26 - 0.41 * absf(sin(z))) / (0.94 + 0.58 * absf(cos(z * 2.1)))
		if q < 0.0 or q > 1.0: continue
		var p := CORE + Vector2((58.0 + 343.0 * (1.0 - pow(1.0 - q, 2.2))) * sin(z), -q * (92.0 + 209.0 * absf(cos(z * 0.36))))
		p.x += 17.0 * sin(q * 5.56 + z)
		var color := MIST if i % 3 else PEARL
		var power := sin(sqrt(q) * PI)
		if i % 9 == 0: star(p, 10.0, color, power, 0.03)
		else: mote(p, 1.99 + 0.91 * cos(z * 3.0), color, power)
