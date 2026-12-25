extends "res://scripts/map/qingheyuan/breeze.gd"
## Only upper leaf clusters and the crowns of flowering trees, at native resolution.
const Outlines := preload("trees.gd")
const Lanterns := preload("lanterns.gd")
const SIZE := Vector2(2912, 1638)
const CROWNS := [
	# The western cliffs, pines above the pavilion and the path down from the pass.
	[630,42,53,30,.72],[579,89,64,33,.68],[630,79,51,27,.57],
	[678,93,61,33,.73],[744,72,39,26,.56],[756,105,47,24,.56],
	[598,280,48,28,.88],[551,317,45,26,.78],[611,308,51,25,.80],
	[536,350,51,27,.84],[627,342,54,26,.76],[553,381,39,20,.6],
	[703,285,36,23,.70],[692,313,46,21,.63],[723,322,35,22,.61],
	[777,365,38,29,.77],[800,386,32,21,.71],[754,392,34,20,.63],
	[951,145,41,26,.69],[1059,132,40,26,.64],[1128,144,40,28,.61],
	[1246,112,24,21,.53],[1224,138,33,21,.55],[1278,146,35,19,.56],
	[1319,261,48,29,.6],[1372,209,35,23,.61],
	# Terrace and market roofs. The lower boundary stops above the tiles.
	[484,421,53,28,.86],[444,456,52,26,.91],[511,456,43,24,.83],
	[446,502,50,27,.78],[515,486,33,26,.69],
	[367,512,47,29,.82],[350,549,39,24,.76],[401,548,48,23,.79],
	[282,550,37,29,.77],[308,578,38,24,.67],[271,580,32,22,.63],
	[563,510,44,24,.76],[577,544,33,22,.63],[654,465,37,27,.78],
	[640,487,38,20,.69],[685,481,31,20,.64],[706,425,52,26,.79],
	[846,418,39,26,.65],[888,420,38,29,.68],[856,454,47,23,.65],
	[1009,372,35,24,.74],[995,398,39,21,.72],[1032,388,31,20,.78],
	[1062,490,46,29,.73],[1034,523,40,24,.71],[1084,518,36,26,.74],
	[1141,351,44,27,.74],[1129,371,41,18,.65],[1255,306,43,30,.64],
	[1261,334,47,21,.66],[294,713,49,31,.76],[279,742,37,25,.69],
	[320,743,42,25,.7],[395,701,47,25,.74],[365,721,36,20,.68],
	# Willow fronds hang in front of the cascade, clear of the mill and balustrade.
	[20,997,33,34,.72],[12,1026,42,29,.65],
	[94,1037,33,27,.68],[62,1065,31,35,.76],[117,1071,30,42,.74],
	[71,1099,32,23,.74],[46,1130,25,31,.92],[94,1137,31,37,.94],
	[249,1013,35,36,.63],[216,1049,29,46,.84],[245,1065,26,38,.73],
	[280,1049,30,51,.81],[278,1080,26,31,.76],
	# South-west farm, river and big shade trees. The strips of low hedge stay still.
	[359,1202,54,35,.90],[322,1242,53,28,.86],[398,1239,56,27,.87],
	[354,1256,42,26,.72],[516,1226,42,29,.81],[493,1261,42,24,.76],
	[538,1261,31,24,.72],[603,1228,58,35,.83],[587,1265,53,34,.8],
	[655,1276,43,30,.84],[565,1299,42,26,.75],[621,1302,51,28,.78],
	[655,1125,50,29,.74],[802,1063,37,28,.71],[794,1093,42,23,.68],
	[829,1338,43,34,.84],[797,1374,44,27,.79],[853,1376,47,30,.92],
	[770,1419,41,31,.77],[819,1399,38,24,.75],[878,1415,38,31,.82],
	[265,1521,48,32,.88],[231,1559,45,29,.92],[302,1566,49,32,.86],
	[214,1605,49,32,.8],[265,1592,43,24,.76],[321,1608,43,29,.86],
	[664,1485,39,30,.82],[627,1528,40,30,.89],[685,1538,50,28,.91],
	[653,1564,52,28,.78],[723,1583,41,26,.85],[602,1580,38,21,.73],
	# East of the gate, two tall valley trees and the cliff-top pines.
	[1626,103,44,29,.62],[1597,135,38,23,.61],[1658,130,40,22,.58],
	[1739,155,43,27,.65],[1720,187,36,22,.63],[1769,191,36,21,.64],
	[1869,191,57,30,.75],[1847,211,41,22,.78],[1909,224,50,27,.81],
	[1871,243,45,27,.69],[1934,255,45,28,.78],[1805,248,36,27,.65],
	[2067,32,51,31,.72],[2036,83,39,25,.71],[2115,83,52,29,.74],
	[2074,66,49,23,.61],[2054,130,53,24,.63],[2081,202,63,38,.9],
	[2029,233,52,28,.88],[2083,234,49,26,.77],[2123,240,46,27,.85],
	[2211,143,44,31,.75],[2235,175,47,30,.72],[2192,190,48,28,.78],
	[2285,123,38,26,.61],[2344,141,36,30,.59],[2411,75,42,28,.63],
	[2418,118,52,32,.68],[2464,150,58,29,.65],[2565,19,72,32,.66],
	[2510,66,52,29,.72],[2576,66,53,29,.72],[2615,42,51,26,.63],
	[2681,27,52,35,.72],[2643,58,47,30,.7],[2694,69,47,27,.69],
	[2764,23,54,35,.64],[2838,17,53,30,.64],[2897,46,43,29,.6],
	[2422,240,63,33,.86],[2384,283,46,28,.87],[2442,278,55,28,.78],
	[2570,213,43,29,.69],[2651,233,57,32,.76],[2684,210,43,29,.73],
	[2709,245,39,28,.7],[2302,314,42,32,.71],
	# Wishing tree. Individual fans around the hanging ribbons, no trunk motion.
	[1622,425,62,33,.92],[1590,441,38,20,.85],[1650,442,43,24,.84],
	[1540,474,41,26,.8],[1594,470,52,32,.88],[1645,474,38,25,.73],
	[1693,462,57,32,.91],[1708,489,47,23,.74],[1501,510,43,32,.86],
	[1545,520,50,30,.8],[1579,503,42,26,.75],[1640,510,46,25,.76],
	[1715,520,54,26,.88],[1751,555,43,32,.85],[1666,545,50,30,.87],
	[1620,545,45,29,.85],[1573,562,47,26,.78],[1694,563,44,25,.75],
	# Outer bank and eastern houses.
	[1968,465,45,34,.75],[1996,488,38,24,.66],
	[2415,453,60,37,.88],[2384,484,47,29,.84],[2440,484,53,31,.86],
	[2376,512,47,26,.78],[2464,506,45,26,.79],
	[2193,582,51,31,.78],[2161,603,43,26,.74],[2217,607,41,24,.72],
	[2267,559,46,32,.76],[2259,595,42,25,.74],[2302,586,30,23,.72],
	[2612,519,40,33,.74],[2598,544,41,24,.72],[2708,550,52,32,.79],
	[2691,578,43,24,.71],[2733,573,39,23,.68],
	[2812,456,47,37,.82],[2780,503,52,32,.83],[2835,498,46,28,.86],
	[2777,545,49,30,.81],[2837,533,47,27,.76],[2888,436,42,33,.73],
	[2894,476,42,33,.7],[2877,580,50,28,.78],[2892,612,43,25,.72],
	[2442,760,50,29,.84],[2410,794,38,24,.74],[2461,796,51,28,.75],
	# From the forge to the east shrine. Stop at the garden fences.
	[1625,990,60,33,.86],[1572,1049,54,33,.82],[1650,1029,64,31,.86],
	[1618,1053,48,28,.81],[1754,993,43,29,.75],
	[1842,1277,47,32,.8],[1815,1323,47,28,.78],[1866,1316,43,29,.74],
	[1975,1318,58,36,.87],[2031,1298,66,38,.88],[2074,1319,50,32,.83],
	[1983,1373,65,37,.89],[2038,1354,54,34,.9],[2089,1360,57,33,.84],
	[1955,1423,62,32,.87],[2010,1406,59,33,.78],[2072,1393,59,34,.89],
	[2131,1404,47,38,.9],[2148,1280,53,30,.82],[2119,1316,43,28,.79],
	[2181,1314,43,29,.8],[2354,1082,39,31,.74],[2310,1115,44,25,.78],
	[2384,1121,39,18,.79],[2447,1238,26,17,.83],[2424,1270,42,28,.81],
	[2482,1275,38,22,.79],[2512,1336,39,26,.83],[2556,1309,37,26,.8],
	[2585,1352,49,30,.81],[2504,1341,35,26,.77],[2517,1382,54,31,.79],
	[2568,1402,49,32,.77],[2628,1302,29,16,.71],[2632,1326,33,26,.69],
	[2802,1223,29,21,.78],[2842,1243,33,22,.75],[2851,1274,46,23,.72],
	[1738,1469,48,30,.77],[1788,1543,55,33,.87],[1763,1587,58,32,.79],
	[1823,1589,43,28,.82],[2846,1464,62,34,.85],[2881,1500,58,33,.88],
	[2799,1501,53,28,.86],[2677,1496,57,33,.8],[2725,1528,60,35,.85],
	[2652,1532,33,29,.83],[2675,1574,48,28,.84],[2788,1574,51,30,.87],
	[2857,1606,67,34,.88],[2898,1593,42,29,.8],
]

