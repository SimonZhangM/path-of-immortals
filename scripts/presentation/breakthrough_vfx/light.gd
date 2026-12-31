extends "res://scripts/entry/root_particles/brush.gd"
## Small moving highlights over fixed, analytic ellipse strips.
const Orbits = preload("res://scripts/presentation/breakthrough_vfx/orbits.gd")
const ROOTS := {
	"metal":Color("ffe14f"),"wood":Color("13e079"),"water":Color("139bff"),
	"fire":Color("ff5522"),"earth":Color("ce621c"),"wind":Color("43e2e1"),"thunder":Color("a868ff")}
const CENTER := Vector2(799.22,631.25)
const SUN := Vector2(800.9375,176.625)
var roots: Array = ["wood"]
var colors := [ROOTS.wood,ROOTS.wood]
var motifs := ["wood","wood"]
var action_only := false
var dial := 0.0
var rings: Orbits
var paths: Array[Curve2D] = []

func _ready() -> void:
	super()
	if action_only:
		_path([186,9,207,8,236,1,265,-5,280,-4,300,5,316,14,331,17,345,15,364,3,377,-2,390,1,405,10,418,18,429,20,436,18])
		_path([202,18,225,16,252,7,276,2,299,4,316,-1,338,-13,354,-17,370,-15,390,-5,402,1,414,4,425,2])
		_path([425,2,432,-8,438,-16,447,-20,455,-29,463,-31,490,-31,553,-31,601,-31])
		_path([425,2,431,8,438,21,447,25,455,32,464,33,490,32,553,32,601,32])
	else:
		_path([149,55,111,57,80,72,67,90,77,99,96,108,89,117,62,126,49,143,70,155,108,161,185,161,243,160,329,157])
		_path([535,94,580,104,604,116,610,132,596,144,553,154,475,161,400,161,328,157])
		_path([105,59,129,56,170,70,198,66,219,47,249,39])
		_path([430,70,407,61,382,64,350,76,332,73,309,61])
		rings=Orbits.new()
		rings.show_behind_parent=true
		add_child(rings)
		paint(t)

func _path(coords: Array) -> void:
	var line := Curve2D.new()
	for i in range(0,coords.size(),2):
		line.add_point(Vector2(coords[i],coords[i+1]))
	for i in line.point_count:
		var tangent := (line.get_point_position(mini(line.point_count-1,i+1))-line.get_point_position(maxi(i-1,0)))/6.
		line.set_point_in(i,-tangent)
		line.set_point_out(i,tangent)
	paths.append(line)

