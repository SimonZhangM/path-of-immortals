extends "light.gd"

const SILK:=preload("res://assets/map-hepandaotian-ripples.png")
const CENTER:=Vector2(2378.,380.5)
var hero:MapPlayer
var point:MapRoutePoint
var route:MapRoute
var disc:ShaderMaterial
var beam:ShaderMaterial
var shift:=ShaderMaterial.new()
var above:=false
var front
var q:float
var particles:Array[Dictionary]=[]
var foot:=Vector2.ZERO
var point_tint: Color
var route_tint: Color
var hero_material: Material

func _sheet(shader:Shader,top_left:Vector2,extent:Vector2) -> ShaderMaterial:
	var rect:=ColorRect.new()
	rect.size=extent
	rect.position=top_left
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.show_behind_parent=true
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	rect.material=mat
	add_child(rect)
	return mat

func mount(player:MapPlayer, marker:MapRoutePoint, approach:MapRoute) -> void:
	position=CENTER
	z_index=2
	hero=player
	point=marker
	route=approach
	point_tint = point.modulate
	route_tint = route.modulate
	hero_material = hero.material
	disc=_sheet(preload("disc.gdshader"),Vector2(-151,-75),Vector2(302,150))
	beam=_sheet(preload("canopy.gdshader"),Vector2(-127,-268),Vector2(254,302))
	beam.set_shader_parameter("silk",SILK)
	shift.shader=preload("departure.gdshader")
	shift.set_shader_parameter("grain",SILK)
	front=get_script().new()
	front.above=true
	front.z_index=2
	add_child(front)
	var rng:=RandomNumberGenerator.new()
	rng.seed=37606
	for i in 126:
		var blade:=i<15
		var spirit:=i>=87
		var hue:=JADE.lerp(LEAF,rng.randf())
		particles.append({"leaf":blade,"spirit":spirit,"phase":rng.randf_range(0.,TAU),
			"delay":rng.randf_range(1.39,2.07) if spirit else rng.randf_range(.17,1.47),
			"span":rng.randf_range(.52,1.4) if spirit else rng.randf_range(1.25,2.63),
			"height":rng.randf_range(40.,115.) if spirit else rng.randf_range(80.,209.),
			"radius":rng.randf_range(11.,39.) if spirit else rng.randf_range(45.,94.),
			"size":rng.randf_range(3.4,6.4) if blade else rng.randf_range(.53,1.59),
			"turn":rng.randf_range(1.8,4.8),"color":hue,"h":rng.randf_range(-16.,16.)})
	front.particles=particles

func restore() -> void:
	point.modulate = point_tint
	route.modulate = route_tint
	hero.material = hero_material
	hero.show()
	hide()

# Waiting on the steps has no scheduled departure.
func seek(seconds:float, since_confirmation:float = -1.) -> void:
	t=seconds
	q=since_confirmation
	front.t=t
	front.q=q
	foot=hero.position-position
	front.foot=foot
	var arrive:=smoothstep(.73,1.95,t)
	var charge:=smoothstep(0.,1.24,q)
	var leave:=smoothstep(2.31,3.65,q)
	var swell:=smoothstep(.32,1.6,q)
	var flash:=bell(q-2.01,.217) if q>0. else 0.
	point.modulate.a=point_tint.a*(1.-smoothstep(.65,1.08,t))
	route.modulate.a=route_tint.a*(1.-smoothstep(.94,1.47,t))
	disc.set_shader_parameter("seconds",t)
	disc.set_shader_parameter("arrival",arrive)
	disc.set_shader_parameter("charge",charge)
	disc.set_shader_parameter("leave",leave)
	beam.set_shader_parameter("seconds",t)
	beam.set_shader_parameter("power",smoothstep(.41,1.55,q)*(1.-smoothstep(2.07,2.99,q)))
	beam.set_shader_parameter("swell",swell)
	beam.set_shader_parameter("flash",flash)
	if q>=1.25 and q<2.22:
		hero.material=shift
		shift.set_shader_parameter("actor_scale",hero.scale.y)
		shift.set_shader_parameter("progress",clampf((q-1.25)/.97,0.,1.))
	elif q>=2.22:hero.hide()
	queue_redraw()
	front.queue_redraw()

