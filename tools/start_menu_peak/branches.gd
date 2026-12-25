extends "res://tools/start_menu_market/branches.gd"
## Register stem and leaf motion in the coordinates of the original painting.
## Only populated 64px cells need stationary sky, grass or stone underneath.
const SOURCE_SIZE:=Vector2i(2784,1566)
const GRID:=Vector2i(44,25)
const CELL:=64
const STRIDE:=80
const COLUMNS:=22
var blades:=0
var flowers:=0
var _head_mask:Image

func build(photo:Texture2D)->Array[Image]:
	assert(photo.get_size()==Vector2(SOURCE_SIZE))
	_atlas=Image.create_empty(1392,783,false,Image.FORMAT_RGBA8)
	_atlas.fill(Color8(128,128,128,128))
	_clip=Rect2i(Vector2i.ZERO,SOURCE_SIZE)
	_origin=Vector2i.ZERO
	_head_mask=Image.create_empty(1392,783,false,Image.FORMAT_L8)
	limbs=0
	tips=0
	blades=0
	flowers=0
	_tree()
	_path()
	_grass()
	_blooms()
	var lookup:=Image.create_empty(GRID.x,GRID.y,false,Image.FORMAT_RGB8)
	lookup.fill(Color.BLACK)
	var active:Array[Vector2i]=[]
	for y in GRID.y:
		for x in GRID.x:
			if _in_wind(Vector2i(x,y)*CELL):
				lookup.set_pixel(x,y,Color8(active.size()%COLUMNS,active.size()/COLUMNS,255))
				active.append(Vector2i(x,y)*CELL)
	_plate=Image.create_empty(COLUMNS*STRIDE,ceili(float(active.size())/COLUMNS)*STRIDE,false,Image.FORMAT_RGBA8)
	var source:=photo.get_image()
	for i in active.size():
		_background(source,active[i]-Vector2i(8,8),Vector2i(i%COLUMNS,i/COLUMNS)*STRIDE)
	print("PEAK limbs=",limbs," tips=",tips," flowers=",flowers," blades=",blades," patches=",active.size())
	return [_atlas,lookup,_plate]

func _in_wind(at:Vector2i)->bool:
	var zero:=Color8(128,128,128,128)
	for y in range(maxi(0,at.y/2-1),mini(783,at.y/2+33)):
		for x in range(maxi(0,at.x/2-1),mini(1392,at.x/2+33)):
			if not _atlas.get_pixel(x,y).is_equal_approx(zero):return true
	return false

