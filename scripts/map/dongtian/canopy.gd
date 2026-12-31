extends RefCounted
const Garden := preload("garden.gd")
const SIZE := Vector2i(2912,1638)
# Sample every four source pixels (two in the tracing). Submit only occupied tiles.
const GRID := Vector2i(729,411)
const TILE := 48
var field := Image.create(GRID.x,GRID.y,false,Image.FORMAT_RGBA8)
var tiles := {}

func build() -> MeshInstance2D:
	for c in Garden.TREES: _tip(c,0,c[4])
	for c in Garden.WHITE_TREE: _tip(c,3,c[4])
	for c in Garden.BEDS: _tip(c,3 if c[4]==Garden.WHITE else 0,.44)
	for c in Garden.TRAILS: _pendant(c,1)
	for c in Garden.WISTERIA: _pendant(c,2)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var faces := PackedInt32Array()
	for tile: Vector2i in tiles:
		var i := points.size()
		for v: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]:
			var xy := Vector2(((tile+v)*TILE).clamp(Vector2i.ZERO,SIZE))
			points.append(xy)
			uvs.append(xy/Vector2(SIZE))
		faces.append_array([i,i+1,i+2, i,i+2,i+3])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_INDEX] = faces
	data[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var leaves := MeshInstance2D.new()
	leaves.name = "LeafClusters"
	leaves.mesh = mesh
	return leaves

func _region(lo: Vector2, hi: Vector2) -> Rect2i:
	var start := Vector2i((lo*.5).floor()).max(Vector2i.ZERO)
	var end := Vector2i((hi*.5).ceil()+Vector2.ONE).min(GRID)
	# Leave a one-sample border for bilinear interpolation across tile seams.
	var first := Vector2i((start-Vector2i.ONE)*4/TILE).max(Vector2i.ZERO)
	var last := (end*4).min(SIZE-Vector2i.ONE)/TILE
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			tiles[Vector2i(x,y)] = true
	return Rect2i(start,end-start)

func _mark(x: int, y: int, channel: int, value: float) -> void:
	var w := field.get_pixel(x,y)
	w[channel] = maxf(w[channel],value)
	field.set_pixel(x,y,w)

func _tip(c: Array, channel: int, bend: float) -> void:
	var p := Vector2(c[0],c[1])
	var r := Vector2(c[2],c[3])
	var rect := _region(p-r,p+r)
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var q := (Vector2(x,y)*2.-p)/r
			var d := q.length_squared()
			if d>=1.: continue
			_mark(x,y,channel,bend*(1.-smoothstep(.19,1.,d))*(1.-.54*smoothstep(.12,.88,q.y)))

func _pendant(c: Array, channel: int) -> void:
	var a := Vector2(c[0],c[1])
	var b := Vector2(c[2],c[3])
	var width: float = c[4]
	var rect := _region(a.min(b)-Vector2(width,0),a.max(b)+Vector2(width,5))
	var length_factor := clampf((b.y-a.y)/54.,.37,1.)
	for y in range(rect.position.y,rect.end.y):
		var t := clampf((y*2.-a.y)/(b.y-a.y),0.,1.)
		var flex := length_factor*pow(t,1.23)*(1.-smoothstep(b.y,b.y+5.,y*2.))
		var mid := lerpf(a.x,b.x,t)
		for x in range(rect.position.x,rect.end.x):
			var d := absf(2.*x-mid)/width
			if d<1.: _mark(x,y,channel,flex*(1.-smoothstep(.42,1.,d)))
