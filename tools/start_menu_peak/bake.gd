extends SceneTree
## Bake only the water, mist and local foliage data. Keep the painting intact.
const SOURCE := "res://assets/UI-startbg-diecuifengyunwu.webp"
const DEST := "res://assets/start_menu_peak/"
const Fields = preload("res://tools/start_menu_peak/fields.gd")
const Branches = preload("res://tools/start_menu_peak/branches.gd")
const Stream = preload("res://tools/start_menu_peak/stream.gd")

func _initialize() -> void:
	var source := load(SOURCE) as Texture2D
	if source == null or source.get_size() != Vector2(Branches.SOURCE_SIZE):
		push_error("Check foliage, shoreline and rock ledges against the peak painting first.")
		quit(1)
		return
	var layers := Branches.new().build(source)
	var fields := Fields.new().build()
	var stream := Stream.new().mesh()
	if (DirAccess.make_dir_recursive_absolute(DEST) != OK
			or fields.save_png(DEST + "fields.png") != OK
			or layers[0].save_png(DEST + "flex.png") != OK
			or layers[1].save_png(DEST + "tiles.png") != OK
			or layers[2].save_png(DEST + "behind.png") != OK
			or ResourceSaver.save(stream, DEST + "stream.res", ResourceSaver.FLAG_COMPRESS) != OK):
		push_error("Could not bake peak weather, foliage and waterfalls.")
		quit(1)
		return
	print("PEAK_BAKED")
	quit()
