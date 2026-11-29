extends "res://tests/map_shop_tests.gd"

func run() -> void:
	create_timer(50).timeout.connect(func():quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO;root.size=Vector2i(1920,1080)
	var map=load("res://scenes/maps/qinglanzong.tscn").instantiate()
	map.inventory_save_path="";map.defer_map_music=true
	root.add_child(map);map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"town startup "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1);return
	var state: MapLoadoutState=map.loadout
	state.cultivation_rank_id="base.cultivation.qi_refining";state.spirit_stones=1000
	map._ensure_event_views()
	var event: String="base.map_event.qinglanzong.sect_shop"
	var catalog: Array=JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/inventory_items.json"))
	var statuses: Array=JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/battle_special_statuses.json"))
	for code in ["zhenweifu","huxingfu","bifengfu","qingshenfu","jielingfu"]:
		var id: String="base.map_item.talisman_"+code
		var icon: String="res://assets/item-talisman-lp-"+code+".webp"
		var entry: Dictionary=catalog.filter(func(row):return row.id==id)[0]
		check(entry.icon==icon and entry.art_status.begins_with("用户"),code+" adopted art")
		var status: Dictionary=statuses.filter(func(row):return row.name==entry.name)[0]
		check(status.icon==icon,code+" status icon")
		var texture: Texture2D=load(icon)
		check(texture!=null and texture.get_image().has_mipmaps(),code+" texture and mipmaps")
		check(map.shops[event].buy_unit_price(id)==15,code+" price 15")
		check(map.shops[event].purchase_realm_allowed(state,id),code+" qi allowed")
		var rank: String=state.cultivation_rank_id
		state.cultivation_rank_id="base.cultivation.mortal"
		check(not map.shops[event].purchase_realm_allowed(state,id),code+" mortal blocked")
		state.cultivation_rank_id=rank
	map.shop_dialog.present(map.event_registry.events[event],map.shops[event],state,map.player_status)
	map.shop_dialog.set_selling(false);map.shop_dialog.set_category("talisman");map.shop_dialog.select_slot(0)
	await settle()
	check(map.shops[event].products("talisman",state).size()==29 and map.shop_dialog._visible_products.size()==8,"29 catalog / first page8")
	var text: String=map.shop_dialog.details.get_node("RealItemEffects").get_parsed_text()
	check(text.contains("持续型") and text.contains("60秒"),"real functional description")
	check(not map.shop_dialog.buy_button.disabled,"purchasable at qi")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/talisman-v2/qinglanzong-29-1920.png")
	var seen: Array=[]
	for page_index in 4:
		map.shop_dialog.page=page_index;map.shop_dialog._refresh_page();map.shop_dialog.select_slot(0)
		await settle()
		check(map.shop_dialog._visible_products.size()==(5 if page_index==3 else 8),"page quantity "+str(page_index))
		for row: Dictionary in map.shop_dialog._visible_products: seen.append(row.item_id)
		if DisplayServer.get_name()!="headless" and page_index in [1,3]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/talisman-v2/qinglanzong-page%d-1920.png"%(page_index+1))
	check(seen.size()==29 and seen.all(func(id):return seen.count(id)==1),"all29 reachable without duplicates")
	print("TALISMAN VISUAL: %d checks, %d failures"%[checks,failures])
	map.queue_free();await process_frame
	quit(1 if failures else 0)
