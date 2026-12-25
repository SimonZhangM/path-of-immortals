extends "res://scripts/map/qingheyuan/breeze.gd"
## Traced on the half-size overview. Drift only the outer leaf clusters.
const PNG := Vector2(2896,1629)
const REFERENCE_SIZE := Vector2(1448,814.5)
const Boughs := preload("boughs.gd")
const CROWNS := [
	# Western rim and entrance
	[20,14,37,19,.78], [76,24,42,22,.84], [115,21,34,18,.73],
	[38,57,43,23,.87], [89,47,49,26,.81], [151,66,45,24,.76],
	[11,79,40,25,.89], [136,89,37,19,.78], [98,142,33,19,.84],
	[146,130,33,21,.73], [188,161,20,13,.87], [41,198,34,15,.81],
	[17,239,28,19,.76], [42,271,46,19,.89], [36,308,41,25,.78],
	[84,333,33,16,.84], [9,343,40,23,.73], [104,354,39,20,.87],
	[132,340,30,17,.81], [167,361,36,19,.76], [93,379,43,24,.89],
	[154,383,39,22,.78], [186,396,28,17,.84], [69,433,37,21,.73],
	[145,435,31,18,.87], [119,478,39,23,.81], [164,504,24,18,.76],
	[25,552,40,24,.89], [71,585,32,21,.78], [22,601,44,25,.84],
	[109,580,32,17,.73], [119,611,46,19,.87], [32,665,36,20,.81],
	[137,593,14,10,.62], # Low sprig in front of N22.
	[94,642,29,19,.76], [186,536,26,17,.89], [289,583,38,21,.78],
	[215,800,35,18,.84], [263,766,34,21,.73], [331,786,46,24,.87],
	[406,803,42,18,.81],
	# Old canopy over the herb sign and the north trail
	[244,49,39,19,.78], [277,22,27,19,.84], [275,44,38,19,.73],
	[307,7,41,17,.87], [240,123,24,16,.81], [267,144,31,16,.76],
	[384,19,43,21,.89], [415,33,37,19,.78], [393,76,31,16,.84],
	[321,153,23,16,.73], [385,158,36,19,.87], [350,190,30,16,.81],
	[416,200,29,17,.94], [445,175,31,19,.91], [478,165,30,18,.78],
	[502,174,26,18,.84], [457,192,29,19,.73], [491,188,27,17,.87],
	[515,199,24,17,.96], [496,231,33,17,.76], [476,272,27,19,.89],
	[522,302,25,15,.78], [432,321,19,18,.84], [491,62,43,24,.73],
	[535,39,44,22,.87], [542,65,41,23,.81], [595,75,32,19,.76],
	[586,116,33,19,.89], [618,129,29,16,.78], [556,168,24,17,.84],
	[671,70,30,22,.73], [680,169,35,18,.87], [712,186,34,20,.81],
	[723,205,26,16,.76], [631,194,38,18,.89], [658,213,42,19,.78],
	[610,305,22,13,.84], [218,261,27,16,.73],
	# Blossoming terrace and the little tree near the cascade
	[322,311,35,18,.78], [293,330,36,19,.84], [353,327,41,21,.73],
	[380,345,26,15,.87], [184,288,32,21,.81], [184,222,23,19,.76],
	[306,423,35,16,.89], [335,432,30,14,.78], [368,397,26,16,.84],
	[410,395,31,20,.73], [396,372,25,17,.87], [447,404,28,17,.81],
	[467,432,31,17,.76], [359,474,24,15,.89], [240,479,36,21,.78],
	[499,492,30,17,.84], [421,557,28,17,.73], [571,445,27,17,.87],
	[585,399,23,13,.81], [620,369,29,16,.76], [638,385,21,15,.89],
	[606,482,22,13,.78], [767,352,16,11,.93], [769,374,20,14,.92],
	[761,388,22,12,.87], [780,396,24,13,.81], [807,497,20,12,.76],
	[857,445,30,17,.89], [883,411,29,15,.78], [564,568,27,14,.84],
	[516,730,30,18,.73], [556,680,40,22,.87], [588,664,40,22,.81],
	[604,693,32,18,.76], [656,632,42,23,.89], [694,661,41,25,.78],
	[763,657,45,23,.84], [723,680,42,27,.73], [800,690,38,22,.87],
	[813,715,36,20,.81], [843,708,28,17,.76], [765,751,36,18,.89],
	[676,762,42,24,.78], [884,787,49,27,.84], [955,771,44,25,.73],
	# East bank, cave and deposits
	[716,11,28,14,.78], [751,29,27,16,.84], [761,85,24,16,.73],
	[858,14,24,15,.87], [1016,40,33,18,.81], [1083,14,43,21,.76],
	[1155,16,41,20,.89], [1139,43,29,19,.78], [1234,14,42,22,.84],
	[1289,39,37,24,.73], [1218,53,38,21,.87], [1323,26,28,16,.81],
	[1440,48,31,20,.76], [1409,98,37,20,.89], [1374,125,44,21,.78],
	[1309,170,36,22,.84], [1351,150,33,20,.73], [1380,161,39,18,.87],
	[1411,176,37,18,.81], [1308,215,34,20,.76], [1321,263,28,19,.89],
	[1364,256,39,19,.78], [1402,235,40,20,.84], [1434,319,23,15,.73],
	[1180,311,25,23,.87], [1238,282,29,20,.81], [1260,309,32,19,.76],
	[1203,358,21,14,.89], [1234,339,33,21,.78], [1299,334,30,21,.84],
	[1321,359,30,16,.73], [1103,280,22,16,.87], [1394,439,34,19,.81],
	[1432,458,31,21,.76], [1303,483,36,20,.89], [1411,497,37,23,.78],
	[1272,498,30,17,.84], [1368,527,43,21,.73], [1390,566,37,22,.87],
	[1426,590,41,20,.81], [1405,610,30,18,.76], [1419,693,38,24,.89],
	[996,393,40,21,.78], [961,427,35,19,.84], [1024,420,42,21,.73],
	[1066,393,35,18,.87], [837,527,35,20,.81], [888,512,36,20,.76],
	[908,538,39,21,.89], [824,558,49,26,.78], [874,549,41,22,.84],
	[837,607,46,22,.73], [904,586,39,21,.87], [911,613,41,22,.81],
	[923,646,38,23,.76], [847,681,28,17,.89], [1157,574,32,18,.78],
	[1193,600,31,16,.84], [1293,627,38,22,.73], [1257,647,38,21,.87],
	[1253,710,31,18,.81], [1122,711,41,23,.76], [1086,740,39,18,.89],
	[1134,749,46,22,.78], [1176,787,43,23,.84], [1347,751,31,21,.73],
	[1372,783,33,19,.87], [548,262,39,20,.68], [1165,451,49,22,.67],
	[1184,367,27,17,.68], [970,614,37,21,.64], [880,708,22,18,.66],
	[1266,185,23,15,.73], [1174,183,25,17,.87],
	# Near-side tips at N11, N12, N13, N16 and the path to N15.
	[173,114,18,14,.79], [182,96,16,14,.75], [611,126,17,12,.84],
	[893,414,17,11,.73], [1236,651,14,12,.74], [1239,668,15,11,.78],
	[949,640,18,13,.76],
]
const BEDS := [
	[268,277,28,16,true], [288,169,21,13,true], [214,186,17,10,true],
	[516,356,19,15,true], [361,400,22,15,false], [396,374,22,14,false],
	[425,399,22,16,false], [409,434,14,10,false], [451,517,21,13,true],
	[376,489,14,12,false], [540,469,13,11,false], [623,246,16,10,true],
	[972,508,22,15,true], [1027,530,32,18,true], [1093,435,27,17,true],
	[1109,581,16,11,true], [1303,610,26,14,false], [1287,631,29,16,false],
	[1249,650,23,15,false], [1262,662,17,10,false], [1036,648,14,10,false],
]

