extends RefCounted
## Subtrees in the 2784 x 1566 painting. Each is registered in two atlases:
## the local bend of stems and leaf stalks, and the fixed sky/lake behind them.
const SIZE := Vector2i(1648, 752)
const PATCHES := [
	[Rect2i(0,0,864,368), Vector2i(0,0)],
	[Rect2i(2336,928,448,384), Vector2i(864,0)],
	[Rect2i(1536,1136,736,352), Vector2i(0,384)],
	[Rect2i(0,1056,384,256), Vector2i(736,384)],
	[Rect2i(1120,1264,496,240), Vector2i(1120,384)]
]
var _atlas: Image
var _plate: Image
var _clip: Rect2i
var _origin: Vector2i
var limbs := 0
var tips := 0

func build(photo:Texture2D) -> Array[Image]:
	assert(photo.get_size()==Vector2(2784,1566))
	var source := photo.get_image()
	_atlas = Image.create_empty(SIZE.x/2, SIZE.y/2, false, Image.FORMAT_RGBA8)
	_atlas.fill(Color8(128,128,128,128))
	_plate = Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	_plate.fill(Color(0,0,0,0))
	limbs=0
	tips=0
	for i in PATCHES.size():
		_clip=PATCHES[i][0]
		_origin=PATCHES[i][1]-_clip.position
		match i:
			0: _overhead()
			1: _peach()
			2: _sunlit()
			3: _west()
			4: _saplings()
		_separate(source,i)
	# Godot generates mipmaps for the backdrop during import.
	return [_atlas, _plate]

# Each spar is fixed at a fork. At the free end it keeps turning as a unit,
# with a broad shoulder outside the silhouette. No oscillation at the joint.
func _spar(x:int,y:int,tx:int,ty:int,r:float,dx:float,dy:float,leaf:=false) -> void:
	var joint:=Vector2(x,y)
	var axis:=Vector2(tx,ty)-joint
	var n:=axis.normalized()
	var reach:=axis.length()
	var a:=(joint.min(joint+axis)-Vector2.ONE*(r+2.)).floor()
	var b:=(joint.max(joint+axis)+Vector2.ONE*(r+2.)).ceil()
	var patch:=Rect2i(Vector2i(a),Vector2i(b-a)).intersection(_clip)
	var dv:=Vector2(dx,dy)
	for v in range(patch.position.y/2,(patch.end.y+1)/2):
		for u in range(patch.position.x/2,(patch.end.x+1)/2):
			var at:=Vector2i(u,v)*2+Vector2i.ONE
			var p:=Vector2(at)-joint
			var along:=p.dot(n)/reach
			if along<=0.: continue
			var lateral:=p-axis*minf(1.,along)
			var cover:=1.-smoothstep(.47*r,r,lateral.length())
			if cover<=0.: continue
			var w:=minf(1.16,along)*smoothstep(0.,.59,along)*cover
			var turn:=n.cross(dv)*p.cross(n)/reach
			var bend:=dv*w + n*turn*cover*smoothstep(0.,.65,along)
			var idx:=Vector2i(u,v)+_origin/2
			var c:=_atlas.get_pixelv(idx)
			var j:=2 if leaf else 0
			var limit:=81. if leaf else 31.
			var prev:=Vector2(c[j]*255.-128.,c[j+1]*255.-128.)/limit
			# Overlapping footprints belong to the stronger limb. Blend at forks.
			if prev.length()>.012:
				var ratio:=bend.length()/maxf(.001,prev.length())
				bend=prev.lerp(bend,smoothstep(.56,1.45,ratio))
			c[j]=clampf((roundf(bend.x*limit)+128.)/255.,0.,1.)
			c[j+1]=clampf((roundf(bend.y*limit)+128.)/255.,0.,1.)
			_atlas.set_pixelv(idx,c)
	if leaf: tips+=1
	else: limbs+=1

