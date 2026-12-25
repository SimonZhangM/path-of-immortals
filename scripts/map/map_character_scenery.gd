extends "res://scripts/entry/root_particles/brush.gd"
## Background-only effects. The character panel owns the clock and the UI layout.
const MALE_MORTAL := "res://assets/ui-mianban-character-male1-fanren.webp"
const FEMALE_MORTAL := "res://assets/ui-mianban-character-female1-fanren.webp"
const FEMALE_QI := "res://assets/ui-mianban-character-female1-lianqi.webp"
const PERIOD := 14.0
const LANDING := Vector2(1217, 739)
const SUN := Color("ffe69c")
const SUNLIGHT := Color("ffe497")
const QI_SCALE := 0.95
const BOTTOM_CENTER := Vector2(0.5, 1.0)
var butterfly := preload("map_character_butterfly.gd").new()
var surface := ShaderMaterial.new()
var artwork := ""
var spirit := false
var _particles_enabled := true

func _init() -> void:
	name = "CharacterScenery"
	visible = false
	add_child(butterfly)

func set_particles(enabled: bool) -> void:
	_particles_enabled = enabled
	visible = enabled and artwork in [MALE_MORTAL, FEMALE_MORTAL, FEMALE_QI]
	if surface.shader != null:
		surface.set_shader_parameter(&"effects_enabled", enabled)

func fit_background(art: TextureRect) -> void:
	var path := art.texture.resource_path
	if artwork != path:
		artwork = path
		var supported := artwork in [MALE_MORTAL, FEMALE_MORTAL, FEMALE_QI]
		visible = _particles_enabled and supported
		if not supported:
			if art.material == surface:
				art.material = null
			return
		spirit = artwork == FEMALE_QI
		butterfly.visible = artwork != MALE_MORTAL
		butterfly.spirit = spirit
		if spirit:
			surface.shader = preload("map_character_bamboo.gdshader")
			surface.set_shader_parameter(&"art_scale", QI_SCALE)
			surface.set_shader_parameter(&"pivot", BOTTOM_CENTER)
		else:
			surface.shader = preload("map_character_brook.gdshader")
			surface.set_shader_parameter(&"female", artwork == FEMALE_MORTAL)
		surface.set_shader_parameter(&"randoms", preload("res://assets/map-hepandaotian-ripples.png"))
		# Keep the existing bottom-anchored scale even when water and shadows are off.
		surface.set_shader_parameter(&"effects_enabled", _particles_enabled)
		art.material = surface
		t = 0.0
		advance(0.0)
	# Keep the UI's reference rectangle unchanged. Match the shader's bottom pivot.
	var factor := QI_SCALE if spirit else 1.0
	position = art.size * BOTTOM_CENTER * (1.0 - factor)
	scale = art.size * factor / Vector2(1920, 1080)

func advance(delta: float) -> void:
	if not visible:
		return
	t = fposmod(t + delta, PERIOD)
	surface.set_shader_parameter(&"seconds", t)
	if butterfly.visible:
		butterfly.t = t
		butterfly.queue_redraw()
	queue_redraw()

func _draw() -> void:
	if artwork == MALE_MORTAL:
		_lantern()
		_reflections()
		_brook_pollen()
		_brook_petals()
		_canopy()
		return
	_reflections()
	_pollen()
	_petals()
	if spirit:
		_bamboo()
	else:
		_lantern()
		_fall()

func _lantern() -> void:
	var phase := TAU * t / PERIOD
	var warm := 0.56 + 0.19 * sin(phase * 4.0) + 0.12 * sin(phase * 9.0 + 1.7) + 0.045 * sin(phase * 19.0)
	var lamp := Vector2(673, 307) if artwork == MALE_MORTAL else Vector2(661, 305)
	glow(lamp, 75.0, Color("ff9f34"), warm * 0.45)
	glow(lamp + (Vector2(-2, 1) if artwork == MALE_MORTAL else Vector2(-1, -1)), 25.0, Color("fff1a8"), warm * 0.74)
	glow(Vector2(328, 451), 34.0, Color("ffb254"), warm * 0.38)
	glow(Vector2(43, 846), 103.0, Color("ffb841"), (0.7 - 0.5 * warm) * 0.4)

