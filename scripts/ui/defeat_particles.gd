extends "res://scripts/entry/root_particles/brush.gd"
## The art grid is 1086 x 362. All emission sites are measured on the individual paintings.
const BRASS := Color("f5bf82")
const RUST := Color("ff7339")
const SILVER := Color("afcbef")
const PEARL := Color("ffe8a9")
const JADE := Color("7ffddd")
const DUSK := Color("c6b8ff")
const SKY := Color("7ed9ff")
const CENTER := Vector2(543, 178)
var tier: int
var behind: bool

func _draw() -> void:
	if t < 0.10 or t >= 2.86: return
	if behind:
		if tier == 3: _eclipse()
		if tier == 4: _silk_mist()
		if tier == 5: _sky_fall()
		return
	match tier:
		0: _token()
		1: _wings()
		3: _golden_core()
		4: _jade()
		5: _astrolabe()

func _mirror(side: float) -> void:
	draw_set_transform(Vector2(1086, 0) if side < 0 else Vector2.ZERO, 0, Vector2(side, 1))

# A single front goes down the measured line. Its last segment dissolves in place.
func _trace(raw: Array, start: float, duration: float, tint: Color, width: float, power: float) -> void:
	var f := (t - start) / duration
	if f <= 0.0 or f >= 1.32: return
	var alpha := smoothstep(0.0, 0.16, f) * (1.0 - smoothstep(0.93, 1.32, f)) * power
	var line := PackedVector2Array()
	var last := raw.size() - 1
	for i in 28:
		var ix := clampf(f - (1.0 - i / 27.0) * 0.68, 0.0, 1.0) * last
		var k := mini(floori(ix), last - 1)
		var p: Vector2 = raw[k].lerp(raw[k + 1], ix - k)
		if line.is_empty() or line[-1].distance_squared_to(p) > 0.001: line.append(p)
	silk(line, tint, alpha, width, true)
	mote(line[-1], 1.95 * width, tint, alpha)

# Release a short-lived fan under gravity, followed by slower cooling dust.
func _dust(at: Vector2, start: float, c: Color, number: int, radius: float, fall: float, key: float) -> void:
	for i in number:
		var h := i * 2.3999 + key
		var u := (t - start - 0.27 * absf(sin(h * 3.6))) / (0.63 + 0.48 * absf(sin(5.43 * h)))
		if u <= 0.0 or u >= 1.0: continue
		var thrust := Vector2(cos(h), 0.59 * sin(h) - 0.23) * radius
		var p := at + thrust * (1.0 - pow(1.0 - u, 2.4))
		p.y += fall * u * u * (0.85 + 0.24 * sin(h * 10.0))
		var a := (1.0 - smoothstep(0.18, 1.0, u)) * (0.8 + 0.2 * sin(h * 6.13 + u * 7.4))
		if i % 5 == 1:
			shard(p, radial(h + u * 5.9) * (4.1 - u * 2.9), c, a, 0.38)
		else:
			mote(p, 1.14 + 0.68 * sin(h * 10.88), c, a)

func _token() -> void:
	# Mortal — only the impact in the metal and a few motes under each stud.
	var crack := [Vector2(568,43),Vector2(560,55),Vector2(555,60),Vector2(549,72),Vector2(545,83),Vector2(537,95)]
	_trace(crack, 0.20, 0.22, BRASS, 1.02, 0.96)
	glow(Vector2(545,73), 35, BRASS, 0.65 * bell(t - 0.34, 0.14))
	for s: float in [-1.0, 1.0]:
		_mirror(s)
		var a := bell(t - 0.46 + s * 0.02, 0.12)
		var pin := Vector2(146,180)
		glow(pin, 40, BRASS, 0.68 * a)
		comet(pin, 14, PI * (0.12 + 1.05 * smoothstep(0.29,0.66,t)), 1.35, BRASS, a * 0.9, 0.89)
		_trace([Vector2(138,210),Vector2(164,215),Vector2(188,224),Vector2(200,241),Vector2(213,256),Vector2(230,265),Vector2(275,265)],0.39,0.41,BRASS,0.86,0.68)
		_dust(Vector2(148,208), 0.42, BRASS, 9, 28, 95, s * 1.9)
		_dust(Vector2(88,287), 0.69, RUST, 5, 21, 57, s * 2.1)
	draw_set_transform(Vector2.ZERO)

