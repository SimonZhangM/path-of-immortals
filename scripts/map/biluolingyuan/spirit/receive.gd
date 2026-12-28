extends "light.gd"
const Stones:=preload("stones.gd")
const SILK:=preload("res://assets/map-hepandaotian-ripples.png")
const LAND:=3.08
var above:=false
var front
var stone:Vector2
var floor_light:ShaderMaterial
var shaft:ShaderMaterial
var body:ShaderMaterial
var actor:MapPlayer
var dust:Node2D
var flecks:Array[Dictionary]=[]
var power:=0.
var ink:=0.
var original_material: Material
var fading := false
var _state: MapLoadoutState
const Options = preload("res://scripts/settings/game_settings.gd")
const Ali = preload("res://scripts/quests/ali_spring_quest.gd")
const STOW_JADE_LINE := 3

func _sheet(shader:Shader,origin:Vector2,extent:Vector2) -> ShaderMaterial:
	var rect:=ColorRect.new()
	rect.size=extent
	rect.position=origin
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.show_behind_parent=true
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	rect.material=mat
	add_child(rect)
	return mat

func mount(hero:MapPlayer, socket:String) -> void:
	assert(socket==Stones.WOOD)
	z_index=2
	actor=hero
	original_material=actor.material
	set_process(false)
	position=hero.position
	stone=Stones.SOCKETS[socket]-position
	floor_light=_sheet(preload("floor.gdshader"),Vector2(-150,-74),Vector2(300,148))
	shaft=_sheet(preload("shaft.gdshader"),Vector2(-95,-180),Vector2(190,208))
	shaft.set_shader_parameter("silk",SILK)
	body=ShaderMaterial.new()
	body.shader=preload("form.gdshader")
	body.set_shader_parameter("actor_scale",actor.scale.y)
	body.set_shader_parameter("grain",SILK)
	actor.hide()
	dust=preload("dust.gd").new()
	dust.z_index=2
	add_child(dust)
	front=get_script().new()
	front.above=true
	front.z_index=2
	add_child(front)
	front.set_process(false)
	var rng:=RandomNumberGenerator.new()
	rng.seed=260606
	# A ring of leaves curls down. The small sparks converge from both sides.
	for j in 112:
		var twig:=j<15
		var fall:=j>=80
		flecks.append({"angle":rng.randf_range(.0,TAU),"leaf":twig,
			"birth":rng.randf_range(2.73,3.16) if fall else rng.randf_range(1.33,2.04),
			"duration":rng.randf_range(.62,1.26) if fall else rng.randf_range(.94,1.57),
			"r":rng.randf_range(51.,99.),"h":rng.randf_range(36.,150.),
			"finish":rng.randf_range(5.,85.),"escape":fall,"spin":rng.randf_range(2.4,5.4),
			"s":rng.randf_range(3.8,6.38) if twig else rng.randf_range(.55,1.56),
			"color":JADE.lerp(LEAF,rng.randf())})
	front.flecks=flecks

func seek(seconds:float) -> void:
	t=seconds
	power=smoothstep(.17,.83,t)*(1.-smoothstep(3.73,5.12,t))
	ink=smoothstep(.44,1.27,t)*(1.-smoothstep(4.16,5.3,t))
	floor_light.set_shader_parameter("elapsed",t)
	shaft.set_shader_parameter("elapsed",t)
	front.t=t
	actor.visible=t>=1.98
	actor.material=body if t>=1.98 and t<LAND else original_material
	body.set_shader_parameter("assembly",clampf((t-1.98)/(LAND-1.98),0.,1.))
	actor.position=position+Vector2.UP*(8.1*(1.-smoothstep(2.41,LAND,t)))
	dust.age=t-LAND
	dust.queue_redraw()
	front.queue_redraw()
	queue_redraw()

# Only the live arrival leaves a glimmer for the subsequent conversation.
# Never instantiate it when a saved line is resumed at the shrine.
func leave_glimmer(state: MapLoadoutState) -> void:
	actor.position = position
	actor.material = original_material
	actor.show()
	for layer in get_children():
		layer.queue_free()
	_state = state
	state.changed.connect(_line_changed)
	Options.watch_effect(self, "map_particles", _particles_changed)
	set_process(true)

func _particles_changed(enabled: bool) -> void:
	if not enabled: queue_free()

func _line_changed() -> void:
	var story := Ali.saved(_state)
	if (story.active == "return" and story.line >= STOW_JADE_LINE) or "return" in story.done:
		fading = true