# The last column indicates ivory petals. Keep the low flowering hedges,
# vegetable rows and the small flowers along fences out of the particle pool.
const FLOWERING := [
	[615,130,37,22,false],[602,149,32,21,false],[648,139,34,19,false],
	[689,366,34,20,true],[714,372,24,18,true],
	[1102,191,39,26,false],[1077,217,36,20,false],[1121,233,39,24,false],
	[1152,238,30,26,false],[2339,193,37,24,false],[2369,204,31,19,false],
	[2322,217,32,23,false],[2401,182,32,24,false],
	[2580,252,32,22,true],[2562,277,31,20,true],[2596,285,30,20,true],
	[2632,277,33,23,true],[2651,299,29,20,true],
	[2866,593,30,19,true],[2892,570,34,22,true],[2890,611,29,18,true],
	[2189,1429,33,22,true],[2173,1460,30,19,true],[2210,1452,31,20,true],
]
var _masks: Array[MeshInstance2D] = []
var _sources := []
var _rng := RandomNumberGenerator.new()
var _next := 0
var _lamps: MeshInstance2D
var _inn_lamps: MeshInstance2D

func _ready() -> void:
	if _background.texture.get_size() != SIZE or _background.centered:
		push_error("Town breeze skipped: check registration against the current art.")
		set_process(false)
		return
	scale = Vector2.ONE * ART_SCALE
	var flowers := []
	for bed: Array in FLOWERING:
		flowers.append([bed[0],bed[1],bed[2],bed[3],.74])
	_surface.shader = preload("street_canopy.gdshader")
	var leaves := _canopy("TreeTips", CROWNS, false)
	var blossoms := _canopy("Blossoms", flowers, true)
	var lamps := Lanterns.new()
	lamps.name = "Lanterns"
	lamps.scale = Vector2.ONE / ART_SCALE
	add_child(lamps)
	_lamps = lamps.get_node("PaperLights")
	_rng.seed = 230541
	_schedule()
	# At equal Z, the background always draws before paths, points and the walker.
	for depth in [4, 1, 2, 1]:
		var front := MeshInstance2D.new()
		front.texture = _background.texture
		front.scale = Vector2.ONE / ART_SCALE
		front.z_index = depth
		var ink := Outlines.new()
		ink.plane = _masks.size()
		var mat := ShaderMaterial.new()
		mat.shader = preload("crossing_branches.gdshader")
		mat.set_shader_parameter(&"detail",ink.build(front))
		mat.set_shader_parameter(&"leaves", leaves)
		mat.set_shader_parameter(&"flowers", blossoms)
		front.material = mat
		add_child(front)
		_masks.append(front)
	_update_wind()

