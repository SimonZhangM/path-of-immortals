extends "res://scripts/map/qingheyuan/breeze.gd"
## Coordinates below refer to a 1394 x 784 overview of the existing village PNG.
const PNG := Vector2(2787,1568)
const REFERENCE_SIZE := Vector2(1394,784)
const Boughs := preload("boughs.gd")
const CROWNS := [
	# Gate, forest edge and vegetable garden.
	[15,14,28,18,.74], [46,24,26,18,.82], [75,14,31,20,.83],
	[98,30,27,19,.88], [115,19,27,13,.8], [16,75,31,20,.78],
	[76,107,29,19,.87], [105,96,25,17,.81], [99,73,29,16,.78],
	[139,60,28,21,.78], [166,50,24,15,.89], [186,67,30,17,.86],
	[174,12,32,18,.72], [226,10,34,16,.72], [222,80,14,10,.76],
	[256,131,22,14,.83], [220,152,25,13,.81], [291,165,23,15,.79],
	[13,142,32,21,.79], [54,156,32,23,.87], [16,185,26,19,.74],
	[73,203,43,19,.87], [22,216,29,20,.8], [65,237,24,18,.76],
	[173,210,21,15,.78], [192,223,22,14,.73], [25,311,39,18,.92],
	[49,327,26,18,.74], [8,341,23,15,.82],
	# Western bamboo. Separate long tips and lower fans, taper before the fence.
	[150,266,12,15,.99], [184,265,16,13,1.], [193,277,15,16,.96],
	[132,284,17,13,.95], [153,281,17,18,.93], [168,295,16,16,.94],
	[203,292,17,16,.96], [219,287,15,12,.88], [116,307,19,14,.99],
	[143,309,18,14,.93], [175,308,21,13,.91], [157,325,19,15,.78],
	[189,316,16,10,.83], [129,323,13,10,.76],
	# Flowering lane, village well and fruit trees.
	[262,268,28,16,.85], [244,278,19,14,.81], [295,252,21,14,.74],
	[307,238,24,13,.85], [330,244,17,13,.84], [338,203,22,14,.77],
	[383,195,17,10,.63], [413,241,16,12,.86], [373,305,24,17,.75],
	[408,289,12,10,.7], [426,310,19,17,.91], [409,322,13,10,.79],
	[450,330,10,7,.68], # N04, just the leaf tips above the fence.
	[438,214,21,15,.78], [466,190,25,17,.79], [488,163,25,15,.86],
	[530,294,19,14,.8], [552,257,21,17,.75], [571,249,22,14,.85],
	[581,262,15,9,.72], [605,155,17,12,.7], [618,198,25,16,.9],
	[636,208,18,11,.8], [762,316,17,11,.8], [738,142,19,12,.76],
	# Pines over the north road, then the trees on either side of the ridge.
	[299,66,25,18,.8], [340,37,20,13,.84], [326,55,24,16,.94],
	[364,58,24,14,.86], [382,75,25,15,.94], [394,99,19,13,.72],
	[298,119,22,11,.68], [423,107,20,13,.8], [450,96,25,18,.89],
	[466,120,20,12,.79], [381,11,32,16,.71], [474,46,23,15,.76],
	[514,31,29,15,.81], [543,19,24,15,.86], [563,64,21,15,.79],
	[655,58,23,15,.73], [677,40,23,14,.74], [702,58,23,16,.78],
	[735,98,28,15,.92], [751,79,25,18,.88], [758,65,18,13,.77],
	[726,29,28,14,.73], [783,48,21,15,.85], [808,33,28,18,.84],
	[903,192,30,19,.85], [923,160,27,20,.78], [996,173,25,18,.81],
	[1046,71,26,16,.82], [1067,82,25,14,.84], [1119,76,25,19,.85],
	[1135,61,21,14,.78], [1060,117,23,17,.83], [1084,111,22,17,.92],
	[1117,129,21,15,.8], [1131,140,19,17,.82], [1200,117,23,16,.77],
	# Behind the drying racks, white hedges and the gnarled tree above the chest.
	[558,369,30,18,.81], [476,382,26,15,.72], [412,384,12,10,.76],
	[329,445,20,14,.79], [355,449,24,16,.85], [342,472,18,12,.77],
	[404,489,24,14,.75], [367,523,21,17,.75], [384,541,25,16,.83],
	[118,411,33,19,.82], [89,428,22,16,.72], [153,428,33,17,.84],
	[32,443,20,18,.84], [131,462,26,15,.81], [161,470,23,15,.86],
	[175,486,27,17,.83], [199,491,20,13,.94], [99,504,29,16,.89],
	[124,506,32,20,.87], [72,529,24,20,.86], [157,534,21,18,.89],
	[182,525,27,13,.89], [216,537,35,20,.98], [200,553,21,13,.92],
	[106,571,20,16,.73], [57,581,27,16,.7], [19,604,28,17,.88],
	[82,615,22,16,.67], [162,613,25,17,.77], [33,752,29,20,.74],
	[101,761,37,19,.73], [136,747,28,13,.78],
]
# Pink and white bloom tips. Use the shared local random stream and 32 s loop.
const BEDS := [
	[120,226,17,14,true], [188,338,25,15,false], [241,430,12,10,false],
	[311,268,18,15,false], [334,260,21,17,false], [354,279,24,16,false],
	[431,53,21,16,false], [626,36,17,13,false], [979,114,10,7,false],
	[1036,131,23,14,false], [1205,178,15,11,false], [43,540,15,13,false],
	[66,641,14,11,false], [139,675,15,13,true], [159,727,21,13,false],
	[188,741,14,10,true], [198,604,17,12,false], [285,587,16,12,true],
	[312,566,21,14,true], [322,541,17,11,true], [382,516,13,11,false],
]

func _ready() -> void:
	if _background.texture.get_size() != PNG or _background.centered:
		push_warning("Baishacun foliage skipped: check the new background coordinates.")
		set_process(false)
		return
	scale = Vector2.ONE * ART_SCALE
	# Match the seven-pixel mesh grid, including its outer gutter.
	var weights := Image.create(401, 227, false, Image.FORMAT_R8)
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
