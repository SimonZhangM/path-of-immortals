extends SceneTree
## Offline build. The game loads only the resulting textures and indexed mesh.
const SOURCE := "res://assets/UI-startbg-haianyuantiao.webp"
const DEST := "res://assets/start_menu_coast/"
const Fields = preload("res://tools/start_menu_coast/fields.gd")
const Matte = preload("res://tools/start_menu_coast/matte.gd")
const PATCH:=Rect2i(2224,736,288,464)
const SIZE:=Vector2i(352,928)
var _verts:=PackedVector2Array()
var _uv:=PackedVector2Array()
var _ids:=PackedColorArray()
var _indices:=PackedInt32Array()

func _initialize() -> void:
	var source := load(SOURCE) as Texture2D
	var photo := source.get_image() if source != null else null
	if photo == null or photo.get_size() != Vector2i(2787, 1568):
		push_error("Check the coastline and character coordinates against the source first.")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(DEST) != OK or not _bake(photo):
		push_error("Could not bake start menu coast")
		quit(1)
		return
	print("COAST_BAKED")
	quit()

func _bake(photo: Image) -> bool:
	var random := RandomNumberGenerator.new()
	random.seed = 957219
	var grain := Image.create_empty(256, 256, false, Image.FORMAT_L8)
	for y in 256:
		for x in 256:
			grain.set_pixel(x, y, Color(random.randf(), 0, 0, 1))
	if grain.save_png(DEST + "noise.png") != OK: return false
	if Fields.new().build().save_png(DEST + "fields.png") != OK: return false
	var paper:=Matte.new()
	paper.start(photo,PATCH,SIZE)
	_grid(0,PATCH,Vector2i.ZERO,500)
	# Coordinates are in source pixels. Preserve the negative spaces between
	# the fine curls, the two sleeve ties, the torn sash and the scalloped hem.
	paper.begin(1,Vector2i(2240,750),Vector2i(160,144))
	paper.shape([10,21, 30,23, 47,22, 57,21, 63,26, 73,28, 80,33, 89,39, 96,46,
		99,52, 98,57, 95,58, 96,54, 93,48, 87,42, 77,36, 68,31, 56,28, 47,26,
		37,28, 28,29, 16,30, 10,28])
	paper.line(1.1,[31,23,45,18,56,15,64,15,77,19.5,89,21,95,25,98,32,98,35])
	paper.line(.95,[55,22,67,20,79,19,88,21])
	paper.line(.76,[31,30,41,31,54,30,62,28])
	paper.line(1.6,[29,28,39,32,46,36,51,42,54,48])
	paper.line(.9,[51,42,52,49,49,54])
	paper.line(.85,[52,43,55,49,54,55,52,57])
	paper.line(.7,[42,32,50,38,53,42])
	paper.line(.74,[74,28,80,29,85,32])
	paper.line(1.45,[55,21,62,24,70,27,77,31])
	paper.line(1.22,[20,28,26,31,35,32])
	paper.line(.94,[99,56,92,59,87,60])
	paper.shape([29,69, 40,74, 53,74, 60,72, 70,68, 84,62, 96,60, 112,60, 121,63,
		127,67, 133,74, 136,81, 134,86, 135,80, 132,75, 125,69, 118,65, 106,64,
		98,62, 89,64, 75,69, 68,73, 62,77, 51,81, 49,82, 54,84, 64,87, 73,88,
		88,87, 94,87, 102,89, 111,95, 116,100, 121,108, 123,114, 121,120, 120,111,
		117,109, 113,103, 107,100, 101,96, 95,93, 86,94, 73,95, 79,101,
		84,109, 84,115, 81,124, 77,128, 80,121, 81,112, 78,105, 73,101, 67,97,
		58,98, 49,96, 37,90, 29,85])
	paper.line(1.,[104,61,119,59,125,61,130,65,133,69])
	paper.line(1.,[124,66,132,68,138,73,141,77])
	paper.line(.8,[54,81,64,79,73,75,83,68,90,63])
	paper.line(1.,[37,86,41,93,48,97,56,98,64,97])
	paper.line(.85,[32,63,43,68,51,73])
	paper.line(.68,[56,74,65,65,64,69])
	paper.line(.82,[64,70,75,62,82,60])
	paper.line(.86,[54,81,66,88,80,84,92,83])
	paper.line(1.05,[90,88,95,84,101,76,102,72])
	paper.line(.96,[102,91,110,91,116,94,120,99,123,105])
	paper.line(1.,[118,106,118,111,116,115,112,118])
	paper.line(.95,[72,98,82,104,88,111,89,122])
	paper.line(1.,[60,78,66,76,70,72])
	paper.line(1.4,[100,95,104,99,107,103])
	_piece(paper,Vector2i(0,464))

	var wrist:=Vector2i(2280,910)
	paper.begin(4,wrist,Vector2i(144,56))
	paper.shape([25,29, 33,29, 47,27, 57,24, 66,21, 75,18, 82,19,
		89,18, 94,16, 105,19, 110,21, 100,20, 93,20, 86,24, 81,23, 74,21,
		71,23, 66,27, 57,31, 50,33, 41,35, 34,36, 25,39])
	_piece(paper,Vector2i(176,464))
	paper.begin(5,wrist+Vector2i(0,24),Vector2i(152,96))
	paper.shape([33,13, 40,14, 48,19, 55,26, 64,32, 74,41, 79,46, 87,44, 93,45, 88,46,
		82,48, 78,50, 75,51, 71,50, 64,46, 56,40, 47,35, 38,30, 33,28])
	_piece(paper,Vector2i(176,528))

	paper.begin(6,wrist+Vector2i(0,76),Vector2i(144,76))
	paper.shape([19,12, 32,15, 48,18, 62,21, 75,23, 83,25,
		91,29, 98,36, 104,45, 109,56, 110,63, 106,54, 103,51, 100,54,
		100,61, 94,56, 90,54, 87,52, 89,57, 87,57, 88,61, 85,60, 84,64,
		81,56, 77,48, 70,39, 61,30, 55,28, 46,30, 39,33, 29,30, 19,26])
	paper.line(1.1,[28,15,44,16,63,21,78,23])
	paper.line(1.,[103,46,107,52,109,61])
	_piece(paper,Vector2i(0,616))

	paper.begin(7,Vector2i(2240,1012),Vector2i(272,184))
	paper.shape([58,11, 70,21, 84,35, 100,38, 119,42, 142,42, 165,44, 180,46,
		196,50, 213,55, 232,62, 255,72, 252,77, 251,84, 254,90, 257,96,
		249,91, 233,82, 219,76, 213,80, 204,89, 198,100, 203,103, 200,110,
		197,114, 196,122, 190,116, 176,107, 164,103, 154,102, 146,108, 140,114,
		159,129, 155,133, 155,138, 151,140, 147,151, 140,140, 131,129, 123,128,
		118,136, 112,142, 108,138, 103,136, 96,152, 94,156, 91,162, 87,170,
		80,159, 70,145, 58,129])
	_piece(paper,Vector2i(0,704))

	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=_verts
	arrays[Mesh.ARRAY_TEX_UV]=_uv
	arrays[Mesh.ARRAY_COLOR]=_ids
	arrays[Mesh.ARRAY_INDEX]=_indices
	var sheet:=ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if paper.finish().save_png(DEST + "figure.png") != OK: return false
	return ResourceSaver.save(sheet, DEST + "figure.res", ResourceSaver.FLAG_COMPRESS) == OK

func _piece(paper: Matte, at: Vector2i) -> void:
	paper.separate(at)
	_grid(paper.id,paper.box,at,4 if paper.id==7 else 3)

func _grid(layer: int, box: Rect2i, at: Vector2i, step: int) -> void:
	var columns:=ceili(float(box.size.x)/step)
	var rows:=ceili(float(box.size.y)/step)
	for i in columns+1:
		for j in rows+1:
			var p:=Vector2(box.size)*Vector2(float(i)/columns,float(j)/rows)
			var n:=_verts.size()
			_verts.append(Vector2(box.position)+p)
			_uv.append((Vector2(at)+p)/Vector2(SIZE))
			_ids.append(Color(float(layer)/8.,0.,0.,1.))
			if i>0 and j>0:
				var q:=n-rows-1
				_indices.append_array(PackedInt32Array([q-1,n-1,n,q-1,n,q]))
