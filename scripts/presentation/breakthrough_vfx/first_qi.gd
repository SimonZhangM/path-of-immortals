extends "res://scripts/entry/root_particles/brush.gd"
## One-shot first perception of qi, followed by a sustained ambient loop.
## The host picture retains its own fade, input and lifetime.
const GUIDE := Vector2(1550,872)
const PERIOD := 12.0
const WATER := Color("52cbff")
const MIST := Color("81f5ff")
const SPARK := Color("d7fbff")
const SUN := Color("ffdc88")
const SUN_CENTER := Vector2(273.4,169.5)
const FINGERTIP := Vector2(810,134)
const WING := preload("first_qi_wings.gd")
const TEXTURE_NOISE := preload("res://assets/map-hepandaotian-ripples.png")
var surface := ShaderMaterial.new()
var arcs: Array[Dictionary] = []
var dust := PackedVector4Array()
var female := false
var butterfly: Node2D
var surge := 0.
var breath := 0.
var elapsed := 0.
var art: TextureRect

func attach(picture: TextureRect, is_female: bool) -> void:
	name = "FirstQiEffect"
	art = picture
	female = is_female
	surface.shader = preload("first_qi.gdshader")
	surface.set_shader_parameter(&"artwork", picture.texture)
	surface.set_shader_parameter(&"indoors",female)
	surface.set_shader_parameter(&"sun_center",SUN_CENTER)
	surface.set_shader_parameter(&"randoms",TEXTURE_NOISE)
	art.material = surface
	art.add_child(self)
	art.resized.connect(_fit)
	_fit()
	_paths()
	_sunbeams()
	if female:
		butterfly = WING.new()
		add_child(butterfly)
	seek(0.)

func _fit() -> void:
	# Match the same centered crop as TextureRect.STRETCH_KEEP_ASPECT_COVERED.
	var size_px := art.texture.get_size()
	var cover := maxf(art.size.x/size_px.x,art.size.y/size_px.y)
	scale = size_px*cover/GUIDE
	position = (art.size-size_px*cover)*.5

func _process(delta: float) -> void:
	if is_visible_in_tree():
		seek(elapsed+delta)

func seek(seconds: float) -> void:
	elapsed = seconds
	t = fposmod(seconds,PERIOD)
	surge = bell(seconds-3.38,.36) if not female else bell(seconds-3.22,.55)
	breath = smoothstep(.18,2.53,seconds)*(1.-.58*smoothstep(3.62,5.26,seconds))
	surface.set_shader_parameter(&"cycle",t/PERIOD)
	surface.set_shader_parameter(&"flash",surge)
	surface.set_shader_parameter(&"lift",breath)
	if butterfly != null:
		butterfly.pose(seconds)
	queue_redraw()

func _arc(coords: Array, turns: int, delay: float, weight: float, count: int) -> void:
	var curve := Curve2D.new()
	curve.bake_interval = 1.5
	var pts := PackedVector2Array()
	for i in range(0,coords.size(),2):
		pts.append(Vector2(coords[i],coords[i+1]))
	for i in pts.size():
		var here := pts[i]
		var before := pts[maxi(i-1,0)]
		var after := pts[mini(i+1,pts.size()-1)]
		var v := (after-before).normalized()*.34
		curve.add_point(here,-v*here.distance_to(before),v*here.distance_to(after))
	arcs.append({"curve":curve,"length":curve.get_baked_length(),"turns":turns,
		"delay":delay,"weight":weight,"count":count})

func _paths() -> void:
	# End back arcs at the sleeves. Only the foreground stroke travels across the robe.
	if female:
		_arc([1128,258,1168,268,1195,286,1202,308,1192,329,1169,350,1142,364,1107,377,1088,381],3,.08,.86,7)
		_arc([1087,320,1120,320,1153,328,1163,342,1156,354,1137,367,1101,379,1088,381],4,.48,.66,5)
		_arc([1033,386,997,392,969,401,934,418,900,429,869,438,830,442,792,441],4,.27,1.,7)
		_arc([761,295,730,304,701,317,684,338,690,350,712,358,737,358,754,355],3,.53,.61,4)
		_arc([713,382,704,369,712,352,729,336,748,326,764,321],3,.22,.47,3)
		_arc([988,448,1011,459,1031,463,1052,459,1069,447],2,.9,.54,3)
		_arc([821,276,788,265,768,251,748,239,713,230,687,222,676,210,681,196,695,184,726,175,754,174],5,.36,1.04,8)
	else:
		_arc([1077,341,1128,342,1171,348,1205,359,1221,375,1216,390,1194,402,1158,413,1108,426,1064,434,1039,437],3,.09,1.,8)
		_arc([1097,394,1146,384,1174,384,1182,391,1166,401,1133,414,1106,429,1087,448,1055,462,1002,476,951,484,914,485],3,.57,.87,7)
		_arc([886,404,838,395,788,381,746,361,723,339,729,321,748,311,780,307],4,.06,1.05,8)
		_arc([803,385,753,369,720,353,697,331,687,309,695,288,713,273,738,263],3,.71,.59,4)

