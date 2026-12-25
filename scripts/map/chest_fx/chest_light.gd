extends "res://scripts/entry/root_particles/brush.gd"
## One short-lived overlay per presentation. It never selects, opens or grants items.
const MARKS_PATH := "res://data/ui/chest_illustrations.json"
const BRASS := Color("ffab35")
const LEMON := Color("ffdc68")
const PALE := Color("fff4b2")
const SWING := 0.56
const FLAT := [[0,0],[0,1],[1,1],[1,0]]
const ARCH := [[0,0],[.015,.37],[.064,.62],[.15,.82],[.27,.94],[.43,1],[.57,1],[.72,.92],[.86,.785],[.96,.57],[1,.385],[1,0]]
static var illustrations: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MARKS_PATH))

var dialog
var original: Material
var facing: ShaderMaterial
var paper: ShaderMaterial
var lamps: ShaderMaterial
var lid: Node2D
var fan: ColorRect
var art: Rect2
var closed: Texture2D
var opened: Texture2D
var size_px: float
var lock: Vector2
var seam := PackedVector2Array()
var hinges := PackedVector2Array()
var tips := PackedVector2Array()
var wells := PackedVector2Array()
var ridge: Array
var thickness: float
var scale_fx: float
var angle := 0.0
var near_side := 0
var build := false
var _particles := true
var picking := false
var picked_at := -10.0
var small: Vector2
var icon_pos: Vector2
var front_controls: Array[Control] = []

func _points(data: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0,data.size(),2):
		points.append(Vector2(data[i],data[i+1]))
	return points

func _rect(node: Control) -> Rect2:
	return (get_global_transform().affine_inverse()*node.get_global_transform())*Rect2(Vector2.ZERO,node.size)

func attach(view: Control, event: Dictionary, result: bool) -> void:
	dialog = view
	_particles = preload("res://scripts/settings/game_settings.gd").value("ui_particles", true)
	picking = result
	z_index = 2
	original = dialog.location_illustration.material
	var path: String = event.get("presentation",{}).get("illustration","")
	var marks: Dictionary = illustrations.get(path.get_file(),{})
	# Older events without illustrations still get feedback on the chosen card.
	if marks.is_empty() or not dialog.location_illustration.texture:
		set_process(false)
		visible = picking
		return
	size_px = dialog.location_illustration.texture.get_width()
	lock = Vector2(marks.lock[0],marks.lock[1])
	icon_pos = Vector2(marks.small[0],marks.small[1])
	hinges = _points(marks.rim)
	tips = _points(marks.top)
	seam = _points(marks.seam) if marks.has("seam") else PackedVector2Array([hinges[3],hinges[2]])
	thickness = marks.height
	ridge = ARCH if marks.profile=="round" else FLAT
	near_side = 0 if hinges[3].x>hinges[0].x else 1
	scale_fx = clampf(hinges[3].distance_to(hinges[2])/232.0,.72,1.55)
	if picking:
		closed = load(path)
		opened = dialog.location_illustration.texture
		build = marks.get("build",false)
		_start_opening(marks)
	_layout()
	dialog.location_illustration.resized.connect(_layout)
	dialog.canvas.item_rect_changed.connect(_layout)
	if not picking: dialog.chest_image.item_rect_changed.connect(_layout)
	_update()

func _layout() -> void:
	if is_queued_for_deletion(): return
	art = _rect(dialog.location_illustration)
	if picking:
		fan.size = art.size
		fan.position = art.position
		lid.position = art.position
		lid.scale = art.size/size_px
		if facing: facing.set_shader_parameter("draw_width",art.size.x)
	elif dialog.chest_image.texture:
		var rect := _rect(dialog.chest_image)
		var tex: Vector2 = dialog.chest_image.texture.get_size()
		small = rect.get_center()+(icon_pos-tex*.5)*minf(rect.size.x/tex.x,rect.size.y/tex.y)
	queue_redraw()

