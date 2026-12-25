extends "res://tools/start_menu_coast/fields.gd"
## Keep the established mist banks. Follow the waterline around protruding
## rocks and the uphill side of each stone slab, in source coordinates.
func _pool_at(channel:int,outline:Array,feather:float)->void:
	var coords:Array=[]
	for k in outline:
		coords.append(roundi(k/1.45))
	pool(coords,1.,channel)
	var a:=Vector2(coords[-2],coords[-1])
	var rim:Array=[]
	for k in range(0,coords.size(),2):
		var b:=Vector2(coords[k],coords[k+1])
		var steps:=maxi(1,ceili(a.distance_to(b)/1.25))
		for j in steps:
			var p:=a.lerp(b,float(j)/steps).round()
			rim.append([int(p.x),int(p.y),ceili(feather),ceili(feather),-1.])
		a=b
	ellipses(channel,rim,1.)

func build()->Image:
	image=Image.create_empty(1920,1080,false,Image.FORMAT_RGBA8)
	image.fill(Color(0,0,0,0))
	_pool_at(0,[1347,1081,1391,1078,1426,1085,1491,1087,1532,1081,1543,1073,1521,1049,
		1546,1036,1565,1035,1590,1048,1605,1051,1637,1048,1671,1046,1692,1044,1723,1042,
		1756,1045,1769,1037,1822,1031,1946,1037,1992,1057,2030,1069,2030,1079,2073,1089,
		2101,1094,2151,1098,2171,1095,2162,1111,2181,1116,2221,1120,2258,1119,2230,1147,
		2211,1187,2202,1195,2156,1197,2109,1207,2106,1212,2054,1219,1994,1227,1987,1233,
		1917,1241,1875,1249,1866,1255,1823,1257,1757,1266,1735,1280,1712,1276,1695,1260,
		1660,1260,1640,1245,1586,1240,1553,1253,1534,1222,1503,1206,1471,1203,1439,1186,
		1401,1183,1374,1161,1352,1147,1296,1137,1330,1122,1362,1116],4.9)
	_pool_at(1,[1824,879,1876,883,1870,864,1910,866,1938,863,1964,855,2042,858,
		2078,874,2040,882,2025,901,1984,910,1950,905,1911,899,1881,897,1855,901,1830,892],3.)
	# Below the bridge the two impact zones share the unused alpha channel.
	# The gap between them follows the crown of the exposed, stepped rocks.
	_pool_at(3,[2072,1377,2114,1376,2154,1361,2191,1360,2224,1355,2263,1351,
		2268,1361,2328,1359,2319,1371,2360,1377,2400,1377,2393,1385,2444,1390,
		2483,1385,2468,1419,2391,1411,2361,1421,2318,1416,2287,1424,2264,1436,
		2255,1451,2207,1446,2196,1425,2174,1421,2140,1405,2110,1383],2.2)
	_pool_at(3,[2221,1483,2272,1478,2308,1455,2346,1450,2354,1461,2384,1439,2423,1431,
		2460,1427,2477,1440,2533,1450,2611,1458,2692,1465,2738,1463,2792,1459,
		2792,1576,2325,1576,2316,1550,2279,1524,2235,1523],2.4)
	# At the throat, before the water curves over the edge of the first ledge.
	_pool_at(3,[2013,1312,2053,1306,2092,1300,2098,1297,2172,1289,2184,1288,
		2180,1304,2230,1316,2249,1333,2205,1328,2149,1317,2120,1339,2055,1332,
		2011,1333],1.9)
	var air:Array=[]
	for a:Array in [[157,343,143,59],[325,223,119,43,1,-1.45],[168,171,117,32],
		[468,165,90,26,.83,-1.4],[669,183,65,22,.84,-1.1],[494,247,29,43,-1],
		[592,159,24,32,-1],[842,150,73,90,-1],[308,335,64,55,-1]]:
		air.append([a[0]*2,a[1]*2,a[2]*2,a[3]*2,a[4] if a.size()>4 else 1.,a[5] if a.size()>5 else 0.])
	ellipses(2,air,1.)
	return image