func _on_disc(angle:float,r:float)->Vector2:
	var y:=sin(angle)*.421*r
	return Vector2(cos(angle)*r-.196*y,y)

# Chased leaves grow over the arrowheads in the floor. Their tips close at the core.
func _rosette() -> void:
	var a:=smoothstep(.12,.82,q)*(1.-smoothstep(2.28,3.42,q))
	if a<.003:return
	for i in 8:
		var angle:float=i*TAU/8.-.027
		var phase:=smoothstep(.04+.043*(i%4),1.17+.06*(i%4),q)
		var shoot:=_on_disc(angle,89.-73.*phase)
		var strength:=a*(.63+.21*cos(3.1*q-i*PI*.5))
		for side in [-1.,1.]:
			var edge:=PackedVector2Array()
			for j in 24:
				var u:=phase*float(j)/23.
				var openness:=sin(PI*u)*(.155+.163*u)
				edge.append(_on_disc(angle+side*openness,89.-73.*u))
			draw_polyline(edge,Color(JADE,strength*.30),2.36,true)
			draw_polyline(edge,Color(PALE,strength*.87),.82,true)
		draw_line(_on_disc(angle,85.),shoot,Color(LEAF,strength*.87),1.1,true)
		glow(shoot,15.,JADE,strength*.37,.54)
		dot(shoot,1.35,PALE,strength*.73)
		star(_on_disc(angle,89.),8.8,LEAF,strength,.2)
		var glint:=_on_disc(angle+q*.78,102.)
		dot(glint,1.29,JADE,a*.86)
		glow(glint,12.,JADE,a*.38,.68)
	glow(Vector2.ZERO,82.,JADE,a*.28,.42)

# The two planes share a trajectory and cross-fade around the silhouette.
func _lift() -> void:
	for e in particles:
		var u:float=(q-e.delay)/e.span
		if u<0. or u>=1.:continue
		var a:=smoothstep(0.,.16,u)*(1.-smoothstep(.57,1.,u))
		var angle:float=e.phase+e.turn*u
		var p:Vector2
		if e.spirit:
			if not above:continue
			p=foot+Vector2(cos(e.phase)*12.,22.-(e.delay-1.25)*153.+e.h*.56)
			p+=Vector2(cos(angle)*e.radius*u,-e.height*pow(u,1.24))
		else:
			var near:=smoothstep(-.41,.41,sin(angle))
			a*=near if above else 1.-near
			var radius:float=e.radius*(1.-.31*sin(PI*u))
			p=_on_disc(angle,radius)+Vector2(0.,-e.height*pow(u,1.35))
		if a<.01:continue
		if e.leaf:
			leaf(p,-PI*.43-sin(angle)*.93,9.*u+e.phase,e.size,a*.92)
		else:
			dot(p,e.size,e.color,a*(.82+.18*sin(12.*u+angle)))
			if e.spirit:glow(p,e.size*7.,LEAF,.39*a)

func _draw() -> void:
	if t<.7:return
	if not above:
		_rosette()
		for i in 2:
			var u:=smoothstep(.75+.515*i,1.59+.44*i,t)
			if u==0. or u==1.:continue
			for side in [-1.,1.]:
				var p:=_on_disc(1.92+PI*(i+side*u),89.2-40.2*i)
				star(p,9.,ICE,.8*sin(PI*u),.21)
	if q<0. or q>4.21:return
	_lift()
	if above:
		var peak:=bell(q-2.01,.194)
		var edge_height:float=clampf((q-1.39)*153.,0.,98.)
		glow(foot-Vector2(0,edge_height),45.,ICE,.35*bell(q-1.71,.31),.43)
		glow(foot-Vector2(0,52),50.,JADE,.25*peak,2.15)
		star(foot-Vector2(0,72),29.,PALE,peak*.79,0.)
