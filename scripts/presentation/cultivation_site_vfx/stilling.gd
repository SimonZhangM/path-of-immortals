extends "res://scripts/entry/root_particles/brush.gd"
## The two scenes share an illustration-sized coordinate system, independent of UI scale.
const FALLS_ART := "res://assets/tanchuang-qingshihewan-xiulian-puxiajingtai-1.webp"
const ARRAY_ART := "res://assets/tanchuang-qingshihewan-xiulian-puxiajingtai-2.webp"
const FALLS := preload("cascade.gdshader")
const ARRAY_LIGHT := preload("array_light.gdshader")
const FADE := preload("res://scripts/map/map_rest_illustration.gdshader")
const Gains := preload("gains.gd")
const C := Vector2(496,509)
const AMBER := Color("ffae31")
const LIGHT := Color("ffdc84")
const SEA := Color("92ffec")
const HUES := [Color("87e1ff"),Color("ffb237"),Color("b58eff"),Color("b6ff52")]
const SOURCES := [Vector2(496,404),Vector2(677,509),Vector2(496,613),Vector2(319,509)]
const GEMS := [Vector2(496,397),Vector2(777,526),Vector2(495,703),Vector2(225,525)]
const RADII := [Vector2(75,23),Vector2(71,32),Vector2(69,34),Vector2(72,31)]
const STARS := [Vector2(384,424),Vector2(610,424),Vector2(620,598),Vector2(377,598)]
const UP := [Vector2(495,269),Vector2(497,239),Vector2(535,208),Vector2(565,179),
	Vector2(582,146),Vector2(574,117),Vector2(532,93),Vector2(487,70),Vector2(456,36)]
var art: TextureRect
var session: MapCultivationSession
var slot: Button
var hints: Gains
var spin := 0.0
var power := 0.0
var blend := 0.0
var breath := 0.0
var technique := false
var lamp := Vector2(138,485)

# Only these two original illustrations match the masks. Other sites keep
# the dialog's ordinary edge fade, even if this dialog was used at N32 before.
func present(panel: Control = null) -> void:
	art = get_parent() as TextureRect
	var surface := art.material as ShaderMaterial
	var expected := ARRAY_ART if panel else FALLS_ART
	visible = art.texture != null and art.texture.resource_path == expected and preload("res://scripts/settings/game_settings.gd").value("ui_particles", true)
	if hints:
		hints.unbind()
	if not visible:
		surface.shader = FADE
		session = null
		return
	t = 0.0
	spin = 0.0
	blend = 0.0
	surface.shader = ARRAY_LIGHT if panel else FALLS
	if panel:
		session = panel.session
		slot = panel.technique_slot
		technique = slot.visible
		lamp = Vector2(62,205)
		if not hints:
			hints = Gains.new()
			panel.canvas.add_child(hints)
		hints.bind(session, panel.cultivation_bar, panel.technique_bar)
	else:
		surface.set_shader_parameter(&"randoms", preload("res://assets/map-hepandaotian-ripples.png"))
	advance(0.0)

# The map advances this once per visible frame, after any committed gains.
# The lamp and incense keep moving while the array rests at its current angle.
func advance(delta: float) -> void:
	if not visible or art == null:
		return
	t += delta
	art.material.set_shader_parameter(&"clock", t)
	if session:
		var running := (session.active and session.started and not session.paused
			and session.suspensions.is_empty() and session.error.is_empty()
			and not session.waiting_for_books and session.elapsed_days < session.duration_days)
		blend = move_toward(blend, 1.0 if running else 0.0, delta / (0.94 if running else 0.58))
		power = smoothstep(0.0, 1.0, blend)
		if running:
			spin += delta
		breath = 0.5 - 0.5 * cos(spin * 1.58)
		art.material.set_shader_parameter(&"power", power)
		art.material.set_shader_parameter(&"spin", spin)
		art.material.set_shader_parameter(&"breath", breath)
		hints.advance(delta, running)
	queue_redraw()

func _draw() -> void:
	if art == null or art.texture == null or art.size.x <= 0.0 or art.size.y <= 0.0:
		return
	draw_set_transform(Vector2.ZERO,0,art.size/art.texture.get_size())
	var flicker:=.5+.2*sin(5.7*t)+.21*sin(3.1*t+.56)+.09*sin(10.9*t)
	glow(lamp,96 if session else 68,AMBER,.11+.18*flicker)
	glow(lamp-Vector2(0,4*flicker),25,IVORY,.18+.25*flicker)
	if session:
		smoke()
		if power>.001:
			array_light()
			book_trail()
	else:
		valley()

