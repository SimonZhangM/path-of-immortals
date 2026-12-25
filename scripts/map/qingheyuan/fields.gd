extends "res://scripts/map/hepandaotian_grain.gd"
## Split each paddy along its painted planting rows. Local coordinates are at
## two pixels to one map texel. The guards keep root lines and paths still.
const NORTH := Vector2(1460,40)
const SOUTH := Vector2(1040,1130)
const PLOTS := [
	[NORTH,.73,74,
	 [168,324,204,302,303,254,430,200,478,179,512,192,593,216,630,237],
	 [168,351,185,368,246,383,253,350,277,341,277,326,316,306,353,321,387,302,414,321,451,337,468,312,588,267,630,247]],
	[NORTH,.71,51,
	 [518,163,578,140,682,93,724,84,783,95,845,115,883,126],
	 [518,183,581,199,640,223,651,242,685,246,711,220,787,183,856,149,883,142]],
	[NORTH,.72,44,
	 [710,226,784,195,888,151,924,139,973,156,1027,174],
	 [710,249,748,267,802,282,826,298,838,298,882,267,951,230,1027,195]],
	[NORTH,.76,68,
	 [466,351,503,323,611,277,667,254,700,261,785,286,807,294],
	 [466,355,488,370,505,388,519,419,547,423,567,445,622,415,694,380,764,346,803,322,807,305]],
	[NORTH,.75,60,
	 [876,285,966,242,1045,204,1079,190,1119,206,1216,234,1261,248],
	 [876,309,931,328,969,347,1015,373,1062,347,1085,325,1113,320,1149,334,1181,316,1203,285,1236,265,1261,257]],
	[NORTH,.81,80,
	 [573,452,618,430,716,376,825,316,851,311,910,333,997,368],
	 [573,462,600,497,672,516,717,531,742,524,844,483,950,434,997,411]],
	[SOUTH,.83,65,
	 [116,276,189,241,294,204,340,185,380,201,402,222,470,252,496,269],
	 [116,291,158,315,244,357,304,395,328,397,370,371,438,338,490,301,496,285]],
	[SOUTH,.8,69,
	 [388,172,430,152,519,125,587,103,613,95,651,109,687,136,748,155,783,175],
	 [388,199,419,220,472,245,506,266,516,292,545,291,578,264,648,238,738,199,783,189]],
	[SOUTH,.85,54,
	 [566,284,624,261,693,227,798,184,820,183,849,199],
	 [566,295,602,315,653,336,671,372,700,357,721,349,768,336,788,294,825,287,839,264,828,230,849,211]],
	[SOUTH,.91,53,
	 [348,388,416,357,478,324,534,299,576,311,617,337,657,356],
	 [348,421,399,446,464,479,483,478,536,450,603,410,657,381]],
]

func _pairs(raw: Array) -> Array:
	var pts := []
	for i in range(0,raw.size(),2):
		pts.append([raw[i]*.5,raw[i+1]*.5])
	return pts

func _ready() -> void:
	var bg := get_parent() as Sprite2D
	var art := bg.texture
	if art.get_size() != Vector2(2765,1580) or bg.centered:
		push_warning("Qingheyuan grain skipped: check the new field coordinates.")
		return
	var patches: Array[Dictionary] = []
	for p: Array in PLOTS:
		var plot := {"origin":p[0],"depth":p[1],"count":p[2],"top":_pairs(p[3]),"bottom":_pairs(p[4])}
		patches.append(plot)
		_cover(plot)
	# The shared generator's UVs are normalized for the riverside map.
	for i in _vertices.size():
		_coords[i] = _vertices[i] / art.get_size()
	var bed := ShaderMaterial.new()
	bed.shader = preload("res://scripts/map/hepandaotian_grain.gdshader")
	bed.set_shader_parameter(&"gusts", NOISE)
	_add_layer("GrainSurface", art, bed)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1720
	for plot in patches:
		_heads(plot, rng)
	var tips := ShaderMaterial.new()
	tips.shader = preload("res://scripts/map/hepandaotian_stalk.gdshader")
	tips.set_shader_parameter(&"gusts", NOISE)
	tips.set_shader_parameter(&"ground", art)
	_add_layer("GrainEars", art, tips)