func _run_light(a: Dictionary) -> void:
	var c: Curve2D = a.curve
	var length_px: float = a.length
	var at: float = t*a.turns/PERIOD+a.delay
	var power: float = a.weight*(.66+.36*breath+.23*surge)
	var hue := MIST if female else WATER
	var head := fposmod(at,1.)
	var visible_part := smoothstep(.0,.12,head)*(1.-smoothstep(.88,1.,head))
	var streak := PackedVector2Array()
	var distance := minf(52.,length_px*.32)
	for j in 16:
		var u := j/15.
		var p := c.sample_baked(maxf(0.,head*length_px-distance*(1.-u)))
		streak.append(p+Vector2(0.,sin(u*3.3+t*PI+float(a.delay)*7.)*1.3*(1.-u)))
	silk(streak,hue,visible_part*power,.93,true)
	var spot := streak[-1]
	glow(spot,24.*a.weight,hue,.52*visible_part*power)
	star(spot,(6.+3.*cos(PI*t))*a.weight,SPARK,visible_part*power,.12,1.33)
	for i in int(a.count):
		var u := fposmod(at*(.5 if a.turns%2==0 and i%2==0 else 1.)+i*.61803+.13,1.)
		var p := c.sample_baked(u*length_px)
		var phase := TAU*(t/6.+i*.317+float(a.delay))
		var drift := Vector2(sin(phase),cos(phase*2.+i))*(2.+i%4*2.)*sin(u*PI)
		var alpha := sin(u*PI)*(.72+.28*sin(phase*3.))*power
		mote(p+drift,1.+.53*cos(i*1.62),hue,alpha)

func _draw() -> void:
	if art==null: return
	_ambient()
	for arc in arcs: _run_light(arc)
	if female: _palm()
	else:
		_tide()
		_stars()

# One pass of motes converges on the existing core. The following movement
# is intentionally quieter, with no repeat of the initial flash.
func _stars() -> void:
	var center := FINGERTIP
	glow(center,76.+surge*36.,WATER,.19*breath+.19*surge)
	var points := [Vector2(797,106),Vector2(810,134),Vector2(828,146),Vector2(839,165),
		Vector2(804,161),Vector2(825,116),Vector2(788,139),Vector2(848,195)]
	for i in points.size():
		var beat := pow(.5+.5*cos(TAU*(t*(4+i%3)/PERIOD+i*.361)),3.)
		star(points[i],(5.+9.*beat)*(.86+.35*breath),SPARK,.20+.76*beat,t*PI/PERIOD+i,1.29)
	for j in 17:
		var f := fposmod(t/6.+j*.618,1.)
		var u := f*f*(2.-f)
		var angle := j*2.4+1.75*u+PI
		var p := center+radial(angle)*Vector2(76.,50.)*(1.-.76*u)
		p.y-=14.*(1.-u)
		mote(p,.81+.43*cos(j*1.31),MIST,sin(f*PI)*(.53+.37*breath))
	if elapsed>5.5: return
	for i in 24:
		var u := clampf((elapsed-.48-fmod(i*.347,1.14))/(2.88-fmod(i*.347,1.14)),0.,1.)
		var phi := i*2.3999
		var r := 73.+31.*sin(phi*2.)
		var v := 1.-pow(1.-u,1.25)
		var p := center+radial(phi+2.4*v)*Vector2(r,r*.73)*(1.-v)
		var alpha := smoothstep(0.,.29,u)*(1.-smoothstep(.93,1.,u))
		mote(p,1.+.64*absf(sin(phi)),MIST,alpha)
		if i%6==0:
			star(p,7.,MIST,.8*alpha,u*1.3,1.44)
	# Facets open from a single small point above the fingers.
	var flare := bell(elapsed-3.36,.205)
	glow(center,51.,SPARK,.71*surge)
	star(center,18.+21.*flare,SPARK,surge,.18+.21*elapsed,1.34)
	star(center,19.+27.*flare,SPARK,.88*surge,-.13,1.34)
	for j in 24:
		var u := clampf((elapsed-3.32-.21*sin(float(j)))/1.81,0.,1.)
		var d := (1.-pow(1.-u,2.5))*(37.+26.*sin(float(j)*1.66))
		var p := center+radial(j*2.4+.68*u)*d-Vector2(0,38.*u*u)
		var alpha := smoothstep(0.,.15,u)*(1.-smoothstep(.24,1.,u))
		mote(p,1.+.64*sin(j*3.7),MIST,alpha)
		if j%5==0: star(p,7.,MIST,.85*alpha,u)
	if flare>.01:
		glow(center,15.,Color("f7fcff"),.96*flare)
		draw_circle(center,3.9*flare,Color(Color.WHITE,.96*flare),true,-1,true)