func _start_opening(marks: Dictionary) -> void:
	if marks.has("wells"):
		wells = _points(marks.wells)
	else:
		for f in [.26,.74]:
			wells.append(hinges[0].lerp(hinges[1],f).lerp(hinges[3].lerp(hinges[2],f),.60))
	if not build:
		facing = ShaderMaterial.new()
		facing.shader = preload("plates.gdshader")
		facing.set_shader_parameter("art_size",size_px)
		facing.set_shader_parameter("hinge",hinges[near_side])
		facing.set_shader_parameter("far_hinge",hinges[1-near_side])
		facing.set_shader_parameter("tip",tips[1-near_side])
		facing.set_shader_parameter("direction",1.0 if near_side==0 else -1.0)
		facing.set_shader_parameter("thickness",thickness)
		facing.set_shader_parameter("closed",closed)
		facing.set_shader_parameter("opened",opened)
		dialog.location_illustration.material = facing
	paper = ShaderMaterial.new()
	paper.shader = preload("paper.gdshader")
	paper.set_shader_parameter("old_page",dialog.BACKGROUND)
	dialog.backing.material = paper
	for control in dialog.canvas.get_children():
		if control in [dialog.location_illustration,dialog.location_frame,dialog.backing,dialog.heading,dialog.later_button,dialog.later_caption,dialog.error_label]: continue
		front_controls.append(control)
	lamps = ShaderMaterial.new()
	lamps.shader = preload("light.gdshader")
	lamps.set_shader_parameter("art_size",size_px)
	lamps.set_shader_parameter("power",.54 if marks.get("lit",false) else 1.)
	lamps.set_shader_parameter("split",1. if marks.get("split",false) or build else 0.)
	for i in 4: lamps.set_shader_parameter(["a","b","c","d"][i],hinges[i])
	lid = Node2D.new()
	lid.draw.connect(_lid)
	lid.z_index = -1
	add_child(lid)
	fan = ColorRect.new()
	fan.material = lamps
	fan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fan.show_behind_parent = true
	add_child(fan)

func _finish_page() -> void:
	if not paper: return
	for control in front_controls:
		control.modulate.a = 1.
	front_controls.clear()
	dialog.backing.material = null
	paper = null

func stop() -> void:
	set_process(false)
	_finish_page()
	dialog.location_illustration.material = original
	hide()
	queue_free()

func selected() -> void:
	if not _particles: return
	_finish_page()
	picked_at = t
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	t += delta
	_update()

func _update() -> void:
	if not picking:
		# One glint on the scene, followed by a smaller one on the detail.
		if t>=5.8: t = fmod(t,5.8)
		if t<2.15: queue_redraw()
		return
	if not lamps:
		if t-picked_at>1.7: set_process(false)
		queue_redraw()
		return
	var age := t-.18
	if paper:
		paper.set_shader_parameter("progress",smoothstep(.0,.34,t))
		for control in front_controls: control.modulate.a = smoothstep(.04,.46,t)
		if t>=.46: _finish_page()
	if angle<1.:
		angle = smoothstep(0.,SWING,age)
		if facing:
			facing.set_shader_parameter("opening",angle)
			if angle>=1.:
				dialog.location_illustration.material = original
				facing = null
		lid.visible = angle>0. and (build or angle<1.)
		if lid.visible: lid.queue_redraw()
	lamps.set_shader_parameter("age",age-.10)
	fan.visible = _particles and age>-.08
	if _particles:
		queue_redraw()
	elif angle >= 1.0 and not paper:
		set_process(false)

# Rotate a rounded or flat cross-section around its painted rear edge.
func _project(side: int, u: float, h: float, theta: float) -> Vector2:
	var base := hinges[side]
	var reach := hinges[3-side]-base
	var max_angle := 1.416
	var up := (tips[side]-base-reach*cos(max_angle))/sin(max_angle)
	var ratio := h*thickness/maxf(1.,absf(up.y))
	if build: ratio *= sin(theta)
	return base+reach*(u*cos(theta)-ratio*sin(theta))+up*(u*sin(theta)+ratio*cos(theta))

