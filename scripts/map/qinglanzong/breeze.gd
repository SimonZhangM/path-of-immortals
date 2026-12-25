extends "res://scripts/map/qingheyuan/breeze.gd"
## Leaf and blossom tips across the mountain. Stone, cloth, painted people and tiles
## have no flexibility. The upper and lower passes share the same gust.
const SIZE := Vector2(2516,1884)
const CUTOUTS := preload("foreground.gd")
const GROVES := preload("mountain_groves.gd")
const CROWNS := [
	# Upper causeway. Keep the post, lantern, flag and attendants rigid.
	[1257,1628,16,9,.48],[1689,560,20,10,.5],[1718,572,23,9,.48],
	[1760,544,24,16,.62],[1774,558,22,13,.6],[1785,518,23,13,.74],
	[1809,498,22,18,.75],[1836,499,23,15,.72],[1857,516,29,16,.73],
	[1794,535,21,13,.63],[1823,546,20,15,.64],[1865,550,35,17,.79],
	[1885,565,18,13,.67],[1846,576,15,11,.62],[1870,526,18,13,.63],
	[1360,570,25,14,.61],[1370,548,29,18,.70],[1375,521,23,13,.66],
	[1406,504,22,10,.69],[1420,501,25,14,.75],[1444,519,22,13,.69],
	[1401,535,22,14,.67],[1432,544,28,14,.64],[1460,551,18,11,.57],
	[1458,567,15,13,.6],[1232,610,11,10,.48],[1241,598,14,7,.46],
	# Courtyard, bamboo, both flowering trees and the garden spur.
	[1314,1670,21,18,.67],[1340,1661,33,16,.77],[1367,1660,33,17,.70],
	[1327,1628,24,15,.75],[1359,1620,32,19,.8],[1394,1616,27,18,.71],
	[1355,1594,21,18,.70],[1397,1581,30,17,.66],[1420,1568,26,18,.74],
	[1535,1156,20,12,.70],[1555,1138,25,16,.90],[1576,1130,18,19,.72],
	[1595,1146,21,20,.85],[1619,1143,19,11,.82],
	[1612,1114,19,11,.66],[1626,1098,16,13,.8],[1650,1084,18,18,.72],
	[1658,1117,22,13,.70],[1682,1105,15,13,.61],[1693,1123,19,14,.81],
	[1886,1175,21,12,.77],[1913,1161,24,16,.78],[1945,1146,25,20,.89],
	[1986,1159,25,16,.85],[2014,1186,19,16,.88],[1965,1190,18,12,.64],
	[1906,1201,22,15,.73],[2020,1198,17,12,.77],
	[2522,1420,15,14,.81],[2557,1406,20,14,.89],[2577,1411,17,13,.71],
	[977,1500,19,11,.68], [1001,1512,17,11,.65], [1016,1533,13,10,.51],
	[1043,1491,17,13,.6], [1057,1482,16,11,.61], [1076,1496,20,14,.68],
	[1256,1951,24,15,.59], [1284,1940,25,15,.74], [1304,1955,27,16,.76],
	[1313,1920,18,9,.63], [1330,1921,15,12,.68], [1350,1931,16,11,.73],
]

var _rack: MeshInstance2D
var _rail: MeshInstance2D
var _forks: MeshInstance2D
var _market_lane: MeshInstance2D
var _lane_material := ShaderMaterial.new()
var _petal_rng := RandomNumberGenerator.new()
var _sources := []
var _next_release := 0

func _ready() -> void:
	if _background.centered or _background.texture.get_size() != SIZE:
		push_error("Qinglanzong: revisit foreground registration after changing the art")
		set_process(false)
		return
	# Petals drift in front of their parent boughs. Keep the ground-level leaves
	# on the background and the occluders at their own walking depths.
	scale = Vector2.ONE * ART_SCALE
	z_index = 4
	var weights := Image.create(362,272,false,Image.FORMAT_R8)
	var leaves := MeshInstance2D.new()
	leaves.name = "TreeTips"
	leaves.z_index = -z_index
	leaves.texture = _background.texture
	leaves.mesh = _crowns(weights)
	_surface.shader = preload("res://scripts/map/qingheyuan/foliage.gdshader")
	leaves.material = _surface
	add_child(leaves)
	_schedule()
	var strength := ImageTexture.create_from_image(weights)
	_overlay("NearObjects",CUTOUTS.Layer.FIXED,_branches,strength)
	_rack = _overlay("WoodenRack",CUTOUTS.Layer.RACK,ShaderMaterial.new(),strength)
	_rail = _overlay("BridgeRail",CUTOUTS.Layer.RAIL,ShaderMaterial.new(),strength)
	_forks = _overlay("ForkStudents",CUTOUTS.Layer.FORKS,ShaderMaterial.new(),strength)
	_market_lane = _overlay("MarketLane",CUTOUTS.Layer.MARKET_LANE,_lane_material,strength)
	process_priority = 1
	var layout := _background.get_parent()
	layout.child_entered_tree.connect(_bind_walker)
	for child in layout.get_children():
		_bind_walker(child)
	_update_wind()

