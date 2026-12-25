extends "res://scripts/entry/root_particles/brush.gd"
## Backlight in the same art space as the embossed rails, behind the original painting.
const INK := [Color("ee9234"), Color("ff922b"), Color("91dcbc"), Color("ffe69e"), Color("77e4d5"), Color("8cceed")]
const ORIGIN := Vector2(330.0, 110.0)
const RADIUS := [82.0, 92.0, 104.0, 121.0, 116.0, 131.0]
var tier: int
var ink: Color

func _init() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add

func prepare(rank_index: int) -> void:
	tier = rank_index
	ink = INK[tier]

func _draw() -> void:
	var rise := smoothstep(0.03, 0.46, t)
	var sustain := 1.0 - smoothstep(0.72, 1.94, t)
	var burst := bell(t - 0.425, 0.235)
	var energy := rise * (0.8 * sustain + 0.2) + burst * 0.24
	var radius: float = RADIUS[tier]
	draw_set_transform(ORIGIN, 0.0, Vector2(2.23, 1.0))
	glow(Vector2.ZERO, radius * 1.73, ink, 0.42 * energy)
	draw_set_transform(ORIGIN)
	for side: float in [-1.0, 1.0]:
		glow(Vector2(0.0, side * (radius - 31.0)), 78.0, ink, (0.21 + 0.30 * burst) * energy)
		if tier > 0: _fan(side, energy, radius)
		draw_set_transform(ORIGIN, 0.0, Vector2(side, 1.0))
		_current(energy)
		if tier == 2: _steel(energy)
		if tier >= 3: _sky(energy, radius)
		draw_set_transform(ORIGIN)
	_dust(energy)

# Short tapered light shafts; the tips stop inside the margins of the battle HUD.
func _fan(side: float, strength: float, r: float) -> void:
	for i in 31:
		var h := i * 2.39996 + side * 3.5
		var angle := lerpf(0.22, PI - 0.22, i / 30.0) + 0.027 * cos(h) + 0.037 * t
		var along := Vector2(cos(angle) * 1.94, sin(angle) * side)
		var cross := along.orthogonal().normalized()
		var len := r * (0.77 + 0.4 * sin(h * 2.1) * sin(h * 2.1) + 0.1 * minf(t, 1.4))
		var root := along * 26.0
		var w := 1.7 + 7.7 * (0.5 + 0.5 * sin(h * 8.0))
		var c := ink.lerp(GOLD, 0.3)
		var power := strength * (0.09 + 0.073 * absf(cos(h * 1.61)))
		var base := Color(c, power)
		var end := Color(c, 0.0)
		draw_polygon([root - cross * 0.4, root + cross * 0.4, along * len + cross * w, along * len - cross * w], [base, base, end, end])

# Two low curling threads travel out as the banner arrives. The terminus drifts
# differently for silk, feathers, blade tips, clouds, jade tassels and scroll ends.
func _current(strength: float) -> void:
	var count := 1 if tier in [0, 2] else 2
	for j in count:
		var u := clampf((t - 0.14 - j * 0.105) / 1.12, 0.0, 1.0)
		var a := sin(PI * pow(u, 0.78)) * strength
		if a < 0.004: continue
		var front := 1.0 - pow(1.0 - u, 1.52)
		var pts := PackedVector2Array()
		var companion := PackedVector2Array()
		for i in 65:
			var f := i / 64.0
			var s := front - minf(front, 0.56) * (1.0 - f)
			var x := s * (391.0 + tier * 3.0)
			var y: float
			match tier:
				0: y = 47.0 + 23.0 * sin(PI * s) - 10.0 * sin(s * TAU + u * 1.5)
				1: y = 59.0 + s * 24.0 - 158.0 * pow(s, 3.0) + 16.0 * sin(s * TAU)
				2: y = 33.0 + s * 95.0 + 12.0 * sin(s * TAU)
				3: y = 58.0 + 46.0 * sin(s * PI * 1.45) + 12.0 * cos(10.0 * s - u * 2.0)
				4: y = 64.0 + 26.0 * sin(s * TAU + u) + 19.0 * sin(s * PI * 3.8 - 1.0)
				_: y = 48.0 + 47.0 * sin(PI * s) + 18.0 * sin(3.5 * PI * s + u * 0.45)
			if j == 1: y = -y * 0.86 + 12.0 * cos(5.0 * s + 0.4)
			# Curl under the wing near the status columns and portraits.
			if y < 0.0: y = lerpf(y, maxf(y, -41.0), smoothstep(105.0, 180.0, x))
			pts.append(Vector2(x, y))
			companion.append(Vector2(x, y + sin(PI * f) * (7.0 + 6.0 * sin(10.0 * s + u))))
		var c := ink if j == 0 else ink.lerp(IVORY, 0.42)
		silk(pts, c, (0.39 if tier == 0 else 0.55) * a, 0.99, true)
		silk(companion, c, 0.38 * a, 0.55, true)
		mote(pts[-1], 1.72, c, 0.81 * a)

