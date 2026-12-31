extends Node2D
## Successful breakthrough only. The outgoing illustration holds the first pose;
## this clock never advances settlement, blocks confirmation or changes playback.
const Geometry := preload("success_geometry.gd")
const Settings := preload("res://scripts/settings/game_settings.gd")
const GOLD := Color("ffac26")
const BLUE := Color("1889ff")
const LOTUS := Vector2(679,644)
const STILL := 3.5

var elapsed := 0.
var held := false
var enabled := true
var geometry := Geometry.new()
var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/breakthrough_success_motion.json"))
var gleam: Texture2D = load("res://assets/breakthrough/gleam.png")
var mist: Texture2D = load("res://assets/breakthrough/aura.webp")
var title: TextureRect
var lights: Array[ShaderMaterial] = []
var under := Node2D.new()
var pollen := Node2D.new()
var front := Node2D.new()
var sparks := Node2D.new()
var glow_map: Texture2D
var tracks_layer := Node2D.new()
var randomness := PackedFloat64Array()

func attach(background: Control, heading: TextureRect, seat_path: String, wait_for_picture: bool, settled: bool) -> void:
	name = "BreakthroughBloom"
	scale = Vector2.ONE*(background.size.x/1920.)
	held = wait_for_picture
	elapsed = STILL if settled else 0.
	title = heading
	var paint := ShaderMaterial.new()
	paint.shader = preload("success_title.gdshader")
	title.material = paint
	lights.append(paint)
	for i in 5200:
		var v := sin(i*114.41+5.)*5149.4213
		randomness.append(v-floorf(v))
	var gradient := GradientTexture2D.new()
	gradient.width = 144
	gradient.height = 144
	gradient.fill = GradientTexture2D.FILL_RADIAL
	gradient.fill_from = Vector2(.5,.5)
	gradient.fill_to = Vector2(1.,.5)
	gradient.gradient = Gradient.new()
	gradient.gradient.offsets = [0.,.1,.26,.45,.65,.85,1.]
	gradient.gradient.colors = [Color.WHITE,Color(1,1,1,.88),Color(1,1,1,.57),Color(1,1,1,.28),Color(1,1,1,.086),Color(1,1,1,.012),Color(1,1,1,0)]
	glow_map = gradient
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for layer in [under,pollen,front,sparks]:
		layer.material = add
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(tracks_layer)
	lights.append(geometry.streams(tracks_layer,data.tracks,gleam))
	lights.append(geometry.rings(tracks_layer))
	add_child(under)
	under.draw.connect(_halos)
	lights.append(geometry.lotus(self))
	add_child(pollen)
	pollen.draw.connect(_petals)
	_seat(load(seat_path))
	add_child(front)
	front.draw.connect(_hands)
	title.add_child(sparks)
	sparks.scale = scale
	sparks.position = -title.position
	sparks.draw.connect(_calligraphy)
	background.add_child(self)
	visibility_changed.connect(_sync_clock)
	Settings.watch_effect(self,"ui_particles",set_effects)
	seek(elapsed)

func _seat(atlas: Texture2D) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("success_seat.gdshader")
	lights.append(paint)
	var origin := Vector2(411,881-.935*536)
	for stone in [true,false]:
		var part := Sprite2D.new()
		part.name = "Stone" if stone else "Meditator"
		part.centered = false
		part.texture = atlas
		part.region_enabled = true
		part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		part.region_rect = Rect2(0,656,800,224) if stone else Rect2(0,0,800,648)
		part.scale = Vector2.ONE*.67*(1. if stone else .9)
		part.position = origin+.67*(Vector2(0,576) if stone else Vector2(40,62))
		part.material = paint
		add_child(part)

func _sync_clock() -> void:
	set_process(enabled and not held and is_visible_in_tree())

func start() -> void:
	held = false
	_sync_clock()

func set_effects(active: bool) -> void:
	enabled = active
	for layer in [tracks_layer,under,pollen,front,sparks]: layer.visible = active
	if not enabled: seek(STILL)
	_sync_clock()

func _process(delta: float) -> void:
	seek(elapsed+delta)

func seek(seconds: float) -> void:
	elapsed = seconds
	for paint in lights: paint.set_shader_parameter("seconds",elapsed)
	queue_redraw()
	for layer in [under,pollen,front,sparks]: layer.queue_redraw()

func release() -> void:
	hide()
	title.material = null
	sparks.hide()
	sparks.queue_free()
	queue_free()

