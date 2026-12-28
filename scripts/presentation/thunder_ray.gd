extends "res://scripts/entry/root_particles/brush.gd"
## The leading point and burst use the game's painted cels. This layer only
## draws the lightning between the emitting slot and that point.
const VIOLET := Color("4526fa")
const BLUE := Color("6562ff")
const ARC := Color("a6abff")
const CORE := Color("f1fbff")
# The same current runs through the whole span until the last impact spark.
const RELEASE := [1.0, 0.98, 0.94, 0.92, 0.87, 0.85, 0.79, 0.73, 0.66, 0.57, 0.48, 0.38, 0.27, 0.16, 0.078]
var span := 0.0
var full := 0.0
var cel := -1
var energy := 0.0
var contact := false

func _init() -> void:
	show_behind_parent = true

func sample(sprite: Sprite2D, source: Vector2) -> void:
	# The tip moves between cels. During the hit (or a pause) the endpoints stay fixed.
	var next_cel: int = sprite.frame + (9 if sprite.impact else 0)
	var local_start := sprite.transform.affine_inverse() * source
	if cel == next_cel and position.is_equal_approx(local_start): return
	position = local_start
	span = local_start.length() / scale.x
	full = source.distance_to(sprite._target) / (sprite.scale.x * scale.x)
	contact = sprite.impact
	cel = next_cel
	energy = RELEASE[sprite.frame] if contact else smoothstep(1.0, 4.0, cel)
	queue_redraw()

func _stroke(points: PackedVector2Array, width: float, strength: float, main: bool) -> void:
	if strength <= 0.002 or points.size() < 2: return
	# Soft outer corona, violet insulation, periwinkle edge, white-hot core.
	const INKS := [VIOLET, VIOLET, BLUE, VIOLET, ARC, CORE]
	const WIDTHS := [15.6, 10.7, 6.8, 3.8, 2.06, 1.0]
	const ALPHAS := [0.063, 0.14, 0.32, 0.66, 0.85, 1.0]
	var profile := PackedFloat32Array()
	for i in points.size():
		var u := float(i)/(points.size()-1)
		var f := strength
		if main:
			var x := points[i].x
			var pulse := exp(-pow((x - fposmod(109.0*cel, full+200.0)) / 87.0, 2.0))
			f *= 0.91 + 0.13*sin(0.035*x+cel) + 0.21*pulse
			# Feed directly into the painted tip, leaving its white fork visible.
			f *= lerpf(0.44 if not contact or cel < 12 else 0.92, 1.0, smoothstep(4., 86., span-x))
		else:
			f *= 1.0 - pow(u, 1.45)
		profile.append(f)
	# Broad light follows the bend without magnifying a sharp core joint into a spike.
	var halo := points.duplicate()
	for i in range(1, points.size()-1):
		halo[i] = points[i].lerp((points[i-1]+points[i+1])*0.5, 0.46)
	for layer in WIDTHS.size():
		if not main and layer == 0: continue
		var colors := PackedColorArray()
		for v in profile: colors.append(Color(INKS[layer], minf(1.0, v*ALPHAS[layer])))
		draw_polyline_colors(halo if layer < 3 else points, colors, width*WIDTHS[layer], true)

func _fork(root: Vector2, reach: float, side: float, seed_value: float, intensity: float) -> void:
	if intensity < 0.04: return
	var branch := PackedVector2Array([root])
	var drift := sin(cel*0.53 + seed_value)
	for j in range(1, 8):
		var u := j/7.0
		var elbow := (0.078 + 0.06*sin(j*1.9 + seed_value + cel*0.6)) * (-1.0 if j%2 else 1.0)
		var step_x := u + 0.064*sin(j*3.26 + seed_value)
		branch.append(root + reach * Vector2(step_x, side*(u*(0.37+0.18*drift) + elbow + 0.10)))
	_stroke(branch, 1.48, intensity, false)
	if reach > 65.0:
		var s := branch[3]
		_stroke(PackedVector2Array([s, s+Vector2(9,side*10), s+Vector2(11,side*8), s+Vector2(24,side*20)]), 0.84, intensity*0.73, false)

func _draw() -> void:
	if energy <= 0.0 or full < 1.0: return
	var charge := energy * (0.93 + 0.07 * cos(1.27 * cel))
	glow(Vector2.ZERO, 43.0, VIOLET, charge*0.74)
	glow(Vector2.ZERO, 21.0, BLUE, charge*0.88)
	star(Vector2.ZERO, 15.0, ARC, charge, 0.29, 0.85)
	if span < 1.0: return
	# Advance into a field fixed to the source. Nodes already revealed stay in
	# place as the front advances. During release only the light decays.
	var path := PackedVector2Array([Vector2.ZERO])
	var width := 2.22 * (0.63+0.37*energy)
	var beat := cel*0.68
	for sign_y in [-1.0,1.0]:
		var fork := PackedVector2Array([Vector2.ZERO])
		for k in range(1, 6):
			var jolt := sin(k*2.4+beat+sign_y)*3.6
			fork.append(Vector2(-k*4.4+jolt, sign_y*(k*2.7+jolt)))
		_stroke(fork, 1.6, charge*0.94, false)
	for i in range(1, ceili(span/16.0)+1):
		var x := i*16.0 + 6.9*sin(i*4.12+sin(i*0.68))
		if x >= span-4.0: break
		var y := 6.2*sin(i*0.63 + beat*0.54) + 4.5*sin(i*1.39 - beat) + 3.8*sin(i*2.90+beat*1.44)
		y *= smoothstep(0., 47., x) * smoothstep(1., 106., span-x)
		var p := Vector2(x,y)
		if (i % 5 == 3 or i % 7 == 1) and x-path[-1].x > 9.0 and x < span-68.0:
			var sign_y := 1.0 if i%2 else -1.0
			var corner := path[-1].lerp(p,0.5)
			var h := (3.9+1.5*sin(i+beat))*sign_y*smoothstep(0.,105.,span-x)
			path.append(corner+Vector2(0.6,h))
			path.append(corner-Vector2(0.6,h*0.72))
		path.append(p)
		if i in [3,12,20,25,36,43,53,60]:
			var side := 1.0 if i%2 else -1.0
			var reach := (69.0+22.0*sin(i*3.66))*smoothstep(15., 110., span-x)
			var strength := charge * (0.73+0.35*sin(i*1.27-beat))
			if reach > 6.0: _fork(p, reach, side, i, strength)
		if i%9 == 4:
			glow(p, 17.0, BLUE, charge*0.41)
			glow(p, 6.0, CORE, charge*0.62)
	path.append(Vector2(span,0))
	# Brief irregular side channels split from a bend and rejoin the trunk.
	for j in [10,39,71]:
		if path.size() <= j+9: break
		var filament := PackedVector2Array()
		for k in 9:
			var offset := sin(k*PI/8.0)*(10.+3.*sin(k*1.56+beat))
			filament.append(path[j+k]+Vector2(0,offset if j%2 else -offset))
		_stroke(filament,1.28,charge*(0.65+0.19*sin(j+beat)),false)
	_stroke(path, width, charge, true)
	if contact:
		var flash := exp(-pow((cel-10.0)/2.1, 2.0))
		glow(Vector2(span,0), 45.0, VIOLET, flash*0.48)
		star(Vector2(span,0), 16.0, ARC, flash*0.90, 0.13, 1.12)