func _canopy(label: String, clusters: Array, flowering: bool) -> ImageTexture:
	var tree := MeshInstance2D.new()
	tree.name = label
	tree.texture = _background.texture
	var grid := Vector2.ONE / (STEP * ART_SCALE)
	var weights := Image.create(ceili(SIZE.x*grid.x)+1,ceili(SIZE.y*grid.y)+1,false,Image.FORMAT_R8)
	tree.mesh = _build_leaf_mesh(weights,clusters,grid,SIZE)
	tree.material = _surface
	tree.set_instance_shader_parameter(&"flowering", 1.0 if flowering else 0.0)
	tree.show_behind_parent = true
	add_child(tree)
	return ImageTexture.create_from_image(weights)

func _candidates() -> Array[Dictionary]:
	var flowers := []
	for bed: Array in FLOWERING:
		var p := Vector2(bed[0],bed[1]) / ART_SCALE
		flowers.append([p.x,p.y,bed[2]*.24,34.,30.,bed[4],6])
	return _flower_candidates(flowers)

func _pick_source(event: Dictionary) -> void:
	if _sources.is_empty():
		_sources = FLOWERING.duplicate()
	var bed: Array = _sources.pop_at(_rng.randi_range(0,_sources.size()-1))
	var point := Vector2(bed[0],bed[1]) + Vector2(_rng.randf_range(-.48,.48)*bed[2], _rng.randf_range(-.32,.24)*bed[3])
	event.origin = point / ART_SCALE
	event.white = bed[4]
	event.angle = _rng.randf_range(0.,TAU)
	event.flower = _rng.randf() < .16