func _plank(side: int, u: float, h: float) -> Vector2:
	if build:
		# The rim is the top face in these two illustrations. The lip's
		# texture comes from the plank below it, even at zero rotation.
		return hinges[side].lerp(hinges[3-side],u)+Vector2.DOWN*thickness*(1.-h)
	return _project(side,u,h,0.)

func _lid() -> void:
	var theta := angle*1.416
	var intensity := smoothstep(0.,.10,angle)
	if not build: intensity *= 1.-smoothstep(.88,1.,angle)
	var a := hinges[0]
	var b := hinges[1]
	var l := _project(0,1,0,theta)
	var r := _project(1,1,0,theta)
	var inside := Color(1.,.86+.14*angle,.70+.30*angle,intensity)
	if build: _cavity(smoothstep(.03,.19,angle))
	if (b-a).cross(l-a)<0.:
		if build:
			_inner_lid(a,b,r,l)
		else:
			lid.draw_primitive([a,b,r,l],[inside],[a/size_px,b/size_px,tips[1]/size_px,tips[0]/size_px],opened)
	var x0 := a
	var x1 := b
	var u0 := _plank(0,0.,0.)
	var u1 := _plank(1,0.,0.)
	var mid := _project(near_side,.5,0.,theta)
	var uv_mid := _plank(near_side,.5,0.)
	for k in range(1,ridge.size()):
		var seg: Array = ridge[k]
		var y0 := _project(0,seg[0],seg[1],theta)
		var y1 := _project(1,seg[0],seg[1],theta)
		var v0 := _plank(0,seg[0],seg[1])
		var v1 := _plank(1,seg[0],seg[1])
		var color := Color(1.,1.,1.,intensity)
		if (x1-x0).cross(y0-x0)>0.:
			lid.draw_primitive([x0,x1,y1,y0],[color],[u0/size_px,u1/size_px,v1/size_px,v0/size_px],closed)
		if near_side==0:
			lid.draw_primitive([mid,x0,y0],[color],[uv_mid/size_px,u0/size_px,v0/size_px],closed)
		else:
			lid.draw_primitive([mid,x1,y1],[color],[uv_mid/size_px,u1/size_px,v1/size_px],closed)
		x0=y0
		x1=y1
		u0=v0
		u1=v1

# Two flat boxes have closed artwork on both pages. Build the inside from
# their own plank texture, recessed into the rim, with a pair of brass hinges.
func _wood(a: Vector2,b: Vector2,c: Vector2,d: Vector2,light: float,opacity: float) -> void:
	var tint := Color(1.,.84,.64,opacity)
	var uv := PackedVector2Array()
	for v in hinges: uv.append(v/size_px)
	lid.draw_primitive([a,b,c,d],[tint.darkened(.78),tint.darkened(.78),tint.darkened(1.-light),tint.darkened(1.-light)],uv,closed)

func _cavity(opacity: float) -> void:
	var a := hinges[0]
	var b := hinges[1]
	var c := hinges[2]
	var d := hinges[3]
	var wood := Color("d69f61",opacity)
	_wood(a,b,c,d,.35,opacity)
	var e := a.lerp(b,.5)
	var f := d.lerp(c,.5)
	# Shadow the back and side walls separately, keeping the center board lit.
	var depth := (d-a)*.52
	var dark := Color("150c06",.96*opacity)
	var dim := Color("3a1a08",.68*opacity)
	for left: Vector2 in [a,e]:
		var right := left+(b-a)*.5
		var front := f if left==a else c
		var corner := right+Vector2(0.,depth.y)
		lid.draw_primitive([left,right,corner,left+depth],[dark,dark,dim,dim],[])
		lid.draw_primitive([right,corner,front],[dark,dim,dark],[])
		lid.draw_line(left+depth,corner,Color("86502c",.75*opacity),1.8,true)
	lid.draw_polyline([a,b,c,d,a],Color("3d2918",opacity),12.,true)
	lid.draw_polyline([a,b,c,d,a],wood,3.,true)
	lid.draw_line(e,f,Color("6b4424",opacity),12.,true)
	lid.draw_line(e,f,wood,3.,true)

