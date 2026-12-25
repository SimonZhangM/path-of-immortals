extends "res://scripts/entry/root_particles/brush.gd"
## The tree, cards and bonus list share the dialog canvas, but scroll independently.
const Strips = preload("ribbons.gd")
const Breeze = preload("tree.gdshader")
const SIZE := Vector2(716.,1075.)
const HONEY := Color("ffcb58")
const LIGHT := Color("fff7b9")
const RED_GOLD := Color("ff8929")
const TEA := Color("878433")
const SPRIG := Color("d5ce4d")
const VALUE_GOLD := Color("f3d58c")
const WISHES := Vector2i(4,1)
const TIPS := [Vector2(275,524),Vector2(184,310)]
const IDLE := Vector2(-10.,-10.)

class Flight extends RefCounted:
	var icon: Control
	var start: float
	var ribbon: int

var art: TextureRect
var wind := ShaderMaterial.new()
var _list_scroll: ScrollContainer
var _effect_scroll: ScrollContainer
var _values: Dictionary[String, Label]
var _flights: Array[Flight] = []
var _pulses: Dictionary[String, float] = {}
var _wish_start := IDLE
var _next_ribbon := 0

func attach(picture: TextureRect, cards: ScrollContainer, bonuses: ScrollContainer, values: Dictionary[String, Label]) -> void:
	name = "AncientTreeEffect"
	z_index = 2
	art = picture
	_list_scroll = cards
	_effect_scroll = bonuses
	# The panel repopulates this same index whenever it rebuilds the rows.
	_values = values
	wind.shader = Breeze
	wind.set_shader_parameter(&"draw_width",art.size.x)
	wind.set_shader_parameter(&"randoms",preload("res://assets/map-hepandaotian-ripples.png"))
	wind.set_shader_parameter(&"strips",Strips.guide())
	wind.set_shader_parameter(&"ribbons",WISHES)
	art.material = wind
	visibility_changed.connect(_sync_visibility)
	art.get_parent().add_child(self)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _toggle_particles)

func _toggle_particles(enabled: bool) -> void:
	art.material = wind if enabled else null
	visible = enabled
	_sync_visibility()

func _sync_visibility() -> void:
	set_process(is_visible_in_tree())
	if not is_visible_in_tree():
		clear_claims()

func clear_claims() -> void:
	_flights.clear()
	for id in _pulses:
		_light_value(_values.get(id),0.)
	_pulses.clear()
	_wish_start = IDLE
	wind.set_shader_parameter(&"wish_start",_wish_start)
	queue_redraw()

func celebrate(card: Control, before: Array, after: Array) -> void:
	if not is_visible_in_tree(): return
	var flight := Flight.new()
	flight.icon = card.get_node("AchievementIconSlot")
	flight.start = t
	flight.ribbon = _next_ribbon
	_flights.append(flight)
	_wish_start[_next_ribbon] = t
	wind.set_shader_parameter(&"wish_start",_wish_start)
	_next_ribbon = (_next_ribbon+1) % TIPS.size()

	# Compare effective totals, not the nominal reward or the row position.
	var previous := {}
	for item: Dictionary in before:
		previous[item.id] = item.value
	var at := t+1.99
	for item: Dictionary in after:
		if item.value <= previous.get(item.id,0) or not _values.has(item.id): continue
		_pulses[item.id] = at
		at += .14
	queue_redraw()

func _process(delta: float) -> void:
	t += delta
	wind.set_shader_parameter(&"seconds",t)
	while not _flights.is_empty() and t-_flights[0].start >= 2.82:
		_flights.pop_front()
	for id: String in _pulses.keys():
		var dt := t-_pulses[id]
		if dt < -.3: continue
		if dt >= 1.42:
			_light_value(_values.get(id),0.)
			_pulses.erase(id)
		else:
			_light_value(_values.get(id),bell(dt-.50,.30))
	queue_redraw()

