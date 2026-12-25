extends Node2D
## Paper lanterns in the five marked areas. Coordinates and soft radii in source pixels.
const LAMPS := [
	# Pavilion and stairway. Both halves of a double lantern share a flame.
	[802.5,245,7.6,7.2,0], [803.5,258,4.2,5.4,0],
	[1002.5,237,8.2,7.2,1], [1002.5,249,4,5,1], [1229,384.5,6.8,6.7,2],
	# Long tiled eaves above the carts.
	[344.5,839,5,5.2,14], [360.5,847.5,5,5.7,15], [442,863,3.8,4.2,16],
	[491,855,6.7,6.5,17], [533,838,5.2,5.5,18], [551,833,4.2,4.6,19,true],
	[575,822,5.7,5.6,20], [595,813,5.3,5.1,21], [624.5,806,5.2,5.2,22],
	# Storehouse. One paper cylinder and two smaller amber lamps.
	[981.5,1162.5,7.5,10.5,23,true], [1044,1170.5,4.9,6.4,24,true], [1132.5,1138.5,4.5,6.1,25,true],
]
const INN := [
	# Upper shop, corner post, awning and the two lights at the side entrance.
	[737,576,7.6,8,3], [760.5,575,3.8,4,4], [993,570,5.6,5.5,5],
	[687,646.5,6.4,6.3,6], [687,661.8,5.2,6,6],
	[718.5,680,3.7,3.9,7], [739.5,685,4.1,4.1,8],
	[889.5,680.5,6.1,5.5,9], [940.8,666.5,5.7,5.4,10], [1012,637,3.5,4,11],
	[1055,623,4.3,5.1,12], [1055.5,636.5,4.5,5,12], [1067,620,5.6,6.9,13],
]

func _ready() -> void:
	add_child(make_lights(LAMPS))

static func make_lights(lamps: Array) -> MeshInstance2D:
	var points := PackedVector2Array()
	var seeds := PackedColorArray()
	var uvs := PackedVector2Array()
	var faces := PackedInt32Array()
	for lamp: Array in lamps:
		var origin := Vector2(lamp[0],lamp[1])
		var radii := Vector2(lamp[2],lamp[3])
		var index := points.size()
		var seed := Color(float(lamp[4]) / 31.0, 1.0 if lamp.size() > 5 else 0.0, 0.0)
		for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			points.append(origin + (corner * 2.0 - Vector2.ONE) * radii * 3.4)
			uvs.append(corner)
			seeds.append(seed)
		faces.append_array([index,index+1,index+2,index,index+2,index+3])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_COLOR] = seeds
	data[Mesh.ARRAY_INDEX] = faces
	var lights := MeshInstance2D.new()
	lights.name = "PaperLights"
	lights.mesh = ArrayMesh.new()
	lights.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	lights.material = ShaderMaterial.new()
	lights.material.shader = preload("lanterns.gdshader")
	return lights
