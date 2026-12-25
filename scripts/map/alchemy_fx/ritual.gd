extends "res://scripts/entry/root_particles/brush.gd"
## Visual clock only. The shop supplies a committed production result.
signal finished

const AlchemyPanel = preload("res://scripts/map/map_alchemy_panel.gd")
const EVENT := 1.35
const AMBER := Color("ff9524")
const HONEY := Color("ffce56")
const WARM := Color("ffeaad")
const VERMILION := Color("ff4515")
const EMBER := Color("ff6b23")
const MINT := Color("78ffce")
const INLET := Vector2(893,536)
const MOUTH := Vector2(789,548)
const PRODUCT := Vector2(1026,474)
const SHIFT := Vector2(-104,-38)

const SUCCESS_READY := 1.21
const FAILURE_READY := 0.92
const SETTLED := 3.0

var shop
var panel: AlchemyPanel
var kiln: TextureRect
var backdrop := ShaderMaterial.new()
var room := ShaderMaterial.new()
var metal := ShaderMaterial.new()
var original_room: Material
var original_backdrop: Material
var firing := false
var revealing := false
var won := false
var since := -1.0
var u := -2.0
var heat := 0.0
var transit := 0.0
var fade := 0.0
var lift := 0.0
var occupied: Array[int] = []

func attach(host: Control) -> void:
	shop = host
	panel = shop.alchemy_panel
	position = -AlchemyPanel.FRAME.position
	kiln = panel.furnace
	metal.shader = preload("kiln.gdshader")
	kiln.material = metal
	room.shader = preload("workshop.gdshader")
	backdrop.shader = preload("opening.gdshader")
	panel.presentation_changed.connect(_sync_page)
	visibility_changed.connect(_sync_visibility)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _toggle_particles)

func _toggle_particles(enabled: bool) -> void:
	kiln.material = metal if enabled else null
	if visible != enabled:
		visible = enabled
		if not is_visible_in_tree(): set_process(false)
	else:
		_sync_visibility()

func _sync_visibility() -> void:
	var active := is_visible_in_tree()
	set_process(active)
	if active:
		original_room = shop.illustration.material
		original_backdrop = shop.backing.material
		shop.illustration.material = room
		shop.backing.material = backdrop
		_sync_page()
		return
	# A forced page change cannot leave the shared shop busy or replay a paid order.
	if revealing:
		if u < 0.0: panel.reveal_result()
		_finish()
	if is_instance_valid(shop.illustration) and shop.illustration.material == room:
		shop.illustration.material = original_room
	if shop.backing.material == backdrop:
		shop.backing.material = original_backdrop
	original_room = null
	original_backdrop = null

func _sync_page() -> void:
	if revealing or not is_visible_in_tree(): return
	occupied.clear()
	for i in panel.material_ids.size():
		if not panel.material_ids[i].is_empty(): occupied.append(i)
	firing = not panel.result.is_empty()
	won = firing and panel.result.quantity > 0
	# Returning from another tab resumes the settled ambient effects.
	since = EVENT + SETTLED if firing else -1.0
	_update_visuals()
	if firing: _reveal_controls()

func play() -> void:
	won = panel.result.quantity > 0
	revealing = true
	firing = true
	since = 0.0
	_update_visuals()

func _finish() -> void:
	panel.result_pill.scale = Vector2.ONE
	revealing = false
	finished.emit()

func _process(delta: float) -> void:
	t += delta
	if firing:
		var before := since
		since += delta
		if revealing and before < EVENT and since >= EVENT:
			panel.reveal_result()
	_update_visuals()
	if revealing and u >= (SUCCESS_READY if won else FAILURE_READY):
		_finish()

