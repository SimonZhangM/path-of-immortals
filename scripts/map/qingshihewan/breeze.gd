extends "res://scripts/map/qingheyuan/breeze.gd"
## Coordinates below refer to a 1383 x 790 overview of the river bend.
const PNG := Vector2(2765,1580)
const REFERENCE_SIZE := Vector2(1383,790)
const Boughs := preload("boughs.gd")
const CROWNS := [
	# West cliffs, shrine and upper falls
	[12,44,17,13,.65], [40,46,22,13,.83], [72,48,19,17,.83],
	[108,89,26,13,.83], [140,117,19,12,.83], [139,17,24,13,.83],
	[173,18,20,17,.83], [202,33,24,16,.83], [235,56,25,15,.83],
	[268,75,29,18,.83], [311,88,25,15,.83],
	[43,145,17,13,.83], [70,165,19,17,.83], [115,203,26,18,.83],
	[131,223,21,14,.83], [169,214,19,16,.83], [145,323,19,14,.83],
	[197,300,28,17,.83], [238,294,25,13,.83], [282,270,25,17,.83],
	[278,288,17,12,.83],
	# North ridge and the green and gold sprays across the river
	[339,37,26,15,.83], [355,19,20,15,.83], [375,38,19,16,.83],
	[394,56,23,14,.83], [349,124,24,17,.83], [378,145,24,15,.83],
	[410,138,22,16,.83], [437,136,17,13,.83], [414,171,22,16,.83],
	[439,186,20,13,.83], [463,114,24,16,.83], [475,126,24,11,.83],
	[490,152,21,15,.83], [510,178,18,13,.83], [541,158,23,17,.83],
	[537,145,12,10,.83],
	[518,194,14,11,.83], [516,204,16,9,.83], [552,201,20,14,.83],
	[575,219,19,13,.83], [485,245,23,15,.83], [519,277,28,18,.83],
	[563,256,18,14,.83], [399,296,22,16,.83], [427,364,25,18,.83],
	[451,348,18,16,.83], [449,369,22,14,.83],
	[600,119,13,7,.60], [622,168,14,11,.83], [651,141,16,13,.83],
	[667,156,14,11,.83], [668,197,19,13,.83], [679,212,20,15,.83],
	[707,175,24,15,.83], [727,186,18,14,.83], [737,209,19,14,.83],
	[674,241,18,15,.83], [837,199,23,14,.83], [854,187,20,17,.83],
	[879,200,16,12,.83],
	# Behind the old forest road to the eastern fields
	[565,18,24,13,.83], [610,21,24,15,.83], [667,44,16,13,.83],
	[738,8,21,14,.83], [819,33,20,12,.83], [849,38,19,13,.83],
	[881,14,30,15,.83], [906,35,26,16,.83], [972,15,20,15,.83],
	[980,69,20,14,.83], [966,90,25,14,.83], [1000,82,20,14,.83],
	[1019,121,24,15,.83], [1049,15,19,14,.83], [1075,51,14,13,.83],
	[1152,83,19,14,.83], [1168,35,20,15,.83], [1203,14,23,15,.83],
	[1239,133,22,16,.83], [1279,126,20,13,.83], [1305,83,26,17,.83],
	[1346,145,25,20,.83], [1277,167,21,17,.83], [1320,159,19,19,.83],
	[1109,157,23,14,.83], [1093,170,15,13,.83], [1146,172,19,16,.83],
	[1160,198,20,16,.83], [1138,217,17,13,.83], [1169,218,19,14,.83],
	[1199,286,25,16,.83], [1298,254,27,18,.83],
	# Spreading leaf tips and bamboo-like tufts on the cliff terraces
	[110,185,9,6,.90], [153,107,9,7,.88], [235,224,11,8,.89],
	[212,232,10,6,.78], [309,338,9,7,.83], [351,199,11,7,.83],
	[373,211,9,8,.83], [390,229,12,9,.83], [466,214,10,7,.86],
	[544,215,10,6,.88], [666,281,13,7,.83], [691,288,12,7,.83],
	[513,447,12,7,.83], [547,465,10,6,.83], [652,439,10,7,.83],
	[762,520,10,6,.83], [804,546,12,7,.83], [1133,597,10,6,.83],
	[1157,588,11,6,.83], [1218,568,9,7,.83],
	# Gorge, stone steps and the fork by the west bank
	[802,249,23,14,.83], [837,271,24,15,.83], [878,259,19,18,.83],
	[883,301,20,16,.83], [944,346,30,18,.83], [960,362,22,14,.83],
	[1016,401,25,14,.83], [973,448,20,16,.83], [954,460,18,13,.83],
	[866,453,18,14,.83], [883,465,15,12,.83], [811,484,23,15,.83],
	[837,465,22,15,.83], [851,496,23,14,.83],
	[549,366,17,14,.83], [523,354,17,12,.83], [432,424,22,16,.83],
	[548,403,20,14,.83], [577,380,19,14,.83], [589,410,18,11,.83],
	[639,365,15,13,.83], [687,413,28,20,.83], [711,365,22,16,.83],
	[730,419,24,18,.83], [791,388,25,18,.83], [790,324,21,13,.83],
	[604,461,17,12,.83], [607,479,15,11,.83], [629,500,18,15,.83],
	[668,477,19,12,.83], [671,488,21,13,.83], [711,531,20,15,.83],
	[761,540,13,10,.83],
	# Island groves, lower falls and southwest promontory
	[38,399,21,14,.83], [102,421,22,15,.83], [138,446,18,13,.83],
	[15,497,20,17,.83], [148,563,21,17,.83], [209,517,25,17,.83],
	[279,523,21,12,.83], [299,557,18,12,.83], [257,593,17,13,.83],
	[392,632,21,16,.83], [414,648,21,15,.83], [442,638,23,14,.83],
	[512,668,23,17,.83], [577,687,17,12,.83], [702,749,21,16,.83],
	[62,667,27,21,.83], [22,685,21,16,.83], [132,713,20,17,.83],
	[91,732,26,18,.83], [205,743,24,16,.83],
	# Far bank, the chest, the gold tree and the field path
	[861,662,26,18,.83], [890,648,21,19,.83], [906,678,17,13,.83],
	# South bank: the low spray at the rocks and three crowns above R28.
	[960,681,12,7,.76], [996,666,13,10,.74], [1018,652,16,11,.82], [1044,642,15,9,.81],
	[958,701,28,15,.83], [998,598,26,17,.83], [1024,614,22,16,.83],
	[1046,667,22,15,.83], [1075,679,13,10,.83], [1113,626,23,17,.83],
	[1128,651,19,14,.83], [1173,667,16,13,.83], [1191,660,15,12,.83],
	[1202,682,20,13,.83], [1159,688,15,10,.83], [1091,721,16,14,.83],
	[1065,715,16,14,.83], [1162,654,11,9,.62],
	[1120,519,25,17,.83], [1192,549,22,16,.83], [1179,569,20,13,.83],
	[1256,446,23,16,.83], [1215,614,21,15,.83], [1233,627,15,12,.83],
	[1207,626,23,11,.83], [1295,648,20,15,.83], [1363,581,17,13,.83],
]
# Pink and white bloom tips. Use the shared local random stream and 32 s loop.
const BEDS := [
	[186,94,11,11,false], [551,233,14,10,false], [535,313,12,10,false],
	[689,26,15,12,false], [705,233,10,8,false], [797,280,16,10,false],
	[777,345,18,12,false], [653,401,13,11,false], [659,376,9,7,false],
	[433,457,17,11,false], [463,478,14,10,false], [1210,140,16,9,false],
	[1215,61,8,6,false], [1358,301,17,13,false], [1296,586,18,14,false],
	[1130,571,7,6,false], [1137,640,9,6,false], [915,715,11,8,false],
	[589,745,17,12,false], [550,716,9,6,false], [316,597,10,8,false],
	[193,594,8,6,false], [924,313,16,9,true], [790,540,12,7,true],
	[1106,575,11,7,true],
]

func _ready() -> void:
	if _background.texture.get_size() != PNG or _background.centered:
		push_warning("Qingshihewan foliage skipped: check the new background coordinates.")
		set_process(false)
		return
	scale = Vector2.ONE * ART_SCALE
	# Match the seven-pixel mesh grid, including its outer gutter.
	var weights := Image.create(398, 229, false, Image.FORMAT_R8)
	_surface.shader = preload("res://scripts/map/qingheyuan/foliage.gdshader")
	var foliage := MeshInstance2D.new()
	foliage.name = "LeafClusters"
	foliage.mesh = _crowns(weights)
	foliage.material = _surface
	foliage.texture = _background.texture
	foliage.show_behind_parent = true
	add_child(foliage)
	_schedule()
	# Fade just the drawn dashes in the gaps under this grove.
	var path := _background.get_parent().get_node("Routes/R28_N26_N25") as MapRoute
	_path_mask.shader = preload("grove_path.gdshader")
	path.material = _path_mask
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
