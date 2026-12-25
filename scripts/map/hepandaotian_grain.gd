extends Node2D
## Two static meshes below the route network. Wind and river use the same shader
## clock but different periods. Refit the banks if the 2896 x 1629 art changes.
const ART_SIZE := Vector2(2896, 1629)
const NOISE := preload("res://assets/map-hepandaotian-ripples.png")
const LENGTHS := [0.0, 0.27, 0.48, 0.62, 0.73, 0.81, 0.89, 0.95, 1.0]
const WIDTHS := [0.56, 0.69, 0.57, 0.54, 1.22, 1.39, 1.19, 0.74, 0.09]
# Local x/y pairs along the top and bottom edge of each field, left to right.
const FIELDS := [
	{ "origin": Vector2(1170, 760), "depth": 1.0, "count": 1860,
		"top": [[38, 447], [91, 393], [112, 371], [142, 350], [161, 325], [171, 297], [173, 270],
		[189, 247], [217, 224], [267, 201], [323, 189], [414, 178], [463, 168], [500, 151],
		[523, 133], [538, 117], [568, 109], [638, 102], [720, 99], [765, 92], [802, 78], [837, 62],
		[867, 54], [914, 48], [1001, 51], [1073, 62], [1162, 67], [1206, 85], [1276, 85],
		[1360, 94], [1397, 105], [1407, 111]],
		"bottom": [[38, 449], [95, 431], [156, 425], [264, 422], [404, 416], [470, 419],
		[517, 426], [566, 425], [611, 419], [648, 406], [686, 385], [747, 371], [802, 346],
		[839, 327], [891, 312], [964, 292], [1058, 267], [1156, 235], [1244, 206], [1322, 165],
		[1387, 133], [1407, 115]] },
	{ "origin": Vector2(1000, 266), "depth": 0.59, "count": 328,
		"top": [[837, 252], [895, 240], [962, 220], [1003, 204], [1058, 192], [1138, 180],
		[1192, 161], [1246, 149]],
		"bottom": [[837, 259], [861, 282], [883, 320], [928, 331], [963, 327], [1013, 310],
		[1062, 298], [1124, 280], [1175, 257], [1211, 220], [1246, 213]] },
	{ "origin": Vector2(1000, 266), "depth": 0.46, "count": 136,
		"top": [[62, 103], [84, 89], [115, 60], [154, 48], [209, 42], [265, 59], [300, 78], [352, 94], [405, 99]],
		"bottom": [[62, 109], [103, 127], [170, 139], [194, 115], [242, 100], [296, 111], [340, 130], [405, 104]] },
]

# Keep the shaders as scene dependencies. Cold GDScript preloads on the
# map loading worker leak references on Godot 4.7.2.
@export var grain_shader: Shader
@export var stalk_shader: Shader

var _vertices := PackedVector2Array()
var _coords := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()

func _ready() -> void:
	var background := get_parent() as Sprite2D
	if background.texture.get_size() != ART_SIZE:
		push_warning("Grain wind skipped: the field coordinates need updating.")
		return
	var image := background.texture
	var surface := ShaderMaterial.new()
	surface.shader = grain_shader
	surface.set_shader_parameter(&"gusts", NOISE)
	for field: Dictionary in FIELDS:
		_cover(field)
	_add_layer("GrainSurface", image, surface)

	var stalks := ShaderMaterial.new()
	stalks.shader = stalk_shader
	stalks.set_shader_parameter(&"gusts", NOISE)
	stalks.set_shader_parameter(&"ground", image)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31415
	for field: Dictionary in FIELDS:
		_heads(field, rng)
	_add_layer("GrainEars", image, stalks)

func _add_layer(layer_name: String, image: Texture2D, mat: ShaderMaterial) -> void:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _vertices
	data[Mesh.ARRAY_COLOR] = _colors
	data[Mesh.ARRAY_TEX_UV] = _coords
	data[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var layer := MeshInstance2D.new()
	layer.name = layer_name
	layer.texture = image
	layer.mesh = mesh
	layer.material = mat
	add_child(layer)
	_vertices.clear()
	_coords.clear()
	_colors.clear()
	_indices.clear()

func _edge(path: Array, x: float) -> float:
	for i in range(1, path.size()):
		var b: Array = path[i]
		if x <= b[0]:
			var a: Array = path[i - 1]
			return remap(x, a[0], b[0], a[1], b[1])
	return path[-1][1]

func _quad(a: int, b: int) -> void:
	_indices.append_array([a, a + 1, b, b, a + 1, b + 1])

func _cover(field: Dictionary) -> void:
	# Four vertices per column pin both edges, feathering toward the interior.
	var start: float = field.top[0][0]
	var end: float = field.top[-1][0]
	var segments := ceili((end - start) / 5.0)
	for i in segments + 1:
		var x := lerpf(start, end, float(i) / segments)
		var top := _edge(field.top, x)
		var bottom := _edge(field.bottom, x)
		var border := minf((bottom - top) * 0.4, 18.0 * field.depth)
		var side := smoothstep(0.0, 23.0, minf(x - start, end - x))
		var column := [top, top + border, bottom - border, bottom]
		var k := _vertices.size()
		for j in 4:
			var p: Vector2 = field.origin + Vector2(x, column[j])
			_vertices.append(p)
			_coords.append(p / ART_SIZE)
			_colors.append(Color(side if j == 1 or j == 2 else 0.0, field.depth, 0.0))
			if j < 3 and i > 0:
				_quad(k + j - 4, k + j)

func _heads(field: Dictionary, rng: RandomNumberGenerator) -> void:
	# Scatter clumps by area, finishing the last clump even if it exceeds the target.
	var placed := 0
	var left: float = field.top[0][0] + 16.0
	var right: float = field.top[-1][0] - 16.0
	# Bound rejection sampling in case future edits leave too little usable area.
	for attempt in int(field.count) * 32:
		if placed >= field.count:
			break
		var x := rng.randf_range(left, right)
		var y := rng.randf_range(0.0, 460.0)
		if y < _edge(field.top, x) + 40.0 * field.depth or y > _edge(field.bottom, x) - 6.0:
			continue
		var tilt := rng.randf()
		for j in rng.randi_range(2, 5):
			var root: Vector2 = field.origin + Vector2(x + rng.randf_range(-6.0, 6.0), y + rng.randf_range(-4.0, 4.0))
			var tint := Color(rng.randf(), clampf(tilt + rng.randf_range(-0.18, 0.18), 0.0, 1.0), 0.0, field.depth)
			_ribbon(root, tint)
			placed += 1

func _ribbon(root: Vector2, tint: Color) -> void:
	for i in LENGTHS.size():
		var k := _vertices.size()
		tint.b = smoothstep(0.6, 0.78, LENGTHS[i])
		for side: float in [-1.0, 1.0]:
			_vertices.append(root)
			_coords.append(Vector2(LENGTHS[i], WIDTHS[i] * side))
			_colors.append(tint)
		if i > 0:
			_quad(k - 2, k)