func _update_visuals() -> void:
	u = since - EVENT
	heat = smoothstep(.06,1.03,since)*(1.-smoothstep(.01,.46,u))
	transit = smoothstep(-.35,.15,u)
	fade = smoothstep(-.52,-.075,u)
	lift = 1.0 - pow(1.0-clampf((u-.113)/.49,0.,1.),2.7)
	var open := u >= 0.0
	if u < .21 or kiln.visible:
		kiln.visible = u < .21
		kiln.position = AlchemyPanel.FURNACE_RECT.position + position + SHIFT*transit
		kiln.modulate.a = 1.-smoothstep(.005,.147,u)
		metal.set_shader_parameter("clock",t)
		metal.set_shader_parameter("fire",heat)
		metal.set_shader_parameter("pulse",bell(since-1.08,.25))
		metal.set_shader_parameter("clear_slots",fade)
		metal.set_shader_parameter("gather",smoothstep(.06,1.19,since))
	room.set_shader_parameter("clock",t)
	room.set_shader_parameter("heat",heat)
	backdrop.set_shader_parameter("clock",t)
	backdrop.set_shader_parameter("beat",u)
	backdrop.set_shader_parameter("result",open)
	backdrop.set_shader_parameter("won",won)
	backdrop.set_shader_parameter("lift",lift)
	if revealing and not open:
		for child in panel.form_controls:
			if child != kiln: child.modulate.a = 1.-fade
		for i in occupied:
			panel.material_holders[i].modulate.a = 1.-smoothstep(.29,.69,since)
	elif open and revealing:
		_reveal_controls()
	queue_redraw()

func _reveal_controls() -> void:
	for child in panel.result_controls:
		child.modulate.a = smoothstep(.33,.61,u)
	panel.again_button.modulate.a = smoothstep(.91,SUCCESS_READY,u) if won else smoothstep(.59,FAILURE_READY,u)
	panel.again_label.modulate.a = panel.again_button.modulate.a
	var receive := smoothstep(.84,1.065,u) if won else smoothstep(.34,.63,u)
	panel.result_pill.pivot_offset = Vector2(48,48)
	panel.result_pill.scale = Vector2.ONE*(.89+.11*receive+.10*bell(u-1.05,.11) if won else 1.)
	panel.result_pill.modulate = Color(1,1,1,receive) if won else Color(.54,.5,.48,.83*receive)
	panel.result_name.get_parent().modulate.a = smoothstep(.62,.94,u) if won else receive
	panel.result_body.modulate.a = smoothstep(.71,1.04,u) if won else smoothstep(.43,.7,u)

func _draw() -> void:
	if not is_processing(): return
	sunlight()
	if u<.23: charge()
	if firing and u>-.40:
		var x:=bell(u-.09,.146)
		var c:=Vector2(893,594)+transit*SHIFT
		var cooling:=0. if won else smoothstep(-.035,.22,u)
		var hue:=AMBER.lerp(VERMILION,cooling)
		glow(c,244,hue,x*.67)
		glow(c,161,HONEY.lerp(EMBER,cooling),x*.8)
		glow(c,110,WARM.lerp(AMBER,cooling),x*.87)
		star(c,66.,WARM,x,-.04,.59)
	if u<0.: return
	if won: harvest()
	else: ashes()

func sunlight() -> void:
	# A few slow, unconnected grains of dust in the warm shop light.
	for i in 22:
		var z:=i*11.29
		var q:=fposmod(t/(3.8+.77*sin(z))+z*.419,1.)
		var p:=Vector2(386+97.*sin(87.*z)+10.*cos(z+3.*q),378+155.*cos(z*4.2)-88.*q)
		if i%4==0: p.x-=204.
		if p.x>216 and p.x<350 and p.y>243. and p.y<388.: continue
		mote(p,1.32+.48*cos(8.*z),WARM,.69*sin(PI*q)*(.69+.31*sin(z+3.*t)))
	# Fine steam from the open cauldron on the left.
	for j in 3:
		var pts:=PackedVector2Array()
		for k in 25:
			var h:=k/24.
			var a:=10.*h-t*1.31+j
			pts.append(Vector2(378.+10.*j+6.*sin(a)+h*12.*cos(a*.63),469.-(53.+6.*j)*h))
		silk(pts,Color("ffedd5"),.09+.033*sin(t*1.38+j),.94+j*.22)

