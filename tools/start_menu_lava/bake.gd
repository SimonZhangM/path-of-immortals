extends SceneTree
## The four mask channels are authored offline in 1920 x 1080 image space.
const DEST := "res://assets/start_menu_lava/"
const Fields = preload("res://tools/start_menu_lava/fields.gd")

func _initialize() -> void:
	if (DirAccess.make_dir_recursive_absolute(DEST) != OK
			or Fields.new().build().save_png(DEST + "fields.png") != OK):
		push_error("Could not bake the lava landscape fields")
		quit(1)
		return
	print("LAVA_BAKED")
	quit()
