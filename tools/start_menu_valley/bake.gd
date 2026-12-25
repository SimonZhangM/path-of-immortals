extends SceneTree
## Offline only. Mask channels carry data even at zero alpha.
const SOURCE := "res://assets/UI-startbg-hechuanwangji.webp"
const DEST := "res://assets/start_menu_valley/"
const Fields = preload("res://tools/start_menu_valley/fields.gd")
const Branches = preload("res://tools/start_menu_valley/branches.gd")

func _initialize() -> void:
	var source := load(SOURCE) as Texture2D
	if source == null or source.get_size() != Vector2(Branches.SOURCE_SIZE):
		push_error("Check the valley, flags and fields against the original painting first.")
		quit(1)
		return
	var layers := Branches.new().build(source)
	var terrain := Fields.new()
	if (DirAccess.make_dir_recursive_absolute(DEST) != OK
			or terrain.build().save_png(DEST + "fields.png") != OK
			or terrain.harvest(source).save_png(DEST + "harvest.png") != OK
			or layers[0].save_png(DEST + "flex.png") != OK
			or layers[1].save_png(DEST + "tiles.png") != OK
			or layers[2].save_png(DEST + "behind.png") != OK):
		push_error("Could not bake the valley wind, clouds, water or wheat.")
		quit(1)
		return
	print("VALLEY_BAKED plots=", Fields.FARMS.size(), " patches=", layers[2].get_size())
	quit()