func _reflections() -> void:
	# Soft broken streaks at different distances. No large stars on the water.
	var sun := SUN if artwork == MALE_MORTAL else SUNLIGHT
	var drift := -24.0 if artwork == MALE_MORTAL else -18.0
	for i in 39:
		var u := fposmod(t * (4 + i % 4) / PERIOD + i * 0.618, 1.0)
		var seed := fposmod(0.37 + i * 0.451, 1.0)
		var p := Vector2(1188.0 + fposmod(0.42 + i * 0.7549, 1.0) * 210.0, 719.0 + seed * 26.0)
		if i % 3 == 1:
			p = Vector2(1281.0 + fposmod(i * 0.3721, 1.0) * 315.0, 753.0 + seed * 45.0)
		elif i % 3 == 2:
			p = Vector2(1516.0 + fposmod(i * 0.3877, 1.0) * 136.0, 666.0 + seed * 18.0)
		if spirit:
			p = Vector2(1288.0 + fposmod(0.34 + i * 0.7549, 1.0) * 195.0, 783.0 + seed * 30.0)
			if i % 3 == 1:
				p = Vector2(1415.0 + fposmod(i * 0.3852, 1.0) * 254.0, 726.0 + seed * 157.0)
			elif i % 3 == 2:
				p = Vector2(1563.0 + fposmod(i * 0.3174, 1.0) * 152.0, 685.0 + seed * 41.0)
		p += Vector2(drift * u, 1.6 * sin(6.1 * i + TAU * u) + 2.5 * u)
		var h := sin(PI * u)
		var a := h * h * (0.56 + 0.31 * sin(i * 2.74 + u * 11.0))
		var delta := Vector2(h * (2.3 + seed * 4.0), 0.0)
		glow(p, 6.5, sun, 0.53 * a)
		draw_line(p - delta, p + delta, Color("fffadc", a), 0.68 + 0.61 * h, true)
		if i % 5 == 0:
			star(p, h * 7.0, sun, a * 0.96, 0.0, 0.76)

func _pollen() -> void:
	for i in 42:
		var u := fposmod(t * (2 + i % 3) / PERIOD + i * 0.618, 1.0)
		var sx := fposmod(i * 0.75488 + 0.1, 1.0)
		var sy := fposmod(i * 0.34251 + 0.4, 1.0)
		var p := Vector2(502.0 + sx * 106.0, 217.0 + sy * 398.0)
		if i % 3 == 1:
			p = Vector2(907.0 + sx * 248.0, 128.0 + sy * 386.0)
		elif i % 3 == 2:
			p = Vector2(1073.0 + sx * 141.0, 571.0 + sy * 351.0)
		if spirit:
			p += Vector2(-u * 54.0 + 13.0 * sin(5.0 * u + i), u * 39.0 + 12.0 * sin(5.0 * u + 4.5 * i))
		else:
			p += Vector2(u * 53.0 + 11.0 * sin(4.0 * u + i), -u * 34.0 + 10.0 * sin(6.0 * u + i * 4.5))
		var a := sin(PI * u) * (0.34 + 0.48 * pow(cos(6.7 * u + i), 4.0))
		var sun := Color("e2ff91") if spirit and i % 4 else SUNLIGHT
		mote(p, 1.15 + sy * 1.05, sun, a)

func _petal(p: Vector2, angle: float, span: float, roll: float, a: float) -> void:
	var d := radial(angle) * span
	var n := d.orthogonal() * roll
	var tip := Color("fffefa" if spirit else "fff4de", a)
	var base := Color("ffc372" if spirit else "ed577a", a)
	var center := Color("fff8dd" if spirit else "ffb0bc", a)
	draw_polygon([p - d, p - n * 0.78, p + d * 0.48 - n, p + d * 0.92 - n * 0.56, p + d * 0.75,
		p + d + n * 0.27, p + d * 0.62 + n * 0.83, p + n * 0.85],
		[base, center, tip, tip, center, tip, tip, center])
	draw_line(p - d, p + d * 0.46, Color("fff9c8", 0.67 * a), 0.55, true)

func _petals() -> void:
	for i in 9:
		var u := fposmod(t / PERIOD + i * 0.38197, 1.0) * (2.41 if spirit else 3.1)
		if u > 1.0: continue
		var h := 4.3 * u + 2.8 * i
		var p := Vector2(978.0 + 22.0 * sin(i) + u * (129.0 + 55.0 * cos(i * 3.6)), 538.0 + i * 2.0 - 53.0 * sin(PI * u) + 171.0 * u * u)
		if spirit:
			p = Vector2(1147.0 + 48.0 * cos(3.6 * i) - u * (79.0 + 62.0 * sin(3.14 * i + 0.52)), 338.0 + i * 3.0 + 337.0 * u)
		p += Vector2(21.0 * sin(2.4 * h), 7.0 * cos(3.5 * h))
		var a := smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.75, 1.0, u))
		_petal(p, 1.2 * h + 0.4 * sin(2.0 * h), 4.5 + 1.3 * sin(i * 1.72), 0.19 + 0.51 * absf(cos(2.4 * h)), a)