func _tree()->void:
	# Below the big limb, the three tapering twigs hang in front of the mist.
	_spar(1779,451,1590,545,39,1.31,2.34)
	_spar(1779,451,1707,537,31,1.71,1.06)
	_spar(1817,452,1753,514,27,1.19,.9)
	_spar(1652,447,1542,510,33,1.26,1.95)
	_spar(1619,413,1462,462,40,.94,2.41)
	_spar(1820,387,1714,396,49,.47,1.25)
	_spar(1697,414,1612,361,52,1.3,-1.18)
	_spar(1616,385,1496,324,52,1.1,-1.3)
	_spar(1556,369,1356,360,39,.61,2.63)
	_spar(1506,361,1431,280,36,1.42,-1.02)
	_spar(1518,347,1522,280,38,1.42,.45)
	_spar(1799,252,1648,300,35,.91,1.92)
	_spar(1756,220,1598,245,40,.72,2.27)
	_spar(1732,216,1621,180,41,.78,-1.53)
	_spar(1804,211,1688,111,42,1.54,-1.32)
	_spar(1813,184,1769,104,42,1.27,-.53)
	_spar(1843,202,1840,98,42,1.47,.29)
	_spar(1845,200,1902,108,41,1.59,.72)
	_spar(1942,40,1742,12,45,.44,-1.86)
	_spar(1897,44,1844,64,31,.79,1.12)
	_spar(1992,38,1943,72,26,.71,.73)
	_spar(1938,310,1796,295,44,.51,-1.3)
	_spar(1934,292,1841,230,44,.94,-1.05)
	_spar(1956,285,1915,206,38,1.19,-.42)
	_spar(2005,270,2000,185,44,1.26,.32)
	_spar(2060,240,2061,163,46,1.23,.25)
	_spar(2196,101,2041,55,33,.65,-1.48)
	_spar(2143,106,2030,113,35,.41,1.3)
	_spar(2300,90,2207,16,36,.94,-1.11)
	_spar(2302,129,2207,146,34,.6,1.17)
	_spar(2390,126,2330,62,50,1.11,-.63)
	_spar(2386,128,2474,42,38,1.27,.81)
	_spar(2282,248,2178,219,38,.61,-1.12)
	_spar(2534,159,2600,153,33,.41,1.04)
	_spar(2686,167,2757,81,42,1.22,.64)
	_spar(2650,189,2755,202,43,.5,1.22)
	_spar(2204,392,2173,453,18,1.09,.51)
	_sprigs([
		[1400,352,1351,367,16,-.87],[1411,357,1377,391,18,-1.07],[1426,344,1394,329,17,.75],
		[1448,367,1425,389,15,.64],[1454,299,1425,282,17,-.9],[1477,302,1476,268,20,.8],
		[1504,369,1489,396,14,-.69],[1509,304,1537,284,18,.87],[1572,350,1596,315,20,-.77],
		[1501,440,1468,464,20,-1.05],[1548,434,1490,418,19,.85],[1599,466,1540,510,19,-.9],
		[1610,419,1573,440,24,-.78],[1656,390,1610,352,21,.76],[1664,382,1683,347,20,.84],
		[1634,518,1593,551,21,-.91],[1626,514,1603,504,16,.71],[1659,500,1643,534,18,-.82],
		[1724,509,1704,542,16,-.93],[1760,493,1759,524,15,.83],[1819,478,1798,502,16,-.76],
		[1794,384,1751,396,19,-.75],[1806,368,1785,339,16,.73],[1833,414,1857,439,16,-.66],
		[1646,229,1603,248,18,-.93],[1659,194,1622,174,17,.9],[1673,269,1641,306,15,-.96],
		[1736,150,1690,110,20,.84],[1726,180,1740,134,18,.7],[1792,146,1773,103,20,-.86],
		[1851,139,1834,94,21,.73],[1886,167,1903,116,19,-.86],[1797,23,1751,43,19,-.94],
		[1898,46,1865,71,15,-.71],[1987,38,1947,73,16,-.87],[1820,310,1797,283,19,-.79],
		[1874,264,1831,237,20,.76],[1940,254,1908,205,21,-.84],[1979,249,1960,203,17,.7],
		[2021,228,2004,180,20,.8],[2084,198,2061,159,18,.79],[2074,69,2040,49,17,-.88],
		[2046,89,2027,119,20,-.68],[2095,76,2117,27,20,-.92],[2162,89,2128,82,16,.78],
		[2242,125,2198,147,20,-.84],[2294,113,2241,96,20,.7],[2353,83,2313,52,17,.68],
		[2371,115,2352,62,20,-.72],[2427,89,2450,43,22,.83],[2599,178,2624,133,21,.82],
		[2699,159,2682,126,18,-.79],[2706,144,2752,87,26,.91],[2720,194,2776,174,19,-.84],
		[2086,399,2063,419,16,.73],[2139,401,2106,417,14,-.81],[2190,408,2200,430,15,.64]
	])

func _path()->void:
	_spar(1263,687,1113,683,31,.47,1.95)
	_spar(1247,663,1143,626,34,.84,-1.58)
	_spar(1290,639,1190,592,34,.96,-1.46)
	_spar(1318,612,1270,542,36,1.42,-.69)
	_spar(1347,600,1359,522,41,1.32,.51)
	_spar(1392,600,1412,509,34,1.57,.42)
	_spar(1406,614,1486,552,29,.81,1.21)
	_spar(1457,637,1565,612,33,.66,1.48)
	_spar(1466,666,1590,672,28,.53,1.82)
	_spar(1194,686,1151,712,16,.72,.85)
	_spar(632,1384,478,1375,34,.47,1.7)
	_spar(608,1352,526,1311,29,.65,-1.26)
	_spar(648,1358,621,1261,35,1.2,-.4)
	_spar(736,1275,666,1236,26,.5,-1.26)
	_spar(1523,812,1453,750,26,.92,-.52)
	_spar(1512,806,1554,740,25,1.11,.59)
	_sprigs([[1151,672,1116,686,15,-.72],[1182,638,1152,620,15,.89],
		[1212,613,1181,589,17,.8],[1247,647,1237,627,14,-.61],[1290,567,1267,549,15,.78],
		[1337,570,1362,517,19,-.74],[1399,546,1410,508,18,.84],[1453,580,1487,552,15,.78],
		[1505,608,1545,596,19,-.68],[1544,653,1591,668,19,.77],[1231,700,1200,723,18,.66],
		[497,1361,479,1384,17,.72],[609,1323,579,1270,20,-.74],[701,1238,731,1209,17,.65],
		[1486,768,1443,754,17,-.77],[1530,775,1552,743,16,.86],[1511,783,1494,749,15,-.69]])