func arc_light(p: Vector2,rad: Vector2,a: float,span: float,c: Color,alpha: float,w: float) -> void:
	if alpha<.015: return
	var line:=PackedVector2Array()
	for j in 32:
		line.append(p+rad*radial(a-span*(1.-j/31.)))
	silk(line,c,alpha,w,true)
	mote(line[-1],2.26*w,c,alpha)
	glow(line[-1],18*w,c,alpha*.48)

func button_breath() -> void:
	var x:=bell(since-.06,.14)
	if x<.015: return
	var p:=Vector2(1308,770)
	glow(p,68,HONEY,.47*x)
	for side: float in [-1.,1.]:
		var offset:=69.*smoothstep(-.12,.26,since)
		var line:=PackedVector2Array()
		for i in 14:
			line.append(p+Vector2(side*offset*i/13.,21.))
		if offset>1.: silk(line,HONEY,.88*x,.79,true)
		star(line[-1],11.,WARM,x,0.,1.3)

func charge() -> void:
	var here:=1.-smoothstep(-.01,.21,u)
	var center:=Vector2(892,736)+SHIFT*transit
	glow(center+Vector2(0,-72),74.+34.*heat,AMBER,(.24+.06*sin(t*6.)+.50*heat)*here)
	for i in 3:
		var a:=.78*t+TAU*i/3.+smoothstep(.05,1.31,since)*3.35
		arc_light(center,Vector2(185.,26.),a,1.42,HONEY,(.66+.32*heat)*here,1.14)
		arc_light(center,Vector2(150.,20.),a+.8,1.06,WARM,(.36+.51*heat)*here,.78)
	for i in 37:
		var z:=i*18.73
		var q:=fposmod(t/(2.15+.51*cos(z))+z*.727,1.)
		var p:=center+Vector2((1. if i%2==0 else -1.)*(83.+78.*cos(z)*cos(z)),13.*sin(z*7.))
		p+=Vector2(13.*sin(q*5.+z),-q*(38.+70.*cos(z*2.4)*cos(z*2.4)))
		mote(p,1.26+.65*sin(z*8.1),AMBER,here*(.61+.38*heat)*sin(PI*q))
	for i in 13:
		var z:=float(i)*7.83
		var q:=fposmod(t/(.91+.47*cos(z))+z*.461,1.)
		var p:=center+Vector2(25.*sin(z*8.3)+5.*sin(8.*q+z),-54.-(58.+36.*sin(z))*q)
		mote(p,1.03+.7*heat,HONEY,sin(PI*q)*here*(.64+.31*heat))
	if fade<1.:
		button_breath()
		for i in occupied:
			herb(i)
		# Travel along the fine gold rail already drawn above the two outer sockets.
		for s: float in [-1.,1.]:
			var a:=.77+fposmod(t*.189,.59)
			var p:=Vector2(892,653)+Vector2(s*239.*cos(a),-239.*sin(a))
			var show_rail:=smoothstep(.77,.89,a)*(1.-smoothstep(1.19,1.34,a))*(1.-fade)
			star(p,7.4,HONEY,.83*show_rail,.16,1.23)
	if since<.34: return
	# Two gold coils tighten as the three streams finish, then draw the eye to the seal.
	var knot:=INLET+SHIFT*transit
	var surge:=smoothstep(.44,.91,since)*here
	glow(knot,84.,HONEY,surge*.64)
	star(knot,25.+12.*heat,WARM,surge,.08,1.12)
	for j in 2:
		var line:=PackedVector2Array()
		var r: float=sin(PI*clampf((since-.34)/1.23,0.,1.))
		var lead:=smoothstep(.41,1.44,since)
		for k in 53:
			var q:=k/52.
			var an:=j*PI+lead*TAU*1.35-(1.-q)*4.3
			var m: float=(92.+78.*(1.-q))*r
			line.append(knot+Vector2(m*cos(an),23.+lead*61.+(1.-q)*86.+m*.28*sin(an)))
		silk(line,HONEY,surge*.84,1.44,true)
		star(line[-1],14.,HONEY,surge,.08,.7)
		for k in 12:
			var loc:=line[52-k*3]+radial(4.6*k+since*7.)*(2.+5.*cos(k*14.87))
			mote(loc,1.67,HONEY,surge*(1.-k/15.))

