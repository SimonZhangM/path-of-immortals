extends "res://tools/start_menu_coast/fields.gd"
## RGBA stores the river, sky clearance, valley fog and solid bank exclusions.
const RIDGE:=[
	[0,325],[40,337],[68,331],[135,346],[220,343],[314,351],[392,346],
	[466,333],[524,341],[595,341],[683,332],[760,345],[859,337],[934,322],
	[991,318],[1042,326],[1167,310],[1209,317],[1262,300],[1347,312],
	[1435,282],[1475,288],[1510,275],[1571,259],[1610,250],[1648,239],
	[1695,234],[1772,240],[1810,234],[1865,211],[1920,198]]

func build()->Image:
	image=Image.create_empty(960,540,false,Image.FORMAT_RGBA8)
	image.fill(Color(0,0,0,0))
	pool([117,273,202,248,166,287,246,304,394,309,493,293,570,297,647,278,751,270,729,284,593,305,500,324,367,346,290,354,235,398,333,422,516,453,444,471,310,488,140,458,40,376,159,331,103,309])
	ellipses(0,[[334,363,54,37,-1],[418,339,34,22,-1],[540,307,30,25,-1],[424,473,51,17,-1]],.35)
	ellipses(0,[[503,400,82,9,.76],[761,393,67,8,.75],[593,350,66,8,.73]])

	var seg:=1
	for x in 960:
		while x*2>RIDGE[seg][0]:seg+=1
		var a:=Vector2(RIDGE[seg-1][0],RIDGE[seg-1][1])
		var b:=Vector2(RIDGE[seg][0],RIDGE[seg][1])
		var ceiling:=lerpf(a.y,b.y,inverse_lerp(a.x,b.x,x*2.))
		for y in ceili(ceiling*.5):
			var shade:=smoothstep(1.,33.,ceiling-2.*y)
			image.set_pixel(x,y,Color(0,shade,0,0))
	ellipses(2,[[42,186,56,10,.54],[132,190,79,9,.43],[219,190,39,8,.42],
		[332,180,74,13,.47],[497,177,82,11,.64,-2.4],[582,175,46,10,.55,-2.1],
		[646,179,40,8,.5],[702,139,46,16,.8,-1.6],[735,123,35,11,.75,-1.15],
		[825,134,36,10,.68,-1.75],[867,132,24,7,.65,-1.65],
		[902,156,51,16,.81,-2.11],[954,146,38,15,.84,-1.18],
		[774,162,32,27,-1],[843,175,16,17,-1],[697,175,14,12,-1]],1.)
	# Piers, poplars, bank lines and hay by the paddies are not water.
	pool([589,266,627,251,665,250,691,258,703,274,679,277,654,274,647,269,632,269,612,281,594,280],1.,3)
	pool([392,256,409,246,432,246,452,257,466,279,461,299,439,302,404,289],1.,3)
	ellipses(3,[[134,248,36,12],[290,278,48,20],[316,296,48,16],[353,368,49,42],
		[461,356,45,29],[532,320,35,29],[767,321,31,31],[805,309,41,38]],.34)
	# Trim the original river where it crosses rocks, islets and bridge piers.
	for outline:Array in [
		[150,472,360,472,360,514,288,531,230,538,152,565],
		[160,570,247,578,265,638,310,656,347,671,278,692,128,725],
		[315,476,1212,450,1203,568,1123,580,989,601,922,611,868,612,
			782,620,663,627,538,626,477,620,391,609,341,596,315,581,370,550],
		[1180,493,1530,508,1528,542,1340,559,1212,566],
		[1112,630,1220,607,1298,597,1380,571,1500,558,1540,568,1112,664],
		[454,794,510,755,615,726,790,683,801,777,1086,862,1086,933,
			1018,912,924,890,793,865,675,847,591,835,533,817],
		[0,770,134,796,245,860,379,909,421,961,0,1020],
		[947,830,1030,810,1130,786,1084,836,950,863],
		[1120,705,1228,684,1267,692,1241,715,1145,729],
		[1410,753,1600,762,1624,787,1470,773,1410,774]]:
		var points:Array=[]
		for coord:int in outline:points.append(roundi(coord*.5))
		pool(points,1.,3)
	return image

