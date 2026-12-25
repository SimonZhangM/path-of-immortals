extends SceneTree
## Offline only. Keep imported RGBA values intact, even where alpha is zero.
const SOURCE := "res://assets/UI-startbg-tianheshangyu.webp"
const DEST := "res://assets/start_menu_market/"
const Fields = preload("res://tools/start_menu_market/fields.gd")
const Branches = preload("res://tools/start_menu_market/branches.gd")

func _initialize() -> void:
	var source := load(SOURCE) as Texture2D
	if source == null or source.get_size() != Vector2(2784, 1566):
		push_error("Check the market tree and lantern positions against the source first.")
		quit(1)
		return
	var canopy := Branches.new()
	var layers := canopy.build(source)
	var fields := Fields.new().build()
	if (DirAccess.make_dir_recursive_absolute(DEST) != OK
			or fields.save_png(DEST + "fields.png") != OK
			or layers[0].save_png(DEST + "flex.png") != OK
			or layers[1].save_png(DEST + "behind.png") != OK):
		push_error("Could not bake market lanterns, weather and foliage")
		quit(1)
		return
	print("MARKET_BAKED lanterns=", Fields.LIGHTS.size(), " branches=", canopy.limbs, " tips=", canopy.tips)
	quit()
