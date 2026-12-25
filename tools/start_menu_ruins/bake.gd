extends SceneTree
## Bake six flags into a single atlas and mesh. The upper half of the atlas
## restores the scenery behind the moving cloth in the lower half.
const SOURCE := "res://assets/UI-startbg-yunhaiyiji.webp"
const DEST := "res://assets/start_menu_ruins/"
const Fields = preload("res://tools/start_menu_ruins/fields.gd")
const CELL:=Vector2i(112,344)
const ATLAS:=Vector2i(672,688)
const ORIGINS:=[Vector2i(1826,230),Vector2i(2328,374),Vector2i(2568,503),Vector2i(1658,698),Vector2i(2284,990),Vector2i(2510,1080)]
# Cut below fixed metalwork. The three narrow distant flags hang before columns.
const CUTS:=[
	[42,68,69.6,68,70,144,69,152,66,152,56,180,45,145,42.4,144],
	[46,36,66.7,36,66.6,150,63.6,156,55.6,182,47,158,46,148],
	[41,137,71.4,137,70.4,231,67.5,244,56,269,54,270,43.5,234,39.7,230],
	[35,43,79.8,43,77.7,164,74.6,170,67,185,53.5,204,39.8,162,34.8,159],
	[32,61,84.8,61,84.3,227,82,239,75,247,69,266,58,282,51.2,295,49.6,306,48.3,290,36,226,30,218],
	[25,84,90.7,84,90,238,87.6,254,78,269,73.5,285,63,303,49.2,325.5,42.6,300,34.6,270,29,232,21.3,222],
]
const THREADS:=[
	[[1.3,43,137,43,161],[1.45,69,138,68.4,185],[1.25,56,173,51,189]],
	[[1.25,46.7,142,46.5,161],[1.25,65.5,143,65.3,159],[1.3,55.7,179,56.7,189]],
	[[1.46,40,211,39,247,37,256],[1.15,69.8,220,69.4,246],[1.52,54.7,265,53.7,293],[1.95,54.7,280,53.8,286]],
	[[1.5,35.5,147,35.4,187],[1.4,77.5,144,76.6,193,75.6,208]],
	[[2.45,31.9,178,31.1,237,30.8,243],[1.45,30.8,241,30.6,262,30.3,275],[2.4,82.7,185,79.7,260,79.5,264],[1.5,79.7,258,79.3,275,79.1,285]],
	[[1.9,23.1,205,21.7,247,20,271],[1.5,20,263,19.4,283],[2.1,89.2,219,88.3,263],[1.26,88.3,261,87,303,87,322],[1.84,87.6,290,87.4,310]],
]

# Only pad the exposed backing through the texture filter footprint. Water and
# mist outside this strip must remain visible through the rest of each cell.
class FlagPatch extends "res://tools/start_menu_coast/matte.gd":
	func finish() -> Image:
		for y in _height:
			for x in _width:
				var d := _dist[y * _width + x]
				if d < -2.4 and d > -8.0:
					_atlas.set_pixel(x, y, _photo.get_pixel(x, y))
		return _atlas

var _points := PackedVector2Array()
var _uv := PackedVector2Array()
var _tri := PackedInt32Array()

func _initialize() -> void:
	var source := load(SOURCE) as Texture2D
	var photo := source.get_image() if source != null else null
	if photo == null or photo.get_size() != Vector2i(2787, 1568):
		push_error("Check the flag and water coordinates against the source first.")
		quit(1)
		return
	if (DirAccess.make_dir_recursive_absolute(DEST) != OK
			or Fields.new().build().save_png(DEST + "fields.png") != OK
			or not _bake_flags(photo)):
		push_error("Could not bake the ruins landscape")
		quit(1)
		return
	print("RUINS_BAKED")
	quit()

func _bake_flags(photo: Image) -> bool:
	var atlas := Image.create_empty(ATLAS.x, ATLAS.y, false, Image.FORMAT_RGBA8)
	var patch_size := Vector2i(CELL.x, 2 * CELL.y)
	for i in ORIGINS.size():
		var paper := FlagPatch.new()
		var pos: Vector2i = ORIGINS[i]
		paper.start(photo, Rect2i(pos, CELL), patch_size)
		paper.begin(2, pos, CELL)
		paper.shape(CUTS[i])
		for cord: Array in THREADS[i]:
			paper.line(cord[0], cord.slice(1))
		paper.separate(Vector2i(0, CELL.y))
		atlas.blit_rect(paper.finish(), Rect2i(Vector2i.ZERO, patch_size), Vector2i(i * CELL.x, 0))
		var top := float([87, 59, 172, 69, 89, 104][i])
		var low := float([201, 199, 305, 220, 318, 336][i])
		_grid(i, top, low, false)
		_grid(i, top, low, true)
	if atlas.save_png(DEST + "flags.png") != OK: return false
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _tri
	var sheet := ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return ResourceSaver.save(sheet, DEST + "flags.res", ResourceSaver.FLAG_COMPRESS) == OK

func _grid(i: int, top: float, low: float, cloth: bool) -> void:
	var cols := 16 if cloth else 1
	var rows := ceili((low - top) / 6.0) if cloth else 1
	var origin := Vector2(ORIGINS[i])
	var at := Vector2(i * CELL.x, CELL.y if cloth else 0)
	for y in rows + 1:
		for x in cols + 1:
			var p := Vector2(8.0 + 96.0 * x / cols, lerpf(top, low, float(y) / rows))
			var n := _points.size()
			_points.append(origin + p)
			_uv.append((at + p) / Vector2(ATLAS))
			if x > 0 and y > 0:
				var k := n - cols - 1
				_tri.append_array(PackedInt32Array([k - 1, n - 1, n, k - 1, n, k]))