func _steel(strength: float) -> void:
	# The two silver tips face down. Their guards illuminate on the other rail.
	var tip := Vector2(278.0, 77.0)
	var d := Vector2(0.932, 0.363)
	var a := strength * bell(t - 0.89, 0.24)
	silk(PackedVector2Array([tip - d * 122.0, tip - d * 39.0, tip + d * 14.0]), IVORY, a * 0.60, 1.3)
	star(tip, 12.0, GOLD, a, d.angle(), 0.68)

func _sky(strength: float, r: float) -> void:
	# Moving arcs are interrupted by the inked clouds. Only the last realm
	# receives the additional broken orbit and the four-point stars.
	var grow := 1.0 - pow(1.0 - clampf((t - 0.03) / 1.76, 0.0, 1.0), 2.6)
	var c := ink.lerp(IVORY, 0.26)
	for k in (3 if tier == 5 else 2):
		for j: float in [-1.0, 1.0]:
			var arc := PackedVector2Array()
			var extent := 1.32 if tier != 4 else 1.7
			var open := clampf((t - 0.07 * k) / 0.76, 0.0, 1.0)
			var sweep := 0.085 + extent * (1.0 - pow(1.0 - open, 2.0))
			var angle_offset := 0.045 * k + 0.08 * t
			var width := 1.04 if tier == 3 else 1.48 if tier == 4 else 1.12
			var radius := r * (0.76 + 0.24 * grow) + k * 7.0
			for n in 53:
				var f := n / 52.0
				var a := angle_offset + f * sweep
				var bend := 8.0 * sin(f * 6.3 + t + 2.2 * k) if tier == 4 else 0.0
				arc.append(Vector2(width * sin(a), j * cos(a)) * (radius + bend))
			silk(arc, c, strength * (0.58 if k == 0 else 0.26), 0.65 if k == 0 else 0.4)
			if tier == 5 and k == 2:
				for index in [6, 15, 27, 42]:
					var p := arc[index]
					star(p, 4.0 + 2.0 * sin(index * 3.2 + t * 5.0), IVORY, strength * 0.85, 0.17)
			if tier == 3 and k == 0:
				glow(arc[7], 26.0, GOLD, strength * 0.2)

func _dust(strength: float) -> void:
	# Staggered ascent keeps the last half second alive without restarting.
	var count := 34 + tier * 7
	for i in count:
		var seed_value := fmod(i * 0.618034 + 0.13, 1.0)
		var age := clampf((t - 0.1 - seed_value * 0.86) / (0.71 + 0.52 * absf(sin(i * 5.2))), 0.0, 1.0)
		if age <= 0.0 or age >= 1.0: continue
		var alpha := sin(PI * age) * (0.54 + 0.46 * strength)
		var side := -1.0 if i%2 else 1.0
		var x := sin(i * 32.337) * (110.0 + 155.0 * seed_value + 56.0 * age)
		var y: float = side * (RADIUS[tier]*(0.46 + 0.36 * absf(sin(i * 17.0))) + age * 50.0)
		if y < 0.0: alpha *= 1.0 - smoothstep(118.0, 157.0, absf(x))
		var p := Vector2(x + 9.0 * sin(age * 3.0 + i), y)
		var c := ink.lerp(IVORY, 0.3)
		if tier == 0 or tier == 2: shard(p, radial(i * 4.0 + age * 1.25) * (1.8 + 0.9 * sin(i)), c, alpha, 0.48)
		elif i%8 == 0: star(p, 4.4, c, alpha, 0.25)
		else: mote(p, 0.79 + 0.39 * cos(i * 1.36), c, 0.78 * alpha)