# A grass blade follows a quadratic arc, with compliance rising from the
# rooted base to the flexible end. Each ribbon has its own local tangent.
func _blade(x:int,y:int,cx:int,cy:int,tx:int,ty:int,width:float,amount:float)->void:
	var start:=Vector2(x,y)
	var control:=Vector2(cx,cy)
	var end:=Vector2(tx,ty)
	var last:=start
	var steps:=ceili((start.distance_to(control)+control.distance_to(end))/4.)
	for i in range(1,steps+1):
		var u:=float(i)/steps
		var p:=start.bezier_interpolate(start.lerp(control,2./3.),end.lerp(control,2./3.),end,u)
		var r:=width*(1.-.43*u)
		var direction:=(p-last).normalized()
		var axis:=Vector2(-direction.y,direction.x)
		var sway:=(Vector2(.64,0)+axis*(axis.x*.53+.48*signf(tx-x)))*amount*u*u
		var lo:=Vector2i((p-Vector2.ONE*r)*.5).max(Vector2i.ZERO)
		var hi:=Vector2i((p+Vector2.ONE*r)*.5).min(Vector2i(1391,782))
		for j in range(lo.y,hi.y+1):
			for k in range(lo.x,hi.x+1):
				var point:=Vector2(k*2+1,j*2+1)
				var f:=1.-smoothstep(r*.29,r,point.distance_to(p))
				var v:=sway*f
				var c:=_atlas.get_pixel(k,j)
				var old:=Vector2(c.r*255.-128.,c.g*255.-128.)/31.
				if v.length_squared()<=old.length_squared():continue
				c.r=(128.+roundf(v.x*31.))/255.
				c.g=(128.+roundf(v.y*31.))/255.
				c.b=(128.+roundf(v.x*24.))/255.
				c.a=(128.+roundf(v.y*24.))/255.
				_atlas.set_pixel(k,j,c)
		last=p
	blades+=1