func _wings() -> void:
	var a := bell(t - 0.31, 0.15)
	star(Vector2(544,73), 22.0 * a, BRASS, 0.94 * a, 0.0, 1.5)
	for s: float in [-1.0,1.0]:
		_mirror(s)
		var lag := 0.045 if s < 0 else 0.0
		var hub := Vector2(224,182)
		var flash := bell(t - 0.411 - lag, 0.16)
		glow(hub, 77, RUST, 0.72 * flash)
		star(hub, 24, BRASS, flash, 0.0, 1.32)
		_trace([Vector2(207,149),Vector2(181,127),Vector2(144,123),Vector2(100,119),Vector2(42,101),Vector2(9,82)],0.32+lag,0.46,BRASS,1.35,0.92)
		_trace([Vector2(198,154),Vector2(162,160),Vector2(125,181),Vector2(87,186),Vector2(45,164)],0.41+lag,0.39,RUST,0.99,0.89)
		_trace([Vector2(196,168),Vector2(174,198),Vector2(141,208),Vector2(108,204)],0.49+lag,0.29,BRASS,0.87,0.8)
		_dust(Vector2(70,183),0.6+lag,BRASS,12,43,113,5.1*s)
		_dust(Vector2(130,239),0.69+lag,RUST,10,32,127,2.5*s)
		for i in 3: _feather(i, s, lag)
	draw_set_transform(Vector2.ZERO)

func _feather(i: int, s: float, lag: float) -> void:
	var u := (t - 0.62 - i * 0.14 - lag) / (0.83 + i * 0.15)
	if u <= 0.0 or u >= 1.0: return
	var source: Vector2 = [Vector2(76,184),Vector2(123,205),Vector2(188,258)][i]
	var angle := 0.42 + u * (3.7 + i * 0.88) + s * 0.13
	var p := source + Vector2(-37.0 * u - 15.0 * sin(u*4.3+i), 26.0*u + 129.0*u*u)
	var long := radial(angle) * (10.0 - 1.7 * i)
	var tip := long.orthogonal() * (0.13 + 0.23 * absf(cos(u*7.0+i)))
	var a := smoothstep(0.0,0.08,u) * (1.0-smoothstep(0.54,1.0,u))
	var c := Color("6a4942").lerp(BRASS, 0.54 + 0.39 * sin(8.2*u+i))
	draw_polygon([p-long,p+tip,p+long,p-tip*0.5],[Color(c,a),Color(BRASS,a),Color(SILVER,a),Color(c,a)])
	draw_line(p-long, p+long, Color(IVORY,0.84*a), 1.05,true)
	glow(p,15.0,BRASS,0.4*a)

func _eclipse() -> void:
	# A bright corona collapses toward the dark disc, in two concentric waves.
	for i in 2:
		var u := clampf((t - 0.11 - i*0.19)/1.11,0.0,1.0)
		if u <= 0.0 or u >= 1.0: continue
		var a := sin(PI * pow(u,0.68))
		for side: float in [-1.0,1.0]:
			var line := PackedVector2Array()
			var r := 196.0 - 50.0 * u - 11.0 * i
			for j in 81:
				var theta := (j/80.0 - 0.5) * (2.32 - u * 0.53)
				line.append(CENTER + Vector2(sin(theta),side*cos(theta))*r)
			silk(line,PEARL,a*(0.79-0.29*i),1.5-i*0.6)
			glow(CENTER+Vector2(0,side*r),88,BRASS,0.46*a)
	for i in 52:
		var h := i * 2.39996
		var u := (t-0.16-fmod(0.618*i,1.0)*0.73)/0.94
		if u <= 0.0 or u >= 1.0: continue
		var angle := (i/51.0-0.5)*1.8+u*0.39
		var p := CENTER + Vector2(sin(angle),cos(angle)*(-1.0 if i%2 else 1.0))*(208.0+18.0*cos(3.5*h)-72.0*u*u)
		mote(p,1.48+0.71*sin(h),PEARL,sin(PI*u))

