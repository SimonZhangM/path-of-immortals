extends SceneTree
## Offline only. The shore and window masks share RGBA, including pixels
## whose alpha is zero. Never fix transparent borders on these textures.
const SOURCE := "res://assets/UI-startbg-baishacunyueye.webp"
const DEST := "res://assets/start_menu_moon/"
const Fields = preload("res://tools/start_menu_moon/fields.gd")
const Branches = preload("res://tools/start_menu_moon/branches.gd")

func _initialize() -> void:
	var source := load(SOURCE) as Texture2D
	if source == null or source.get_size() != Vector2(Branches.SOURCE_SIZE):
		push_error("Check the village shore, lamps, chimney and canopy against the painting first.")
		quit(1)
		return
	var layers := Branches.new().build(source)
	var fields := Fields.new().build()
	if (DirAccess.make_dir_recursive_absolute(DEST) != OK
			or fields.save_png(DEST + "fields.png") != OK
			or layers[0].save_png(DEST + "flex.png") != OK
			or layers[1].save_png(DEST + "tiles.png") != OK
			or layers[2].save_png(DEST + "behind.png") != OK):
		push_error("Could not bake the village lighting, tide and wind textures.")
		quit(1)
		return
	print("MOON_BAKED lanterns=", Fields.PIER.size(), " rooms=", Fields.ROOMS.size())
	quit()
