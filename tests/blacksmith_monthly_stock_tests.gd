extends "res://tests/map_shop_tests.gd"

const FORGE := "base.map_event.qingshizhen.blacksmith"
const Stock = preload("res://scripts/map/map_shop_stock.gd")
const OUTPUT := "res://artifacts/blacksmith-stock-20261114/"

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
	check(map.startup_error.is_empty(), "town loads all catalogs")
	if not map.startup_error.is_empty(): quit(1); return
	var state: MapLoadoutState = map.loadout
	var shop: MapShop = map.shops[FORGE]
	if OS.get_environment("BLACKSMITH_PREPARE_ONLY") == "1":
		prepare_current_stock(MapLoadoutStore.candidate(state).state, shop)
		map.queue_free()
		await settle()
		print("CURRENT STOCK PREPARE: %d checks, %d failures" % [checks,failures])
		quit(1 if failures else 0)
		return
	check(shop.categories().map(func(c): return c.label) == ["武器","防具","材料","器方"], "approved category order")
	check(shop.definition.products.all(func(p): return p.category != "throwable" and p.category != "ore"), "no old tabs or throwing stock")
	check(shop.definition.products.filter(func(p): return p.category == "armor").all(func(p): return state.records[p.item_id].armor_type == "重甲"), "only heavy armor stocked")
	check(shop.products("material",state).size() == 5, "two existing ores plus three new basic materials")
	for rank in [0,1]:
		var stock := Stock.generate(shop.definition, state.records, rank, state.calendar, 12345)
		check(stock == Stock.generate(shop.definition,state.records,rank,state.calendar,12345), "seeded shelf stable")
		for category in ["weapon","armor"]:
			var ids: Array = stock.items.filter(func(id): return state.records[id].category == category)
			var low := ids.filter(func(id): return MapItemQuality.index(state.records[id].quality) == rank-1).size()
			var same := ids.filter(func(id): return MapItemQuality.index(state.records[id].quality) == rank).size()
			var high := ids.filter(func(id): return MapItemQuality.index(state.records[id].quality) == rank+1).size()
			check([low,same,high] == ([0,6 if category=="weapon" else 4,2] if rank==0 else [2,10,0]), "quota and catalog shortages rank %d %s" % [rank,category])
	var next := state.snapshot()
	next.spirit_stones = 100000
	next.shop_stocks = {shop.definition.id: Stock.generate(shop.definition,state.records,1,state.calendar,12345)}
	check(state.restore(next).is_empty(), "isolated shelf fixture")
	var shelf := state.shop_stocks.duplicate(true)
	check(shop.ensure_stock(state, "").is_empty() and state.shop_stocks == shelf, "reopening keeps current shelf")
	var id: String = shop.products("weapon",state)[0].item_id
	var before := state.snapshot()
	check(not shop.purchase(state,id,2,"").is_empty() and state.snapshot()==before, "reject quantity above one atomically")
	check(not shop.purchase(state,id,1,OUTPUT+"missing/failed.json").is_empty() and state.snapshot()==before, "failed save preserves stock money and inventory")
	var wallet := state.spirit_stones
	var amount := count(state,id)
	check(shop.purchase(state,id,1,OUTPUT+"transaction.json").is_empty(), "purchase one succeeds")
	check(count(state,id)==amount+1 and state.spirit_stones==wallet-shop.buy_unit_price(id), "exact item and payment")
	check(shop.available_quantity(state,id)==0 and not shop.products("weapon",state).any(func(row): return row.item_id==id), "sold item disappears")
	var sold := state.snapshot()
	check(not shop.purchase(state,id,1,"").is_empty() and state.snapshot()==sold, "stale repeat rejected")
	var copy: MapLoadoutState = MapLoadoutStore.candidate(state).state
	var reload_error := MapLoadoutStore.load_into(copy,OUTPUT+"transaction.json")
	check(reload_error.is_empty() and copy.shop_stocks==state.shop_stocks, "stock survives disk reload: "+reload_error)
	check(shop.ensure_stock(copy, "").is_empty() and shop.available_quantity(copy,id)==0, "reloaded shop never replenishes sold stock")
	var invalid := state.snapshot()
	invalid.shop_stocks[shop.definition.id].sold.append(id)
	check(not state.restore(invalid).is_empty() and state.snapshot()==sold, "invalid duplicate sale rejected")
	var date := WorldCalendar.initial([1,30])
	check(Stock.month(date)==0, "month final day")
	WorldCalendar.advance(date,1,"test.month")
	check(Stock.month(date)==1, "restock on first day")
	var old_month := Stock.month(state.calendar)
	WorldCalendar.advance(copy.calendar,30,"test.month")
	check(shop.ensure_stock(copy, "").is_empty() and copy.shop_stocks[shop.definition.id].month==old_month+1 and copy.shop_stocks[shop.definition.id].sold.is_empty(), "next month resets shelf and purchases")
	# Render a filled first page without mouse automation.
	state.restore(before)
	var dialog: MapShopDialog = map.shop_dialog
	dialog.present(map.event_registry.events[FORGE], shop, state, map.player_status)
	dialog.set_selling(false)
	check(dialog.category=="weapon" and dialog._visible_products.size()==8 and dialog.plus_button.disabled, "weapons default and quantity capped")
	for category in ["weapon","armor","material"]:
		dialog.set_category(category)
		await settle()
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUTPUT+category+"-1920.png")
	check(dialog._visible_products.size()==2, "material page renders two ores")
	prepare_current_stock(copy, shop)
	map.queue_free()
	await settle()
	print("BLACKSMITH MONTHLY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func prepare_current_stock(copy: MapLoadoutState, shop: MapShop) -> void:
	# Validate and prepare current-save stock only; real installation is separate.
	for filename in ["live_session.json","quick_save.json"]:
		var source: String = OUTPUT+"source-"+filename
		if not FileAccess.file_exists(source): continue
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source))
		check(copy.restore(raw).is_empty(), "current save validates "+filename)
		check(shop.ensure_stock(copy, "").is_empty(), "current save shelf prepared "+filename)
		raw.shop_stocks = copy.shop_stocks.duplicate(true)
		check(copy.restore(raw).is_empty(), "patched save validates "+filename)
		var file := FileAccess.open(OUTPUT+"candidate-"+filename, FileAccess.WRITE)
		file.store_string(JSON.stringify(raw,"\t"))
		file.close()
