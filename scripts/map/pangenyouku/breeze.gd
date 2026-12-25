extends "res://scripts/map/qingheyuan/breeze.gd"
## Leaf and flower centres measured at half resolution. Keep the stone,
## crystal facets, open water and central woody roots fixed.
const PNG := Vector2(2670,1780)
const REFERENCE_SIZE := Vector2(1335,890)
const Boughs := preload("boughs.gd")
const CROWNS := [
	# West wall, thin hanging shoots above the spring and the inner banks.
	[46,117,23,45,.74], [43,180,10,46,.89], [74,139,14,40,.76],
	[66,185,12,40,.91], [110,83,12,44,.87], [138,73,9,41,.83],
	[163,29,10,27,.76], [187,47,12,42,.83], [211,34,8,28,.81],
	[320,82,22,14,.64], [344,19,9,25,.71], [364,33,10,29,.81],
	[461,30,10,32,.85], [489,60,17,11,.58], [550,67,30,18,.77],
	[582,102,24,13,.74], [629,58,22,12,.75], [681,30,22,13,.71],
	[689,78,25,16,.77], [695,111,11,25,.85], [779,33,13,36,.79],
	[797,24,11,27,.66], [864,17,9,19,.72], [922,6,16,10,.66],
	[138,156,30,15,.7], [104,166,16,12,.69], [175,133,20,11,.57],
	[218,107,13,9,.54], [378,103,14,10,.58], [432,93,20,9,.65],
	[477,108,25,13,.78], [452,157,24,14,.78], [582,142,21,13,.71],
	[632,178,18,12,.68], [716,179,17,11,.64], [738,166,15,11,.68],
	[772,139,19,14,.62], [58,251,25,19,.7], [183,247,23,14,.68],
	[204,256,10,18,.76], [269,266,18,13,.7], [290,312,26,16,.77],
	# Ledges beside the central root. Flex only the sprigs, including the ones on R14.
	[467,230,24,17,.82], [467,250,16,16,.74], [538,199,18,13,.76],
	[560,197,17,10,.69], [594,208,22,10,.7], [610,235,19,11,.81],
	[661,199,17,8,.74], [686,205,13,9,.8], [740,220,26,16,.79],
	[765,245,21,13,.68], [752,271,11,19,.74], [792,299,21,12,.66],
	[411,292,25,10,.64], [466,303,23,16,.75], [489,322,18,13,.7],
	[560,285,16,10,.64], [581,270,11,7,.67], [622,331,15,10,.74],
	[602,373,15,11,.66], [617,394,10,14,.75], [642,354,10,14,.72],
	[550,504,16,15,.76], [553,533,9,28,.81], [397,568,22,15,.8],
	[418,607,24,15,.82], [409,629,12,16,.76], [487,649,17,11,.74],
	[514,668,24,13,.69], [630,659,24,14,.72], [687,514,22,16,.8],
	[627,546,26,17,.65], [599,572,20,11,.66], [749,415,25,17,.71],
	[795,407,23,11,.65], [814,469,21,13,.8], [689,584,20,12,.76],
	[734,605,22,12,.66], [794,699,18,11,.68], [699,766,29,22,.81],
	# Broken stone bridge, west entrance and south wall.
	[43,346,21,12,.7], [47,393,27,17,.82], [91,393,32,18,.76],
	[119,383,28,17,.8], [117,423,13,28,.82], [155,354,24,15,.8],
	[34,471,25,17,.68], [36,491,12,22,.73], [204,446,15,16,.69],
	[202,480,28,24,.84], [138,518,31,19,.81], [74,536,27,20,.74],
	[104,575,31,18,.74], [132,592,21,11,.69], [48,646,27,14,.8],
	[96,626,41,22,.7], [120,653,26,22,.8], [125,696,15,34,.82],
	[32,701,13,29,.77], [90,795,27,12,.73], [66,826,32,19,.78],
	[129,840,28,21,.77], [185,738,31,14,.75], [207,763,20,22,.82],
	[241,811,33,16,.76], [238,845,24,19,.7], [252,725,17,11,.69],
	[330,664,22,11,.62], [350,732,35,23,.85], [385,707,16,14,.69],
	[368,768,14,14,.7], [339,835,26,16,.79], [445,806,21,15,.75],
	[469,776,18,12,.73], [542,787,18,13,.74], [592,790,24,16,.66],
	[581,847,33,22,.83], [649,820,25,15,.74], [713,857,40,21,.78],
	# Eastern cavern, fern tips above the pool and the crystal shore.
	[1096,44,13,40,.83], [1113,51,11,27,.7], [1188,29,22,16,.73],
	[1181,75,9,39,.85], [1203,56,13,25,.68], [1260,143,12,39,.88],
	[1292,158,12,32,.77], [1170,211,28,20,.84], [1201,198,27,21,.78],
	[1214,173,20,18,.75], [1163,249,13,23,.84], [1241,280,23,16,.72],
	[1259,311,24,18,.78], [1290,336,14,20,.8], [1052,296,31,15,.78],
	[1037,306,18,11,.75], [1148,329,20,14,.68], [1162,375,27,15,.75],
	[927,350,21,14,.65], [977,370,21,10,.68], [884,408,17,11,.79],
	[876,447,21,14,.73], [888,472,18,13,.65], [945,455,13,11,.62],
	[1077,457,25,14,.76], [1110,467,22,19,.79], [1190,450,21,14,.69],
	[1248,486,22,15,.72], [1280,507,22,14,.73], [1310,533,21,15,.77],
	[951,524,27,15,.76], [986,533,26,17,.8], [883,593,25,15,.72],
	[925,600,33,19,.7], [924,635,24,13,.75], [788,785,16,10,.71],
	[870,797,20,11,.65], [940,850,31,17,.81], [982,868,23,14,.77],
	[1045,807,22,12,.66], [1080,823,32,22,.8], [1121,800,21,16,.75],
	[1184,793,26,14,.69], [1226,830,19,13,.74], [1291,691,21,15,.79],
	[1184,696,22,12,.65],
]
# Pink and white flower heads, away from cave walls and water.
const BEDS := [
	[145,149,19,11,true], [544,54,23,11,true], [650,51,18,12,false],
	[447,153,18,13,true], [818,295,19,12,false], [1197,169,23,19,false],
	[1060,273,19,11,true], [286,306,18,12,false], [474,296,23,15,true],
	[55,366,23,11,true], [146,490,29,19,false], [107,569,18,13,false],
	[475,669,20,12,true], [623,658,18,12,false], [627,533,18,13,false],
	[804,402,20,12,false], [701,574,16,10,false], [878,601,18,11,true],
	[949,587,23,16,false], [998,493,19,12,false], [1258,703,20,14,true],
	[1116,792,19,12,true], [895,796,16,11,false], [699,846,24,15,false],
	[468,765,13,10,false], [450,795,15,11,true], [345,826,16,9,true],
	[242,847,20,15,false],
]

func _ready() -> void:
	if _background.texture.get_size() != PNG or _background.centered:
		push_warning("Pangenyouku foliage skipped: check the new background coordinates.")
		set_process(false)
		return
	scale = Vector2.ONE * ART_SCALE
	# Match the seven-pixel mesh grid, including its outer gutter.
	var weights := Image.create(385, 258, false, Image.FORMAT_R8)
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