# Three intermittent streams from the painted crests, disappearing in
# the back arc just before the sleeve.
func _tide() -> void:
	for i in 6:
		var u := fposmod(t/6.+i*.318,1.)
		var origin := Vector2(280.+i*54.,507.+36.*sin(i*2.6))
		var p1 := origin+Vector2(21.+i*12.,-135.)
		var p2 := Vector2(613.+i*14.,449.-i*21.)
		var dest := Vector2(713.+i*5.,351.-i*5.)
		var p := origin.bezier_interpolate(p1,p2,dest,u)
		var a := smoothstep(.0,.08,u)*(1.-smoothstep(.9,1.,u))
		var pts := PackedVector2Array()
		for k in 9:
			var f := maxf(0.,u-(8-k)*.006)
			pts.append(origin.bezier_interpolate(p1,p2,dest,f))
		silk(pts,MIST,.61*a,.69,true)
		mote(p,1.83,WATER,a)
		star(p,5.2+3.8*sin(TAU*u*3.),SPARK,.80*a,.11)
	for i in 22:
		var u := fposmod(t/3.+.618*i,1.)
		var p := Vector2(67.+fmod(79.2*i,307.),427.+fmod(37.23*i,103.))
		p.x+=5.*u
		star(p,4.2+2.*cos(i*1.62),WHITE,.81*bell(u-.43,.117),-.05,.73)

func _palm() -> void:
	var center := Vector2(728.,212.)
	glow(center,66.,MIST,.21*breath+.25*surge)
	glow(center+Vector2(9,22),39.,SPARK,.26*breath+.14*surge)
	for j in 18:
		var u := fposmod(t/6.+j*.618,1.)
		var phi := TAU*u+j*2.4
		var p := center+Vector2(68.*cos(phi),35.*sin(phi))*lerpf(1.,.55,u)
		p.y+=7.*sin(2.*phi)-u*22.
		mote(p,.93+.51*sin(j*1.34),MIST,sin(PI*u)*(.75+.22*breath))
	for i in 3:
		var line := PackedVector2Array()
		var phase := TAU*(t/4.+i*.33)
		for j in 34:
			var u := j/33.
			var p := Vector2(790,265).bezier_interpolate(Vector2(747,216),Vector2(673,245),Vector2(676,203),u)
			line.append(p+Vector2(1.8*cos(phase+u*7.),4.3*sin(phase+u*8.))*sin(u*PI))
		silk(line,MIST,(.27+.42*breath)*(.68+.32*sin(phase)),.57)
	for i in 4:
		var p: Vector2 = [Vector2(687,189),Vector2(750,188),Vector2(723,231),Vector2(793,267)][i]
		var k := .5+.5*sin(t*TAU/3.+i*3.92)
		star(p,3.+6.*k,MIST,.78*k,.06)
	star(Vector2(729,222),16.,SPARK,surge,.08,1.31)

func _sunbeams() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=173921
	for j in (94 if female else 69):
		var p: Vector2
		if female:
			if j<48: p=Vector2(rng.randf_range(139.,613.),rng.randf_range(217.,669.))
			elif j<77: p=Vector2(rng.randf_range(1145.,1518.),rng.randf_range(329.,716.))
			else: p=Vector2(rng.randf_range(337.,683.),rng.randf_range(504.,765.))
		elif j<37: p=Vector2(rng.randf_range(39.,566.),rng.randf_range(121.,350.))
		elif j<53: p=Vector2(rng.randf_range(336.,624.),rng.randf_range(574.,709.))
		else: p=Vector2(rng.randf_range(1163.,1441.),rng.randf_range(235.,605.))
		dust.append(Vector4(p.x,p.y,rng.randf(),rng.randf_range(.56,1.61)))

func _ambient() -> void:
	for i in dust.size():
		var seed := dust[i]
		var u := fposmod(t*(2+i%2)/PERIOD+seed.z,1.)
		var a := pow(sin(PI*u),2.)*(.68+.32*cos(8.*u+i))
		var p := Vector2(seed.x,seed.y)+Vector2(38.*u+11.*sin(i+u*4.),-50.*u+6.*cos(8.*u+i))
		if not female and i<37:
			a*=smoothstep(36.,52.,p.distance_to(SUN_CENTER))
		mote(p,seed.w,SUN,a*.74)
	if female:
		# Two single petals per cycle, independent of the spirit lights.
		for j in 2:
			var u := fposmod(t/PERIOD-.16-.54*j,1.)*3.7
			if u>=1.: continue
			var start := Vector2(214,355) if j==0 else Vector2(169,377)
			var p := start+Vector2(55.*u+17.*sin(9.*u),186.*u-22.*u*(1.-u)+5.*sin(14.*u))
			var a := smoothstep(.0,.13,u)*(1.-smoothstep(.85,1.,u))
			var axis := radial(.52*sin(u*PI*5.)+u*3.55)
			var side := axis.orthogonal()*(.31+.69*absf(sin(10.8*u)))
			var pts := PackedVector2Array()
			for k in 13:
				var angle := TAU*k/13.
				pts.append(p+axis*4.7*cos(angle)+side*2.82*sin(angle)*(1.-.32*cos(angle)))
			draw_colored_polygon(pts,Color(WHITE,a*.98))
			draw_line(p+axis*4.,p-side,Color(SUN,a*.87),.68,true)
