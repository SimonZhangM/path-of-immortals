extends SceneTree
## Static preview with authored recipes; no input, grants, production or saves.
const Alchemy = preload("res://scripts/map/map_alchemy.gd")
const Picker = preload("res://scripts/map/map_alchemy_recipe_picker.gd")
const OUT := "res://artifacts/alchemy-picker-layout-20261202/"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	create_timer(30).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	var registry := ContentRegistry.new()
	assert(registry.load_base_content(),str(registry.errors))
	var created := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	assert(created.error.is_empty(),created.error)
	var recipes := Alchemy.recipes()
	for recipe: Dictionary in recipes:
		recipe.category = Alchemy.FUNCTIONS.get(Alchemy.function_key(created.state.records[recipe.output_item_id]),"")
		recipe.yield_min = recipe.base_yield
		recipe.yield_max = recipe.base_yield
	root.content_scale_size = Vector2i.ZERO
	var picker := Picker.new()
	root.add_child(picker)
	picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picker.configure(created.state)
	assert(picker.set_recipes(recipes).is_empty())
	for dimensions in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = dimensions
		for id in ["base.pill_recipe.hemostatic_pill","base.pill_recipe.jinsuidan"]:
			picker.present(id)
			for frame in 8: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUT+id.get_slice(".",2)+"-%d.png"%dimensions.y)
	picker.queue_free()
	for frame in 8: await process_frame
	print("ALCHEMY DETAIL PREVIEW: authored recipes, 1080p/2K; no input or saves.")
	quit()
