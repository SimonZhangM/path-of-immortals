extends "res://scripts/entry/root_particles/brush.gd"
## One contact, one resource. Origin is the icon center, never the bar or portrait.
const ICE := Color("72ceff")
const AMETHYST := Color("a58dff")
# Shadow, half tone and highlight sampled from the pale metal of the armor icon.
const STEEL := Color("919eb2")
const SILVER := Color("dee0e5")
const EDGE := Color("f9fbfe")
const SHIELD_TIME := 0.58
const PLATE_TIME := 0.62
# Six distinct launch vectors keep the heavier fragments from stacking in mid-flight.
const LAUNCH := [
	Vector2(-16, -32), Vector2(-31, -23), Vector2(-42, -10),
	Vector2(-22, 5), Vector2(16, -28), Vector2(24, -5)
]
var armor: bool

func attach(icon: TextureRect, metal: bool, paired: bool) -> void:
	armor = metal
	t = -0.05 if paired and metal else 0.0
	position = icon.size * 0.5
	z_index = 3
	icon.add_child(self)

func _process(delta: float) -> void:
	t += delta
	if not is_visible_in_tree() or t >= (PLATE_TIME if armor else SHIELD_TIME):
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	if t < 0.0: return
	if armor: plate()
	else: crystal()

func crystal() -> void:
	var u := t / SHIELD_TIME
	var flash := bell(u - 0.13, 0.16)
	glow(Vector2.ZERO, 34.0, AMETHYST, flash * 0.91)
	star(Vector2.ZERO, 19.0, ICE, flash, 0.32, 1.0)
	# A hairline fracture, then a short, broken shell of light.
	if u < 0.36:
		var seam := [Vector2(-6, -13), Vector2(2, -4), Vector2(-2, 1), Vector2(4, 5), Vector2(2, 13)]
		draw_polyline(seam, Color("4e50bd", flash), 2.65, true)
		draw_polyline(seam, Color(WHITE, flash), 1.2, true)
		draw_polyline([seam[2], Vector2(-7, 2), Vector2(-12, 7)], Color(IVORY, flash), 0.9, true)
	var expand := 1.0 - pow(1.0 - u, 3.0)
	for j in 7:
		var start := j * TAU / 7.0 + 0.06
		var arc := PackedVector2Array()
		for k in 11:
			var a := start + 0.8 * k / 10.0
			var separation := expand * (0.45 + 0.55 * absf(sin(j * 26.0)))
			arc.append(radial(a) * (13.0 + separation * 9.0))
		silk(arc, ICE, (1.0 - u) * (1.0 - u), 1.18)
	for j in 10:
		var f := clampf((u - 0.07 * fmod(0.63 * j, 1.0)) / (0.86 + 0.14 * absf(sin(j * 28.0))), 0.0, 1.0)
		if f <= 0.0 or f >= 1.0: continue
		var theta := j * TAU / 10.0 + 0.17 + 0.12 * cos(j * 76.0)
		var d := radial(theta)
		var strength := 1.0 - smoothstep(0.48, 0.99, f)
		var reach := 17.0 + 15.0 * absf(sin(j * 30.9))
		# Keep the adjacent bar's value and the next row clear.
		if d.x > 0.0: reach *= 0.61
		if d.y > 0.33: reach *= 0.36
		var p := d * (10.0 + reach * (1.0 - pow(1.0 - f, 2.0))) + Vector2.UP * 4.0 * f
		var c := ICE.lerp(AMETHYST, 0.55 + 0.42 * cos(j * 7.2))
		var size_factor := (3.1 + 2.3 * absf(sin(j * 36.0))) * (1.0 - 0.48 * f)
		var axis := d.rotated(sin(13.64 * j) * f * 2.35) * size_factor
		glow(p, 8.0, c, 0.55 * strength)
		shard(p, axis, c, strength, 0.36 + 0.31 * absf(sin(17.0 * j)))
		if j%4 == 1: star(p + axis, 4.0, IVORY, strength * 0.84, 0.13)
	for j in 8:
		var d := radial(2.69 + j * 3.72 / 8.0)
		mote(d * (12.0 + expand * (22.0 + 15.0 * sin(j * 7.0))), 0.7 + 0.6 * absf(cos(j)), ICE, sin(PI * pow(u, 0.6)))

func plate() -> void:
	var u := t / PLATE_TIME
	var flash := bell(u - 0.12, 0.16)
	glow(Vector2.ZERO, 30.0, SILVER, 0.82 * flash)
	star(Vector2(-3, -2), 20.0 * flash, EDGE, flash, -0.27, 0.64)
	var cut := PackedVector2Array([Vector2(-19, 8), Vector2(-8, 4), Vector2(4, -2), Vector2(16, -9)])
	silk(cut, SILVER, flash, 1.54)
	# A broad white facet with a fine cool rim, still visible against bright backgrounds.
	for j in LAUNCH.size():
		var f := clampf((u - 0.046 * fmod(j * 0.7, 1.0)) / (0.91 + 0.09 * cos(5.5 * j)), 0.0, 1.0)
		if f <= 0.0 or f >= 1.0: continue
		var velocity: Vector2 = LAUNCH[j]
		var dir := signf(velocity.x)
		var p := Vector2(dir * 7.0 + velocity.x * (1.0 - pow(1.0 - f, 1.65)), (float(j%4) - 1.5) * 3.0 + velocity.y * f + 39.0 * f * f)
		var alpha := (1.0 - smoothstep(0.53, 1.0, f)) * (1.0 - smoothstep(14.0, 22.0, p.y) * smoothstep(-24.0, -14.0, p.x))
		var axis := radial(j * 1.04 + dir * f * 4.4) * (4.1 + 1.15 * cos(3.7 * j)) * (1.0 - 0.43 * f)
		var side := axis.orthogonal() * (0.36 + 0.45 * absf(sin(f * 6.0 + j)))
		var a := p - axis - side * 0.59
		var b := p + axis - side * 0.9
		var c := p + axis * 0.82 + side * 0.87
		var d := p - axis * 0.62 + side * 0.83
		var tint := SILVER.lerp(EDGE, 0.36 + 0.26 * cos(f * TAU + j * 2.0))
		glow(p, 9.0, SILVER, alpha * 0.44)
		draw_polygon([a, b, c, d], [Color(EDGE, alpha), Color(tint, alpha), Color(STEEL, alpha), Color(tint, alpha)])
		draw_line(a, b, Color(EDGE, alpha), 1.4, true)
		draw_line(d, c, Color(STEEL, alpha), 0.85, true)
		draw_line(d, b, Color(EDGE, alpha * 0.86), 0.88, true)
	for j in 11:
		var f := clampf((u - 0.014 * j) / (0.39 + 0.48 * absf(sin(j * 7.1))), 0.0, 1.0)
		if f <= 0.0 or f >= 1.0: continue
		var d := radial(2.72 + sin(5.72 * j) * 1.15 + 0.57)
		var p := d * (10.0 + (24.0 + 19.0 * sin(j * 1.7)) * (1.0 - pow(1.0 - f, 2.0))) + Vector2.DOWN * 16.0 * f * f
		var a := sin(PI * pow(f, 0.58)) * (1.0 - smoothstep(12.0, 22.0, p.y) * smoothstep(-24.0, -14.0, p.x))
		var axis := (d + Vector2.DOWN * 0.74 * f).normalized()
		draw_line(p - axis * 6.0 * (1.0 - f), p, Color(SILVER, a), 1.18, true)
		mote(p, 0.78 + 0.52 * absf(cos(j * 38.0)), EDGE, a)
