extends MeshInstance2D
## Generate narrow strips once. UV is phase along the orbit and signed distance in px.
## The color channels carry the band kind, side, brightness and tier to the shader.
const ALTAR := [
	Vector4(804.2,709.9,118.4,15.6), Vector4(804.2,709.9,149,19.55),
	Vector4(804.2,709.9,187.5,26.65), Vector4(804,714.6,304.2,41.9),
	Vector4(804,714.2,319.4,45.1), Vector4(805,726.6,406.2,66.2),
	Vector4(805,733.4,441.8,70.9), Vector4(802.4,736.8,495.8,80.5)]
const SPEED := [-.2,.14,.17,-.155,.12,-.142,.099,.077]
var points := PackedVector2Array()
var coords := PackedVector2Array()
var params := PackedColorArray()
var indices := PackedInt32Array()

func _init() -> void:
	for side in [-1,1]:
		for i in 3:
			var band := Vector4(801,148,[231,294,327][i],[39.4,42.7,43.7][i])
			_strip(band,-1.25,1.23,29,0,side,[.9,.76,.36][i],i)
		_strip(Vector4(800,435.4,277,229.4),-PI/2.,-PI/2.+2.9675,32,1,side,1,0)
		_strip(Vector4(802.8,739.3,548.6,86.9),-1.57,1.04,16,3,side,.84,0)
	for i in ALTAR.size():
		_strip(ALTAR[i],0,TAU,12,2,1,[.66,.65,.73,.47,.81,.66,.44,.74][i],i)
	_strip(Vector4(802,686.4,411,87.1),0,TAU,16,4,1,.8,0)
	_strip(Vector4(799.22,631.25,53.25,53.25),0,TAU,14,5,1,.94,0)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_COLOR] = params
	arrays[Mesh.ARRAY_INDEX] = indices
	var strips := ArrayMesh.new()
	strips.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh = strips
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/presentation/breakthrough_vfx/orbits.gdshader")
	material = paint

func _strip(ellipse: Vector4, a: float, b: float, w: float, kind: int, side: int, power: float, tier: int) -> void:
	var count := ceili((b-a)*ellipse.z/5.0)+32
	for i in count+1:
		var u := float(i)/count
		var r := Vector2.from_angle(lerpf(a,b,u))*Vector2(side,1)
		var pos := Vector2(ellipse.x,ellipse.y)+Vector2(ellipse.z,ellipse.w)*r
		var normal := Vector2(r.x*ellipse.w,r.y*ellipse.z).normalized()
		# At tight folds parallel ellipses prevent the outer halo from folding back.
		if kind==0: normal = r*Vector2(1,.245)
		elif kind==2: normal = normal.lerp(r*Vector2(1,.6),.59*pow(absf(r.x),16))
		var n := points.size()
		for d: float in [-w,w]:
			points.append(pos+d*normal)
			coords.append(Vector2(u,d))
			params.append(Color(kind/8.,.5+.5*side,power,tier/8.))
		if i>0: indices.append_array([n-2,n-1,n,n,n-1,n+1])

