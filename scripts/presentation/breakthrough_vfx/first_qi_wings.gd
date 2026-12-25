extends "res://scripts/map/map_character_butterfly.gd"
## The same four wings as the character page. Fold about the thorax and
## project from above. Particles emerge from the projected veins on release.
const AZURE := Color("55baff")
const ICE := Color("d6fdff")
var form := 0.
var release := 0.
var wing_time := 0.

func pose(seconds: float) -> void:
	wing_time = seconds
	visible = seconds>1.44 and seconds<6.41
	if visible: queue_redraw()

func _draw() -> void:
	var s := wing_time
	form = smoothstep(2.63,3.34,s)
	release = smoothstep(4.36,5.21,s)
	var rise := smoothstep(3.12,5.06,s)
	_center = Vector2(729.,215.)+Vector2(-8.*rise+4.*sin(rise*4.),-42.*rise)
	_size = 1.02+.47*form+.15*rise
	var yaw := -1.19-.58*rise+.08*sin(4.*s)
	var tilt := .113*cos(3.*s)
	# Two beats with a short interval of gliding between them.
	var beat := .16+1.08*bell(s-3.46,.143)+.95*bell(s-4.09,.15)+.65*bell(s-2.7,.25)
	_opacity = form*(1.-release)
	_forward = Vector2(cos(yaw),.82*sin(yaw))*_size
	glow(_center,63.,AZURE,.45*_opacity)
	glow(_center,29.,JADE,.43*_opacity)
	for sign1: float in [-1.,1.]:
		var a := beat+sign1*tilt
		_lateral = (Vector2(-sin(yaw),.82*cos(yaw))*sign1*cos(a)+Vector2(0.,-.57*sin(a)))*_size
		_filaments(HIND,false,sign1)
		_filaments(FORE,true,sign1)
	if _opacity<.01: return
	var head := _center+_forward*5.
	draw_line(_center-_forward*6.,head,Color(AZURE,_opacity),3.8,true)
	draw_line(_center-_forward*5.6,head,Color(ICE,_opacity),1.7,true)
	mote(head,1.64,ICE,_opacity)
	for j in [-1.,1.]:
		var end := head+_forward*5.+_forward.orthogonal()*float(j)*3.5
		draw_line(head,end,Color(ICE,_opacity),.81,true)
		mote(end,1.,JADE,_opacity)
	glow(_center,18.,ICE,.6*_opacity)

func _filaments(shape: Array,upper: bool,sign1: float) -> void:
	var root := _center-_forward*(.84 if upper else 2.1)
	var prev := root
	var core := Color("2993d1",.71*_opacity)
	var rim := Color("91efff",.84*_opacity)
	var white := Color(ICE,.96*_opacity)
	for i in shape.size():
		var q: Vector2 = shape[i]
		var p := root+_lateral*q.x-_forward*q.y
		if _opacity>.002:
			draw_primitive([root,prev,p],[core,rim,rim],[])
			draw_line(prev,p,white,1.24,true)
			if i%2==0:
				draw_line(root.lerp(p,.14),p,Color(ICE,.63*_opacity),.66,true)
				glow(p,7.1,JADE,.4*_opacity)
			if i>2 and i<10:
				draw_circle(root.lerp(p,.86),1.14,white,true,-1.,true)
				draw_circle(root.lerp(p,.69),1.53,Color("4d8ed2",.78*_opacity),true,-1.,true)
			if i==4:
				star(p,5.,ICE,_opacity,.09)
		prev=p
		# Points gather along the outline and dissolve outwards independently.
		var k := float(i)+(19. if upper else 0.)+sign1*31.
		var angle := k*2.4
		var u := clampf((wing_time-1.48-.35*(1.+cos(k*4.7)))/1.44,0.,1.)
		var v := clampf((wing_time-4.14-.36*(1.+sin(k*2.91)))/1.53,0.,1.)
		var pos := p+radial(angle+u*1.42)*Vector2(63.,48.)*pow(1.-u,1.4)
		pos+=radial(angle+v*.89)*(28.+20.*cos(k))*v-Vector2(18.*v,46.*v*v)
		var hot := maxf(sin(PI*u),sin(PI*v))
		mote(pos,1.+.52*cos(k*1.7),JADE,hot*.93)
		if i==5 or i==8: star(pos,7.,ICE,hot,.3*k)