func _fog(layer: Node2D, x: float, y: float, w: float, h: float, color: Color, power: float) -> void:
	if power>.002:
		layer.draw_texture_rect(glow_map,Rect2(x-w,y-h,2*w,2*h),false,Color(color,minf(power,1.)))

func _star(layer: Node2D, p: Vector2, r: float, a: float, blue:=false) -> void:
	if a<.01 or r<.25: return
	var extent := Vector2.ONE*r*2.5
	layer.draw_texture_rect_region(gleam,Rect2(p-extent,extent*2.),Rect2(200 if blue else 0,206,200,200),Color(1,1,1,minf(a,1.)*.83))

func _dust(layer: Node2D, p: Vector2, r: float, a: float, blue:=false) -> void:
	if a<.025: return
	var extent := Vector2.ONE*r*4.5
	layer.draw_texture_rect_region(gleam,Rect2(p-extent,extent*2.),Rect2(515 if blue else 405,252,108,108),Color(1,1,1,minf(a,1.)))

func _pulse(x: float, width: float) -> float:
	return exp(-x*x/(width*width))

func _draw() -> void:
	var t := elapsed
	var rise := smoothstep(.24,1.92,t)
	var power := rise*(1.+.32*_pulse(t-2.53,.38))
	_fog(self,679,612,538,538,Color("14112b"),.81)
	_fog(self,679,896,785,184,Color("041230"),.96)
	_fog(self,679,880,605,160,Color("030c28"),.96)
	_fog(self,679,869,300,30,Color("060d19"),.9)
	_fog(self,679,588,384,384,Color("663212"),.59*rise)
	_fog(self,679,584,400,400,Color("fc8b16"),power*.63)
	_fog(self,679,650,279,279,GOLD,power*.58)
	if enabled: draw_texture_rect(mist,Rect2(0,240,1280,820),false,Color(1,1,1,minf(1.,power*.95)))

func _wave(y: float, width: float, height: float, w: float, a: float, hue: Color) -> void:
	if a<.005: return
	var points := PackedVector2Array()
	for i in 241:
		points.append(Vector2(679,y)+Vector2(width,height)*Vector2.from_angle(TAU*i/240.))
	under.draw_polyline(points,Color(hue,a*.16),w*6.,true)
	under.draw_polyline(points,Color(hue,a*.58),w*2.,true)
	under.draw_polyline(points,Color(Color.WHITE,a),w*.8,true)

func _halos() -> void:
	var t := elapsed
	var peak := _pulse(t-2.53,.38)
	var power := smoothstep(.24,1.92,t)*(1.+.32*peak)
	var floor_light := .025+.975*smoothstep(.11,1.63,t)
	var lit := floor_light*(1.+.19*peak)
	_fog(under,679,873,629,172,Color("1449db"),.45*floor_light)
	_fog(under,679,801,466,66,GOLD,.24*lit)
	_fog(under,679,605,215,131,Color("fa7912"),.37*smoothstep(.21,1.37,t))
	_fog(under,679,520,18,226,Color("ffe579"),.55*power)
	under.draw_line(Vector2(679,358),Vector2(679,788),Color(GOLD,.85*power),3.,true)
	under.draw_line(Vector2(679,358),Vector2(679,788),Color(Color.WHITE,.91*power),1.5,true)
	for j in 3:
		var u := fposmod(t*.17+j/3.,1.)
		_wave(860,328+248*u,57+76*u,1.6,pow(sin(PI*u),2.)*.43*floor_light,BLUE)
	for j in 2:
		var u := (t-1.58-.225*j)/1.56
		if u<=0. or u>=1.: continue
		var r := 269.+303.*(1.-pow(1.-u,1.6))
		_wave(866,r,41.+(r-269.)*.275,2.95,pow(sin(PI*u),1.8)*.9,BLUE if j else GOLD)
	if t>1.96 and t<3.42:
		var q := (t-1.96)/1.46
		_wave(586,124+234*smoothstep(0.,1.,q),118+198*smoothstep(0.,1.,q),2.8,.79*pow(sin(q*PI),2.),GOLD)
	_stream_dust(t,power)
	_ring_dust(t,lit,peak)
	for s: Vector3 in [Vector3(679,361,36),Vector3(440,584,30),Vector3(918,584,30),Vector3(679,433,24),Vector3(503,431,16),Vector3(855,431,16)]:
		var cap := power*(.9+.1*cos(2.4*t))
		_star(under,Vector2(s.x,s.y),s.z*(.94+.08*sin(t*2.7+s.y+s.x)+.23*peak),cap)
		_fog(under,s.x,s.y,s.z*3.9,s.z*.21,GOLD,cap*.25)
	for side in [-1,1]:
		var p := Vector2(679+side*(452+8*sin(t*1.82)),887+side*10*cos(t*1.65))
		_star(under,p,25+6*sin(t*3+side),lit)
		_fog(under,p.x,p.y,73,12,GOLD,.46*lit)
	_star(under,Vector2(679,989),34+16*peak,lit)
	_star(under,Vector2(679,913),22+9*peak,floor_light,true)
	_fog(under,679,989,171,7,GOLD,.47*lit)
	_fog(under,679,913,94,5,Color("84ecff"),.47*lit)
	for k in 413:
		var theta := TAU*randomness[k+500]+t*(.07+.06*randomness[k])
		var r := 300.+240.*randomness[k+231]
		var u := fposmod(t*.18+randomness[k+40],1.)
		var p := Vector2(679+r*cos(theta),867+sin(theta)*(55+.28*(r-300))-u*u*31)
		var a := sin(PI*u)*floor_light*(.43+.51*randomness[k+6])
		if k%31==0: _star(under,p,6+randomness[k+55]*9,a,r<371)
		else: _dust(under,p,.52+1.03*randomness[k],a,k%3==0)