func _set_environment(enabled: bool) -> void:
	super._set_environment(enabled)
	if _inn_lamps != null: _inn_lamps.visible = enabled

func _advance_petals(delta: float) -> void:
	# Reassign only on takeoff. In-flight petals can cross the loop boundary.
	for i in _events.size():
		if fposmod(_events[_next].t - _petal_time,CYCLE) > delta:
			break
		_pick_source(_events[_next])
		_next = (_next + 1) % _events.size()

func attach_inn_lights(front: MeshInstance2D) -> void:
	# Draw the paper glow just above the painted inn on either side of the alley.
	_inn_lamps = Lanterns.make_lights(Lanterns.INN)
	front.add_child(_inn_lamps)

func _update_wind() -> void:
	_surface.set_shader_parameter(&"phase",_time/CYCLE)
	_lamps.set_instance_shader_parameter(&"elapsed", _background.elapsed)
	if _inn_lamps != null:
		_inn_lamps.set_instance_shader_parameter(&"elapsed", _background.elapsed)
	for front in _masks:
		front.material.set_shader_parameter(&"phase", _time / CYCLE)

# Each branch passes a different side of the very same tree or pedestrian.
func show_lane(lane: String) -> void:
	if _masks.is_empty(): return
	_masks[Outlines.Layer.VILLAGERS].z_index = 5 if lane in ["r21", "r47"] else 1
	_masks[Outlines.Layer.UPPER_LANE].z_index = 4 if lane in ["r31", "r16"] else 1
	_masks[Outlines.Layer.LOWER_LANE].z_index = 4 if lane == "r60" else 2