func _overlay(label: String, layer: int, mat: ShaderMaterial, strength: Texture2D) -> MeshInstance2D:
	var front := MeshInstance2D.new()
	front.name = label
	front.texture = _background.texture
	front.scale = Vector2.ONE / ART_SCALE
	front.z_as_relative = false
	front.show_behind_parent = true
	front.z_index = 4
	mat.shader = preload("res://scripts/map/qingheyuan/branch.gdshader")
	mat.set_shader_parameter(&"detail",CUTOUTS.new(layer).build(front))
	mat.set_shader_parameter(&"flexibility",strength)
	front.material = mat
	add_child(front)
	return front

func _crowns(flex: Image) -> ArrayMesh:
	var masses := GROVES.PINES.duplicate()
	# Routes were traced in layout coordinates, groves on the half-size PNG.
	for c: Array in CROWNS:
		var p := Vector2(c[0],c[1]) * CUTOUTS.RATIO * .5
		var r := Vector2(c[2],c[3]) * CUTOUTS.RATIO * .5
		masses.append([p.x,p.y,r.x,r.y,c[4]])
	for bed: Array in GROVES.BEDS:
		masses.append([bed[0],bed[1],bed[2],bed[3],.66])
	return _build_leaf_mesh(flex, masses, Vector2.ONE * 2. / (STEP * ART_SCALE), SIZE)

func _candidates() -> Array[Dictionary]:
	var flowers := []
	for bed: Array in GROVES.BEDS:
		var center := Vector2(bed[0],bed[1]) * 2. / ART_SCALE
		flowers.append([center.x,center.y,bed[2]*.6,42.,33.,bed[4],7])
	return _flower_candidates(flowers)

# Draw without replacement. Only change the particle that is just taking off,
# so petals already in flight cross the wind loop without disappearing.
func _release(event: Dictionary) -> void:
	if _sources.is_empty():
		_sources = GROVES.BEDS.duplicate()
	var bed: Array = _sources.pop_at(_petal_rng.randi_range(0, _sources.size()-1))
	var offset := Vector2(_petal_rng.randf_range(-.65,.65), _petal_rng.randf_range(-.55,.25))
	event.origin = (Vector2(bed[0],bed[1]) + offset * Vector2(bed[2],bed[3])) * 2. / ART_SCALE
	event.white = bed[4]
	event.flower = _petal_rng.randf() < .20
	event.angle = _petal_rng.randf_range(0.,TAU)

func _bind_walker(child: Node) -> void:
	if child is MapPlayer:
		_walker = child
		_last_walker = _walker.transform
		_sync_processing()
		_update_actor()

func _update_actor() -> void:
	# Keep the cutouts above the route lines. Sort against the walker's feet
	# in layout coordinates, including while paused or travelling in reverse.
	var foot := _walker.position
	# The rack feet end at y=1719, between the upper R15 and lower R10.
	_rack.z_index = 2 if foot.y > 1719.0 else 4
	# R38 passes behind the pines and awning. R05 reaches N17 from the front.
	_market_lane.z_index = 2 if foot.y > 1850.0 else 4
	# At N11 the lower path (R17) curls under the left end of the R18 rail.
	var edge := 1102.0 + clampf((foot.x-1689.0)*0.55,0.,64.)
	_rail.z_index = 2 if foot.y > edge else 4
	# Only R34 leaves N31 to the upper left. R32 and R33 pass in front.
	# At N11 only the upper right branch (R19) goes behind the student.
	var to_rest := Rect2(685,2187,154,112).has_point(foot)
	var to_stairs := Rect2(1689,899,173,189).has_point(foot)
	# At z=3 the background draws before the player, but still above signs.
	# The corner of the N31 sign must not pop over the guard on turns.
	_forks.z_index = 4 if to_rest or to_stairs else 3

func _advance_petals(delta: float) -> void:
	if fposmod(_events[_next_release].t - _petal_time, CYCLE) <= delta:
		_release(_events[_next_release])
		_next_release = (_next_release + 1) % _events.size()

func _update_wind() -> void:
	_surface.set_shader_parameter(&"phase",_time/CYCLE)
	_branches.set_shader_parameter(&"phase",_time/CYCLE)
	_lane_material.set_shader_parameter(&"phase",_time/CYCLE)