func _fall() -> void:
	# A separate blossom reaches the sunlit water after the butterfly takes off.
	var fall := 9.62
	if t < fall:
		var u := t / fall
		var a := u * TAU * 3.45
		var p := Vector2(917, 206).lerp(LANDING, u)
		p += Vector2(70.0 * sin(a) + 16.0 * sin(a * 1.74), 17.0 * cos(2.0 * a)) * sin(PI * u)
		var settle := smoothstep(0.92, 1.0, u)
		_petal(p, lerpf(0.17 - 0.84 * cos(a) + 0.24 * sin(2.4 * a), 0.17, settle), 8.0,
				lerpf(0.42 + 0.29 * cos(a * 1.65), 0.33, settle), smoothstep(0.0, 0.085, u))
	else:
		var dt := t - fall
		_ripples(dt)
		var p := LANDING + Vector2(-7.7 * dt, 0.59 * dt + 0.8 * sin(4.0 * dt))
		var a := 1.0 - smoothstep(2.74, 4.28, dt)
		draw_line(p + Vector2(-6, 1.8), p + Vector2(6, 2.8), Color("164446", 0.69 * a), 1.75, true)
		_petal(p, 0.09 + 0.08 * cos(dt * 2.4), 8.0, 0.33, a)

func _bamboo() -> void:
	# Two narrow leaf blades on different planes. The near one passes the rail.
	for i in 2:
		var u := fposmod(t / PERIOD + 0.54 * i, 1.0) * 1.53
		if u > 1.0: continue
		var a := u * TAU * 2.79 + 1.97 * i
		var p := Vector2(1164, 93).lerp(Vector2(1060, 686), u) if i == 0 else Vector2(565, 130).lerp(Vector2(403, 739), u)
		p += Vector2(61.0 * sin(a) + 16.0 * cos(1.6 * a), 15.0 * sin(2.0 * a)) * sin(PI * u)
		if i == 0: p.x += 78.0 * sin(PI * u)
		var angle := 0.5 + 0.89 * cos(a) + 0.21 * sin(3.2 * a)
		var d := radial(angle) * (15.0 - 3.1 * i)
		var n := d.orthogonal() * (0.16 + 0.106 * sin(1.35 * a))
		var alpha := smoothstep(0.0, 0.13, u) * (1.0 - smoothstep(0.79, 1.0, u))
		var lo := Color("56771f", alpha)
		var hi := Color("dfeb65", alpha)
		var mid := Color("a7c436", alpha)
		draw_polygon([p - d, p - d * 0.28 - n * 0.88, p + d * 0.55 - n * 0.87, p + d + n * 0.1, p + d * 0.24 + n * 0.46, p - d * 0.45 + n * 0.46],
			[lo, mid, hi, hi, mid, lo])
		draw_line(p - d * 1.17, p - n * 0.22, Color("effc97", alpha * 0.9), 0.82, true)
		draw_line(p - n * 0.22, p + d, Color("f8ffad", alpha * 0.7), 0.65, true)

func _ripples(dt: float) -> void:
	for i in 2:
		var age := dt - 0.41 * i
		if age > 0.0 and age < 3.2:
			_wave(LANDING + Vector2(-2.4, 0.3) * age, age / 3.2, 1.0 - 0.32 * i)

func _wave(p: Vector2, u: float, intensity: float) -> void:
	var r := 2.0 + (1.0 - pow(1.0 - u, 1.64)) * 44.0
	var a := intensity * (1.0 - smoothstep(0.09, 1.0, u)) * smoothstep(0.0, 0.055, u)
	var last := p + Vector2(r, 0.0)
	for i in range(1, 77):
		var phi := TAU * i / 76.0
		var pos := p + Vector2(cos(phi) * r, sin(phi) * r * 0.267 + 0.39 * sin(phi * 6.0 + u * 5.0) * sin(PI * u))
		var c := 0.48 + 0.26 * cos(3.0 * phi + 2.0 * u) + 0.2 * sin(9.0 * phi + u * 8.0)
		draw_line(last + Vector2(0, 1.0), pos + Vector2(0, 1.0), Color("0c5e63", a * 0.54), 1.0, true)
		draw_line(last, pos, Color("fffcd4", c * a), 1.36 - 0.56 * u, true)
		last = pos

func _brook_pollen() -> void:
	for i in 47:
		var u := fposmod(t * (2 + i % 3) / PERIOD + i * 0.618, 1.0)
		var sx := fposmod(i * 0.75488 + 0.1, 1.0)
		var sy := fposmod(i * 0.34251 + 0.4, 1.0)
		var p := Vector2(517.0 + sx * 107.0, 262.0 + sy * 305.0)
		if i % 3 == 1:
			p = Vector2(840.0 + sx * 264.0, 195.0 + sy * 309.0)
		if i % 3 == 2:
			p = Vector2(1084.0 + sx * 127.0, 620.0 + sy * 360.0)
		p += Vector2(u * 53.0 + 11.0 * sin(4.0 * u + i), -u * 34.0 + 10.0 * sin(6.0 * u + i * 4.5))
		var a := sin(PI * u) * (0.31 + 0.51 * pow(cos(6.7 * u + i), 4.0))
		mote(p, 1.15 + sy * 0.98, SUN, a)
		if i % 6 == 0:
			glow(p, 14.0, GOLD, 0.4 * a)

