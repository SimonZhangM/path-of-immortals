extends "res://scripts/entry/root_particles/brush.gd"
## Cubic contours measured from the pink lotus painted into the composition.
const DURATION := 3.68
const ROSE := Color("ff8bab")
var age := DURATION
var petals: Array[Dictionary] = []

func _init() -> void:
	_petals([-30,-22,-36,-56],[30,-22,36,-56],Vector2(0,-92),.06,26)
	_petals([10,-36,18,-61],[45,-7,73,-36],Vector2(54,-73),.14,23)
	_petals([19,-22,56,-43],[49,9,77,-6],Vector2(91,-35),.23,18)
	_petals([20,-12,54,-12],[32,22,53,10],Vector2(69,10),.31,12)
	_petals([4,-29,23,-45],[35,1,55,-26],Vector2(46,-53),.09,17)
	_petals([-29,-12,-35,-39],[27,-13,34,-39],Vector2(0,-66),0,20)

func _petals(a: Array,b: Array,tip: Vector2,lag: float,radius: float) -> void:
	for side: int in ([1] if tip.x==0 else [-1,1]):
		var edges: Array[PackedVector2Array] = []
		for c: Array in [a,b]:
			var path := PackedVector2Array()
			for j in 33:
				var p := Vector2.ZERO.bezier_interpolate(Vector2(c[0],c[1]),Vector2(c[2],c[3]),tip,j/32.0)
				path.append(p*Vector2(side,1))
			edges.append(path)
		petals.append({"a":edges[0],"b":edges[1],"lag":lag+(.025*side if tip.x else 0.0),"r":radius})

func finish() -> void:
	age=DURATION
	queue_redraw()

func bloom() -> void:
	age=0.0
	queue_redraw()

func advance_bloom(delta: float) -> void:
	if age>=DURATION: return
	age=minf(age+delta,DURATION)
	queue_redraw()

func _trace(path: PackedVector2Array, u: float, light: float, expansion: float) -> void:
	if u<=0 or u>=1.46 or light<.02: return
	var last := mini(32,ceili(u*32))
	var first := maxi(0,floori((u-.46)*32))
	if last<=first: return
	var points := PackedVector2Array()
	for k in range(first,last+1): points.append(path[k]*expansion)
	silk(points,IVORY,light*(1.-smoothstep(1.,1.46,u)),.67,true)

func _draw() -> void:
	var active := age<DURATION
	var idle := 1.0-smoothstep(0.,.64,age) if active else 1.0
	var heart := .5-.5*cos(TAU*(t+.31)/5.6)
	var warm := smoothstep(0.,.34,age)*(1.-smoothstep(.55,2.,age))
	for i in petals.size():
		var p := petals[i]
		var f := .5-.5*cos(TAU*(t-p.lag*2.24)/5.6)
		var u: float = (age-p.lag)/.81
		var pulse := smoothstep(0.,.24,u)*(1.-smoothstep(.73,1.88,u))
		var k := roundi((clampf(u,.12,.87) if pulse>0. else .37+.32*f)*32.)
		var center: Vector2 = p.a[k].lerp(p.b[k],.52)
		var lift := idle*f*f
		glow(center,p.r*1.44,ROSE,lift*.52+pulse*.42)
		glow(center,p.r*.88,IVORY,lift*.3+pulse*.64)
		var q := fposmod(t/5.6-.081*i,1.)
		var shine := lift*pow(sin(q*PI),2)*.68
		_trace(p.a,q,shine,1.)
		star(p.a[-1],3.25,ROSE,shine)
		if pulse>0.0:
			_trace(p.a,u,pulse,1.)
			_trace(p.b,u-.062,pulse,1.)
			star(p.a[-1],9,IVORY,bell(u-1.,.2)*pulse)
		if active and i<7:
			var v: float = (age-.48-p.lag)/1.19
			var scale_out := 1.0+.26*smoothstep(0.,1.,v)
			_trace(p.a,v,.72*warm,scale_out)
			_trace(p.b,v,.66*warm,scale_out)
	glow(Vector2(0,-6),48.,GOLD,.45*heart*idle+.56*warm)
	star(Vector2(0,-4),5.+4.*heart+6.*warm,IVORY,.65*idle*heart+.79*warm)
	if not active: return
	for i in 48:
		var p := petals[i%petals.size()]
		var q: float = (age-.41-p.lag-.51*fposmod(i*.317,1.))/(1.12+1.21*fposmod(i*.528,1.))
		if q<=0 or q>=1: continue
		var rise := q*(2.-q)
		var point: Vector2 = p.a[-1]*Vector2(.71+.29*fposmod(i*.741,1.)+.33*rise,.76+.12*cos(i))
		point+=Vector2(sin(i*3.92+q*4.)*(4.+q*8.),-(18.+39.*fposmod(i*.421,1.))*rise)
		mote(point,(.93+.79*fposmod(i*.29,1.))*(1.-.5*q),IVORY,sin(PI*q)*(.73+.24*cos(i+10*q)))
