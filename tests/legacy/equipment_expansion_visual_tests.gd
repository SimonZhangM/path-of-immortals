extends "res://tests/map_shop_tests.gd"
const PREFIX := "base.map_item.expansion_"
func run() -> void:
	create_timer(50).timeout.connect(func():quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO;root.size=Vector2i(1920,1080)
	var map=load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path="";map.defer_map_music=true
	root.add_child(map);map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"town startup "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1);return
	var state: MapLoadoutState=map.loadout
	state.cultivation_rank_id="base.cultivation.qi_refining";state.spirit_stones=10000
	for sample: Array in [["blacksmith","weapon","sandieqiang"],["sect","armor","tingyuxiu"],["sect","artifact","tiaoyuanchi"]]:
		var event: String="base.map_event.qingshizhen."+sample[0]
		var shop: MapShop=map.shops[event]
		state.shop_stocks[shop.definition.id]={"month":MapShop.Stock.month(state.calendar),"items":[PREFIX+sample[2]],"sold":[],"material_purchases":{}}
		map.shop_dialog.present(map.event_registry.events[event],shop,state,map.player_status)
		map.shop_dialog.set_selling(false);map.shop_dialog.set_category(sample[1]);map.shop_dialog.select_slot(0)
		await settle()
		check(map.shop_dialog.selected_id==PREFIX+sample[2],"render correct selected item")
		var text: String=map.shop_dialog.details.get_node("RealItemEffects").get_parsed_text()
		check(text.contains(ItemTooltip.effect_text(state.registry.get_item(PREFIX+sample[2])).split("\n")[0].left(8)),"approved functional rules visible")
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/equipment-expansion-20261116/"+sample[2]+"-1920.png")
	map.queue_free();await settle()
	print("EXPANSION VISUAL: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