func _process(delta: float) -> void:
	if above or not is_visible_in_tree(): return
	t += delta
	if fading:
		ink = move_toward(ink, 0., delta * .83)
		if ink == 0.: queue_free()
	power = move_toward(power, 0., delta * .93)
	queue_redraw()

func _draw() -> void:
	if _state != null:
		if not above: _pillar()
		return
	if t<.15 or t>5.31:return
	if not above:
		_pillar()
		_feeder()
		_bloom_ring()
	if t>=1.33 and t<4.44:_motes()
	if above:
		var flash:=bell(t-2.44,.225)
		glow(Vector2(0,-40),35.,JADE,.2*flash,1.14)
		star(Vector2(0,-46),19.,PALE,flash*.77,.09)
		glow(Vector2.ZERO,52.,LEAF,.28*bell(t-LAND,.126),.23)

# Follow the rhombus of the socket and the two narrow, angled medallions.
func _pillar() -> void:
	if power<.001 and ink<.001:return
	var beat:=.88+.12*sin(5.1*t)
	var a:=power*beat
	var seed:=bell(t-.76,.208)
	var c:=stone
	var rim:=PackedVector2Array([c+Vector2(-15,-2.3),c+Vector2(-1.2,-7.3),
		c+Vector2(14.9,-2.2),c+Vector2(.5,4.9),c+Vector2(-15,-2.3)])
	glow(c+Vector2(0,9),55.,JADE,.17*a)
	glow(c,38.,LEAF,.35*a,.47)
	glow(c,18.,JADE,.8*a,.4)
	draw_polyline(rim,Color(LEAF,.59*a),1.,true)
	star(c,9.2+seed*7.25,LEAF,.6*a+.35*seed,.12)
	for sign_x in [-1.,1.]:
		var p:=c+Vector2(sign_x*9.2,19.)
		glow(p,17.,JADE,.28*ink,1.22)
		_carving(p,sign_x,ink*(.84+.16*sin(t*3.)))
	glow(c+Vector2(-1,36),38.,JADE,.25*ink,.32)
	# The first new shoot unfolds out of the depression, then loses its light.
	var open:=smoothstep(.36,1.08,t)
	var tip:=c+Vector2(-2.8*sin(3.*t),-20.*open)
	var spine:=PackedVector2Array()
	for j in 19:
		var f:=j/18.
		spine.append(c.lerp(tip,f)+Vector2(1.8*sin(f*PI),0.))
	if open>.01:
		draw_polyline(spine,Color(JADE,a*.55),1.,true)
		leaf(spine[10]+Vector2(5.,-3.)*open,-.55+.07*cos(t*5.),.49,7.5*open,a)
		leaf(spine[14]+Vector2(-4.,-4.)*open,-2.34-.11*sin(4.*t),.28,6.6*open,a)
		leaf(tip+Vector2(1.7,-4.5)*open,-1.24+.14*cos(3.*t),.43,6.2*open,a)
		glow(tip,31.,JADE,.24*a)
	for i in 32:
		var phase:=i*2.39996
		var v:=fposmod(.157*i+t/(1.14+fposmod(i*.87,1.5)),1.)
		var r:float=6.+(13.+8.*sin(i*4.1))*v
		var theta:=phase+4.4*v
		var p:=c+Vector2(r*cos(theta),-v*(42.+21.*sin(phase))+r*.34*sin(theta))
		var alpha:=power*sin(PI*v)*(.75+.19*sin(phase+v*7.))
		if i%7==2:leaf(p,theta-v*3.,6.*v+phase,3.7,alpha)
		else:dot(p,.82+.44*sin(phase),LEAF if i%2 else JADE,alpha)
	# Both pedestal corners fall successively into the recessed stone floor.
	for side in [-1.,1.]:
		var edge:=c+Vector2(side*16.,.15)
		var u:=smoothstep(.48,.94,t)
		var end:=edge+Vector2(side*.25,22.*u+7.*u)
		draw_line(edge,end,Color(JADE,a*.62),.84,true)
		dot(end,1.48,JADE,a)

func _carving(c:Vector2,side:float,strength:float) -> void:
	var k:=smoothstep(.39,1.04,t)
	if k<.01:return
	var axis:=Vector2(side*2.5,-15.6)
	var from:=c-.5*axis
	var to:=from+axis*k
	draw_line(from,to,Color(PALE,strength),.8,true)
	for s in [-1.,1.]:
		var line:=PackedVector2Array()
		for i in 14:
			var f:=k*i/13.
			line.append(from+axis*f+Vector2(s*3.9,s*side*-1.42)*sin(PI*f))
		draw_polyline(line,Color(JADE,.64*strength),1.78,true)
		draw_polyline(line,Color(LEAF,.93*strength),.76,true)
		for j in 3:
			var u:=.22+.18*j
			var origin:=from+axis*u
			if u>=k:continue
			var v:=Vector2(2.5*s,-1.87-side*s*.95)
			draw_line(origin,origin+v*smoothstep(u,u+.17,k),Color(LEAF,.92*strength),.55,true)

