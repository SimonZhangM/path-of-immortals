extends SceneTree
## Static check and rendering of authored recipe costs; no input or save access.
const Alchemy = preload("res://scripts/map/map_alchemy.gd")
const Picker = preload("res://scripts/map/map_alchemy_recipe_picker.gd")
const OUT := "res://artifacts/alchemy-recipe-costs-20261201/"

func _initialize() -> void:
	run.call_deferred()

func settle() -> void:
	for frame in 8: await process_frame

func capture(filename: String) -> void:
	await settle()
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OUT+filename+".png") == OK)

func run() -> void:
	create_timer(30).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	var registry := ContentRegistry.new()
	assert(registry.load_base_content(), str(registry.errors))
	var created := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	assert(created.error.is_empty(),created.error)
	var state: MapLoadoutState = created.state
	var recipes := Alchemy.recipes()
	for recipe: Dictionary in recipes:
		var item := registry.item_for_entry(state.records[recipe.id])
		var line := "耗时：%d日 · 炉资：%d灵石" % [recipe.days,recipe.stone_cost]
		assert(ItemTooltip.effect_text(item).contains(line),recipe.id)
		recipe.category = Alchemy.FUNCTIONS.get(Alchemy.function_key(state.records[recipe.output_item_id]),"")
		recipe.yield_min = recipe.base_yield
		recipe.yield_max = recipe.base_yield
	await settle()
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var picker := Picker.new()
	root.add_child(picker)
	picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picker.configure(state)
	assert(picker.set_recipes(recipes).is_empty())
	picker.present("base.pill_recipe.hemostatic_pill")
	await capture("picker")
	picker.queue_free()
	await settle()
	var previews: Array[ItemTooltip] = []
	for id in ["base.pill_recipe.hemostatic_pill","base.pill_recipe.jinsuidan"]:
		var tip := ItemTooltip.new()
		tip.configure(registry.item_for_entry(state.records[id]),{},-1,0,true)
		root.add_child(tip)
		tip.position = Vector2(90+previews.size()*900,160)
		previews.append(tip)
	await capture("tooltips")
	for tip in previews: tip.queue_free()
	await settle()
	print("ALCHEMY COSTS: all %d recipe descriptions match authored per-batch days/fee; picker and tooltips rendered; no input/saves." % recipes.size())
	quit()
