extends "res://scripts/map/hepandaotian_grain.gd"
## The two south-west paddies and the smaller patch inside the south gate.
## Each near edge follows the painted silhouette of the objects in front of it.
const WEST := Vector2(140,1300)
const EAST := Vector2(1580,1410)
const PLOTS := [
	{"origin":WEST,"depth":.86,"count":175,
	 "top":[[40,102],[78,83],[125,64],[192,85],[215,83],[274,47],[399,68],
			[550,96],[587,101],[600,139],[630,156],[664,158],[677,151]],
	 "bottom":[[40,130],[94,140],[131,150],[141,120],[151,106],[174,113],
			[197,108],[211,114],[232,110],[252,114],[267,128],[278,146],
			[302,144],[311,106],[327,98],[343,104],[355,138],[382,128],[389,139],
			[391,171],[405,186],[485,197],[506,164],[535,164],[567,210],[612,189],[677,154]]},
	{"origin":WEST,"depth":.94,"count":240,
	 "top":[[613,323],[623,263],[660,231],[688,205],[711,199],[721,175],[746,166],
			[831,178],[919,190],[986,203],[993,209]],
	 "bottom":[[613,338],[913,338],[934,299],[936,261],[956,230],[969,230],[993,213]]},
	{"origin":EAST,"depth":.66,"count":34,
	 "top":[[177,89],[188,79],[200,59],[235,69],[271,82],[303,100],[325,117]],
	 "bottom":[[177,94],[204,92],[220,93],[249,114],[252,136],[271,141],[277,155],[314,148],[325,128]]},
	{"origin":EAST,"depth":.56,"count":0,
	 "top":[[66,88],[84,79],[101,76],[111,75],[117,85],[135,86]],
	 "bottom":[[66,91],[89,107],[108,92],[126,91],[135,91]]},
]

func _ready() -> void:
	var art := (get_parent() as Sprite2D).texture
	if art.get_size() != Vector2(2912,1638):
		push_error("Check the town's field outlines after resizing the background.")
		return
	for plot: Dictionary in PLOTS:
		_cover(plot)
	for i in _vertices.size():
		_coords[i] = _vertices[i] / art.get_size()
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://scripts/map/hepandaotian_grain.gdshader")
	surface.set_shader_parameter(&"gusts", NOISE)
	_add_layer("GrainSurface", art, surface)

	var rng := RandomNumberGenerator.new()
	rng.seed = 3116
	for plot: Dictionary in PLOTS:
		_heads(plot, rng)
	var tips := ShaderMaterial.new()
	tips.shader = preload("res://scripts/map/hepandaotian_stalk.gdshader")
	tips.set_shader_parameter(&"gusts", NOISE)
	tips.set_shader_parameter(&"ground", art)
	_add_layer("GrainEars", art, tips)
