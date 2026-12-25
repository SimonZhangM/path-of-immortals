extends SceneTree
## Offline only. Positions use the same original painting as the menu shader.
const SOURCE := "res://assets/UI-startbg-yunhaixiangong.webp"
const DEST := "res://assets/start_menu_palace/"
const Fields = preload("res://tools/start_menu_palace/fields.gd")

func _initialize() -> void:
	var source := load(SOURCE) as Texture2D
	if source == null or source.get_size() != Vector2(2787, 1568):
		push_error("Check the palace clouds and waterfall coordinates against the source first.")
		quit(1)
		return
	var landscape := Fields.new()
	var fields := landscape.build()
	if (DirAccess.make_dir_recursive_absolute(DEST) != OK
			or fields.save_png(DEST + "fields.png") != OK
			or ResourceSaver.save(landscape.mesh(), DEST + "falls.res", ResourceSaver.FLAG_COMPRESS) != OK):
		push_error("Could not bake palace clouds and falls")
		quit(1)
		return
	print("PALACE_BAKED streams=", landscape.count, " vertices=", landscape.vertices.size())
	quit()
