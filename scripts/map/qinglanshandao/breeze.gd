extends "res://scripts/map/qingheyuan/breeze.gd"
## Qinglanshandao uses the same wind and petal timing as Qingheyuan. Positions
## below use the reference view, while branch contours use source pixels.
const PNG := Vector2(2787,1568)
const REFERENCE_SIZE := Vector2(1672,940)
const Boughs := preload("boughs.gd")
# Foliage and bloom tips traced in the overview. Last value controls flex.
const CROWNS := [
	# Waterfall ridge, from cloud line to bridge.
	[62,14,38,13,.63], [137,39,32,23,.67], [51,82,47,21,.75],
	[20,111,25,17,.64], [263,19,57,18,.74], [215,41,38,21,.70],
	[261,90,42,21,.76], [315,110,47,28,.74], [182,156,33,19,.69],
	[258,142,43,21,.93], [288,154,23,16,.82], [230,158,25,14,.83],
	[238,211,26,14,.78], [340,214,43,22,.85], [317,227,20,13,.67],
	[438,111,53,31,.78], [502,46,43,36,.70], [545,57,32,22,.68],
	[504,143,49,27,.91], [471,171,34,23,.8], [540,169,31,21,.94],
	[571,204,35,19,.75], [559,279,31,16,.69], [610,286,39,21,.87],
	[676,275,35,26,.8], [602,33,49,24,.83], [650,41,29,17,.8],
	# West path, southern hairpins and the high junction.
	[143,276,40,32,.72], [23,321,28,20,.85], [46,340,31,19,.85],
	[150,310,54,35,.9], [111,326,36,19,.8], [190,329,41,26,.91],
	[200,368,44,26,.75], [271,260,28,18,.81], [371,323,42,27,.84],
	[304,375,44,27,.94], [276,395,26,17,.84], [332,389,22,16,.88],
	[540,408,35,17,.86], [621,367,44,25,.92], [595,386,28,15,.89],
	[647,384,23,15,.8], [793,426,39,19,.95], [764,447,38,18,.9],
	[825,439,30,16,.84], [93,431,42,23,.82], [133,447,26,15,.78],
	[45,518,40,22,.72], [273,535,56,32,.88], [246,564,44,22,.84],
	[300,560,34,18,.9], [436,482,38,19,.9], [403,501,32,15,.89],
	[465,500,25,17,.93], [387,536,45,22,.72], [519,525,43,25,.9],
	[487,544,27,15,.8], [551,546,29,16,.91], [611,600,32,15,.69],
	# Gate gardens, cliff trail and eastern pine forest.
	[719,17,29,14,.68], [728,153,43,20,.84], [870,228,39,21,.89],
	[935,12,31,11,.67], [1068,32,38,21,.7], [1099,73,41,20,.84],
	[1169,122,40,19,.84], [1237,35,45,23,.75], [1201,206,49,23,.82],
	[1159,243,42,25,.89], [1188,263,40,21,.83], [1127,263,32,19,.9],
	[1083,241,28,17,.73], [784,284,45,23,.93], [742,303,26,16,.82],
	[820,300,30,15,.88], [936,350,28,18,.83], [898,409,34,18,.82],
	[977,376,36,23,.8], [1027,329,52,29,.96], [996,345,38,20,.86],
	[1075,353,45,22,.9], [1148,383,47,24,.82], [1405,100,46,21,.75],
	[1365,119,28,16,.69], [1493,150,37,19,.76], [1408,229,43,22,.9],
	[1384,245,26,16,.86], [1433,242,28,16,.78], [1497,249,34,16,.71],
	[1319,325,39,25,.9], [1283,348,31,18,.79], [1556,357,34,16,.72],
	[1513,389,33,19,.8], [1214,446,43,22,.9], [1282,499,30,17,.76],
	# Valley, cave rim and the two pines above the beach.
	[954,486,55,31,.8], [987,503,32,21,.8], [1068,532,39,22,.86],
	[1127,578,46,24,.94], [1094,590,35,15,.84], [1166,594,33,17,.81],
	[1027,657,44,27,.76], [1076,730,43,24,.82], [1135,774,27,14,.78],
	[1242,753,28,15,.95], [1222,764,19,13,.83], [1268,798,37,17,.94],
	[1241,810,21,13,.85], [1291,811,23,13,.88], [1096,842,43,21,.8],
	[1151,851,40,17,.82], [698,606,57,27,.81], [796,615,50,26,.78],
	[621,680,48,25,.92], [669,716,45,22,.9], [644,745,40,21,.88],
	[742,656,50,31,.85], [788,671,32,19,.76], [845,757,52,27,.87],
	[817,848,65,32,.81], [935,798,36,21,.72], [982,871,46,22,.81],
	[863,898,46,25,.73], [610,839,56,27,.82], [546,790,40,28,.76],
	[142,646,57,31,.72], [211,679,60,34,.83], [253,738,40,22,.72],
	[339,762,54,29,.89], [401,812,41,24,.75], [74,805,42,19,.71],
	[249,819,63,26,.82], [472,858,48,26,.86], [555,908,53,24,.78],
]
# Actual pink blossom tips, in the same reference view as the crowns.
const BEDS := [
	[328,180,31,21,false], [429,331,29,22,false], [347,560,32,19,false],
	[779,178,24,22,false], [810,173,30,24,false], [1115,146,38,22,false],
	[1464,265,21,15,false], [931,386,22,15,false], [668,652,21,14,false],
	[822,700,27,21,false], [826,802,21,13,false], [666,825,25,16,false],
	[644,858,18,15,false],
]

