extends RefCounted
## One surface. Each cross section specifies the two visible water edges
## and cumulative flight time in the original 2784 x 1566 illustration.
var vertices:=PackedVector2Array()
var texcoords:=PackedVector2Array()
var colors:=PackedColorArray()
var indices:=PackedInt32Array()
var count:=0

func _ribbon(kind:float,amount:float,span:float,rows:Array)->void:
	var seed:=float(23+(count*83)%194)
	var length:float=rows[-1]
	var stride:=13
	count+=1
	var path:=PackedVector2Array()
	for j in range(0,rows.size(),5):
		path.append(Vector2(rows[j],rows[j+1]))
		path.append(Vector2(rows[j+2],rows[j+3]))
	var n:=path.size()/2
	for j in n-1:
		var steps:=maxi(2,ceili(maxf(path[2*j].distance_to(path[2*j+2]),path[2*j+1].distance_to(path[2*j+3]))/4.))
		for k in range(0 if j==0 else 1,steps+1):
			var f:=float(k)/steps
			var l:=path[2*j].cubic_interpolate(path[2*j+2],path[maxi(0,2*j-2)],path[mini(2*j+4,2*n-2)],f)
			var r:=path[2*j+1].cubic_interpolate(path[2*j+3],path[maxi(1,2*j-1)],path[mini(2*j+5,2*n-1)],f)
			var travel:=lerpf(rows[5*j+4],rows[5*j+9],f)
			for i in stride:
				var u:=float(i)/(stride-1)
				var ix:=vertices.size()
				vertices.append(l.lerp(r,u))
				texcoords.append(Vector2(-travel,seed+(u-.5)*span))
				colors.append(Color(u,travel/length,kind,amount))
				if i>0 and (j>0 or k>0):
					indices.append_array(PackedInt32Array([ix-stride-1,ix-1,ix,ix-stride-1,ix,ix-stride]))

func _fall(opacity:float,rows:Array)->void:
	var curves:Array=[]
	var height:float=rows[-3]-rows[0]
	var span:=0.
	for j in range(0,rows.size(),3):
		var h:float=(rows[j]-rows[0])/height
		curves.append_array([rows[j+1],rows[j],rows[j+2],rows[j],height*(sqrt(1.+8.*h)-1.)*.5])
		span+=rows[j+2]-rows[j+1]
	_ribbon(0.,opacity,span*3./rows.size(),curves)

func mesh()->ArrayMesh:
	count=0
	vertices.clear()
	texcoords.clear()
	colors.clear()
	indices.clear()
	# Three terraces above the pool. Split around the protruding boulders.
	_fall(.93,[793,1982,2049,802,1975,2040,813,1969,2024,837,1960,2015,872,1947,2013])
	_fall(.82,[795,2040,2103,804,2026,2091,825,2015,2080,854,2007,2076,878,1992,2072])
	_fall(.74,[897,1837,1877,902,1844,1880,921,1852,1882,939,1855,1886])
	_fall(.81,[899,1933,2018,907,1923,2001,923,1915,1991,948,1904,1975])
	_fall(.66,[939,1809,1843,950,1789,1816,986,1771,1800,1048,1761,1785])
	_fall(.98,[936,1842,1924,945,1824,1908,961,1816,1885,982,1812,1872,1016,1801,1864,1058,1795,1856])
	_fall(.95,[936,1906,1973,945,1891,1955,967,1873,1921,1005,1856,1911,1058,1840,1917])
	_fall(.73,[943,1952,1968,950,1949,1960,971,1935,1947,1012,1930,1939,1058,1920,1938])
	_fall(.81,[946,1983,2005,962,1965,1986,996,1953,1975,1057,1944,1974])
	_fall(.66,[877,1580,1598,891,1561,1580,926,1554,1574,987,1538,1558,1041,1523,1558])
	_fall(.49,[846,1354,1376,864,1340,1359,882,1331,1347,921,1312,1337])
	_fall(.36,[1027,921,940,1045,906,930,1082,897,918,1135,878,909])
	# The first lip is tucked under the diagonal undersides of the slabs.
	_ribbon(.31,.94,190.,[
		2016,1318,2182,1287,0,2010,1328,2185,1300,17,2029,1339,2226,1316,35,
		2041,1356,2247,1324,52,2046,1380,2258,1346,68,2061,1383,2264,1364,80,2116,1387,2275,1370,91])
	# The central dark stone divides the second shelf into two small races.
	_ribbon(.31,.91,108.,[
		2180,1412,2288,1404,0,2193,1425,2303,1408,18,2233,1435,2326,1428,42,
		2263,1458,2340,1450,60,2282,1476,2358,1465,72])
	_ribbon(.31,.94,158.,[
		2279,1408,2430,1390,0,2300,1413,2453,1400,23,2331,1435,2466,1412,46,
		2343,1458,2474,1433,62,2364,1467,2479,1449,76])
	# The pool shader now carries both outflows continuously to their banks.
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=texcoords
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	print("PEAK streams=",count," vertices=",vertices.size())
	return result
