extends "res://tests/map_shop_tests.gd"
const Alchemy = preload("res://scripts/map/map_alchemy.gd")
func run() -> void:
	AudioServer.set_bus_mute(0,true)
	var map: Node = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path="";map.defer_map_music=true
	root.add_child(map);await settle()
	check(map.startup_error.is_empty(),"bag map startup")
	var empty: Dictionary = map.loadout.snapshot()
	empty.owned_units={};empty.placements=[];empty.unit_enhancements={}
	map.loadout.restore(empty)
	for row: Dictionary in Alchemy.recipes():
		check(map.loadout.add_reward({"id":"base.map_reward.preview."+row.id,"item_id":row.id,"quantity":1}).is_empty(),"recipe fixture")
	map.set_inventory_open(true);await settle()
	map.inventory_catalog.set_filter("category","blueprint")
	map.inventory_catalog.set_filter("category","pill_recipe")
	await settle()
	check(map.inventory_catalog.visible_entries().size()==22,"blueprint recipe hierarchy")
	map.inventory_catalog.set_filter("pill_function","cleanse")
	await settle()
	check(map.inventory_catalog.visible_entries().size()==2,"bag function filtering")
	var picker: OptionButton = map.inventory_screen.pill_function_picker
	check(picker.is_visible_in_tree(),"function control shows in recipe category")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.resize(1280,720)
		picture.save_png("res://artifacts/alchemy-integration-20261201/bag.png")
	map.inventory_catalog.reset_filters()
	check(map.inventory_catalog.pill_function.is_empty(),"reset clears function")
	map.deactivate_location();map.queue_free();await settle()
	print("ALCHEMY BAG: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
