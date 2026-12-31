extends RefCounted
## Fixed meshes in the approved 1920 px composition. Only uniforms change per frame.
## Radius x/y, centre y, line width, power, speed, light count, starting phase.
const BANDS := [
	[244,227.41,584,.88,.38,-.16,0,2.6], [239,222.75,584,2.57,1.,.231,4,2.42],
	[212,197.58,584,1.19,.73,-.24,4,.53], [191,178.01,588,.92,.67,.08,5,4.4],
	[167,155.64,589,2.5,1.,-.23,8,1.4], [149,138.87,589,.99,.84,.31,6,1.04],
	[129,120.23,589,.94,.69,.16,0,1.56],
	[557,116,874,1.05,.66,.11,8,1.33], [507,113,880,1.68,.74,-.165,8,.16],
	[465,98,891,2.35,1.,.254,6,.64], [432,93,882,.9,.61,.24,4,1.43],
	[410,87,879,1.13,.58,-.12,7,.76], [365,74,859,.98,.64,-.17,8,2.],
	[339,66,846,2.59,1.08,-.34,7,1.8], [323,62,845,1.38,1.,.24,5,2.4],
	[382,40,800,1.54,.93,.279,5,2.34]]
const WIDTH := 34.
var points := PackedVector2Array()
var uvs := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var tracks: Array[PackedVector2Array] = []

func _pair(p: Vector2, normal: Vector2, u: float, data: Color) -> void:
	var n := points.size()
	for d: float in [-WIDTH,WIDTH]:
		points.append(p+d*normal)
		uvs.append(Vector2(u,d))
		colors.append(data)
	if u>0.:
		indices.append_array([n-2,n-1,n,n,n-1,n+1])

func _build(parent: Node, label: String, shader: Shader, texture: Texture2D=null) -> ShaderMaterial:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not colors.is_empty(): arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var layer := MeshInstance2D.new()
	layer.name = label
	layer.mesh = mesh
	layer.texture = texture
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var paint := ShaderMaterial.new()
	paint.shader = shader
	layer.material = paint
	parent.add_child(layer)
	points.clear()
	uvs.clear()
	colors.clear()
	indices.clear()
	return paint

func streams(parent: Node, curves: Array, brush: Texture2D) -> ShaderMaterial:
	var lengths := PackedFloat32Array()
	for id in curves.size():
		var curve: Array = curves[id]
		var data := Color((id+1)/16.,curve[0],curve[1])
		lengths.append(curve[2])
		var track := PackedVector2Array()
		for i in range(3,curve.size(),2):
			track.append(Vector2(curve[i],curve[i+1])*.1)
		tracks.append(track)
		var last := track.size()-1
		for i in track.size():
			var tangent := track[mini(i+1,last)]-track[maxi(i-1,0)]
			_pair(track[i],-tangent.normalized().orthogonal(),float(i)/last,data)
	var paint := _build(parent,"GoldenStreams",preload("success_streams.gdshader"))
	paint.set_shader_parameter("brush",brush)
	paint.set_shader_parameter("lengths",lengths)
	return paint

func rings(parent: Node) -> ShaderMaterial:
	var bands := PackedVector4Array()
	var phases := PackedFloat32Array()
	for id in BANDS.size():
		var row: Array = BANDS[id]
		var r := Vector2(row[0],row[1])
		var center := Vector2(679,row[2])
		bands.append(Vector4(row[3],row[4],row[5],row[6]))
		phases.append(row[7])
		var count := ceili(TAU*r.x/5.)
		for i in count+1:
			var u := float(i)/count
			var ray := Vector2.from_angle(TAU*u)
			var normal := (ray*Vector2(r.y,r.x)).normalized()
			# Prevent the wide halo from folding inside a tight ellipse.
			if id>=7: normal = normal.lerp(ray*Vector2(1,.45),pow(absf(ray.x),14.))
			_pair(center+ray*r,normal,u,Color(id/32.,0,0))
	var paint := _build(parent,"CelestialRings",preload("success_rings.gdshader"))
	paint.set_shader_parameter("bands",bands)
	paint.set_shader_parameter("phase",phases)
	return paint

func lotus(parent: Node) -> ShaderMaterial:
	# Each of the 17 petals has 41 ribs and 11 vertices per rib. The unposed
	# quad spans the whole bloom so it remains visible to the canvas culler.
	for id in 17:
		var tile := Vector2(id%5,floori(id/5.))*Vector2(216,540)
		for y in 41:
			for x in 11:
				var n := points.size()
				var uv := Vector2(x*.1,y*.025)
				points.append(uv*Vector2(1680,1092))
				uvs.append((tile+Vector2(1.5,1.5)+uv*Vector2(212,536))/Vector2(1080,2160))
				if x and y: indices.append_array([n-12,n-1,n,n-12,n,n-11])
	var paint := _build(parent,"GoldenLotus",preload("success_lotus.gdshader"),load("res://assets/breakthrough/lotus-silk.webp"))
	paint.set_shader_parameter("motion",load("res://assets/breakthrough/lotus-motion.png"))
	var flower := parent.get_node("GoldenLotus") as MeshInstance2D
	flower.scale = Vector2.ONE*.256
	flower.position = Vector2(679,644)-Vector2(840,794)*.256
	return paint