func _grass()->void:
	for a:Array in [
		[567,1563,565,1457,478,1510,19,2.9],[567,1554,576,1447,654,1516,19,2.9],
		[537,1537,500,1468,455,1496,17,2.1],[571,1530,598,1474,626,1491,13,2.4],
		[727,1564,706,1457,669,1487,12,2.9],[760,1564,723,1477,755,1459,10,2.1],
		[832,1560,815,1464,763,1477,13,2.3],[879,1551,877,1436,812,1444,11,2.6],
		[946,1494,917,1352,863,1398,11,2.5],[943,1503,903,1382,932,1386,10,2.2],
		[1020,1465,994,1324,961,1375,12,2.8],[1056,1406,1041,1292,991,1321,12,2.8],
		[1007,1517,1010,1375,1098,1415,19,2.5],[983,1511,991,1381,1081,1410,16,2.5],
		[991,1485,987,1431,956,1437,13,1.7],[1070,1468,1081,1385,1127,1377,14,2.2],
		[1220,1399,1204,1304,1157,1333,15,2.2],[1262,1387,1248,1257,1172,1338,18,2.6],
		[1298,1407,1288,1240,1235,1261,18,2.9],[1306,1408,1321,1210,1261,1264,14,2.57],
		[1308,1404,1335,1212,1360,1263,12,2.4],[1313,1411,1332,1264,1402,1298,19,3.],
		[1297,1375,1243,1286,1200,1321,14,2.6],[1327,1416,1392,1311,1453,1370,23,2.7],
		[1425,1450,1432,1330,1388,1316,11,2.23],[1408,1447,1449,1334,1494,1400,14,2.5],
		[1475,1450,1486,1377,1523,1426,12,2.2],[1318,1380,1355,1316,1394,1330,13,2.1],
		[2067,1555,2040,1462,2009,1478,10,2.2],[2081,1553,2103,1451,2134,1494,9,1.94],
		[2140,1546,2165,1441,2194,1484,10,2.1],[2168,1541,2193,1468,2229,1527,12,2.1],
		[2660,1279,2633,1128,2556,1170,20,2.81],[2668,1257,2600,1149,2560,1164,12,2.3],
		[2674,1263,2663,1085,2593,1084,14,2.84],[2676,1242,2696,1090,2640,1089,19,2.73],
		[2680,1228,2698,1095,2741,1099,17,2.82],[2703,1249,2747,1111,2781,1141,17,2.7],
		[2685,1266,2709,1175,2773,1187,19,2.5],[2687,1266,2757,1197,2781,1248,18,2.45],
		[2628,1292,2580,1210,2559,1250,13,1.96],[2602,1297,2564,1220,2500,1255,13,2.2],
		[2427,1337,2442,1224,2488,1258,12,2.21],[2377,1054,2401,963,2362,983,10,1.89],
		[2370,1063,2356,973,2307,1008,12,2.23],[2407,1034,2432,979,2452,993,9,2.02],
		[2445,1011,2430,894,2378,914,12,2.23],[2417,952,2369,841,2344,858,11,2.14],
		[2289,895,2328,818,2355,862,10,1.58],[2219,882,2187,807,2154,840,10,1.64],
		[2507,834,2549,753,2565,792,12,1.73],[2492,828,2489,758,2454,774,11,1.65],
		[1542,832,1556,748,1608,780,13,1.51],[1290,991,1253,892,1236,942,11,1.73],
		[1264,1160,1284,1093,1306,1132,9,1.64],[915,1182,897,1101,845,1147,11,1.84],
		[949,1182,955,1096,982,1123,12,1.45],[1121,1242,1107,1153,1137,1176,9,1.51]]:
		_blade(a[0],a[1],a[2],a[3],a[4],a[5],a[6],a[7])

# Keep the corolla rigid at the tip of a bending stalk. The last few pixels
# carry full translation and only a small rotation about the calyx.
func _bloom(x:int,y:int,r:float,amount:float)->void:
	var center:=Vector2(x,y)
	var anchor:=Vector2(x+cos(x*.46+y)*r*.69,y+2.25*r)
	var d:=Vector2(amount,amount*.41*sin(x*.151-y*.031))
	var rr:=r*1.65
	for j in range(maxi(0,floori((y-rr)/2.)),mini(783,ceili((anchor.y+4.)/2.))):
		for k in range(maxi(0,floori((x-rr)/2.)),mini(1392,ceili((x+rr)/2.))):
			var p:=Vector2(k*2+1,j*2+1)
			var stem:=Geometry2D.get_closest_point_to_segment(p,center,anchor)
			var head:=1.-smoothstep(.88*r,rr,p.distance_to(center))
			var stalk:=(1.-smoothstep(.11*r,.5*r,p.distance_to(stem)))*smoothstep(0.,1.,stem.distance_to(anchor)/center.distance_to(anchor))
			var weight:=maxf(head,stalk)
			if weight<.01: continue
			var prev:=_head_mask.get_pixel(k,j).r
			if prev>=weight: continue
			_head_mask.set_pixel(k,j,Color(weight,0,0))
			var c:=_atlas.get_pixel(k,j)
			var tip:=Vector2(-(p.y-y),p.x-x)*.017*sin(x*.41)+d*.29
			var joint:=Color8(128+roundi(d.x*31.),128+roundi(d.y*31.),128+roundi(tip.x*81.),128+roundi(tip.y*81.))
			_atlas.set_pixel(k,j,c.lerp(joint,weight))
	flowers+=1