var _tips := ShaderMaterial.new()
var _near_path: Curve2D
var _far_path: Curve2D
var _near_bounds := Rect2()
var _foreground: MeshInstance2D

func _ready() -> void:
	if _background.texture.get_size() != PNG or _background.centered:
		push_warning("Qinglanshandao foliage skipped: check the new background coordinates.")
		set_process(false)
		return
	# Read the current feet position after MapScreen advances the traveller.
	process_priority = 1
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
	var flex := ImageTexture.create_from_image(weights)
	_foreground = _layer("NearBranches", Boughs.new(), _branches, flex)
	var tips := _layer("PineTips", Boughs.Tips.new(), _tips, flex)
	tips.position = Vector2(21., -3.5) / ART_SCALE
	var layout := _background.get_parent()
	_near_path = layout.get_node("Routes/R04_N04_N05").curve
	_far_path = layout.get_node("Routes/R38_N05_N37").curve
	_near_bounds = Rect2(_near_path.get_point_position(0), Vector2.ZERO)
	for p in _near_path.get_baked_points():
		_near_bounds = _near_bounds.expand(p)
	_near_bounds = _near_bounds.grow(2.)
	layout.child_entered_tree.connect(_on_child_entered)
	var existing := layout.get_node_or_null("MapPlayer")
	if existing != null:
		_on_child_entered(existing)
	_update_wind()

func _layer(label: String, contours: RefCounted, surface: ShaderMaterial, flex: Texture2D) -> MeshInstance2D:
	var part := MeshInstance2D.new()
	part.name = label
	part.texture = _background.texture
	part.scale = Vector2.ONE / ART_SCALE
	part.z_index = 4
	surface.shader = preload("res://scripts/map/qingheyuan/branch.gdshader")
	surface.set_shader_parameter(&"detail", contours.build(part))
	surface.set_shader_parameter(&"flexibility", flex)
	part.material = surface
	add_child(part)
	return part

func _on_child_entered(child: Node) -> void:
	if child is MapPlayer and child.name == &"MapPlayer":
		_walker = child
		_last_walker = _walker.transform
		_sync_processing()
		_update_actor()

func _update_actor() -> void:
	# Classify the current step along the two authored paths, in either
	# direction. At their junction the actor is already clear of the tree.
	var feet := _walker.position
	var on_near_path := false
	if _near_bounds.has_point(feet):
		on_near_path = (feet.distance_squared_to(_near_path.get_closest_point(feet))
			< feet.distance_squared_to(_far_path.get_closest_point(feet)))
	# The background draws before MapPlayer at equal depth. Both settings
	# leave the branches above the lower layers for dots and route dashes.
	var depth := 3 if on_near_path else 4
	if _foreground.z_index != depth:
		_foreground.z_index = depth

func _update_wind() -> void:
	_surface.set_shader_parameter(&"phase",_time/CYCLE)
	_branches.set_shader_parameter(&"phase",_time/CYCLE)
	_tips.set_shader_parameter(&"phase",_time/CYCLE)

func _crowns(flex: Image) -> ArrayMesh:
	var masses := CROWNS.duplicate()
	for bed: Array in BEDS:
		masses.append([bed[0], bed[1], bed[2], bed[3], .66])
	return _build_leaf_mesh(flex, masses, PNG / REFERENCE_SIZE / (STEP * ART_SCALE), PNG)

func _candidates() -> Array[Dictionary]:
	var flowers := []
	for bed: Array in BEDS:
		var center := Vector2(bed[0], bed[1]) * PNG / REFERENCE_SIZE / ART_SCALE
		flowers.append([center.x, center.y, bed[2] * .6, 42., 33., bed[4], 8])
	return _flower_candidates(flowers)

# Keep the timing selected by the shared wind. For any missed blossom,
# reassign one duplicate release from a different tree.
func _schedule() -> void:
	super._schedule()
	var remaining := BEDS.duplicate()
	var repeats: Array[Dictionary] = []
	for e in _events:
		var at: Vector2 = e.origin * ART_SCALE * REFERENCE_SIZE / PNG
		var index := remaining.find_custom(func(b: Array) -> bool:
			return absf(at.x - b[0]) <= b[2] and absf(at.y - b[1]) <= b[3])
		if index < 0:
			repeats.append(e)
		else:
			remaining.remove_at(index)
	for bed: Array in remaining:
		var e: Dictionary = repeats.pop_back()
		e.origin = Vector2(bed[0], bed[1]) * PNG / REFERENCE_SIZE / ART_SCALE