func _brook_petals() -> void:
	# A few loose petals lift from the pink flowers beside the shop.
	for i in 9:
		var u := fposmod(t / PERIOD + i * 0.38197, 1.0) * 2.82
		if u > 1.0: continue
		var h := 4.3 * u + 2.8 * i
		var p := Vector2(971.0 + 23.0 * sin(i) + u * (115.0 + 61.0 * cos(i * 3.6)),
			538.0 + i * 2.0 - 54.0 * sin(PI * u) + 175.0 * u * u)
		p += Vector2(18.0 * sin(2.4 * h), 6.0 * cos(3.5 * h))
		var a := smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.75, 1.0, u))
		var d := radial(1.2 * h + 0.4 * sin(2.0 * h)) * (3.6 + 1.7 * sin(i * 1.72))
		var n := d.orthogonal() * (0.14 + 0.44 * absf(cos(2.4 * h)))
		var tip := Color("fff6dd", a)
		var edge := Color("ff9eab", a)
		draw_polygon([p - d, p - n, p + d * 0.62 - n * 0.68, p + d, p + n * 0.8 + d * 0.38, p + n * 0.8],
			[edge, edge, tip, tip, tip, edge])

func _canopy() -> void:
	var fall := 7.2
	if t < fall:
		var u := t / fall
		var a := u * TAU * 3.4
		var p := Vector2(1053.0, 192.0).lerp(LANDING, u)
		p += Vector2(62.0 * sin(a) + 15.0 * sin(a * 1.85), 15.0 * sin(2.0 * a + 0.18)) * sin(PI * u)
		var settle := smoothstep(0.934, 1.0, u)
		var roll := lerpf(0.6 + 0.4 * cos(1.64 * a), 0.27, settle)
		_leaf(p, lerpf(0.12 - 0.85 * cos(a) + 0.28 * sin(a * 2.4), 0.209, settle), roll, lerpf(1.0 + 0.1 * sin(a), 0.87, settle),
				smoothstep(0.0, 0.079, u), false)
	else:
		var dt := t - fall
		_ripples(dt)
		var p := LANDING + Vector2(-8.4 * dt, 0.74 * dt + 0.9 * sin(4.0 * dt))
		var a := 1.0 - smoothstep(4.42, 6.45, dt)
		_leaf(p, 0.13 + 0.079 * cos(dt * 2.4), 0.27, 0.87, a, true)
	# Smaller, distant leaf turning over in the strip of light above the shop.
	var v := (t - 7.16) / 5.54
	if v > 0.0 and v < 1.0:
		var p := Vector2(833.0 + v * 115.0 + 35.0 * sin(v * 13.7), 146.0 + v * 292.0 + 8.0 * sin(v * 28.0))
		_leaf(p, 0.7 * cos(v * 13.0), 0.53 + 0.47 * sin(18.0 * v), 0.63, 0.91 * sin(PI * v), false)

func _leaf(p: Vector2, angle: float, roll: float, k: float, a: float, resting: bool) -> void:
	if a < 0.008: return
	# Curved midrib, two differently lit halves, a stem and tapered side veins.
	var d := radial(angle) * 13.5 * k
	var n := d.orthogonal() * (0.10 + 0.37 * roll)
	var shade := Color("748428").lerp(Color("c6a630"), roll)
	var light := Color("c5cb46").lerp(Color("fff08a"), roll)
	if resting:
		shade = Color("8c8625")
		light = Color("e5c139")
		draw_line(p - d + Vector2(0, 2), p + d + Vector2(0, 2), Color("214242", a * 0.65), 2.3, true)
	for side: float in [-1.0, 1.0]:
		var last := p - d
		var old_edge := last
		var tint := shade if side > 0 else light
		for i in range(1, 11):
			var s := i / 10.0
			var heart := p + d * (2.0 * s - 1.0) + n * 0.44 * sin(PI * s)
			var rim := heart + n * side * (1.12 - 0.45 * s) * pow(maxf(0.0, sin(PI * s)), 0.85)
			var c := Color(tint, a)
			var e := Color(tint.darkened(0.19), a)
			draw_primitive([last, old_edge, rim, heart], [c, e, e, c], [])
			if i % 2 == 1 and i > 1 and i < 9:
				draw_line(heart - d * 0.38, rim.lerp(heart, 0.16), Color("fff9a3", a * 0.47), 0.48 * k, true)
			if side < 0.0:
				draw_line(last, heart, Color("ffe794", a * 0.87), 0.83 * k, true)
			last = heart
			old_edge = rim
	draw_line(p - d * 1.34, p - d, Color("735023", a), 0.96 * k, true)
