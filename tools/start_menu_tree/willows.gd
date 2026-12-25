extends "res://tools/start_menu_coast/matte.gd"
## Source-pixel tracing. The first half of the atlas stays with the landscape.
## The second contains only premultiplied leaf colour and fine hanging stems.
const AREA:=Rect2i(1440,0,1344,544)
const RES:=Vector2i(1344,1088)

func build(photo: Image) -> Image:
	assert(photo.get_size()==Vector2i(2787,1568))
	start(photo,AREA,RES)
	_atlas.blit_rect(_photo,Rect2i(Vector2i.ZERO,AREA.size),Vector2i.ZERO)
	# The long golden strands just above the pavilion. Keep the upturned roof clear.
	begin(1,Vector2i(1500,240),Vector2i(100,280))
	line(2.1,[29,25,26,54,27,76,25,102,27,120])
	line(2.9,[35,26,38,49,36,83,37,111,35,129])
	line(1.4,[37,121,38,145,34,158,35,172,32,193])
	line(3.5,[48,25,47,64,48,95,47,125])
	line(1.85,[47,118,46,146,47,169,46,193,47,228,47,270])
	line(1.55,[46,193,43,204,43,214,40,232])
	line(1.4,[38,225,37,235,37,242])
	line(1.3,[37,208,39,207])
	line(1.8,[49,108,54,119,56,142,55,160,56,176,55,184])
	line(2.1,[70,51,68,74,67,102,68,124])
	shape([20,61,32,56,33,70,30,71,25,78,24,65])
	shape([64,71,72,68,71,83,68,87,72,101,66,97,64,90,61,88,57,91])
	shape([42,78,50,69,54,78,55,92,51,100,57,117,54,126,48,120,43,118,41,115])
	shape([33,90,39,92,40,106,36,118,39,131,36,135,28,133,34,122])
	shape([35,146,40,140,37,155,37,162,33,168,31,155])
	shape([20,108,27,103,29,117,25,120])
	_separate_leaves()

	# Fine double loops reaching down to the small pine.
	begin(1,Vector2i(1620,210),Vector2i(64,212))
	line(1.15,[17,19,13,49,11,84,12,105,15,114])
	line(1.9,[24,22,25,51,25,87,26,123,25,167])
	line(1.15,[25,77,31,80,41,83])
	line(1.25,[26,61,31,85,32,112,29,122])
	line(1.15,[24,87,21,104,21,151])
	line(1.4,[46,23,43,49,42,67,40,81])
	_separate_leaves()

	# Slender tendrils over the blue peak; leave the rock profile stationary.
	begin(1,Vector2i(1740,200),Vector2i(78,166))
	line(1.25,[28,17,26,44,24,75,27,99,27,125])
	line(1.95,[35,17,36,44,36,75,37,104,34,127,34,153])
	line(2.,[51,13,51,39,52,64,54,78])
	line(1.05,[52,43,55,76,53,91,52,108])
	_separate_leaves()

	begin(1,Vector2i(1850,220),Vector2i(126,244))
	shape([24,100,32,87,43,77,53,79,55,99,51,112,49,129,44,141,39,126,42,109])
	line(1.75,[47,114,43,143,43,158])
	line(1.8,[49,109,48,146,49,165,48,180,50,221])
	line(1.3,[46,136,51,144,45,164])
	line(1.6,[42,110,37,128])
	shape([72,51,82,50,91,70,91,114,94,138,90,161,87,181,83,159,80,145,83,129,77,133,80,112,85,94])
	line(2.3,[91,67,94,109,94,141,98,186,96,212])
	line(1.45,[87,138,89,174,90,218])
	line(2.3,[104,89,103,108,106,126,108,148,110,163])
	_separate_leaves()

	begin(1,Vector2i(1970,260),Vector2i(120,240))
	line(1.55,[16,48,15,65])
	line(2.65,[23,52,21,61,24,68,22,79])
	line(2.,[56,62,56,82,58,103])
	line(2.7,[65,56,68,80,68,109,69,127,69,144])
	line(1.75,[72,118,75,106,79,93,81,70])
	line(1.6,[73,114,73,152,70,176,69,205,75,217,75,229])
	line(2.1,[83,68,85,90,86,122,85,153])
	line(1.8,[97,65,99,84,99,119])
	_separate_leaves()

	# Farther, shaded vines. The small upper window ends at a limb, not the sky.
	begin(1,Vector2i(2380,0),Vector2i(144,114))
	line(1.7,[21,56,22,71,20,87])
	line(2.45,[28,52,25,78,23,94])
	line(1.6,[60,47,60,65,56,85])
	line(1.3,[67,49,68,89])
	line(1.6,[82,39,84,60,85,85])
	line(2.4,[90,26,88,53,84,75])
	line(3.5,[97,32,98,56,98,92])
	line(1.8,[114,25,113,45,115,78])
	_separate_leaves()

	begin(1,Vector2i(2580,100),Vector2i(168,244))
	line(1.4,[26,70,29,89,28,120])
	line(2.,[35,69,36,101,36,139,38,170])
	line(1.45,[43,71,42,92,41,115])
	shape([74,65,89,66,90,85,87,98,88,107,84,108,84,117,77,118,76,108,75,100,78,94])
	line(1.55,[81,105,81,135,80,179])
	line(1.55,[91,76,92,101,94,135])
	shape([97,62,120,59,117,83,121,94,116,108,116,130,113,136,110,119,106,112,102,136,97,129,101,108,99,92])
	line(2.7,[104,102,99,130,97,155,97,179,97,197])
	shape([93,127,100,127,103,140,100,151,97,146,92,145,94,139])
	line(1.75,[95,147,94,166,97,181,100,181])
	line(1.45,[101,120,100,157,101,212])
	line(2.4,[111,99,111,124,111,144,113,162,113,193,113,213])
	line(1.7,[116,127,116,145,113,148,115,161,113,169])
	line(1.75,[121,51,126,78,126,101,129,127])
	line(1.55,[131,51,130,76,132,91,131,119,131,162])
	line(1.2,[139,32,140,67,138,98,135,131])
	shape([125,95,134,89,141,99,137,115,130,121,124,110,122,107])
	line(1.65,[123,107,125,113,129,124,129,131])
	line(1.65,[136,112,135,127])
	_separate_leaves()

	# Pack only the two strips with moving foliage. Keep an aligned margin
	# around both strips for mip filtering and the full swing of each tip.
	var sheet := Image.create_empty(1024, 704, false, Image.FORMAT_RGBA8)
	for layer in 2:
		var base := Vector2i(0, layer * AREA.size.y) - AREA.position
		var at := Vector2i(0, layer * 352)
		sheet.blit_rect(_atlas, Rect2i(base.x + 1480, base.y + 192, 624, 352), at)
		sheet.blit_rect(_atlas, Rect2i(base.x + 2376, base.y, 400, 352), at + Vector2i(624, 0))
	return sheet