func _trail(line: Curve2D, u: float, length: float, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		pts.append(line.sample_baked(maxf(0.,u-length*(1.-i/24.))*line.get_baked_length(),true))
	var strength := minf(1.,sin(PI*u)*2.2)
	silk(pts,GOLD,.86*strength,width,true)
	star(pts[-1],4.1*width,IVORY,.84*strength)

func set_roots(ids: Array) -> void:
	if roots==ids: return
	roots=ids.duplicate() if not ids.is_empty() else ["wood"]
	paint(t)

func paint(seconds: float) -> void:
	t=seconds
	if rings!=null:
		for i in 2:
			var phase := t/4.8+i*.5
			var index := posmod(floori(phase)*2-i,roots.size())
			var prior := posmod(index-2,roots.size())
			var v := smoothstep(.01,.22,fposmod(phase,1.)) if roots.size()>2 else 1.
			var a: Color = ROOTS.get(roots[prior],GOLD)
			var b: Color = ROOTS.get(roots[index],GOLD)
			colors[i]=a.srgb_to_linear().lerp(b.srgb_to_linear(),v).linear_to_srgb()
			motifs[i]=roots[index if v>.5 else prior]
		rings.material.set_shader_parameter("left_light",colors[0])
		rings.material.set_shader_parameter("right_light",colors[1])
		rings.material.set_shader_parameter("seconds",t)
	queue_redraw()

func _draw() -> void:
	if action_only:
		_action()
		return
	_title()
	for i in 2:
		_current(i)
		_breath(i)
	_altar()

func _title() -> void:
	draw_set_transform(Vector2(953,125)/1.6,0,Vector2.ONE/1.6)
	for j in 4:
		var u := fposmod((t-2.03)/5.65+.34+.13*j+(.51 if j<2 else 0.),1.)
		_trail(paths[j],u,.21 if j<2 else .42,1.4)
	draw_set_transform(Vector2.ZERO)
	var beat := pow(.5+.5*cos((t-2.03)*TAU/5.65),2)
	glow(SUN,24.,GOLD,.28+.27*beat)
	for i in range(-9,10):
		var angle := i*.154+.025*sin(.85*t+2.52*i)
		var v := .5+.5*cos(1.53*t-1.72*i)
		var ray := radial(angle-PI/2.)
		var reach := minf(62.,(16.+.62*absf(i))/cos(angle))*(.73+.18*v+.2*beat)
		var w := ray.orthogonal()*(.46 if i%2 else .94)
		var bright := Color(IVORY,.28+.28*beat+.32*v)
		draw_primitive([SUN-w,SUN+w,SUN+ray*reach],[bright,bright,Color(GOLD,0.)],[])
		var q := fposmod(.27*t+i*.381,1.)
		if i%2==0: mote(SUN+ray*reach*q,.77,GOLD,.56*sin(PI*q))
	star(SUN,6.+4.*beat,GOLD,.9)
	for s in [-1.,1.]:
		for k in 36:
			var u := fposmod(k*.618+t*(.095+.018*(k%6)),1.)
			var a := (2.*u-1.)*1.19
			var r: float = [231.,294.,327.][k%3]+sin(45.*k)*8.
			var p := Vector2(801+s*r*cos(a),148+(39.+2.*(k%3))*sin(a)+cos(8.*k)*1.6)
			mote(p,.83,GOLD if k%3!=1 else Color.SKY_BLUE,.7*sin(PI*u))

func _current(i: int) -> void:
	var s := i*2.-1.
	var c: Color = colors[i]
	for j in 68:
		var u := fposmod(j*.618+t*(.09+.016*(j%9))+s*.22,1.)
		var a := u*2.9675
		var tangent := Vector2(s*277.*cos(a),229.4*sin(a)).normalized()
		var p := Vector2(800+s*277*sin(a),435.4-229.4*cos(a))
		p+=tangent.orthogonal()*sin(PI*u)*sin(j*7.72+s)*30.
		var strength := sin(PI*u)*(.55+.44*sin(t*2.09+j*2.61))
		if j%9==0:
			var v := tangent.rotated(.37*sin(t+j))*(3.2+1.2*sin(j))
			match motifs[i]:
				"water": mote(p,2.3,c,strength)
				"metal","earth": shard(p,v,c,strength,.74)
				"thunder": silk([p-2.*v,p+v.orthogonal(),p-v*.4,p+2.*v],c,strength,.73)
				"wind": silk([p-4.*v,p-v+v.orthogonal(),p+v,p+3.*v],c,strength,.54)
				"fire": silk([p-3.*v,p-v+.6*v.orthogonal(),p],c,strength,.97,true)
				_: shard(p,v,c,strength,.41)
		elif j%17==0: star(p,5.,IVORY,strength)
		else: mote(p,.72+.42*cos(j*14.1),c,strength)
	var q := fposmod(t/4.8+i*.5,1.)
	var head := 1.19*q-.053+.024*sin(TAU*q)
	var at := clampf(head,0.,1.)*2.9675
	var point := Vector2(800+s*277*sin(at),435.4-229.4*cos(at))
	var gain := smoothstep(-.04,.11,head)*(1.-smoothstep(.96,1.07,head))
	glow(point,37.,c,.43*gain)
	star(point,6.,c,.94*gain)
	glow(Vector2(752.5+95.*i,661.25),24.,c,.76*bell(head-1.,.076))

func _breath(i: int) -> void:
	var s := i*2.-1.
	var c: Color = colors[i]
	var phase := t*TAU/5.8+.44*s
	for j in 2:
		var line := PackedVector2Array()
		for k in 41:
			var a := PI*(k/40.-.5)
			var x := cos(a)*(65.+2.1*j+3*sin(phase+a*2.+j))
			var y := 3.*sin(phase)-2.*s+20.*sin(a)-s*3.3*cos(a)
			line.append(CENTER+Vector2(s*x,y))
		silk(line,c,.44+.15*sin(phase+j),.66)
		mote(line[floori(fposmod(t*.185+.5*j+.07*s,1.)*40)],1.05,c,.83)
	for k in 30:
		var u := fposmod(.618*k+(.132+.017*(k%5))*t+.29*s,1.)
		var p := CENTER+Vector2(s*(47.+sin(PI*u)*(15.+6.*cos(k))-11.*u+3.*cos(4.*u+k)),32.-70.*u)
		if k>12: p=CENTER+radial(2.46*k+.5*s*u)*(54.+9.*cos(k))
		mote(p,.68+.23*cos(k*3.61),c if k<13 else GOLD,sin(PI*u)*.87)
	for j in 5:
		var a := -PI/2.+s*(j*.59+.04*sin(phase+j))
		star(CENTER+radial(a)*53.25,6.6 if j==0 else 3.9,GOLD,.53+.41*cos(phase+j*2.4))

func _altar() -> void:
	for j in Orbits.ALTAR.size():
		var ring: Vector4 = Orbits.ALTAR[j]
		var count := 3 if j<3 else 5
		for i in count*4:
			var a: float = t*Orbits.SPEED[j]+1.457*j+TAU*i/(count*4.)
			var p := Vector2(ring.x,ring.y)+radial(a)*Vector2(ring.z,ring.w)
			if p.y>810. or Rect2(725,775,151,33).has_point(p): continue
			var c: Color = colors[int(p.x>804)] if j<3 else GOLD
			if i%4==0:
				star(p,5.8+2.7*sin(a),c,.52+.38*cos(1.39*t+i+j))
			else:
				var age := fposmod(.16*t+.336*i+.425*j,1.)
				mote(p-Vector2(0,(8.+6.*cos(i))*age),.97,c,sin(PI*age)*.76)

func _action() -> void:
	for s in [-1.,1.]:
		draw_set_transform(Vector2(801.65-601.5*s,848.15),0,Vector2(s,1))
		for j in 4:
			_trail(paths[j],fposmod((t+.22*s)/6.35+.53*j,1.),.223,1.13 if j<2 else .73)
	draw_set_transform(Vector2.ZERO)
	for i in 2:
		comet(Vector2(717.1875,848.125),16.35,dial+PI*i-.12,1.37,GOLD,.84,.79)
		star(Vector2(801.65,817.8+i*63.),6.8,GOLD,.66+.31*cos(t*1.97+i*PI))

