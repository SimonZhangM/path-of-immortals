extends "res://tests/map_shop_tests.gd"

const OUT := "res://artifacts/item-art-adoption-20261127/"
const INCENSE := "base.map_item.xiang"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var specs: Array = JSON.parse_string(FileAccess.get_file_as_string("res://docs/sources/talisman-preflight-20261126.json")).items
	var statuses: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/battle_special_statuses.json"))
	for town in ["qingshizhen", "qinglanzong"]:
		if not OS.get_environment("ITEM_ART_TOWN").is_empty() and town != OS.get_environment("ITEM_ART_TOWN"): continue
		var map = load("res://scenes/maps/" + town + ".tscn").instantiate()
		map.inventory_save_path = ""
		map.defer_map_music = true
		root.add_child(map)
		map.set_process(false)
		await settle()
		check(map.startup_error.is_empty(), town + " startup " + map.startup_error)
		if not map.startup_error.is_empty(): quit(1); return
		map._ensure_event_views()
		var state: MapLoadoutState = map.loadout
		state.cultivation_rank_id = "base.cultivation.qi_refining"
		state.spirit_stones = 10000
		state.bag_capacity = 999
		var event: String = "base.map_event." + town + (".sect" if town == "qingshizhen" else ".sect_shop")
		var shop: MapShop = map.shops[event]
		check(shop.products("talisman", state).size() == 29, town + " all29 offered")
		for spec: Dictionary in specs:
			var record: Dictionary = state.records[spec.id]
			check(record.icon == spec.icon and record.art_status.begins_with("用户"), spec.name + " adopted art")
			var texture: Texture2D = load(record.icon)
			check(texture != null and texture.get_image().has_mipmaps(), spec.name + " mipmaps")
			check(shop.buy_unit_price(spec.id) == ceili(spec.base_price * 1.5), spec.name + " approved buy price")
			check(shop.pricing.sell_unit_price(spec.id) == floori(spec.base_price * 0.5), spec.name + " approved sell price")
			check(shop.available_quantity(state, spec.id) == 999 and not shop.monthly_item(spec.id) and not shop.monthly_material(spec.id), spec.name + " regular stock")
			if spec.talisman_type == "sustained":
				check(statuses.filter(func(s): return s.name == spec.name and s.icon == spec.icon).size() == 1, spec.name + " status art")
		state.cultivation_rank_id = "base.cultivation.mortal"
		check(shop.products("talisman", state).is_empty(), town + " mortal purchase gate")
		state.cultivation_rank_id = "base.cultivation.qi_refining"
		var before := count(state, specs[0].id)
		check(shop.purchase(state, specs[0].id, 2, OUT + town + "-save.json").is_empty(), town + " purchase2")
		check(count(state, specs[0].id) == before + 2 and shop.available_quantity(state, specs[0].id) == 999, town + " purchase units / no monthly deduction")
		map.shop_dialog.present(map.event_registry.events[event], shop, state, map.player_status)
		map.shop_dialog.set_selling(false)
		map.shop_dialog.set_category("talisman")
		for page_index in 4:
			map.shop_dialog.page = page_index
			map.shop_dialog._refresh_page()
			map.shop_dialog.select_slot(0)
			await settle()
			check(map.shop_dialog._visible_products.size() == (5 if page_index == 3 else 8), town + " page " + str(page_index))
			await screenshot(town + "-page" + str(page_index + 1))
		if town == "qingshizhen":
			var general: MapShop = map.shops[EVENT]
			var item: ItemData = state.registry.get_item(INCENSE)
			check(item != null and item.category == "misc" and not item.is_key_item(), "incense is ordinary misc")
			check(general.buy_unit_price(INCENSE) == 2 and general.pricing.sell_unit_price(INCENSE) == 1, "incense buy2 sell1")
			check(not state.inventory.equipment_allowed(item) and state.inventory.available_cells(INCENSE).is_empty(), "misc cannot equip")
			check(MapLoadoutState.counts_toward_bag_capacity(item), "misc counts bag kind")
			check(not str(ItemTooltip.classification_tags(item)).contains("占格"), "misc hides combat footprint")
			state.cultivation_rank_id = "base.cultivation.mortal"
			var stones := state.spirit_stones
			check(general.purchase(state, INCENSE, 2, OUT + "incense-save.json").is_empty(), "incense mortal purchase")
			check(count(state, INCENSE) == 2 and state.spirit_stones == stones - 4, "2 units are 2 sticks")
			check(general.sell(state, INCENSE, 1, OUT + "incense-save.json").is_empty(), "incense sell")
			check(count(state, INCENSE) == 1 and state.spirit_stones == stones - 3, "incense exact sale")
			var restored: MapLoadoutState = MapLoadoutStore.candidate(state).state
			check(MapLoadoutStore.load_into(restored, OUT + "incense-save.json").is_empty() and count(restored, INCENSE) == 1, "incense save reload")
			var texture: Texture2D = load(item.icon_path)
			check(texture != null and texture.get_image().has_mipmaps(), "incense mipmaps")
			map.shop_dialog.present(map.event_registry.events[EVENT], general, state, map.player_status)
			map.shop_dialog.set_selling(false)
			map.shop_dialog.set_category("grocery")
			for i in map.shop_dialog._visible_products.size():
				if map.shop_dialog._visible_products[i].item_id == INCENSE: map.shop_dialog.select_slot(i)
			await settle()
			check(map.shop_dialog.details.get_node("RealItemEffects").get_parsed_text().contains("每个为1支香"), "incense visible description")
			await screenshot("incense-shop")
		map.queue_free()
		await process_frame
	print("ITEM ART SHOP ADOPTION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func screenshot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + label + ".png")