func _golden_core() -> void:
	var a := bell(t-0.49,0.24)
	var curve := PackedVector2Array()
	for j in 49:
		var q := (j/48.0-0.5)*1.41
		curve.append(Vector2(543+97*sin(q),200-97*cos(q)))
	silk(curve,PEARL,a,2.0)
	glow(Vector2(543,104),56.0,PEARL,0.87*a)
	_trace([Vector2(530,146),Vector2(542,139),Vector2(550,132),Vector2(568,120),Vector2(578,111),Vector2(597,98),Vector2(608,89)],0.34,0.38,GOLD,1.03,1.0)
	_trace([Vector2(523,208),Vector2(530,216),Vector2(540,231),Vector2(542,241),Vector2(532,251),Vector2(520,257)],0.48,0.31,PEARL,1.04,1.0)
	for s: float in [-1.0,1.0]:
		_mirror(s)
		var pin := Vector2(186,179)
		var w := bell(t - 0.81 - s*0.035,0.18)
		glow(pin,56,BRASS,0.91*w)
		_trace([Vector2(243,161),Vector2(234,153),Vector2(227,148),Vector2(214,140)],0.63,0.22,SILVER,1.18,1.0)
		_trace([Vector2(164,189),Vector2(164,222),Vector2(164,250),Vector2(164,277)],0.75,0.32,PEARL,1.0,0.96)
		_dust(Vector2(164,277),0.91,PEARL,12,31.0,92.0,s*3.3)
		_dust(Vector2(341,285),0.73,BRASS,11,42,101,s*8.9)
	draw_set_transform(Vector2.ZERO)

func _silk_mist() -> void:
	for side: float in [-1.0,1.0]:
		_mirror(side)
		for layer in 2:
			var u := (t - 0.18 - 0.29*layer)/1.47
			if u<=0.0 or u>=1.0: continue
			var trail := PackedVector2Array()
			for i in 56:
				var f := i/55.0
				var q := u - (1.0-f)*minf(u,0.47)
				var p := Vector2(133.0-140.0*sin(q*4.2)+27.0*layer,153.0+181.0*q+68.0*sin(q*PI)+layer*19.0)
				trail.append(p)
			silk(trail,JADE if layer==0 else DUSK,sin(PI*u)*0.53,1.5, true)
	draw_set_transform(Vector2.ZERO)

func _jade() -> void:
	# Soul pendants lose their light in the order in which the ties break.
	_trace([Vector2(546,29),Vector2(545,61),Vector2(545,85),Vector2(546,98)],0.21,0.29,DUSK,1.38,0.95)
	for s: float in [-1.0,1.0]:
		_mirror(s)
		var lag := 0.077 if s<0 else 0.0
		var jade := Vector2(125,168)
		var w := bell(t-0.53-lag,0.22)
		glow(jade,73.0,JADE,w*0.81)
		_trace([Vector2(119,148),Vector2(122,156),Vector2(125,162),Vector2(128,174),Vector2(139,187)],0.33+lag,0.25,JADE,1.15,1.0)
		comet(jade,23.8,1.9 + 5.4*smoothstep(0.21,0.74,t-lag),2.03,JADE,0.78*w,1.0)
		_trace([Vector2(122,183),Vector2(121,215),Vector2(115,244),Vector2(94,261),Vector2(64,266),Vector2(42,282),Vector2(37,298)],0.46+lag,0.59,DUSK,1.25,0.95)
		_dust(Vector2(120,183),0.46+lag,JADE,12,49,126,1.4*s)
		_dust(Vector2(53,282),0.89+lag,DUSK,13,48,106,1.8*s)
		# Loose pieces of the frayed paper charms catch alternating sides of the light.
		for i in 7:
			var h := i*2.3999 + 0.75*s
			var u := (t - 0.50 - 0.093*i - lag)/(1.10+0.27*absf(cos(h)))
			if u<=0.0 or u>=1.0: continue
			var p := Vector2(147.0+cos(h)*16.0,274.0+sin(5.9*h)*20.0)
			if i%3==1: p=Vector2(36,178)
			p+=Vector2(28.0*sin(u*5.1+h)-38.0*u,102.0*u+32.0*u*u)
			var d := radial(h+u*3.7)*(3.3+cos(3.8*h)*2.0)
			var cross := d.orthogonal()*(0.19+0.48*absf(sin(h+u*7.1)))
			var a := sin(PI*pow(u,0.78))
			var paper:=Color("e1bf87").lerp(IVORY,absf(sin(4.6*u+h)))
			draw_colored_polygon([p+d,p+cross-d*0.51,p-d,p-cross],Color(paper,a))
	draw_set_transform(Vector2.ZERO)
	var center := Vector2(544,273)
	glow(center,58,JADE,bell(t-0.82,0.23)*0.86)
	_trace([center,Vector2(544,293),Vector2(545,310),Vector2(548,332),Vector2(564,348)],0.78,0.43,JADE,1.17,0.97)
	# Keep the central trail clear of the two result buttons.
	for i in 13:
		var u := (t-0.83-0.034*i)/0.79
		if u<=0.0 or u>=1.0: continue
		var p := center + Vector2(0,94*u)+radial(i*2.4+u*3.2)*Vector2(11+u*28,7)
		mote(p,1.5,JADE,sin(PI*u))

