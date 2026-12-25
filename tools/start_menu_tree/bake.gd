extends SceneTree
## Rebuild from the imported painting offline. At runtime only the PNGs are needed.
const SOURCE := "res://assets/UI-startbg-lingshufeipu.webp"
const DEST := "res://assets/start_menu_tree/"
const Fields = preload("res://tools/start_menu_tree/fields.gd")
const Willows = preload("res://tools/start_menu_tree/willows.gd")

func _initialize() -> void:
	var source := load(SOURCE) as Texture2D
	var photo := source.get_image() if source != null else null
	if photo == null or photo.get_size() != Vector2i(2787, 1568):
		push_error("Check the willow positions against the original painting.")
		quit(1)
		return
	if (DirAccess.make_dir_recursive_absolute(DEST) != OK
			or Fields.new().build().save_png(DEST + "fields.png") != OK
			or Willows.new().build(photo).save_png(DEST + "willows.png") != OK):
		push_error("Could not bake the start menu spirit tree")
		quit(1)
		return
	print("TREE_BAKED")
	quit()
