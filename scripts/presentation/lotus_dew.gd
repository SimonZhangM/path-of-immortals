extends Node2D
const ParticleDot := preload("res://scripts/presentation/particle_dot.gd")

# Positions at 30 fps relative to the lotus heart, in 276-wide portrait coordinates.
const PATH: Array[Vector2] = [
	Vector2(-42, 11), Vector2(-53, 6), Vector2(-62, 0), Vector2(-72, -4),
	Vector2(-83, -5), Vector2(-94, -1), Vector2(-101, 8), Vector2(-104, 19),
	Vector2(-101, 31), Vector2(-94, 42), Vector2(-82, 51), Vector2(-66, 58),
	Vector2(-47, 63), Vector2(-26, 66), Vector2(-4, 67), Vector2(18, 66),
	Vector2(39, 62), Vector2(57, 56), Vector2(72, 48), Vector2(83, 38),
	Vector2(89, 27), Vector2(89, 18), Vector2(84, 12)
]
const FAN: Array[Vector2] = [
	Vector2(-7, -41), Vector2(17, -47), Vector2(23, -19), Vector2(-14, -24),
	Vector2(4, -30), Vector2(10, -16), Vector2(-9, -11), Vector2(22, -32)
]
const SEGMENTS := 40
static var _indices := _make_strip_indices()
var cel := 0.0

# Each ribbon uses the same four-vertex cross section, including two feathered edges.
static func _make_strip_indices() -> PackedInt32Array:
	var indices := PackedInt32Array()
	for i in range(1, SEGMENTS + 1):
		for j in range(1, 4):
			var k := i * 4 + j
			indices.append_array(PackedInt32Array([k-5, k-4, k, k-5, k, k-1]))
	return indices

func bind(flower: Sprite2D, design_scale: float) -> void:
	name = "LotusDew"
	flower.add_child(self)
	scale = Vector2.ONE / design_scale
	flower.frame_changed.connect(sample.bind(flower))
	sample(flower)

func sample(flower: Sprite2D) -> void:
	cel = flower.frame + 1.0
	show_behind_parent = cel < 9
	visible = cel >= 3 and cel < 32
	queue_redraw()

func path_at(t: float) -> Vector2:
	var x := clampf(t-2, 0, PATH.size()-1)
	var i := floori(x)
	var last := PATH.size()-1
	return PATH[i].cubic_interpolate(PATH[mini(i+1, last)], PATH[maxi(i-1, 0)], PATH[mini(i+2, last)], x-i)

func glow(p: Vector2, r: float, color: Color, amount: float) -> void:
	for k in range(10, 0, -1):
		ParticleDot.draw(self, p, r*k*0.1, Color(color, amount*(11-k)/45.0))

# A soft outer wash, two separated brush tips and a bright central filament.
func ribbon(width: float, tint: Color, shift: float, lag: float, opacity: float) -> void:
	var head := minf(cel-lag, 24)
	var tail := maxf(2.0, cel-lag-6.1)
	if head-tail < 0.3: return
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	# Explicit strips keep the path continuous even as the last short curl dies out.
	var falloff := smoothstep(1.8, 7, cel)*(1.0-smoothstep(23, 29, cel))
	if falloff <= 0: return
	var spread := smoothstep(0, 4.0, head-tail)
	for i in SEGMENTS + 1:
		var f := float(i) / SEGMENTS
		var t := lerpf(tail, head, f)
		var normal := (path_at(t+0.05)-path_at(t-0.05)).normalized().orthogonal()
		var p := path_at(t)+normal*(shift*spread*sin(f*PI))
		var w := width*pow(f, 0.8)*(1.0-0.70*smoothstep(0.80, 1, f))
		var a := opacity*falloff*pow(f, 0.65)*minf(1, w/0.68)
		var edge := 0.72+width*0.15
		var inner := maxf(0.01, w-edge)
		var offsets := Vector4(-w-edge, -inner, inner, w+edge)
		for j in 4:
			points.append(p+normal*offsets[j])
			colors.append(Color(tint, a if j==1 or j==2 else 0.0))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices, points, colors)

func glint(p: Vector2, r: float, tint: Color, a: float) -> void:
	if a<0.01: return
	glow(p, 2.80*r, tint, a*0.82)
	ParticleDot.draw(self, p, r*0.56, Color(tint, a))
	var star := PackedVector2Array()
	for i in 8:
		var ray := Vector2.RIGHT.rotated(i*PI/4+0.12)
		star.append(p+ray*Vector2(1.0, 1.30)*r*(1.0 if i%2==0 else 0.22))
	draw_colored_polygon(star, Color(1.0, 1.0, 0.89, a))
	star.append(star[0])
	draw_polyline(star, Color(1.0, 1.0, 0.89, a*0.42), 0.82, true)

func _draw() -> void:
	var p := path_at(cel)
	var a := smoothstep(2, 5, cel)*(1.0-smoothstep(22, 26, cel))
	for k in range(5, 0, -1):
		ribbon(2.5+k*2.1, Color("21bc87"), 0, 0, 0.10)
	ribbon(5.4, Color("15866d"), 0, 0, 0.68)
	ribbon(4.3, Color("42dab0"), 0, 0, 0.90)
	ribbon(2.9, Color("a1ffdb"), 0, 0, 0.97)
	ribbon(1.4, Color("ffffea"), 0, 0, 0.94)
	ribbon(1.1, Color("fff0ac"), 8.8, 0.60, 0.88)
	ribbon(1.15, Color("88ffdc"), -7.6, 0.28, 0.72)
	# The wake detaches at different points along the arc, leaving drifting sparks.
	for i in 16:
		var birth := 5.8+i*1.10
		var u := (cel-birth)/(6.8+float(i%4))
		if u<=0 or u>=1: continue
		var dir := -1 if i%2==0 else 1
		var drift := Vector2(sin(i*2.4)*15, dir*(11+float(i%5)*5)-u*16)
		var q := path_at(birth)+drift*sqrt(u)
		glint(q, 1.7+float((i*7)%5)*0.58, Color("ffb31b") if i%3==0 else Color("52eeb7"), sin(PI*u)*0.85)
	if a>0:
		var r := (4.25+2.75*smoothstep(6, 14, cel))*(1-0.38*smoothstep(21, 25, cel))
		glow(p, 20, Color("75ffbd"), 0.86*a)
		ParticleDot.draw(self, p, r, Color(0.02, 0.54, 0.39, a))
		ParticleDot.draw(self, p, r*0.90, Color(0.21, 1, 0.77, a))
		ParticleDot.draw(self, p, r*0.69, Color(0.83, 1, 0.85, a))
		glint(p+Vector2(-1, -2), r*1.05, Color("93ffda"), a*0.92)
		ParticleDot.draw(self, p+Vector2(0.38, 0.44)*r, r*0.23, Color(1, 0.91, 0.45, a))
	# Release the pollen at the right leaf tip, away from the healing point.
	for i in FAN.size():
		var born := 21.0+(i%5)*0.68
		var u := (cel-born)/(31.9-born-(i%3)*0.74)
		if u<=0 or u>=1: continue
		var q := Vector2(85, 13)+FAN[i]*(1-pow(1-u, 1.9))+Vector2(5*sin(u*PI+i)*sin(PI*u), 0)
		var alpha := smoothstep(0, 0.22, u)*(1-smoothstep(0.55, 1.0, u))
		glint(q, 2.65+(i%4)*0.92, Color("ffb12c") if i%4!=3 else Color("7affc6"), 0.88*alpha)
