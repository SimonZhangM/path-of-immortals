extends RefCounted
## A small local motion guide for the painted red wishes. Each profile is
## written as [height in the artwork, left hem, right hem], starting at the knot.
const PROFILES := [
	[[136,50,63],[191,44,70],[202,44,61],[226,43,61]],
	[[143,163,189],[200,155,192],[262,144,196],[272,174,196],[330,170,197]],
	[[292,62,75],[345,56,78],[390,52,76]],
	[[416,124,140],[493,117,145],[504,115,135],[545,111,137],[553,121,138],[572,121,138]],
	[[384,263,284],[449,256,289],[495,249,284],[505,266,284],[541,264,286]],
	[[341,310,322],[391,309,325]],
	[[348,370,380],[381,376,387]],
	[[380,404,418],[440,401,427],[449,401,416],[490,400,419]],
	[[285,562,573],[345,559,575]],
	[[252,681,694],[331,677,695]],
	[[444,489,502],[498,488,504]],
	[[523,499,516],[580,493,515],[612,489,510],[639,485,511],[646,493,511],[667,493,512]],
	[[466,592,606],[520,589,614],[530,587,604],[570,581,605],[580,591,606],[603,590,606]],
	[[480,641,651],[521,640,653]],
	[[650,569,577],[697,565,581],[731,567,582]],
	[[602,106,117],[665,104,121]],
	[[591,141,153],[641,135,159],[676,134,162],[685,132,146]],
	[[647,70,81],[698,68,81],[721,66,83]],
	[[442,60,68],[497,56,72]],
	[[560,517,529],[618,514,531]],
	[[554,610,620],[611,609,623]],
	[[564,678,686],[613,675,688]],
	[[459,461,470],[478,460,473]],
]

static func guide() -> ImageTexture:
	var image := Image.create(716,1075,false,Image.FORMAT_RGBA8)
	for i in PROFILES.size():
		var rows: Array = PROFILES[i]
		var length: float = rows[-1][0] - rows[0][0]
		var scale := clampf(length/139.,.31,1.0)
		for k in range(1, rows.size()):
			var a: Array = rows[k-1]
			var b: Array = rows[k]
			var extra := 12 if k==rows.size()-1 else 0
			for y in range(a[0],b[0]+extra):
				var s := smoothstep(a[0],b[0],y)
				var lo := lerpf(a[1],b[1],s)
				var hi := lerpf(a[2],b[2],s)
				var u := clampf((y-rows[0][0])/length,0.,1.)
				var pad := 3.+scale*12.*u
				var hem := 1.-smoothstep(3.,11.,y-rows[-1][0])
				for x in range(maxi(0,floori(lo-pad-12)),mini(716,ceili(hi+pad+12))):
					var gap := maxf(lo-x,x-hi)
					# The high half of R is a tight silhouette, including the pale
					# stitches. The low half is clearance for a swinging tip.
					var fabric := (1.-smoothstep(1.,5.,gap))*(1.-smoothstep(1.,4.,y-rows[-1][0]))
					var weight := .5*((1.-smoothstep(pad,pad+7.,gap))*hem+fabric)
					if weight <= image.get_pixel(x,y).r: continue
					var side := clampf(inverse_lerp(lo,hi,x),0.,1.)
					image.set_pixel(x,y,Color(weight,u*scale,side,i/255.))
	return ImageTexture.create_from_image(image)