func _light_value(value: Label, k: float) -> void:
	if not is_instance_valid(value): return
	value.begin_bulk_theme_override()
	value.add_theme_color_override(&"font_color",VALUE_GOLD.lerp(Color("ffffe5"),k))
	if k > 0.:
		value.add_theme_color_override(&"font_shadow_color",Color(HONEY,.9*k))
		value.add_theme_constant_override(&"shadow_outline_size",int(4.*k))
		value.add_theme_constant_override(&"shadow_offset_x",0)
		value.add_theme_constant_override(&"shadow_offset_y",0)
	else:
		value.remove_theme_color_override(&"font_shadow_color")
		value.remove_theme_constant_override(&"shadow_outline_size")
		value.remove_theme_constant_override(&"shadow_offset_x")
		value.remove_theme_constant_override(&"shadow_offset_y")
	value.end_bulk_theme_override()

func _art(p: Vector2) -> Vector2:
	return art.position+art.size*(p/SIZE)

func _bounds(node: Control) -> Rect2:
	return (get_global_transform().affine_inverse()*node.get_global_transform())*Rect2(Vector2.ZERO,node.size)

# Fold the two faces around the midrib. The narrowing silhouette turns before
# its highlights swap sides. Natural leaves and reward leaves share one shape.
func _leaf(p: Vector2, length: float, angle: float, roll: float, a: float, magic: bool, tint: Color) -> void:
	if a < .01: return
	var axis := radial(angle)
	var normal := Vector2(-axis.y,axis.x)
	var phase := sin(roll)
	var width := length*(.20+.32*absf(phase))
	var spine := normal*(length*.16*cos(roll))
	var mid := p-.06*length*axis
	var root := mid-length*.92*axis
	var tip := mid+length*axis+spine
	var center := mid-.42*spine
	var gold := Color("ffbf38") if magic else tint
	var deep := Color("dd6414") if magic else tint.darkened(.56)
	var rim := Color("ffffc9") if magic else Color("fff18a")
	var shine := .5+.5*phase
	var top := gold.lerp(rim,shine*.94)
	var back := deep.lerp(gold,1.-shine*.86)
	if magic:
		glow(p,length*2.55,GOLD,a*.64)
		glow(p,length*1.28,HONEY,a*.44)
	var vein := PackedVector2Array()
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for j in 13:
		var v := j/12.
		var lift := sin(PI*v)
		var w := width*pow(maxf(0.,lift),.84)*(1.21-.47*v)
		var bend := root.lerp(tip,v)+(center-.5*(root+tip))*lift
		vein.append(bend)
		upper.append(bend-normal*w)
		lower.append(bend+normal*w*.81)
		if j==0: continue
		var bright := Color(top.lerp(rim,.22*lift),a)
		var dim := Color(back.lerp(gold,.31*lift),a)
		draw_primitive([vein[j-1],upper[j-1],upper[j],bend],[Color(gold,a),bright,bright,Color(gold,a)],[])
		draw_primitive([vein[j-1],bend,lower[j],lower[j-1]],[Color(gold,a),Color(gold,a),dim,dim],[])
	draw_polyline(upper,Color(rim,a*(.95 if magic else .57)),.87,true)
	draw_polyline(lower,Color(gold,a*.84),.84,true)
	draw_polyline(vein,Color(rim,a*.90),.98 if magic else .69,true)
	draw_line(root-axis*.27*length,root,Color(rim,a*.86),.94,true)
	if magic and width>3.8:
		for i in [3,6]:
			draw_line(vein[i],lower[i+2],Color(LIGHT,.58*a),.67,true)
			draw_line(vein[i],upper[i+2],Color(IVORY,.68*a),.72,true)