func herb(i: int) -> void:
	var slot: Vector2=AlchemyPanel.CENTERS[i]
	var color: Color=[Color("ffb631"),MINT,Color("ff7542")][i]
	if occupied.size()==2: color=Color("ff915c") if i==0 else Color("c6ffdc")
	var delay: float=[.04,.0,.12][i]
	var x:=since-delay
	var fl:=1.-fade
	var lit:=smoothstep(0.,.29,x)*(1.-smoothstep(.25,.88,x))
	var sign_dir: float=-1. if i==2 else 1.
	var phase:=i*1.91+sign_dir*(.84*t+smoothstep(0.,.7,x)*4.8)
	for j in 2:
		arc_light(slot,Vector2.ONE*54.,phase+PI*j,sign_dir*(.98+lit*1.4),HONEY.lerp(color,lit),fl*(.65+.33*lit),.86+.6*lit)
	glow(slot,68.,color,.53*fl*lit)
	if x<.07: return
	var lead:=clampf((x-.085)/.80,0.,1.)
	var a:=smoothstep(.08,.27,x)*(1.-smoothstep(.79,1.07,x))
	var path:=PackedVector2Array()
	for j in 2:
		path.clear()
		for k in 42:
			var q:=k/41.
			var h:=clampf(lead-(1.-q)*.54+maxf(0.,x-.885)*(1.-q)*2.9,0.,1.)
			var p:=stream(slot,i,h)
			p+=Vector2(cos(8.3*h+1.46),sin(10.*h+j*PI))*sin(PI*h)*(3. if j==0 else 13.)
			if path.is_empty() or path[-1].distance_to(p)>.1: path.append(p)
		silk(path,color.lerp(HONEY,.52*lead),a*(.97 if j==0 else .53),1.67 if j==0 else .84,true)
		if j==0:
			glow(path[-1],39.,color,.8*a)
			star(path[-1],16.,WARM,a,lead*PI,.86)
	for j in 36:
		var z:=j*8.09+i
		var h: float=(x-.12-.30*absf(sin(4.71*z)))/(.64+.09*cos(z))
		if h<0. or h>=1.: continue
		var p:=stream(slot,i,h)
		var d:=radial(z+4.1*h)
		p+=d*(1.-h)*(.44+.56*sin(z*1.11))*(29.+11.*sin(z*2.89))
		var alpha:=fl*pow(sin(PI*h),.61)
		if j%6==0: shard(p,d*4.,color,alpha,.38)
		else: mote(p,1.64+.92*cos(6.66*z),color.lerp(WARM,h),alpha)

func stream(slot: Vector2, i: int, h: float) -> Vector2:
	if i==1:
		return slot.bezier_interpolate(Vector2(975,391),Vector2(1012,500),INLET,h)
	var d:=1. if i==0 else -1.
	return slot.bezier_interpolate(slot+Vector2(d*38.,-130.),INLET+Vector2(-116.*d,37.),INLET,h)

