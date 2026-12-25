extends SceneTree
## The four mask channels are authored offline in 1920 x 1080 image space.
const DEST := "res://assets/start_menu_snow/"
const Fields = preload("res://tools/start_menu_snow/fields.gd")

func _initialize() -> void:
	if (DirAccess.make_dir_recursive_absolute(DEST) != OK
			or Fields.new().build().save_png(DEST + "fields.png") != OK):
		push_error("Could not bake the snowy city landscape fields")
		quit(1)
		return
	print("SNOW_BAKED")
	quit()
