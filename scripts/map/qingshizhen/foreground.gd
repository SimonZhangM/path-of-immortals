extends Node2D
## Roads cross in projection. Resolve depth using the actual traversed segment,
## including reversed paths, instead of guessing a road from screen coordinates.
const Architecture := preload("architecture.gd")
const StoneCaps := preload("stone_caps.gd")
@onready var _background: Sprite2D = $"../Background"
@onready var _breeze: Node2D = $"../Background/Breeze"
var _stones: MeshInstance2D
var _last_lane := ""

func _ready() -> void:
	_layer("Architecture", Architecture.new(), 3)
	_stones = _layer("StoneCaps", StoneCaps.new(), 2)
	_breeze.attach_inn_lights(_stones)
	var layout := get_parent()
	layout.child_entered_tree.connect(_bind_player)
	_bind_player(layout.get_node_or_null("MapPlayer"))

func _layer(label: String, contours: RefCounted, depth: int) -> MeshInstance2D:
	var front := MeshInstance2D.new()
	front.name = label
	front.texture = _background.texture
	front.z_index = depth
	var surface := ShaderMaterial.new()
	surface.shader = preload("eaves.gdshader")
	surface.set_shader_parameter(&"detail", contours.build(front))
	front.material = surface
	add_child(front)
	return front

func _bind_player(child: Node) -> void:
	if child is MapPlayer and child.name == &"MapPlayer":
		child.route_depth = _walker_depth

func _walker_depth(travel: MapTravelState) -> int:
	var lane := travel.current_route_id().get_extension()
	if lane.is_empty():
		# At rest, keep the same occlusion even when restoring directly at a point.
		match travel.current_node_id.get_extension():
			"n03": lane = "r03"
			"n06": lane = "r04"
			"n22": lane = "r31"
			"n32": lane = "r44"
			"n40": lane = "r62"
	if lane != _last_lane:
		_last_lane = lane
		_breeze.show_lane(lane)
	var y := travel.map_position.y
	# R71 goes behind the inn and the blue passer-by. R49 crosses in front.
	var behind_street := lane == "r71" or (lane in ["r03", "r12"] and y < 326.0)
	_stones.z_index = 3 if behind_street else 2
	# N06 stands in front of the shop. Only the upper part of the home
	# approach passes behind its roof. Cross the posts at the open right edge.
	if lane == "r04" or (lane == "r03" and y >= 396.0): return 4
	if lane == "r07" and travel.map_position.x >= 2110.0: return 4
	if lane == "r46" and y < 505.0: return 4
	# The lower aisle passes in front of the market stalls. At the clinic
	# change sides at the open bend, clear of both the roof and the bough.
	if lane in ["r21", "r41"]: return 4
	if lane in ["r13", "r44", "r55", "r61", "r62", "r63"]: return 3
	if lane == "r69" and y >= 536.0: return 3
	return 2