func _stream_dust(t: float, power: float) -> void:
	if power<.01: return
	for index in geometry.tracks.size():
		var id := index+1
		var track := geometry.tracks[index]
		var last := track.size()-1
		var start_at := .1+.06*(id%3)
		var reach := smoothstep(start_at,start_at+(1.85 if id>5 else 1.45),t)
		var strength: float = data.tracks[index][0]*power
		var theta: float = data.tracks[index][1]*TAU+.89*t
		for j in (105 if id<=5 else 33):
			var k := id*171+j
			var u := fposmod(randomness[k]+t*(.084+.125*randomness[k*2]),1.)
			if u>=reach: continue
			var a := strength*(.22+.78*pow(.5+.5*cos(theta*3.2+k),2))*smoothstep(0.,.09,u)*smoothstep(0.,.12,reach-u)
			var drift := (randomness[44+k]-.5)*(.43+.57*sin(PI*u))*(92 if j%4==0 else 32)
			var i := mini(last-1,floori(u*last))
			var p := track[i].lerp(track[i+1],u*last-i)
			p -= (track[i+1]-track[i]).normalized().orthogonal()*(drift+4*sin(1.5*t+k))
			if j%24==0: _star(under,p,7+8*randomness[k],a)
			else: _dust(under,p,.51+1.04*randomness[9*k%randomness.size()],a)

func _ring_dust(t: float, lit: float, peak: float) -> void:
	var h := smoothstep(.14,1.52,t)
	for id in Geometry.BANDS.size():
		var b: Array = Geometry.BANDS[id]
		if not b[6]: continue
		var power: float = b[4]*(lit if id>=7 else h*(1.+.26*peak))
		var r := Vector2(b[0],b[1])*(1. if id>=7 else .86+.14*h)
		var origin := Vector2(679,b[2])
		var angle: float = b[5]*t+b[7]
		var blue := id in [8,12,13,14]
		for i in int(b[6]):
			var p := origin+r*Vector2.from_angle(angle+i*TAU/b[6])
			var a := power*(.54+.46*pow(sin(i*2.53+t*2.14+b[7]),2.))
			if id>=7: a *= 1.-.46*smoothstep(0.,.9,(origin.y-p.y)/r.y)
			_star(under,p,b[3]*(4.09+3.2*randomness[i+id*7]),a*.93,blue)
			_fog(under,p.x,p.y,31*b[3],9*b[3],BLUE if blue else GOLD,.18*a)
		for j in 43:
			var u := angle*.84+randomness[j*5+id]*TAU
			var p := origin+r*Vector2.from_angle(u)*(1.+(randomness[j*11]-.5)*(48 if id in [13,14] else 25)/r.x)
			_dust(under,p,1.57 if j%6==0 else .89,(.45+.38*sin(j+t*2))*power,blue)