func _ready() -> void:
	if _background.texture.get_size() != PNG or _background.centered:
		push_warning("Xiyuanyaopo foliage skipped: check the new background coordinates.")
		set_process(false)
		return
	scale = Vector2.ONE * ART_SCALE
	# Match the seven-pixel mesh grid, including its outer gutter.
	var weights := Image.create(417, 236, false, Image.FORMAT_R8)
	_surface.shader = preload("res://scripts/map/qingheyuan/foliage.gdshader")
	var foliage := MeshInstance2D.new()
	foliage.name = "LeafClusters"
	foliage.mesh = _crowns(weights)
	foliage.material = _surface
	foliage.texture = _background.texture
	foliage.show_behind_parent = true
	add_child(foliage)
	_schedule()
	var front := MeshInstance2D.new()
	front.name = "NearBranches"
	front.texture = _background.texture
	front.scale = Vector2.ONE / ART_SCALE
	# Above the actor (3), before the Alt nameplates at the same drawing depth.
	front.z_index = 4
	_branches.shader = preload("res://scripts/map/qingheyuan/branch.gdshader")
	_branches.set_shader_parameter(&"detail", Boughs.new().build(front))
	_branches.set_shader_parameter(&"flexibility", ImageTexture.create_from_image(weights))
	front.material = _branches
	add_child(front)
	_update_wind()

func _update_wind() -> void:
	_surface.set_shader_parameter(&"phase", _time / CYCLE)
	_branches.set_shader_parameter(&"phase", _time / CYCLE)

func _crowns(flex: Image) -> ArrayMesh:
	var masses := CROWNS.duplicate()
	for bed: Array in BEDS:
		masses.append([bed[0], bed[1], bed[2], bed[3], .66])
	return _build_leaf_mesh(flex, masses, PNG / REFERENCE_SIZE / (STEP * ART_SCALE), PNG)

func _candidates() -> Array[Dictionary]:
	var flowers := []
	for bed: Array in BEDS:
		var center := Vector2(bed[0], bed[1]) * PNG / REFERENCE_SIZE / ART_SCALE
		flowers.append([center.x, center.y, bed[2] * .6, 42., 33., bed[4], 7])
	return _flower_candidates(flowers)

# Cover each bed at least once without adding more petals to the loop.
func _schedule() -> void:
	super._schedule()
	var remaining := BEDS.duplicate()
	var repeats: Array[Dictionary] = []
	for e in _events:
		var at: Vector2 = e.origin * ART_SCALE * REFERENCE_SIZE / PNG
		var index := remaining.find_custom(func(b: Array) -> bool:
			return b[4] == e.white and absf(at.x - b[0]) <= b[2] and absf(at.y - b[1]) <= b[3])
		if index < 0:
			repeats.append(e)
		else:
			remaining.remove_at(index)
	for e in repeats:
		if remaining.is_empty():
			break
		var index := remaining.find_custom(func(b: Array) -> bool: return b[4] == e.white)
		var bed: Array = remaining.pop_at(maxi(index, 0))
		e.origin = Vector2(bed[0], bed[1]) * PNG / REFERENCE_SIZE / ART_SCALE
		e.white = bed[4]