func _sky_fall() -> void:
	# Each orbit separates into arcs. Their stars leave the arcs and descend individually.
	for tier_index in 3:
		var u := clampf((t-0.12-tier_index*0.105)/1.71,0.0,1.0)
		if u<=0.0 or u>=1.0: continue
		var r := 178.0+tier_index*19.0-12.0*pow(u,2.0)
		var tint := SKY if tier_index!=1 else DUSK
		var a := sin(PI*pow(u,0.73))
		for s: float in [-1.0,1.0]:
			for j in 4:
				var line := PackedVector2Array()
				var mid := (j-1.5)*0.58 + s*0.18*u - 0.14*tier_index
				for k in 35:
					var q := (k/34.0-0.5)*(0.61-0.47*u)
					var theta := mid+q
					var p := Vector2(1.36*sin(theta),s*cos(theta))*r
					# The lower orbit dies above the review and return buttons.
					p.y += u*u*(20.0 if s>0.0 else 54.0)*(0.7+0.3*cos(1.7*j+2.11*tier_index))
					line.append(CENTER + p)
				silk(line,tint,(0.78-0.16*tier_index)*a,1.19-0.21*tier_index)
				var point := line[12+tier_index*3]
				star(point,6.5+1.2*cos(j*2.0),tint,a,0.23+0.14*j,1.35)
	for j in 81:
		var h := 2.3999*j
		var u := (t-0.41-0.87*fmod(j*0.61803,1.0))/(0.81+0.51*absf(sin(h)))
		if u<=0.0 or u>=1.0: continue
		var sign_y := -1.0 if j%2 else 1.0
		var theta := (j/80.0-0.5)*2.34
		var p := CENTER + Vector2(sin(theta)*1.38,sign_y*cos(theta))*(186+24*sin(h))
		var velocity := Vector2(19.0*cos(h),122.0+64*sin(h*3.0))
		p+=velocity*u*u+Vector2(21.0*u*sin(h),0)
		var a := sin(PI*pow(u,0.71))
		if sign_y>0.0: a*=1.0-smoothstep(368.0,403.0,p.y)
		if a<0.03: continue
		var tint:=SKY if j%3 else DUSK
		if j%4==1:
			draw_line(p-velocity*0.18*u,p,Color(tint,a*0.68),1.08,true)
		mote(p,1.21+0.74*absf(sin(h)),tint,a)

func _astrolabe() -> void:
	var eye:=Vector2(544,36)
	var w:=bell(t-0.41,0.21)
	glow(eye,62,SKY,w*0.64)
	for s: float in [-1.0,1.0]:
		comet(eye,21.0,PI*(s*0.5+smoothstep(0.17,0.71,t)),1.8,SKY,w,1.02)
	_trace([Vector2(550,130),Vector2(557,108),Vector2(575,99),Vector2(592,79),Vector2(608,58)],0.25,0.35,SKY,1.45,1.0)
	_trace([Vector2(592,79),Vector2(624,76),Vector2(641,67),Vector2(655,47)],0.43,0.26,SILVER,1.27,1.0)
	_trace([Vector2(544,220),Vector2(533,231),Vector2(528,249),Vector2(516,265),Vector2(501,280),Vector2(479,302)],0.37,0.40,SKY,1.29,1.0)
	_trace([Vector2(534,232),Vector2(544,243),Vector2(558,258),Vector2(571,284)],0.48,0.33,SILVER,1.22,1.0)
	for s: float in [-1.0,1.0]:
		_mirror(s)
		var u := clampf((t-0.34)/0.91,0.0,1.0)
		var scroll:=Vector2(170,116)
		var a := bell(t-0.74,0.32)
		glow(scroll,56,SKY,0.67*a)
		comet(scroll,22.0,TAU*u*s,2.9,SKY,a,1.04)
		var course := [Vector2(418,71),Vector2(365,48),Vector2(309,70),Vector2(269,77),Vector2(224,56),Vector2(188,43)]
		_trace(course,0.44,0.63,SKY,1.33,0.93)
		_trace([Vector2(216,207),Vector2(177,227),Vector2(136,250),Vector2(99,244),Vector2(96,210),Vector2(51,192),Vector2(29,164)],0.67,0.82,SILVER,1.18,0.84)
		_dust(Vector2(213,212),0.85,SKY,13,49,111,2.3*s)
		_dust(Vector2(153,148),0.70,PEARL,8,27,99,1.7*s)
	draw_set_transform(Vector2.ZERO)