func shape(path: Array) -> void:
	# A leaf and its stem overlap. Combine their filled silhouettes as a union.
	var previous:=_dist.duplicate()
	_dist.fill(-9.)
	super.shape(path)
	for i in _dist.size():
		_dist[i]=maxf(previous[i],_dist[i])

func _separate_leaves() -> void:
	var offset:=box.position-AREA.position
	var source:=_photo.get_region(Rect2i(offset,box.size))
	var sky:=_backdrop(source)
	for y in _height:
		# The last brush mark meets the roof. Keep the roof and its outline fixed.
		if box.position.x==1500 and y>=271: break
		for x in _width:
			var d:=_dist[y*_width+x]
			if d< -2.35: continue
			var src:=_rgb(source.get_pixel(x,y))
			var base:=_rgb(sky.get_pixel(x,y))
			if box.position.x==1500 and y>=254:
				if x<45 or x>47: continue
				# Horizontal interpolation excludes the dark roof just below this tip.
				base=_rgb(source.get_pixel(44,y)).lerp(_rgb(source.get_pixel(49,y)),(x-44)/5.)
			# A strand absorbs blue skylight. In blue-on-blue sections of the
			# ridge, leave the original lithography in the fixed layer.
			var yellow:=src.y-src.z-(base.y-base.z)*.84
			var shade:=base.z-src.z
			var key:=maxf(yellow,.60*shade)
			if box.position.x==1970 and y>=146 and y<206:
				# The golden tip crosses a darker pine, with the contrast inverted.
				if x>77: continue
				key=minf(src.x-src.z,maxf(yellow,src.x-base.x))
			var cut:=smoothstep(-2.35,-.82,d)*smoothstep(.003,.082,key)
			var bg:=src.lerp(base,cut)
			var pigment:=clampf(maxf(shade/maxf(.25,base.z-.05),yellow*1.54),0.,1.)
			var a:=cut*maxf(pigment,smoothstep(-.7,1.85,d)*smoothstep(.064,.25,key))
			var delta:=src-bg
			var bound:=delta.abs()/(Vector3.ONE*.5-delta.sign()*(bg-Vector3.ONE*.5)).max(Vector3.ONE*.21)
			a=maxf(a,clampf(bound[bound.max_axis_index()],0.,1.))
			if a<.002: continue
			var ink:=(src-bg*(1.-a)).clamp(Vector3.ZERO,Vector3.ONE*a)
			var p:=offset+Vector2i(x,y)
			_atlas.set_pixelv(p,Color(bg.x,bg.y,bg.z,1.))
			_atlas.set_pixel(p.x,p.y+AREA.size.y,Color(ink.x,ink.y,ink.z,a))