# For leaves, apply a small rotation at the petiole instead of translating
# an entire crown. Anchor, terminal, effective width, maximum tip excursion.
func _sprigs(items:Array) -> void:
	for a:Array in items:
		var v:=Vector2(a[2]-a[0],a[3]-a[1]).normalized()
		var d:=Vector2(-v.y,v.x)*float(a[5])
		_spar(a[0],a[1],a[2],a[3],a[4],d.x,d.y,true)

func _overhead() -> void:
	# Lower two offshoots under the large stationary fork.
	_spar(34,290,119,325,39,.9,1.86)
	_spar(67,299,46,350,24,1.73,.39)
	_spar(155,210,282,262,43,1.02,1.95)
	_spar(179,229,152,274,27,1.45,.65)
	_spar(204,238,237,291,25,1.57,-.55)
	_spar(61,109,133,112,33,.51,1.23)
	_spar(50,53,101,70,28,.67,1.1)
	# Leaves at the top of the limb are sheltered by the neighbouring crown.
	_spar(312,71,350,10,57,1.02,.44)
	_spar(433,96,466,37,53,.84,.32)
	_spar(486,73,550,19,52,.79,.56)
	_spar(473,122,505,184,32,1.28,-.38)
	_spar(527,115,552,83,39,.53,.56)
	# The longest two tips face into the wind, at different heights.
	_spar(607,80,834,85,66,.64,2.86)
	_spar(603,63,653,9,40,1.21,1.08)
	_spar(596,150,751,198,54,1.24,2.31)
	_spar(597,184,565,227,28,1.59,.64)
	_spar(636,185,676,226,29,1.46,.68)
	_sprigs([
		[61,320,48,350,14,.96],[89,312,121,329,18,.77],[78,306,86,271,22,-.65],
		[169,239,155,272,17,.9],[197,231,222,208,16,.77],[221,259,239,292,19,.81],
		[233,245,251,220,21,.85],[251,244,282,261,19,.87],[172,246,193,260,13,-.56],
		[109,120,137,112,17,.6],[74,56,99,77,16,.65],[86,15,107,35,13,.65],
		[336,19,319,49,18,-.56],[347,17,364,44,21,.67],[408,0,412,28,16,.48],
		[454,49,477,75,23,.71],[458,45,441,69,17,.77],[505,36,531,12,19,.68],
		[539,28,563,50,20,.79],[559,89,544,119,22,.63],[554,90,583,95,15,-.59],
		[520,152,501,185,20,.86],[621,106,650,94,20,.52],[642,100,691,112,25,.8],
		[622,39,610,9,18,-.73],[649,37,674,10,20,.91],[677,68,702,30,23,.76],
		[710,69,737,101,18,.82],[747,71,752,34,26,.96],[760,74,784,95,18,.79],
		[796,76,808,54,16,-.76],[813,74,841,98,18,1.08],[770,78,784,102,14,.83],
		[585,200,563,227,17,.91],[577,205,554,213,13,-.56],[598,191,609,206,13,.69],
		[681,196,673,226,17,.91],[663,154,690,138,17,.69],[694,162,713,142,18,.7],
		[718,182,749,166,19,.83],[735,190,752,218,17,1.03],[701,189,704,212,14,-.72]
	])

