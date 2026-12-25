extends "res://scripts/entry/root_particles/brush.gd"
## Coordinates follow the 2172 x 724 artwork at half scale.
const SILVER := Color("b3dcff")
const RED := Color("ff633a")
const COPPER := Color("f79866")
const GEM := Vector2(543, 36)
const CUT := [Vector2(532,51), Vector2(538,42), Vector2(542,41), Vector2(546,34),
	Vector2(549,33), Vector2(553,26), Vector2(557,25), Vector2(569,10)]
const EDGE := [Vector2(194,270),Vector2(199,262),Vector2(204,263),
	Vector2(211,269), Vector2(210,275), Vector2(205,290)]
const RED_ENDS := [Vector2(147,311), Vector2(169,271), Vector2(935,310), Vector2(1002,265)]
const RIM := [Vector2(402,103),Vector2(411,90),Vector2(427,75),Vector2(447,60),
	Vector2(470,48),Vector2(490,42),Vector2(519,37)]

func _draw() -> void:
	var crack := bell(t - 0.36, 0.105)
	glow(GEM, 64.0, RED, crack * 0.82)
	glow(GEM, 36.0, RED, bell(t - 0.44, 0.27) * 0.56)
	silk(PackedVector2Array(CUT), RED, crack, 1.3)
	silk(PackedVector2Array(CUT), IVORY, crack, 0.5)
	for side: float in [-1.0,1.0]:
		draw_set_transform(Vector2(1086,0) if side<0 else Vector2.ZERO, 0.0, Vector2(side,1))
		_ring(side)
		_broken_tip(side)
		draw_set_transform(Vector2.ZERO)
	_embers()

func _ring(side: float) -> void:
	var u := clampf((t - 0.18) / 0.20, 0.0, 1.0)
	var power := bell(t - 0.313,0.103)
	if power > 0.015:
		var path := PackedVector2Array()
		for i in 21:
			var f := clampf(u * 1.4 - (1.0-i/20.0)*0.81, 0.0, 1.0)*5.99
			var j := floori(f)
			path.append(RIM[j].lerp(RIM[j+1],f-j))
		silk(path, SILVER, power * 0.65, 0.91, true)
	for i in 9:
		var h := i * 2.4 + side * 0.42
		var age := (t - 0.32 - 0.09 * absf(sin(h*2.2))) / (0.51 + 0.22 * absf(sin(h)))
		if age <= 0.0 or age >= 1.0: continue
		var p := GEM + Vector2(-6.0, 0.0) + Vector2(-35.0 - 53.0 * cos(h), -8.0 + 27.0 * sin(h)) * (1.0 - pow(1.0-age,1.9))
		p.y += 72.0 * age * age
		var alpha := (1.0 - smoothstep(0.21,1.0,age))
		if i % 3 == 0:
			shard(p,radial(1.8*h+4.0*age)*3.4,COPPER,alpha*0.92,0.32)
		else:
			mote(p,1.45 + 0.42*cos(h),RED,alpha*0.98)

func _broken_tip(side: float) -> void:
	var delay := 0.04 if side < 0.0 else 0.0
	var phase := t - delay
	var hilt_light := bell(phase-0.38,0.16)
	glow(Vector2(238,119),48.0,RED,0.56*hilt_light)
	glow(Vector2(131,58),26.0,RED,0.4*hilt_light)
	var hit := bell(phase - 0.61,0.116)
	var f := smoothstep(0.37,0.63,phase)
	var pos := Vector2(300,226).lerp(Vector2(202,269),f)
	var a := bell(phase-0.535,0.113)
	if a>0.02:
		var stripe := PackedVector2Array()
		for k in 16:
			var delta := (1.0-k/15.0)*minf(f,0.59)
			stripe.append(pos + Vector2(98,-43)*delta)
		silk(stripe,SILVER,a*0.96,1.45,true)
		mote(pos,2.0,SILVER,a)
	silk(PackedVector2Array(EDGE),SILVER,hit,1.4)
	glow(Vector2(205,272),63.0,SILVER,hit*0.65)
	for i in 15:
		var seed_value := 37.41*i+side*2.5
		var age := (phase-0.547-0.15*absf(cos(seed_value)))/(0.65+0.29*absf(sin(5.12*i)))
		if age<=0.0 or age>=1.0: continue
		var start: Vector2 = EDGE[i%EDGE.size()]
		var drift := Vector2(-20.0+49.0*cos(seed_value),-29.0+40.0*sin(seed_value*1.27))
		var p := start + drift*(1.0-pow(1.0-age,1.8)) + Vector2.DOWN*age*age*(125.0+66.0*cos(seed_value*4.5))
		var alpha := (1.0-smoothstep(0.37,1.0,age))
		if i%3==1:
			var axis := radial(3.72*seed_value+age*4.34)*(3.8+2.2*sin(seed_value*5.7))*(1.0-0.46*age)
			shard(p,axis,SILVER,alpha,0.34)
			glow(p,9.0,SILVER,alpha*0.33)
		else:
			mote(p,0.9+0.6*absf(sin(seed_value)),SILVER,alpha*0.92)

func _embers() -> void:
	for k in 30:
		var h := 2.39996*k
		var age := (t-0.38-fmod(0.618*k,1.0)*1.02)/(0.72+0.5*absf(sin(h)))
		if age<=0.0 or age>=1.0: continue
		var p: Vector2 = RED_ENDS[k%RED_ENDS.size()]
		p += Vector2(sin(h)*38.0,-15.0*cos(h))
		p += Vector2((45.0*cos(h*8.7)+14.0)*age+6.2*sin(age*5.0+h),32.0*age+92.0*age*age)
		var power := sin(PI*pow(age,0.68))*(0.74+0.23*cos(age*6.5+h))
		if k%4==0:
			shard(p,radial(h+age*3.0)*2.8,RED,power*0.84,0.5)
		else:
			mote(p,0.82+0.65*absf(cos(h*3.1)),RED,power)