func harvest() -> void:
	# A fan of uneven shafts begins inside the rim and falls off below the title.
	var on:=smoothstep(.07,.38,u)
	var bloom:=bell(u-.52,.34)
	var a: float=on*(.33+.47*bloom+.14*cos(u*3.2))
	var pulse: float=.5+.5*cos(3.5*u)
	glow(MOUTH,115.,HONEY,.4*a)
	glow(MOUTH,58.,WARM,.56*a)
	for i in 11:
		var z:=8.773*i
		var span:=cos(z)*49.
		var h: float=(48.+50.*absf(sin(z)))*(1.+.18*sin(t*3.+z))
		var q:=MOUTH+Vector2(span,1.)
		var axis:=Vector2(span*.66+12.*sin(z+t*2.43),-h)
		var w:=Vector2(2.+1.72*cos(z),0.)
		var c:=Color(HONEY.lerp(WHITE,.44),a*(.36+.30*sin(4.2*t+z)))
		var clear:=Color(HONEY,0.)
		draw_primitive([q-w,q+w,q+axis+4.*w,q+axis-4.*w],[c,c,clear,clear],[])
	for i in 2:
		arc_light(Vector2(790,704),Vector2(129,19),.88*t+i*PI,.92,HONEY,on*(.59+.25*pulse),.92)
		arc_light(MOUTH,Vector2(82,10),1.34*t+PI*i,.87,WARM,on*.64,.95)
	star(Vector2(789,654),11.+8.*pulse,HONEY,on*(.45+.43*pulse),0.,1.41)
	# Short-lived pollen, then a few slow drifting sparks through the open rim.
	for i in 53:
		var z:=i*18.329
		var q:float=(u-.12-.23*absf(sin(z*6.1)))/(1.09+.38*cos(z))
		if q>0. and q<1.:
			var d:=Vector2(sin(z)*137.,-92.-55.*cos(z*11.63))
			var p:=MOUTH+Vector2(35.*sin(z),0.)+d*(1.-pow(1.-q,2.))+Vector2(sin(q*6.+z)*8.,98.*q*q)
			var intensity:=sin(PI*pow(q,.6))
			if i%6==0: star(p,8.+cos(z)*2.,HONEY,intensity,z+q,.89)
			else: mote(p,1.92+.79*sin(z*4.),HONEY,intensity)
	for i in 26:
		var z:=i*17.66
		var q:=fposmod(u/(1.84+.51*sin(z))+z*.328,1.)
		var p:=MOUTH+Vector2(64.*sin(z)*(1.+1.03*q)+9.*sin(z+5.*q),-q*(85.+64.*cos(z*8.91)))
		mote(p,1.51+.55*sin(z*.21),HONEY,on*sin(PI*q)*(.66+.26*sin(t*3.12+z)))
	if u>.17 and u<1.56:
		deliver()
	var settle:=bell(u-1.003,.112)
	glow(PRODUCT,105.,AMBER,settle*.62)
	star(PRODUCT,31.,WARM,settle*.84,.0,.84)
	# The burst only expands. It leaves the numeral and pill clear as it dies out.
	for j in 29:
		var z:=j*13.63
		var q: float=(u-.943)/(1.14+.34*cos(z))
		if q<=0. or q>=1.: continue
		var r:=23.+(62.+22.*sin(z))* (1.-pow(1.-q,3.))
		var p:=PRODUCT+radial(z)*r+Vector2(0,9.*q*q)
		var b:float=sin(PI*sqrt(q))*(1.-smoothstep(1087.,1111.,p.x))
		if j%7==0: star(p,9.,WARM,b,z,.9)
		else: mote(p,1.76+.39*cos(z*4.3),HONEY,b)
	var flash:=bell(u-1.24,.2)
	star(PRODUCT+Vector2(55,-51),15.,WARM,flash,.06,1.31)
	star(PRODUCT+Vector2(-58,49),9.,WARM,flash*.87,.0,1.13)
	for i in 18:
		var z:=i*7.171
		var q:float=(u-.31-i*.044)/(.74+.22*sin(z))
		if q<=0. or q>=1.: continue
		var p:=Vector2(1008.+(1. if i%2 else -1.)*(70.+i*10.),374.-(42.+23.*cos(z))*q+sin(z*11.)*8.)
		star(p,5.+3.*sin(z*4.),HONEY,.93*sin(q*PI),.17,.98)

func dan_path(h: float) -> Vector2:
	return MOUTH.bezier_interpolate(Vector2(888,528),Vector2(867,367),PRODUCT,h)