func _peach() -> void:
	# Hold the dark trunk, the cliff and the roof above it. The terminal
	# flower clusters bend off the wood, rather than taking the wood with them.
	_spar(2652,1195,2376,1160,42,-.63,2.72)
	_spar(2519,1184,2418,1221,25,-.39,2.39)
	_spar(2511,1168,2496,1121,22,1.97,.82)
	_spar(2570,1182,2554,1135,38,1.48,.69)
	_spar(2618,1197,2610,1143,30,1.24,.54)
	_spar(2702,1141,2660,1094,29,1.49,-.74)
	_spar(2754,1116,2740,1058,30,1.03,-.39)
	_spar(2699,1211,2622,1244,32,.42,1.12)
	_spar(2662,1071,2538,1086,27,.38,1.71)
	_spar(2636,1097,2620,1010,43,1.46,-.38)
	_sprigs([
		[2411,1171,2380,1160,18,-.96],[2411,1174,2434,1183,15,.72],
		[2447,1174,2446,1146,19,.72],[2463,1204,2428,1220,16,.93],
		[2495,1181,2481,1199,19,.84],[2502,1150,2494,1119,17,-.95],
		[2542,1170,2522,1152,19,.8],[2559,1165,2558,1135,18,.91],
		[2585,1189,2596,1166,20,-.86],[2607,1165,2609,1139,17,.84],
		[2631,1172,2638,1151,16,-.62],[2655,1193,2661,1167,22,.76],
		[2678,1113,2660,1091,21,.88],[2698,1134,2707,1104,24,-.71],
		[2729,1140,2742,1101,20,.7],[2751,1086,2740,1059,19,.7],
		[2776,1113,2770,1078,21,-.71],[2768,1183,2758,1151,21,.6],
		[2703,1223,2697,1199,21,-.57],[2646,1241,2619,1240,18,.73],
		[2570,1080,2536,1091,22,.89],[2604,1069,2582,1040,23,-.77],
		[2615,1048,2621,1012,23,.72],
		[2688,1075,2705,1043,18,-.57]
	])

func _sunlit() -> void:
	_spar(1870,1280,1710,1272,34,.28,2.11)
	_spar(1845,1275,1766,1218,33,1.44,-1.38)
	_spar(1873,1253,1827,1200,31,1.48,-.6)
	_spar(1900,1263,1935,1169,48,1.87,.63)
	_spar(1954,1247,1990,1163,38,1.79,.56)
	_spar(1969,1262,2078,1200,42,1.14,1.16)
	_spar(2071,1260,2154,1217,29,.7,1.38)
	_spar(2123,1280,2220,1276,33,.43,1.35)
	_spar(1974,1300,2025,1251,36,.77,.5)
	_sprigs([
		[1737,1265,1707,1273,16,.87],[1767,1265,1751,1289,14,.72],
		[1787,1240,1754,1216,20,.93],[1793,1243,1823,1231,15,-.67],
		[1844,1220,1828,1197,19,.84],[1888,1214,1869,1184,18,-.76],
		[1919,1199,1939,1161,21,.89],[1974,1192,1983,1159,20,.92],
		[1997,1212,2022,1186,17,-.66],[2047,1239,2070,1197,21,.88],
		[2082,1233,2100,1204,18,-.73],[2128,1231,2154,1213,18,.79],
		[2150,1275,2175,1254,17,-.73],[2184,1271,2222,1278,22,.82],
		[2012,1254,2048,1237,21,.61],[1857,1290,1820,1309,18,.78],
		[1956,1321,1991,1280,24,-.69]
	])
	# Daisies and their short stems, kept above the stone edge.
	for a:Array in [[1571,1461],[1607,1461],[1598,1386],[1622,1423],[1659,1380],
			[1665,1419],[1686,1432],[1706,1349],[1752,1335],[1719,1398],
			[1749,1452],[1797,1377],[1834,1372],[1865,1396],[1896,1362]]:
		_spar(a[0]+6,a[1]+27,a[0],a[1],22,1.24,.36)
		_spar(a[0],a[1]+13,a[0]-3,a[1]-9,15,.54,-.18,true)

func _west() -> void:
	_spar(111,1159,15,1117,25,.88,-1.11)
	_spar(97,1156,57,1099,24,1.28,-.22)
	_spar(116,1144,132,1098,34,1.29,.31)
	_spar(150,1155,200,1124,27,.52,1.27)
	_spar(169,1195,244,1169,25,.61,1.44)
	_spar(188,1256,242,1217,26,.81,.94)
	_spar(249,1245,344,1264,20,.38,1.54)
	_sprigs([[42,1122,15,1115,14,-.66],[74,1121,55,1097,17,.68],[123,1133,135,1097,18,.79],
		[176,1137,191,1116,18,.6],[222,1175,250,1167,17,-.72],[269,1248,290,1224,13,.65],
		[322,1261,349,1265,13,-.58],[226,1230,250,1211,19,.69]])