func oval(center: Vector2,r: Vector2,angle: float,arc: float,col: Color,alpha: float,w: float) -> void:
	var line:=PackedVector2Array()
	for i in 26:
		line.append(center+r*radial(angle-arc*(1.-i/25.)))
	silk(line,col,alpha,w,true)
	mote(line[-1],2.25*w,col,alpha)
	glow(line[-1],20*w,col,.47*alpha)

func valley() -> void:
	# Shallow perspective at the upper edge of the stone platform.
	var center:=Vector2(420,599)
	var a:=.54*t-.3
	for i in 2:
		oval(center,Vector2(157,17),a+i*PI,1.05,LIGHT,.65,.98)
		oval(center,Vector2(95,10),a+1.45+i*PI,.81,SEA,.53,.78)
	for i in 27:
		var h:=i*7.914
		var life:=fposmod(t/(3.15+sin(h)*.56)+h*.331,1.)
		var p:=center+Vector2(177.*sin(h*2.3)+11.*sin(life*3.+h),-life*(60.+39.*cos(h))+16.*cos(4.*h))
		var val:=sin(PI*life)*(.72+.27*sin(t*3.+h))
		mote(p,2.07+.73*sin(h),SEA if i%3==0 else LIGHT,val)
		if i%6==0: star(p,7.,LIGHT,val*.73,.34)
	for i in 29:
		var seed:=i*10.531
		var u:=fposmod(t/(.74+.25*cos(seed))+i*.631,1.)
		var p:=Vector2(649+33.*cos(seed)+sin(seed*7.1)*41.*u,737.-(16.+11.*sin(seed))*sin(PI*u)+9.*u)
		mote(p,1.05+.62*sin(seed*4.),Color("c6f6ff"),.86*sin(PI*u))
	for i in 16:
		var h:=i*5.33
		var u:=fposmod(.65*t+h,1.)
		var p:=Vector2(581.+176.*sin(h*3.)-23.*u,856.+22.*cos(h)+7.*u)
		if i%3==0: p+=Vector2(173,-116)
		star(p,5.+5.*sin(PI*u),Color("c6ffff"),.87*pow(sin(PI*u),3.),-.095,.52)

func smoke() -> void:
	# Transparent wisps start behind the bronze lid and drift with the painted smoke.
	for j in 2:
		var line:=PackedVector2Array()
		for i in 34:
			var u:=i/33.
			var wave:=sin(u*7.-t*1.22+j*.87)
			line.append(Vector2(775.+116.*u*u+sin(8.4*u+j*.5)*8.+11.*u*wave,
				423.-51.*sin(1.79*u)+u*11.*sin(7.*u-1.29*t+j)))
		silk(line,Color("faeee2"),.102+.035*sin(1.24*t+j),1.95+j*.78)