func deliver() -> void:
	var f:=clampf((u-.23)/.757,0.,1.)
	var head:=smoothstep(0.,1.,f)
	var a:=smoothstep(.17,.37,u)*(1.-smoothstep(.946,1.14,u))
	var tip:=dan_path(head)
	for i in 3:
		var pts:=PackedVector2Array()
		for j in 42:
			var r:=j/41.
			var h:=maxf(0.,head-(1.-r)*maxf(0.,.52-3.35*maxf(0.,u-.937)))
			var p:=dan_path(h)
			if i>0: p+=radial(9.*h+i*PI+f*3.)*(14.*sin(PI*h)*sin(PI*r))
			if pts.is_empty() or pts[-1].distance_to(p)>.09: pts.append(p)
		silk(pts,HONEY if i==0 else AMBER,a*(1. if i==0 else .74),1.99 if i==0 else .86,true)
	for j in 39:
		var z:=j*17.159
		var h:=j/38.
		if h>head: continue
		var q:=clampf((u-.287-h*.656)/.56,0.,1.)
		var p:=dan_path(h)+radial(z+q)*(q*26.+6.)+Vector2(0.,29.*q*q)
		mote(p,1.55+.79*cos(z),HONEY,(1.-q)*.94)
	glow(tip,48.,AMBER,a*.78)
	glow(tip,23.,WARM,a*.86)
	draw_circle(tip,6.,Color(HONEY,a),true,-1,true)
	draw_circle(tip-Vector2(1,1),4.,Color(IVORY,a),true,-1,true)
	star(tip,14.,WARM,.96*a,-.13,.94)

func ashes() -> void:
	# The forge dies inward. Each carbon fleck cools as gravity takes over.
	var a:=1.-smoothstep(.14,1.04,u)
	var hot:=smoothstep(.05,.24,u)*a
	glow(MOUTH,109.,VERMILION,.51*hot)
	glow(MOUTH,50.,EMBER,.53*hot)
	for i in 2:
		arc_light(MOUTH,Vector2(75,9),i*PI-1.7*u,1.95*a,EMBER,hot,.96)
	for i in 45:
		var z:=float(i)*15.87
		var v:=u-.06-.21*absf(cos(z))
		var q:=v/(1.35+.53*sin(z))
		if q<=0. or q>=1.: continue
		var p:=MOUTH+Vector2(56.*sin(z)+102.*sin(z)*v,-(54.+100.*absf(cos(z*1.176)))*v+91.*v*v)
		p.x+=q*12.*sin(q*5.+z)
		var b:float=smoothstep(.0,.09,q)*(1.-smoothstep(.48,1.,q))*(1.-smoothstep(910.,943.,p.x))*(1.-smoothstep(688.,732.,p.y))
		var cool:=smoothstep(.06,.63,q)
		var c:=EMBER.lerp(Color("806f63"),cool)
		var shape:=radial(z+v*(3.+cos(z)*2.1))
		if i%3==0:
			draw_colored_polygon([p+shape*2.6,p-shape*1.6+shape.orthogonal()*1.3,p-shape*2.9,p-shape.orthogonal()*1.76],Color(c,b*.98))
		else:
			mote(p,1.57+.67*cos(z*5.11),c,b*(1.-cool))
			draw_circle(p,1.16,Color(c,b*.75),true,-1,true)
	for i in 4:
		var pts:=PackedVector2Array()
		var age:=clampf((u-.06)/1.15,0.,1.)
		for k in 41:
			var h:=k/40.*age
			var p:=MOUTH+Vector2(-19.+i*11.-h*h*55.+(3.+17.*h)*sin(11.*h-1.99*u+.93*i),-132.*h)
			pts.append(p)
		if age>.05:
			silk(pts,Color("b2a49e"),(.081+.047*sin(i*4.+t*1.9))*age,1.83+i*.54)
	# A single ember runs out in both directions along the red title.
	for s: float in [-1.,1.]:
		var q:=clampf((u-.33)/.81,0.,1.)
		var p:=Vector2(1008.+s*(57.+214.*q),384.-19.*q+3.*sin(q*PI*3.))
		mote(p,2.35,EMBER,.88*sin(PI*q))
		glow(p,42.,VERMILION,.35*sin(PI*q))