func _inner_lid(a: Vector2,b: Vector2,c: Vector2,d: Vector2) -> void:
	_wood(d,c,b,a,.61,1.)
	lid.draw_polyline([a,b,c,d,a],Color("2a1c11"),12.,true)
	lid.draw_polyline([a,b,c,d,a],Color("a77e52"),3.,true)
	for f in [.18,.82]:
		var center := a.lerp(b,f)
		var axis := (b-a).normalized()
		lid.draw_line(center-axis*18.,center+axis*18.,Color("331e0b"),12.,true)
		lid.draw_line(center-axis*17.,center+axis*17.,Color("b18147"),8.,true)
		lid.draw_line(center-axis*17.,center+axis*17.,Color("fbe6a7"),2.,true)

func _glint(p: Vector2, s: float, k: float) -> void:
	glow(p,s*1.65,BRASS,k*.52)
	silk([p-Vector2(s*1.4,0.),p,p+Vector2(s*1.4,0.)],LEMON,.68*k,.66)
	star(p,s,LEMON,k,.24+t*.43,1.15)

func _locked(age: float) -> void:
	var moving := smoothstep(.22,1.34,t)
	var sparkle := 0. if picking else bell(t-.78,.22)+bell(t-1.05,.09)*.44
	_glint(lock+Vector2(-10.+19.*moving,17.-39.*moving)*scale_fx,27.*scale_fx,sparkle)
	if not picking: return
	var open := smoothstep(-.18,.08,age)
	var glow_level := bell(age-.015,.21)
	var origin := seam[0].lerp(seam[1],clampf((lock.x-seam[0].x)/(seam[1].x-seam[0].x),0.,1.))
	for end: Vector2 in seam:
		var path := PackedVector2Array()
		for j in 18:
			var f := open*j/17.
			path.append(origin.lerp(end,f))
		silk(path,LEMON,glow_level,1.68)
		if open>0.: star(path[-1],16.,LEMON,glow_level,.32)
	_glint(lock+Vector2(0.,-9.),39.,glow_level)
	glow(lock,89.,BRASS,glow_level*.52)

func _light(age: float) -> void:
	var shock := bell(age-.34,.23)
	var splash := smoothstep(.025,.37,age)*(1.-smoothstep(.72,2.64,age))
	var steady := smoothstep(.17,1.19,age)
	var center := wells[0].lerp(wells[1],.5)
	glow(center,220.*scale_fx,GOLD,.37*shock)
	for w in 2:
		var p := wells[w]
		var k := .5+.5*sin(t*2.89+w*1.8)
		# Light sits just behind the brass rim of each compartment.
		var beam := p+Vector2(0.,-8.)
		draw_set_transform(art.position+beam*art.size.x/size_px,(hinges[2]-hinges[3]).angle(),art.size/size_px*Vector2(1.,.38)*scale_fx)
		glow(Vector2.ZERO,100.,GOLD,.50*shock+.16*splash+.11*steady)
		glow(Vector2.ZERO,68.,PALE,.62*shock+.30*splash+(.12+k*.10)*steady)
		draw_set_transform(art.position,0.,art.size/size_px)
		for j in 3:
			var a := age-.08-.09*j-.067*w
			if a<0. or a>1.94: continue
			var u := a/1.94
			var tail := PackedVector2Array()
			var spread := (-1. if w==0 else 1.)*(51.+j*46.)
			for n in 26:
				var f := clampf(u*1.40-(1.-n/25.)*.43,0.,1.)
				tail.append(p+scale_fx*Vector2(spread*f+23.*sin(f*6.4+j*.87)-12.,-(239.-j*32.)*f*(1.55-.55*f)))
			var opacity := sin(PI*u)*(1.-smoothstep(.44,.91,u))
			silk(tail,LEMON,opacity*.68,1.0,true)
			mote(tail[-1],2.93,PALE,opacity)
	for j in 86:
		var life := 1.04+fmod(.731*j,1.49)
		var u := (age-.068-fmod(j*.241,.73))/life
		if u<=0. or u>=1.: continue
		var drift := sin(j*37.71)*137.*u+sin(j*.83+5.*u)*16.
		var p := wells[j%2]+scale_fx*Vector2(cos(j*6.835)*32.+drift,-u*(109.+fmod(j*97.,188.))*(1.42-.42*u))
		var k := sin(PI*pow(u,.72))*(.70+.30*cos(u*15.+j))
		if j%7==0: star(p,6.+j%10,LEMON,k,u*1.70+j)
		else: mote(p,1.17+.46*(j%5),LEMON,k)
	for j in 20:
		var z := fposmod(age*(.32+.033*(j%4))+j*.618,1.)
		var p := wells[j%2]+scale_fx*Vector2(30.*sin(j*17.82)+12.*sin(z*6.+j),-z*(68.+(j%6)*17.))
		var k := steady*sin(z*PI)*(.73+.21*cos(9.*z+j))
		if j%5==0: star(p,8.4,LEMON,k,z*1.7)
		else: mote(p,1.44+.64*(j%3),GOLD,k)