func _garden() -> void:
	# Motes appear only within the illustration and only in short shafts of light.
	for i in 31:
		var q := fposmod(t*(.105+.021*(i%4))+i*.618,1.)
		var x := 54.+fposmod(177.*i,536.)+34.*q+15.*sin(4.*q+i)
		var y := 148.+fposmod(301.*i,710.)-103.*q+7.*cos(9.*q+i)
		var light := .5+.5*sin(2.05*t+1.72*i)
		var a := sin(q*PI)*(.08+.63*light*light)
		mote(_art(Vector2(x,y)),.69+.24*(i%4),HONEY,a)
	# Long cycles with offsets leave gaps between individual drifting leaves.
	for i in 4:
		var q := fposmod(t+1.18-i*4.57,18.28)/(6.56-.22*i)
		if q>=1.: continue
		var origin: Vector2 = [Vector2(313,221),Vector2(67,335),Vector2(492,151),Vector2(187,76)][i]
		var d := sin(10.8*q+.7*i)
		var p := origin+Vector2(96.*q+49.*d+10.*sin(19.*q),476.*q-19.*sin(11.3*q+i))
		var a := smoothstep(.0,.12,q)*(1.-smoothstep(.78,1.,q))
		_leaf(_art(p),8.65+.75*(i%3),.24+1.31*d+.36*cos(17.*q),15.4*q+i,a*.98,false,[SPRIG,Color("f0b333"),TEA,SPRIG][i])

# Each reward takes its own arc. Approach the icon from the left so neither
# the achievement name nor the reward text is crossed by any trail.
func _path(a: Vector2, b: Vector2, i: int, u: float, which: int) -> Vector2:
	var x := b.x-a.x
	var curve := a.bezier_interpolate(a+Vector2(x*.23,61. if which==0 else 130.),b-Vector2(x*.40,136. if which==0 else -81.),b,u)
	var arc := sin(u*PI)
	var spread := float([0.,1.,-1.][i])
	curve.y += arc*(spread*40.+sin(8.2*u+i*1.67)*19.)
	curve.x += arc*(sin(u*6.6+i)*13.-9.*spread)
	return curve

func _flight(a: Vector2,b: Vector2,i: int,age: float,which: int) -> void:
	var progress := (age-.35-i*.139)/(1.19+.055*i)
	if progress<0. or progress>=1.15: return
	var u := minf(1.,progress)
	var ease := u*u*(2.14-1.14*u)
	var p := _path(a,b,i,ease,which)
	var weight := 1.-i*.138
	var a1 := smoothstep(0.,.12,u)*(1.-smoothstep(.91,1.,u))
	# Once the tip reaches the icon, only the tail moves, closing the gap
	# from behind. Keep each spark at a fixed fraction of that shrinking gap.
	var remaining := 1.-smoothstep(.93,1.15,progress)
	var power := smoothstep(0.,.2,u)*remaining
	var trail := PackedVector2Array()
	for j in 29:
		var v := maxf(0.,ease-(1.-j/28.)*.34*remaining)
		trail.append(_path(a,b,i,v,which))
	silk(trail,HONEY,power*.84*weight,1.15*weight,true)
	for j in 17:
		var z := fposmod(j*.618+.09+i*.21,1.)
		var past := ease-.32*z*remaining
		if past<0.: continue
		var scatter := radial(j*2.40+progress*1.9)*sqrt(z)*(5.+(j%5)*3.2)
		var point := _path(a,b,i,past,which)+scatter*remaining
		var twinkle := .80+.20*sin(progress*15.+j*2.4)
		mote(point,.73+.43*(j%4),HONEY,sin(PI*z)*power*twinkle*smoothstep(0.,.05,past))
	var forward := _path(a,b,i,minf(1.,ease+.025),which)-_path(a,b,i,maxf(0.,ease-.025),which)
	var angle := forward.angle()+.62*sin(u*8.+i*2.)+.26
	_leaf(p,(13.75-1.55*i)*(.5+.50*smoothstep(.0,.15,u)),angle,9.*u+1.6*i+.52,a1,true,GOLD)
	star(p+radial(angle)*10.,7.4,HONEY,a1*bell(u-.58,.11),.39)