func _saplings() -> void:
	_spar(1372,1372,1283,1318,24,1.14,-1.28)
	_spar(1364,1340,1360,1294,24,1.54,.31)
	_spar(1334,1369,1243,1379,24,.4,1.48)
	_spar(1410,1352,1512,1304,27,.72,1.47)
	_spar(1428,1388,1480,1350,22,1.03,.63)
	_spar(1249,1470,1174,1456,24,.53,1.15)
	_spar(1252,1463,1213,1424,21,1.14,-.3)
	_sprigs([[1279,1369,1245,1378,18,-.68],[1318,1336,1287,1315,15,.8],
		[1365,1316,1362,1293,15,-.69],[1398,1342,1412,1319,17,.56],
		[1455,1328,1463,1302,19,.77],[1492,1317,1517,1301,17,-.74],
		[1189,1457,1158,1453,16,-.6],[1232,1447,1243,1420,16,.71]])

# Reconstruct the short strip of water or sky revealed at a moving edge.
# On covered pixels the original illumination is retained, including the
# sunset reflecting through the gaps in the outermost peach twig.
const OFFSETS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),
	Vector2i(1,1),Vector2i(-1,-1),Vector2i(-1,1),Vector2i(1,-1)]

func _opacity(c:Color, group:int) -> float:
	if group==1:
		var petal:=smoothstep(.028,.163,c.r-c.g)
		var wood:=1.-smoothstep(.196,.424,c.b)
		var green:=smoothstep(-.046,.021,c.g-c.b)
		return maxf(petal,maxf(wood,green))
	if group==0: return 1.-smoothstep(.326,.614,c.b)
	return 1.-smoothstep(.217,.441,c.b)*smoothstep(.003,.119,c.b-c.g)

func _separate(source:Image,group:int) -> void:
	var back:=Image.create_empty(_clip.size.x,_clip.size.y,false,Image.FORMAT_RGBA8)
	for y in _clip.size.y:
		for x in _clip.size.x:
			var v:=Vector2i(x,y)+_clip.position
			var c:=source.get_pixelv(v)
			var a:=_opacity(c,group)
			# The last twig lies over the gold reflection. Test warmth and
			# value as well as blue so the glints stay on the surface.
			if group==1 and v.x<2480 and v.y<1210:
				var pink:=smoothstep(.019,.119,c.r-c.g)*smoothstep(-.025,.057,c.b-c.g)
				var bark:=1.-smoothstep(.15,.31,c.g)
				a=maxf(pink,bark)
				if v.y<1138 or (v.x<2418 and v.y<1144) or (c.g>c.b+.068 and c.g>.29):
					a=0.
			if group==2 and v.x>2160 and v.y<1300 and c.r>c.g+.052: a=0.
			back.set_pixel(x,y,Color(c.r,c.g,c.b,a))
	for y in _clip.size.y:
		for x in _clip.size.x:
			var pos:=Vector2i(x,y)
			var src:=back.get_pixelv(pos)
			var coord:=pos+_clip.position+_origin
			var weight:=_atlas.get_pixelv(coord/2)
			if weight==Color8(128,128,128,128) and src.a>.995:
				_plate.set_pixelv(coord,src)
				continue
			if src.a>.002:
				var sum:=Color(0,0,0,0)
				var samples:=0
				for distance in [2,4,7,11]:
					for offset:Vector2i in OFFSETS:
						var at:=pos+offset*int(distance)
						if at.x<0 or at.y<0 or at.x>=_clip.size.x or at.y>=_clip.size.y: continue
						var other:=back.get_pixelv(at)
						if other.a>.025: continue
						sum+=other
						samples+=1
					if samples>=2: break
				if samples>0:
					var c:=sum/float(samples)
					src=Color(c.r,c.g,c.b,src.a)
				else: src.a=1.
			_plate.set_pixelv(coord,src)