func array_light() -> void:
	for i in 4:
		var phase:=fposmod(.397*spin+.25*i,1.)
		var hue: Color=HUES[i]
		var lead: Vector2=SOURCES[i]
		var loc: Vector2=GEMS[i]
		var beat:=bell(phase-.202,.138)*smoothstep(.0,.08,phase)*power
		var angle:=1.55*spin+1.9*i
		var arc:=fposmod(angle,TAU)
		# Only the near half of the light skims in front of the objects.
		if arc<PI:
			var alpha:=sin(arc)*(.53+beat*.44)*power
			oval(loc,RADII[i],arc,minf(arc,1.12),hue,alpha,1.07)
		glow(lead,51,hue,.19*power+.48*beat)
		glow(loc+Vector2(0,15),74,hue,.16*beat)
		star(lead,9.+11.*beat,hue,.44*power+.55*beat,.05,1.48)
		for j in 9:
			var z:=i*91.6+j*5.731
			var f:=fposmod(spin/(1.7+.57*sin(z))+z*.454,1.)
			var x: float=(59.+20.*sin(z*3.1))*(1. if j%2==0 else -1.)
			var p: Vector2=loc+Vector2(x+7.*sin(z+5.*f),15.-f*(96.+sin(z*2.)*40.))
			if i==0 and absf(x)<54.: continue # Keep the book title clear.
			var val:=sin(PI*f)*power*(.56+.38*beat+.12*cos(z+spin*4.))
			mote(p,2.05+.72*cos(z),hue,val)
			if j==4: star(p,8.,hue,val,.12)
		# Each pulse lifts off its engraving and returns to the inner gold ring.
		var stop: Vector2=C+(lead-C)*(.62 if technique else .485)
		var u:=smoothstep(.03,.74,phase)
		var trail:=PackedVector2Array()
		var alpha:=smoothstep(.007,.15,phase)*(1.-smoothstep(.58,.8,phase))*power
		var c:=hue.lerp(LIGHT,smoothstep(.23,.89,u))
		for j in 19:
			var f:=maxf(0.,u-(1.-j/18.)*.57)
			var side: Vector2=(lead-C).normalized().orthogonal()*sin(f*PI)*(11.+sin(f*5.+spin*1.13+i)*4.)
			if j==0 or f>0.: trail.append(lead.lerp(stop,f)+side)
		silk(trail,c,alpha,1.37,true)
		star(trail[-1],14.,c,alpha,.24,1.28)
		glow(trail[-1],32,c,.58*alpha)
		var spark:=power*pow(.5+.5*cos(spin*1.24-PI*.5*i-1.8),5.)
		star(STARS[i],10.+spark*10.,AMBER,spark,.17,1.2)
		glow(STARS[i],34,AMBER,.57*spark)
	for i in 2:
		var a:=.62*spin+i*PI
		oval(C,Vector2(150,98),a,1.39,AMBER,.93*power,1.26)
		oval(C,Vector2(112,74),a+1.68,1.65,LIGHT,power*.9,.94)
		for j in 12:
			var ang:=a-j*.125
			var p:=C+Vector2(150,98)*radial(ang)*(1.+.095*sin(j*21.27+spin*.88))
			mote(p,1.9+.55*sin(j*21.),AMBER,power*(1.-j/13.)*(.72+.24*cos(4.*spin+j*15.)))
	# A pair of thin filaments leaves the outer engraving and curls into the inner rim.
	for k in 2:
		var phase:=fposmod(spin/3.45+.5*k,1.)
		var a:=spin*.36+phase*2.28+PI*k
		var amp:=power*smoothstep(0.,.23,phase)*(1.-smoothstep(.71,1.,phase))
		var line:=PackedVector2Array()
		for i in 35:
			var q:=i/34.
			var angle:=a-(1.-q)*1.65
			var radius:=lerpf(181.,111.,phase)+(1.-q)*23.+sin(q*PI*1.5+spin*1.41)*9.
			line.append(C+Vector2(1.,.655)*radial(angle)*radius)
		silk(line,LIGHT,.86*amp,1.05,true)
		star(line[-1],13.,GOLD,amp,.2,1.13)
		for i in 10:
			var p:=line[33-3*i]+Vector2(4.*sin(9.*i+spin),7.*sin(i*11.8+spin*2.3))
			mote(p,1.98+.5*sin(i*4.),LIGHT,amp*(1.-i*.08))
	if not technique:
		var amp:=power*(.30+.68*breath)
		glow(C,86,AMBER,.29*amp)
		for j in 2:
			var p:=C+Vector2(0,-23 if j==0 else 20)
			glow(p,24,AMBER,.47*amp)
			star(p,11.,LIGHT,.81*amp,.25,1.33)
		oval(C,Vector2(68,46),spin*.95,2.25,AMBER,power*.87,.89)
	else:
		var p:=slot.get_global_rect().get_center()-art.global_position
		p*=art.texture.get_size()/art.size
		glow(p,98,LIGHT,power*(.26+.25*breath))

func ribbon(u: float) -> Vector2:
	var f:=clampf(u*8.,0.,7.999)
	var k:=floori(f)
	var p: Vector2=UP[k]
	return p.cubic_interpolate(UP[k+1],UP[maxi(0,k-1)],UP[mini(8,k+2)],f-k)

func book_trail() -> void:
	var gold:=Color("ffbd53")
	glow(UP[0],58,gold,power*(.21+.18*breath))
	for j in 2:
		var pts:=PackedVector2Array()
		for i in 48:
			var u:=i/47.
			var p:=ribbon(u)
			var q:=6. if j==0 else 32.
			p.x+=sin(PI*u)*q*sin(u*7.5-1.25*spin+.75*j)
			pts.append(p)
		silk(pts,gold,power*(.47+.19*sin(1.45*spin+3.1*j)),.84+.16*j)
	for i in 30:
		var seed:=i*11.795
		var u:=fposmod(spin/(3.8+.87*sin(seed))+.618*i,1.)
		var p:=ribbon(u)
		p.x+=sin(u*PI)*(11.+33.*sin(seed*.44))*sin(9.*u+seed+.76*spin)
		var alpha:=power*sin(PI*u)*(.8+.18*sin(4.*spin+seed))
		mote(p,1.86+.85*cos(seed),gold,alpha)
		if i%7==0: star(p,9.+3.*sin(seed),LIGHT,alpha,.2,1.31)
