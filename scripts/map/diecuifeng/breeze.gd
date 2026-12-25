extends "res://scripts/map/qingheyuan/breeze.gd"
## Diecuifeng uses the same wind and petal timing as Qingheyuan. Positions
## below use the reference view, while branch contours use source pixels.
const PNG := Vector2(2787,1568)
const REFERENCE_SIZE := Vector2(1672,940)
const Boughs := preload("boughs.gd")
# Foliage and bloom tips traced in the overview. Last value controls flex.
const CROWNS := [
	# Old tree, its two low arms and the distant side of the ridge.
	[438,60,56,32,.94], [479,82,57,32,.90], [400,98,50,32,.86],
	[459,118,55,30,.94], [499,138,48,29,.93], [539,125,48,27,1.],
	[417,167,49,25,.80], [445,189,36,21,.79], [379,154,34,19,.75],
	[541,203,44,24,.99], [581,210,34,29,.96], [602,234,25,17,.95],
	[335,66,62,37,.85], [285,91,55,37,.87], [338,125,51,31,.89],
	[283,146,51,26,.85], [232,168,46,30,.94], [193,201,43,34,.87],
	[253,219,35,21,.83], [107,23,50,26,.8], [148,42,42,24,.75],
	[70,37,45,23,.80], [88,200,50,26,.73], [174,297,55,31,.86],
	[123,329,46,22,.87], [202,323,46,24,.76], [604,166,48,28,.78],
	# Steps, trees on the upper trail and the orchard.
	[622,69,68,37,.88], [588,94,44,23,.77], [679,124,56,32,.92],
	[659,253,43,23,.79], [802,201,52,31,.79], [762,233,47,27,.93],
	[733,247,31,20,.92], [791,249,26,21,.81], [877,315,53,34,.79],
	[906,328,38,23,.84], [822,296,34,20,.67], [952,84,39,25,.73],
	[990,107,57,30,.84], [1020,130,41,27,.9], [1044,17,62,24,.74],
	[1120,46,63,32,.84], [1171,56,30,28,.8], [1101,97,45,30,.73],
	[1136,173,56,30,.88], [1099,197,44,31,.86], [1167,205,47,31,.82],
	[1183,228,29,22,.74], [1093,229,35,24,.69], [1211,184,33,22,.77],
	[1175,275,54,25,.95], [1141,295,37,24,.82], [1213,288,40,22,.89],
	[1048,308,47,31,.72], [1021,343,42,26,.76], [1258,143,36,25,.69],
	[1305,105,47,29,.72], [1406,79,61,34,.82], [1460,73,58,31,.86],
	[1480,152,58,30,.86], [1446,186,35,27,.77], [1509,189,41,28,.89],
	[1382,237,50,26,.86], [1565,105,48,30,.63], [1600,245,56,32,.68],
	# Western pool, south slope and path on the east side.
	[440,450,51,27,.91], [419,475,52,30,.88], [483,465,45,29,.9],
	[653,364,48,28,.92], [632,388,40,25,.85], [719,363,43,28,.87],
	[700,391,44,27,.90], [740,406,48,27,.88], [780,427,28,16,.69],
	[119,451,61,31,.88], [71,468,49,29,.88], [168,478,52,30,.89],
	[293,558,59,36,.79], [324,578,37,28,.73], [208,581,56,36,.76],
	[245,611,50,28,.85], [380,683,58,30,.68], [508,730,52,30,.91],
	[478,757,46,26,.88], [553,752,34,22,.87], [130,772,53,29,.8],
	[81,809,52,34,.81], [161,804,53,26,.76], [407,822,60,32,.73],
	[812,677,56,30,.71], [782,729,49,26,.76], [981,600,50,24,.92],
	[933,621,55,34,.91], [1023,623,44,24,.92], [1114,591,55,32,.92],
	[1166,614,38,23,.94], [1101,654,44,23,.94], [1061,671,51,31,.9],
	[1087,696,49,19,.83], [1136,685,31,22,.86], [1012,732,53,30,.79],
	[978,835,51,28,.78], [1055,806,56,32,.73], [1184,862,54,30,.78],
	[1160,894,47,31,.84], [1292,912,48,26,.72], [1319,446,42,28,.94],
	[1280,468,47,27,.9], [1358,461,47,28,.91], [1478,556,54,29,.74],
	[1584,519,59,34,.9], [1628,544,44,28,.87], [1552,638,61,34,.91],
	[1350,762,48,27,.85], [1391,803,53,28,.9], [1422,827,39,27,.85],
	[1516,811,51,34,.81], [1602,785,62,33,.77], [1640,358,52,31,.78],
]
# x, y, horizontal spread of the flower heads, vertical radius, white.
const BEDS := [
	[245,396,35,27,false], [273,420,43,31,false], [217,428,39,26,false],
	[336,423,32,19,true], [408,400,31,20,false], [536,505,31,22,false],
	[751,492,32,18,true], [600,367,20,18,false], [608,287,24,15,true],
	[773,78,41,24,false], [805,92,23,17,false], [768,132,25,14,true],
	[848,235,30,20,false], [833,354,29,18,true], [1067,264,35,21,false],
	[1135,344,34,21,false], [1170,371,34,24,false], [1071,423,32,17,true],
	[1378,174,42,22,false], [1445,277,24,16,true], [1492,273,36,22,false],
	[1237,537,31,25,false], [1304,588,27,17,false], [1445,615,30,18,false],
	[1270,660,30,17,true], [957,751,34,22,false], [990,778,25,19,false],
	[1288,816,46,28,false], [1415,753,35,20,false], [399,613,30,19,true],
	[467,619,44,24,false], [497,630,33,20,false], [609,683,25,17,true],
	[358,785,39,22,true], [235,755,23,15,false], [335,821,28,19,true],
]

func _ready() -> void:
	if _background.texture.get_size() != PNG or _background.centered:
		push_warning("Diecuifeng foliage skipped: check the new background coordinates.")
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
	_branches.set_shader_parameter(&"detail",Boughs.new().build(front))
	_branches.set_shader_parameter(&"flexibility",ImageTexture.create_from_image(weights))
	front.material = _branches
	add_child(front)
	_update_wind()

func _update_wind() -> void:
	_surface.set_shader_parameter(&"phase",_time/CYCLE)
	_branches.set_shader_parameter(&"phase",_time/CYCLE)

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