func _blooms()->void:
	# Close pink sprays, upper bank, the flower bed on the inner bend, daisies.
	for a:Array in [
		[2470,1015,15,2.21],[2491,981,16,2.14],[2517,1010,19,1.75],[2528,968,17,2.02],
		[2559,979,19,1.98],[2575,909,23,2.38],[2589,1052,16,1.22],[2596,1030,21,1.41],
		[2606,948,23,2.11],[2627,987,21,1.74],[2637,910,21,2.24],[2648,860,17,2.44],
		[2686,841,19,2.49],[2689,861,22,2.24],[2681,922,26,2.16],[2674,964,26,1.76],
		[2692,1006,22,1.71],[2728,998,21,1.48],[2731,887,24,2.12],[2752,966,23,1.86],
		[2768,868,20,2.19],[2767,1017,23,1.53],
		[1618,741,12,1.78],[1650,731,13,1.73],[1677,738,13,1.87],[1689,706,12,1.91],
		[1717,711,12,1.7],[1733,682,14,2.17],[1766,694,11,1.86],[1750,722,11,1.76],
		[1700,763,12,1.61],[1748,752,12,1.53],[1771,735,10,1.34],[1784,769,9,1.32],
		[1343,982,10,1.49],[1374,967,11,1.57],[1396,962,11,1.71],[1421,946,12,1.82],
		[1454,971,11,1.68],[1483,970,11,1.52],[1502,989,10,1.51],[1433,991,10,1.42],
		[829,1488,18,1.98],[851,1435,16,2.13],[868,1461,15,1.86],[880,1448,16,1.82],
		[900,1491,18,1.55],[949,1466,21,1.95],[1056,1389,17,2.04],[1114,1391,19,1.86],
		[1098,1305,17,1.91],[1131,1268,16,2.32],[1135,1302,17,1.89],[1159,1254,14,2.42],
		[1187,1279,17,2.14],[1172,1363,18,1.89],[2561,1205,17,1.89],[2597,1235,12,1.63],
		[2531,1222,11,1.78],[2503,1232,10,1.64]]:
		_bloom(a[0],a[1],a[2],a[3])

func _leaf(c:Color,p:Vector2i)->float:
	var green:=smoothstep(.017,.092,c.g-c.b)
	if p.y<720 and (p.x<1600 or p.y<575):
		return maxf(green,1.-smoothstep(.28,.50,c.b))
	if p.x<800 and p.y>1160 and p.y<1400:
		return maxf(green,1.-smoothstep(.26,.46,c.b))
	var rose:=smoothstep(.043,.174,c.r-c.g)*smoothstep(-.066,.067,c.b-c.g)
	var white:=smoothstep(.63,.87,minf(c.g,c.r))
	if p.x>2430 and p.y<1080 and p.y>795:
		var bud:=smoothstep(.036,.139,c.r-c.g)*smoothstep(-.11,-.018,c.b-c.g)
		var twig:=1.-smoothstep(.18,.306,c.g)
		return maxf(maxf(rose,bud),maxf(twig,green*smoothstep(.017,.094,c.g-c.r)))
	if p.y>634 and p.x>1580 and p.x<1800 and p.y<787:
		return maxf(rose,green)
	return maxf(rose,maxf(white,green*maxf(smoothstep(-.015,.063,c.g-c.r),smoothstep(.113,.24,c.g-c.b))))

const SEARCH:=[Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(-1,-1)]
func _background(src:Image,base:Vector2i,out:Vector2i)->void:
	# Sample in source space across tile boundaries. A gutter retains the
	# background under the antialiased edge even at maximum deflection.
	var key:=Image.create_empty(104,104,false,Image.FORMAT_RGBA8)
	for j in 104:
		for i in 104:
			var at:=(base+Vector2i(i-12,j-12)).clamp(Vector2i.ZERO,SOURCE_SIZE-Vector2i.ONE)
			var c:=src.get_pixelv(at)
			c.a=_leaf(c,at)
			key.set_pixel(i,j,c)
	for y in STRIDE:
		for x in STRIDE:
			var v:=Vector2i(x+12,y+12)
			var c:=key.get_pixelv(v)
			if c.a>.002:
				var tone:=Color(0,0,0,0)
				var n:=0
				for step:int in [2,4,7,11]:
					for dir:Vector2i in SEARCH:
						var air:=key.get_pixelv(v+dir*step)
						if air.a>.04: continue
						tone+=air
						n+=1
					if n>1:break
				if n>0:
					c=Color(tone.r/n,tone.g/n,tone.b/n,c.a)
				else:c.a=1.
			_plate.set_pixel(out.x+x,out.y+y,c)