func _outline(r: Rect2, distance: float, side: float) -> Vector2:
	var length := r.size.x+r.size.y
	var s := clampf(distance,0.,length)
	var x := r.size.x*.5
	var y := r.size.y*.5
	var pos := Vector2(minf(x,s),-y)
	if s>x: pos.y+=minf(s-x,r.size.y)
	if s>x+r.size.y: pos.x=length-s
	pos.x *= side
	return r.get_center()+pos

func _selection() -> void:
	var selected = dialog.cards[dialog.selected_index]
	var r := _rect(selected)
	var s := r.size.x/562.
	var dt := t-picked_at
	var icon: Vector2=_rect(selected.portrait).get_center()
	var check := r.position+Vector2(521,37)*s
	var k := bell(dt-.23,.21)
	glow(icon,84.*s,LEMON,k*.26)
	_glint(check+Vector2(11.,-11.)*s,14.*s,k)
	for i in 12:
		var u := (dt-.023*(i%6))/.79
		if u<0. or u>1.:continue
		var p := check+radial(i*2.4)*(12.+(22.+i%3*4.)*sqrt(u))*s
		mote(p,(1.18+.46*(i%3))*s,LEMON,.92*sin(u*PI))
	if dt>1.68:return
	for side in [-1.,1.]:
		var progress := smoothstep(.02,1.39,dt)
		var points := PackedVector2Array()
		for j in 50:
			points.append(_outline(r,(progress-.32*(1.-j/49.))*(r.size.x+r.size.y),side))
		var power := smoothstep(.03,.29,dt)*(1.-smoothstep(1.22,1.62,dt))
		silk(points,LEMON,power*.93,s*1.38,true)
		star(points[-1],13.*s,LEMON,power,.14+dt)
		for j in 9:
			var gap:=j/9.
			var v:=progress-.26*gap
			if v<=0.:continue
			var p:=_outline(r,v*(r.size.x+r.size.y),side)+radial(4.2*j+dt*3.8)*s*(4.+gap*7.)
			mote(p,(1.4+j%3*.36)*s,LEMON,(1.-gap)*power)
	_glint(r.get_center()+Vector2(0,r.size.y*.5),17.*s,bell(dt-1.36,.141))

func _draw() -> void:
	if not _particles: return
	if not picking:
		draw_set_transform(art.position,0.,art.size/size_px)
		_locked(0.)
		draw_set_transform(Vector2.ZERO)
		if dialog.chest_image.texture:
			_glint(small+Vector2(1.,-6.),12.6,bell(t-1.55,.207))
		return
	if lamps:
		var age := t-.18
		draw_set_transform(art.position,0.,art.size/size_px)
		if age<.39: _locked(age)
		if age>0.: _light(age)
		draw_set_transform(Vector2.ZERO)
	if t-picked_at<=1.68 and dialog.selected_index>=0: _selection()