# The first thread reaches the original stone seam. The other threads follow it inward.
func _feeder() -> void:
	if t<.78 or t>3.79:return
	for j in 3:
		var u:=smoothstep(.79+.135*j,1.79+.13*j,t)
		var strength:float=(1.-smoothstep(1.58+.35*j,3.11+.32*j,t))*(.9-.12*j)
		var origin:=stone+Vector2(-10,40)
		var line:=PackedVector2Array()
		for k in 42:
			var s:=float(k)/41.*u
			var p:=origin.lerp(Vector2.ZERO,s)
			p.y+=sin(s*PI)*(-3.+(j-1)*7.+1.6*sin(s*7.+2.*t))
			line.append(p)
		if u<=.002 or strength<=.002:continue
		draw_polyline(line,Color(JADE,.16*strength),5.,true)
		draw_polyline(line,Color(LEAF,.66*strength),1.05,true)
		dot(line[-1],1.95,PALE,strength)
		glow(line[-1],16.,LEAF,strength*.43)
		var flutter:=sin(PI*u)*strength
		leaf(line[-1]+Vector2(4.,-6.),2.7+.33*sin(8.*u),u*8.,4.6,flutter)

func _flat(angle:float,r:float)->Vector2:
	var y:=sin(angle)*r*.417
	return Vector2(cos(angle)*r-.05*y,y)/(1.-.00195*y)-Vector2(0,1.45)

func _bloom_ring() -> void:
	var u:=smoothstep(1.07,2.,t)
	if u>0. and u<1.:
		for side in [-1.,1.]:
			var p:=_flat(-.653+PI*side*u*1.1,118.)
			var blocked:=p.y>18. and (absf(p.x-77.)<26. or absf(p.x+93.)<26.)
			if not blocked:star(p,9.,LEAF,sin(PI*u),.06)
	var a:=smoothstep(1.57,2.33,t)*(1.-smoothstep(2.82,3.59,t))
	if a<.001:return
	for i in 8:
		var theta:float=i*TAU/8.-.01
		var k:=smoothstep(1.61+.034*(i%3),2.26+.05*(i%3),t)
		var l:=a*(.69+.19*cos(3.9*t-2.17*i))
		for side in [-1.,1.]:
			var arc:=PackedVector2Array()
			for j in 22:
				var f:=k*j/21.
				arc.append(_flat(theta+side*.248*sin(PI*f),82.-f*69.))
			draw_polyline(arc,Color(JADE,l*.21),3.5,true)
			draw_polyline(arc,Color(LEAF,l),.95,true)
		var p:=_flat(theta,82.)
		var tip:=_flat(theta,82.-69.*k)
		draw_line(p,tip,Color(LEAF,l*.73),.84,true)
		star(p,6.,LEAF,l,.14)
		dot(tip,1.4,LEAF,l)
		glow(p,15.,JADE,.42*l,.53)
	glow(Vector2.ZERO,66.,JADE,.32*a,.49)

func _motes() -> void:
	for e in flecks:
		var f:float=(t-e.birth)/e.duration
		if f<=0. or f>=1.:continue
		var k:=smoothstep(0.,1.,f)
		var heading:float=e.angle+f*e.spin
		var r:float=lerpf(e.r,6.,k)
		var h:float=lerpf(e.h,e.finish,k)
		if e.escape:
			r=14.+.77*e.r*f
			h=e.h*.49*f
		var x:=cos(heading)*r
		var y:=sin(heading)*r*.245
		var p:=Vector2(x,y-h)
		var close:=smoothstep(-.34,.34,sin(heading))
		var strength:=sin(PI*f)*(.81+.16*sin(9.*f+e.angle))
		# Do not give the stone behind the arriving actor a second green aura.
		var back:=1.-smoothstep(15.,36.,absf(x-6.5))
		strength*=1.-.97*back*smoothstep(54.,72.,-p.y)
		strength*=close if above else 1.-close
		if e.leaf:leaf(p,-.82*sin(heading)+1.5,8.*f+e.angle,e.s,strength)
		else:dot(p,e.s,e.color,strength)