func _wish(age: float, src: Vector2, which: int) -> void:
	if age>1.45: return
	var top := _art(Vector2(273,384) if which==0 else Vector2(176,143))
	var q := clampf((age-.035)*2.02,0.,1.)
	var line := top.lerp(src,q)
	var envelope := smoothstep(0.,.17,age)*(1.-smoothstep(.49,1.,age))
	glow(line,46.,RED_GOLD,.74*envelope)
	glow(line,21.,HONEY,.82*envelope)
	star(line,18.,LIGHT,.86*envelope,.13+age*.41)
	glow(src,44.,GOLD,.87*bell(age-.55,.24))
	for j in 14:
		var v := (age-.24-(j%4)*.067)/.80
		if v<0. or v>1.: continue
		var tip := src+radial(2.4*j)*(1.-pow(1.-v,2.))*(18.+(j%5)*6.8)+Vector2(9.,-11.)*v
		mote(tip,1.2+.48*(j%3),HONEY,sin(v*PI)*.97)

func _arrival(age: float, icon: Vector2, card: Control) -> void:
	var power := bell(age-1.79,.315)
	glow(icon,77.,GOLD,.44*power)
	for j in 17:
		var v := (age-1.48-(j%4)*.073)/.80
		if v<0. or v>1.: continue
		var p := icon+radial(j*2.4)*(10.+33.*(1.-pow(1.-v,2.)))+Vector2(0.,-6.*v)
		mote(p,1.1+.5*(j%3),HONEY,sin(v*PI)*.88)
	star(icon+Vector2(24,-25),18.,HONEY,.96*bell(age-1.83,.16),.17)
	star(icon+Vector2(-24,22),12.,GOLD,.86*bell(age-1.63,.16),.28)
	var area := _bounds(card)
	var progress := clampf((age-1.61)/.57,0.,1.)
	if progress>0. and progress<1. and area.end.y <= _bounds(_list_scroll).end.y+1.:
		var edge := area.position+Vector2(17.,area.size.y-3.6)
		var arc := PackedVector2Array()
		for i in 32:
			var f := maxf(.0,progress-(1.-i/31.)*.35)
			arc.append(edge+Vector2(f*(area.size.x-30.),-1.25*sin(f*PI)))
		var a := sin(PI*progress)
		silk(arc,HONEY,.90*a,.93,true)
		star(arc[-1],9.,HONEY,a,.17)

func _row(row: Control, dt: float) -> void:
	if dt<=0. or dt>1.42: return
	var area := _bounds(row)
	var clip := _bounds(_effect_scroll)
	if not clip.encloses(area.grow(-1.)): return
	var amount := smoothstep(0.,.14,dt)*(1.-smoothstep(.49,1.29,dt))
	var from := area.position+Vector2(0.,42.)
	var to := from+Vector2(area.size.x,0.)
	var u := smoothstep(0.,.5,dt)
	var line := PackedVector2Array()
	for i in 24: line.append(from.lerp(to,maxf(0.,u-.54*(1.-i/23.))))
	glow(from+Vector2(15,-21),30.,HONEY,.53*bell(dt-.14,.154))
	silk(line,HONEY,.86*amount*(1.-smoothstep(.40,.7,dt)),.83,true)
	star(from.lerp(to,u),9.,HONEY,amount*(1.-smoothstep(.4,.63,dt)),.02)
	var light := bell(dt-.53,.278)
	var value := to+Vector2(-15,-20)
	glow(value,40.,HONEY,.36*light)
	star(to+Vector2(3,-32),10.2,HONEY,light,.09)
	for i in 5:
		var v := (dt-.28-i*.06)/.63
		if v<0. or v>1.: continue
		mote(to+Vector2(-2.-10.*i+sin(PI*v)*6.,-3.-v*(19.+5.*(i%3))),1.15+.34*(i%2),HONEY,sin(v*PI)*.89)

func _draw() -> void:
	_garden()
	for flight in _flights:
		if not is_instance_valid(flight.icon): continue
		var dest := _bounds(flight.icon).get_center()
		if not _bounds(_list_scroll).has_point(dest): continue
		var age := t-flight.start
		var source := _art(TIPS[flight.ribbon])
		_wish(age,source,flight.ribbon)
		for i in 3: _flight(source,dest,i,age,flight.ribbon)
		if age>1.38: _arrival(age,dest,flight.icon.get_parent())
	for id in _pulses:
		var value: Label = _values.get(id)
		if is_instance_valid(value):
			_row(value.get_parent(),t-_pulses[id])