# Each strip follows the two edges of its own field as seen in perspective.
# The lower edge of the front row is fixed. Rear rows show mainly ears.
const ORIGIN:=Vector2i(1040,754)
const EXTENT:=Vector2i(1744,564)
const FARMS:=[
	[.32,[[1660,569,573],[1752,549,566],[1853,554,568],[1895,555,563]]],
	[.44,[[1406,609,612],[1501,597,620],[1559,600,620]]],
	[.52,[[1692,575,582],[1747,566,585],[1797,569,584]]],
	[.55,[[1212,643,649],[1361,626,659],[1510,635,661]]],
	[.62,[[1133,658,671],[1261,646,681],[1329,651,686],[1362,655,685]]],
	[.72,[[757,716,729],[832,705,740],[933,707,754],[1094,715,731],[1118,718,723]]],
	[.79,[[1086,736,746],[1162,722,755],[1234,726,763],[1281,729,768],[1370,742,760]]],
	[.86,[[1620,742,760],[1691,731,766],[1790,728,776],[1877,734,775],[1920,737,769]]],
	[.94,[[1686,801,823],[1788,778,824],[1864,771,805],[1920,763,790]]],
	[1.,[[1270,852,869],[1341,835,882],[1415,814,894],[1496,801,890],[1554,802,895],[1628,807,894],[1758,823,885]]]
]

func _clearance(x:float,y:float)->float:
	# Close-up of the fence and the two boulders in front of the ears.
	if x<1428.:
		return smoothstep(.0,7.,868.+(x-1280.)*.13-y)
	if x<1500.:
		return smoothstep(1.,7.,854.+(1500.-x)*.64-y)
	if x<1610.:
		return smoothstep(1.,7.,854.+(x-1500.)*.057-y)
	return smoothstep(1.,7.,minf(860.+(x-1610.)*.32,868.-(x-1680.)*.53)-y)

func harvest(photo:Texture2D)->Image:
	var src:=photo.get_image()
	var data:=Image.create_empty(EXTENT.x,EXTENT.y,false,Image.FORMAT_RGB8)
	data.fill(Color.BLACK)
	for i in FARMS.size():
		var strip:Array=FARMS[i][1]
		var depth:float=FARMS[i][0]
		for j in range(1,strip.size()):
			var a:Array=strip[j-1]
			var b:Array=strip[j]
			for x in range(ceili(a[0]*1.45),mini(2784,ceili(b[0]*1.45))):
				var u:=inverse_lerp(a[0],b[0],x/1.45)
				var top:=lerpf(a[1],b[1],u)*1.45
				var bottom:=lerpf(a[2],b[2],u)*1.45
				for y in range(floori(top)-6,ceili(bottom)+3):
					var c:=src.get_pixel(x,y)
					var amber:=smoothstep(.016,.108,c.r-c.g)*smoothstep(.076,.302,c.r-c.b)*smoothstep(.42,.78,c.r)
					var straw:=smoothstep(.73,.91,c.r)*smoothstep(.032,.113,c.g-c.b)*smoothstep(-.021,.045,c.r-c.g)
					var ochre:=smoothstep(.005,.105,c.r-c.g)*smoothstep(.115,.305,c.r-c.b)
					var mask:=maxf(maxf(amber,straw),ochre)
					# Shadows under the ears gradually reveal the dark bases.
					var h:=smoothstep(-1.,minf(32.*depth,(bottom-top)*.73),bottom-y)
					var edge:=smoothstep(-6.,4.,y-top)*smoothstep(-2.,3.,bottom-y)
					var weight:=mask*edge
					if i==9:weight*=_clearance(x/1.45,y/1.45)
					var pix:=Vector2i(x,y)-ORIGIN
					if weight<data.get_pixelv(pix).r:continue
					# Local stalk coordinates break the front into narrow sprays.
					var lane:=(x+.26*y)/(6.+7.*depth)
					var seed:=.5+.24*sin(lane*2.61+i*2.1)+.21*sin(4.03*lane+y*.083)
					data.set_pixelv(pix,Color(weight,depth*h,seed))
	return data
