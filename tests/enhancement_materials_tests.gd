extends "res://tests/map_shop_tests.gd"

const OUTPUT := "res://artifacts/enhancement-material-integration-20261114/"

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "all shops and new material catalog load: " + map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	var state: MapLoadoutState = map.loadout
	var fixture := state.snapshot()
	fixture.spirit_stones = 10000
	check(state.restore(fixture).is_empty(), "isolated funded state")
	var material_filter := OS.get_environment("ENHANCEMENT_MATERIALS_ITEM")
	for row in [["jingtiekuang","blacksmith","material",12],["yingmu","blacksmith","material",3],["jianshi","blacksmith","material",3],["cumabu","shop","grocery",3],["culingyu","sect","material",6],["lingyu","sect","material",12],["shupi","shop","grocery",3]]:
		if not material_filter.is_empty() and row[0] != material_filter: continue
		var id: String = "base.material." + row[0]
		var shop: MapShop = map.shops["base.map_event.qingshizhen." + row[1]]
		var record: Dictionary = state.records.get(id,{})
		check(not record.is_empty() and not record.grant_on_start and count(state,id)==0, "registered without gifting " + id)
		check(shop.products(row[2],state).any(func(p): return p.item_id==id), "material in intended shop category " + id)
		check(shop.buy_unit_price(id)==row[3] and not shop.monthly_item(id), "low price and no equipment monthly quota " + id)
		var art: Texture2D = load(record.icon)
		check(art.get_size()==Vector2(627,627) and art.get_image().has_mipmaps(), "full transparent asset imported with mipmaps " + id)
		check(not state.inventory.equipment_allowed(state.registry.get_item(id)), "crafting material cannot enter battle board " + id)
		if row[0] == "shupi":
			check(record.category == "beast" and record.subcategory == "皮革" and record.enhancement_material_kind == "basic" and record.enhancement_material_group == "leather", "processed leather is explicitly basic, not a drop")
			check(not record.has("source_enemy_id") and record.effects.is_empty(), "processed leather has no enemy origin or combat effects")
			var preprocessing: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/sources/enhancement-preprocessed.json"))
			var recipes: Array = preprocessing.rows.filter(func(r): return r.basic_material_ids.has(id))
			check(recipes.size() == 9 and recipes.filter(func(r): return r.category == "weapon").size() == 4, "all four whips and five leather armors reference the live material")
			check(recipes.all(func(r): return r.planned_basic_material_ids.is_empty() and r.basic_count_each_stage == (2 if r.quality == "下品" else 4)), "live leather uses two or four per stage")
		var wallet := state.spirit_stones
		check(shop.purchase(state,id,2,OUTPUT+"transaction.json").is_empty(), "purchase material " + id)
		check(count(state,id)==2 and state.spirit_stones==wallet-2*int(row[3]), "exact purchase result " + id)
		var copy: MapLoadoutState = MapLoadoutStore.candidate(state).state
		check(MapLoadoutStore.load_into(copy,OUTPUT+"transaction.json").is_empty() and count(copy,id)==2, "material ownership survives save reload " + id)
		var sale_wallet := state.spirit_stones
		check(shop.sell(state,id,2,OUTPUT+"transaction.json").is_empty() and count(state,id)==0, "same shop can buy back its material " + id)
		if row[0] == "shupi": check(state.spirit_stones == sale_wallet + 2, "leather sells for one stone per unit")
	if DisplayServer.get_name() != "headless":
		for row in [["blacksmith","n23","material"],["shop","n16","grocery"],["sect","n01","material"]]:
			if material_filter == "shupi" and row[0] != "shop": continue
			map.travel.current_node_id = "base.map.quyu.qingshizhen.point."+row[1]
			map.travel.mode = "idle"
			check(map._try_start_event(map.travel.current_node_id,"click",true), "open shop for static render " + row[0])
			map.shop_dialog.set_selling(false)
			map.shop_dialog.set_category(row[2])
			check(map.shop_dialog.slot_frames[0].visible and not map.shop_dialog.conversation_view.visible, "material shelf visible for static render " + row[0])
			await settle()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUTPUT+row[0]+"-1920.png")
			map._close_shop()
	map.queue_free()
	await settle()
	print("ENHANCEMENT MATERIALS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
