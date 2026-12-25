extends "res://scripts/map/qingheyuan/breeze.gd"
## Hepandaotian · traced against the half-scale view of the original artwork.
const PNG := Vector2(2896,1629)
const REFERENCE_SIZE := PNG * .5
const Boughs := preload("boughs.gd")
# Separate masses on the same tree leave its trunk and the path at rest.
const CROWNS := [
	# West grove, the trail from the river bend and the ruined yard.
	[40,28,55,27,.74], [93,18,47,24,.68], [135,34,41,20,.72],
	[177,15,50,20,.71], [209,28,38,21,.74], [77,80,50,32,.81],
	[150,82,44,32,.92], [210,76,34,24,.86], [41,106,59,33,.76],
	[201,147,51,29,.95], [149,163,37,23,.9], [247,129,30,20,.85],
	[173,128,24,18,.91], [21,160,51,31,.84], [67,180,43,22,.75],
	[36,214,47,27,.74], [68,246,37,23,.86], [119,287,49,24,.89],
	[36,305,46,25,.86], [89,330,51,29,.91], [34,383,45,31,.87],
	[102,377,57,27,.94], [61,415,51,26,.92], [174,401,25,19,.89],
	[219,282,43,27,.95], [195,304,35,24,.89], [249,296,29,21,.92],
	[346,272,41,22,.87], [294,428,24,16,.9], [427,299,39,24,.93],
	[431,381,21,16,.82], [470,382,30,20,.9], [300,218,34,21,.9],
	[247,239,31,17,.9], [307,63,34,22,.86], [386,109,41,23,.92],
	[391,158,30,19,.87], [456,163,39,24,.9], [493,158,37,24,.95],
	[516,142,34,21,.83], [404,23,52,27,.8], [455,45,47,23,.84],
	[533,21,62,27,.77], [589,88,42,24,.93], [648,87,49,27,.87],
	[691,99,33,21,.88], [711,131,35,19,.87], [758,139,24,15,.82],
	# Great tree and the north path, including the small trees at N02.
	[570,237,40,24,.94], [624,202,43,25,.91], [505,234,31,19,.89],
	[565,308,31,19,.84], [718,223,51,31,.98], [676,249,52,28,.92],
	[646,278,44,28,.91], [705,260,38,24,.88], [762,248,54,29,.97],
	[795,264,35,23,.98], [811,285,25,17,.98], [757,304,27,14,.79],
	[649,10,31,14,.71], [736,31,61,27,.88], [804,68,46,21,.92],
	[864,76,39,23,.94], [881,123,24,15,.83], [915,104,26,17,.87],
	[913,39,25,17,.82], [820,175,28,17,.88], [896,178,43,23,.88],
	[877,254,46,26,.96], [917,286,24,15,.84], [875,329,30,19,.93],
	# East hillside and riverbank.
	[970,23,32,20,.78], [1026,39,47,27,.84], [1071,18,43,19,.74],
	[1128,53,50,27,.8], [1183,33,52,30,.82], [1236,53,47,29,.9],
	[1283,15,47,23,.77], [1345,17,49,24,.72], [1321,90,40,22,.86],
	[1079,98,39,21,.88], [1124,118,40,24,.94], [1176,133,34,21,.89],
	[1162,212,37,23,.96], [1264,225,48,24,.93], [1334,172,42,24,.83],
	[1404,177,52,27,.89], [1421,218,34,24,.82], [1406,247,33,17,.87],
	[1324,271,45,23,.91], [1416,331,32,20,.82], [1298,346,30,20,.9],
	[1241,373,33,22,.86], [1405,379,26,17,.83], [1346,473,25,18,.92],
	[1411,470,42,31,.9], [1307,557,39,23,.94], [1291,574,33,17,.88],
	[1405,572,24,14,.76], [1121,587,57,30,.96], [1019,657,26,15,.86],
	[870,626,54,27,.94], [799,660,28,18,.89],
	[342,659,44,25,.54], [658,670,39,22,.52], [823,427,26,18,.79],
	[644,450,33,19,.88], [587,502,54,29,.97], [435,629,40,23,.92],
	[333,614,24,17,.88], [253,554,53,33,.96], [153,541,53,27,.96],
	[35,610,39,23,.89], [73,669,36,21,.87], [33,684,31,23,.79],
	# Near side of the river.
	[99,788,55,26,.9], [183,780,42,24,.75], [303,784,35,22,.82],
	[367,769,56,32,.93], [455,777,45,26,.89], [542,779,57,28,.87],
	[762,791,43,24,.8], [843,785,53,27,.84], [949,794,49,20,.74],
	[1044,781,28,18,.86], [1214,786,51,27,.91], [1319,746,62,30,.95],
	[1416,681,48,32,.91],
]
# x, y, radii and bloom colour. Only flowering shrubs can release petals.
const BEDS := [
	[271,160,23,13,true], [110,236,18,12,true], [203,357,22,14,false],
	[151,424,35,22,false], [34,488,30,17,true], [210,596,34,20,false],
	[99,692,36,21,false], [548,621,19,12,false], [325,28,25,16,false],
	[451,212,33,22,false], [610,124,24,15,false], [665,143,16,10,true],
	[649,339,21,12,false], [760,343,21,15,false], [755,365,21,13,false],
	[861,210,20,12,true], [923,210,16,11,false], [949,224,24,13,true],
	[962,47,24,16,false], [949,67,19,12,false], [1155,97,22,13,true],
	[1287,51,25,14,false], [1376,241,22,13,true], [1388,293,34,21,false],
	[1339,383,22,14,true], [1278,523,37,21,false], [949,403,19,12,false],
	[954,597,32,17,true], [946,616,21,13,false], [1420,753,31,20,false],
]

func _ready() -> void:
	if _background.texture.get_size() != PNG or _background.centered:
		push_warning("Hepandaotian foliage skipped: check the new background coordinates.")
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
		flowers.append([center.x, center.y, bed[2] * .6, 42., 33., bed[4], 4])
	return _flower_candidates(flowers)

# There are as many release slots as flower beds on this map. Redirect only
# repeat visits, retaining the shared lifetime, drift and random timing.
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