func _petals() -> void:
	var t := elapsed
	var reveal := smoothstep(.21,1.37,t)
	if reveal<=0.: return
	var f := minf(32.,t*10.)
	var i := mini(31,floori(f))
	var j := 2+i*2
	var peak := _pulse(t-2.45,.35)
	var opening := smoothstep(.18,2.68,t)
	for id: int in data.tips.size():
		var row: Array = data.tips[id]
		var k := id+1
		var p := LOTUS+.1*Vector2(row[j],row[j+1]).lerp(Vector2(row[j+2],row[j+3]),f-i)
		var spread := smoothstep(row[0]+.32,row[0]+.32+row[1],t)
		_fog(pollen,p.x,p.y,45,45,Color("fa7912"),(.14+.14*peak)*spread*reveal)
		_fog(pollen,p.x,p.y,15,15,GOLD,.38*spread*reveal)
		if spread<.38: continue
		var glow := _pulse(spread-.94,.19)*_pulse(t-row[0]-row[1]-.15,.41)
		_star(pollen,p,2.3+6.66*glow,(.2+.11*sin(t*2.5+k)+.72*glow)*spread)
		for n in 7:
			var u := fposmod(t*(.21+.17*randomness[n+k])+randomness[k*22+n],1.)
			var d := Vector2((p.x-679)*.17+sin(k*56+n*72+t)*10,-22-36*randomness[7*n+k])*u
			_dust(pollen,p+d,.27+.56*randomness[k*12+n],sin(PI*u)*spread*smoothstep(1.,3.,t)*(.4+.48*randomness[k+n]))
	_fog(pollen,679,644,100,60,Color("ffe579"),(.22+.4*peak+.052*sin(t*2.24))*reveal)
	for n in 90:
		var u := fposmod(t*(.114+randomness[n]*.13)+randomness[31+n],1.)
		var angle := TAU*randomness[n*2+1]
		var r := 72.+156.*randomness[n*5]
		var p := Vector2(679+sin(angle)*r*(.43+.57*opening)+sin(u*5+n)*5.6,622-u*185+cos(angle)*47)
		var a := sin(PI*u)*(.24+.63*randomness[n+7])*reveal
		if n%14==0: _star(pollen,p,2.56,a)
		else: _dust(pollen,p,.33+.56*randomness[n*3],a)

func _hands() -> void:
	var light := smoothstep(.34,2.22,elapsed)
	_fog(front,679,844,343,26,GOLD,.16*light)
	_fog(front,679,892,352,48,BLUE,.34*light)
	_fog(front,679,890,254,18,Color("84ecff"),.18*light)
	_star(front,Vector2(679,807),15,.8*light)
	_star(front,Vector2(679,859),13,.76*light)
	for k in 2:
		var mid := 543 if k==0 else 816
		_fog(front,mid,715,66,66,Color("fa7912"),.33*light)
		for j in 12:
			var u := fposmod(elapsed*.36+randomness[j+38*k],1.)
			_dust(front,Vector2(mid+sin(3*u+j*5)*24,715-u*72),1.38,sin(PI*u)*light*.72)

func _calligraphy() -> void:
	var t := elapsed
	if t<.42: return
	var edge := (t-.73)*930./1.94-52.
	if t<3.35:
		var grains: Array = data.grains
		for n in range(0,grains.size(),3):
			var k := int(grains[n+2])
			var d: float = (edge-grains[n]+181+64*(randomness[k]-.5))/300
			if d<=0. or d>=1.: continue
			var w := pow(1.-smoothstep(0.,.75,d),2.)
			var p := Vector2(grains[n],grains[n+1])*.75+Vector2(382.5,123.75)
			p += Vector2(36*cos(k*2.6),34+65*randomness[k*4%randomness.size()])*w
			var a := sin(PI*d)*.94*smoothstep(.48,.93,t)
			if k%22==0: _star(sparks,p,6+8*randomness[k+300],a)
			else: _dust(sparks,p,.6+1.32*randomness[k+56],a)
	for s: Vector3 in [Vector3(462,182,0),Vector3(537,254,.18),Vector3(680,256,.41),Vector3(781,199,.55),Vector3(814,252,.69),Vector3(932,203,.91),Vector3(512,303,.1)]:
		var after := edge-(s.x-383)/.75
		var a := smoothstep(-45.,83.,after)*(.18+.32*pow(maxf(0.,sin(t*1.69+19*s.z)),4.)+.81*_pulse(after-66,121))
		_star(sparks,Vector2(s.x,s.y),11+10*a,a)
	_fog(sparks,679,247,371,125,GOLD,.22*_pulse(t-2.55,.31))
