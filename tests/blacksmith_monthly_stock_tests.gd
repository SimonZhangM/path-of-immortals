extends "res://tests/fixtures/shop_test_base.gd"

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
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	check(shop.categories().map(func(c): return c.label) == ["武器","防具","材料","暗器"], "approved category order")
	check(shop.definition.products.all(func(p): return p.category != "throwable" and p.category != "ore"), "no old tabs or throwing stock")
	var smith_gear := shop.definition.products.filter(func(p): return p.category == "armor") as Array
	check(smith_gear.size() == 26 and smith_gear.all(func(p): return state.records[p.item_id].material_tags[0].get_slice(".",2) in ["copper","iron","metal","rattan","stone"]), "smith armor and accessories retained")
	check(shop.product("base.map_item.t01_0067").is_empty(), "spirit armor t01_0067 removed from blacksmith")
	check(shop.products("material",state).size() == 7, "five original materials plus both grades of jade")
	for rank in [0,1]:
		var rank_state: MapLoadoutState = MapLoadoutStore.candidate(state).state
		rank_state.cultivation_rank_id = "base.cultivation.mortal" if rank == 0 else "base.cultivation.qi_refining"
		rank_state.shop_stocks = {}
		var stock := shop._current_stock(rank_state)
		check(stock == shop._current_stock(rank_state), "seeded shelf stable")
		for category in ["weapon","armor"]:
			var ids: Array = stock.items.filter(func(id): return state.records[id].category == category)
			var low := ids.filter(func(id): return MapItemQuality.index(state.records[id].quality) == rank-1).size()
			var same := ids.filter(func(id): return MapItemQuality.index(state.records[id].quality) == rank).size()
			var high := ids.filter(func(id): return MapItemQuality.index(state.records[id].quality) == rank+1).size()
			check([low,same,high] == ([0,6 if category=="weapon" else 4,2] if rank==0 else [2,10,4]), "quota and catalog shortages rank %d %s" % [rank,category])
	var next := state.snapshot()
	next.growth = CultivationGrowth.initial(1)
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
	# Let the town scene own the dialog dependency and release it on teardown.
	var dialog = map.shop_dialog
	dialog.present(map.event_registry.events[FORGE], shop, state, map.player_status)
	dialog.set_selling(false)
	check(dialog.category=="weapon" and dialog._visible_products.size()==8 and dialog.plus_button.disabled, "weapons default and quantity capped")
	for category in ["weapon","armor","material"]:
		dialog.set_category(category)
		await settle()
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUTPUT+category+"-1920.png")
	check(dialog._visible_products.size()==7, "material page renders all seven materials")
	verify_clj_5_03_regressions(map, state)
	map.queue_free()
	await settle()
	print("BLACKSMITH MONTHLY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func complete_river_scene(done: Array, scene_id: String) -> void:
	for req: String in RiverQuest.data.scenes[scene_id].requires:
		complete_river_scene(done, req)
	if scene_id not in done: done.append(scene_id)

func verify_clj_5_03_regressions(map: Node, base_state: MapLoadoutState) -> void:
	# 1. Armor-type purity and full catalog routing across all four monthly shops.
	var general: MapShop = map.shops["base.map_event.qingshizhen.shop"]
	var forge: MapShop = map.shops[FORGE]
	var town_sect: MapShop = map.shops["base.map_event.qingshizhen.sect"]
	var mountain_sect := MapShop.new()
	check(mountain_sect.load_catalog("res://data/shops/qinglanzong_sect.json", base_state).is_empty(), "qinglanzong sect catalog valid")
	var general_gear := general.definition.products.filter(func(p): return p.category == "armor") as Array
	check(general_gear.size() == 26 and general_gear.all(func(p): return base_state.records[p.item_id].material_tags[0].get_slice(".",2) in ["cloth","leather","silk","wood"]), "general armor and accessories retained")
	check(not general.product("base.map_item.t01_0014").is_empty() and general.product("base.map_item.t01_0011").is_empty() and general.product("base.map_item.t01_0059").is_empty(), "general includes cloth bracer and excludes heavy/spirit armor")
	for sect: MapShop in [town_sect, mountain_sect]:
		var sect_gear := sect.definition.products.filter(func(p): return p.category == "armor") as Array
		check(sect_gear.size() == 18 and sect_gear.all(func(p): return base_state.records[p.item_id].get("barrier_capacity",0)>0), "sect barrier gear retained: " + sect.definition.id)
		check(not sect.product("base.map_item.t01_0067").is_empty(), "sect includes converted thunder bracer t01_0067: " + sect.definition.id)
		check(sect.definition.products.filter(func(p): return p.category == "artifact").size() == 49, "sect stocks all 49 artifacts: " + sect.definition.id)
		check(not sect.product("base.map_item.t01_0019").is_empty() and sect.product("base.map_item.training_guide_stone").is_empty(), "sect includes ordinary artifacts and excludes guide stone: " + sect.definition.id)
	# 2. Locked key item warm_jade never enters monthly stock draw pool before return_jade.
	var jade := "base.map_item.warm_jade"
	for rank_id in ["base.cultivation.mortal", "base.cultivation.qi_refining"]:
		var locked_state: MapLoadoutState = MapLoadoutStore.candidate(base_state).state
		var snap := locked_state.snapshot()
		snap.growth = CultivationGrowth.initial(0 if rank_id == "base.cultivation.mortal" else 1)
		snap.shop_stocks = {}
		snap.quests[RiverQuest.ID].done = []
		check(locked_state.restore(snap).is_empty() and not locked_state.ordinary_acquisition_allowed(jade), "locked warm_jade fixture " + rank_id)
		for sect: MapShop in [town_sect, mountain_sect]:
			var drawn_jade := false
			for m in 12:
				locked_state.calendar.elapsed_days = m * 30
				locked_state.shop_stocks = {}
				var s := sect._current_stock(locked_state)
				if jade in s.items: drawn_jade = true
				var visible_low: int = s.items.filter(func(item_id): return locked_state.records[item_id].category == "artifact" and locked_state.records[item_id].quality == "下品").size()
				check(visible_low == (3 if rank_id == "base.cultivation.mortal" else 2), "full lower-grade artifact quota without locked jade")
			check(not drawn_jade, "locked warm_jade excluded across 12 months in " + sect.definition.id + " " + rank_id)
	# Unlocked warm_jade becomes eligible after return_jade.
	var unlocked_state: MapLoadoutState = MapLoadoutStore.candidate(base_state).state
	var unlocked_snap := unlocked_state.snapshot()
	unlocked_snap.growth = CultivationGrowth.initial(0)
	unlocked_snap.shop_stocks = {}
	complete_river_scene(unlocked_snap.quests[RiverQuest.ID].done, "return_jade")
	unlocked_snap.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	check(unlocked_state.restore(unlocked_snap).is_empty() and unlocked_state.ordinary_acquisition_allowed(jade), "unlocked warm_jade fixture")
	var unlocked_hits := 0
	for m in 12:
		unlocked_state.calendar.elapsed_days = m * 30
		unlocked_state.shop_stocks = {}
		if jade in town_sect._current_stock(unlocked_state).items: unlocked_hits += 1
	check(unlocked_hits > 0, "unlocked warm_jade eligible in sect monthly pool")
	# 3. Cross-shop monthly equipment isolation between Qingshizhen and Qinglanzong sect shops.
	var iso_state: MapLoadoutState = MapLoadoutStore.candidate(base_state).state
	var iso_snap := iso_state.snapshot()
	iso_snap.growth = CultivationGrowth.initial(1)
	iso_snap.spirit_stones = 100000
	iso_snap.shop_stocks = {}
	check(iso_state.restore(iso_snap).is_empty(), "cross-shop fixture")
	var iso_path := OUTPUT + "cross-shop.json"
	check(town_sect.ensure_stock(iso_state, iso_path).is_empty() and mountain_sect.ensure_stock(iso_state, iso_path).is_empty(), "both sect shelves initialized")
	var town_before: Dictionary = iso_state.shop_stocks[town_sect.definition.id].duplicate(true)
	var mountain_item: String = mountain_sect.products("artifact", iso_state)[0].item_id
	check(mountain_sect.purchase(iso_state, mountain_item, 1, iso_path).is_empty(), "mountain sect artifact purchase commits")
	check(iso_state.shop_stocks[town_sect.definition.id] == town_before, "mountain sect purchase leaves town sect ledger untouched")
	check(mountain_sect.available_quantity(iso_state, mountain_item) == 0, "mountain sect artifact marked sold")
	var reloaded_iso: MapLoadoutState = MapLoadoutStore.candidate(base_state).state
	check(MapLoadoutStore.load_into(reloaded_iso, iso_path).is_empty() and reloaded_iso.shop_stocks == iso_state.shop_stocks, "both sect ledgers survive reload")
	# 4. ensure_stock write failure, retry with identical seed, and legacy record migration.
	var retry_state: MapLoadoutState = MapLoadoutStore.candidate(base_state).state
	var retry_snap := retry_state.snapshot()
	retry_snap.growth = CultivationGrowth.initial(1)
	retry_snap.shop_stocks = {}
	check(retry_state.restore(retry_snap).is_empty(), "ensure_stock retry fixture")
	var expected_shelf := forge._current_stock(retry_state)
	check(not forge.ensure_stock(retry_state, OUTPUT + "missing/ensure-fail.json").is_empty() and retry_state.shop_stocks.is_empty(), "failed ensure_stock leaves live state untouched")
	var retry_path := OUTPUT + "ensure-retry.json"
	check(forge.ensure_stock(retry_state, retry_path).is_empty() and retry_state.shop_stocks[forge.definition.id] == expected_shelf, "ensure_stock retry produces identical deterministic shelf")
	# Legacy record missing material_purchases preserves sold equipment on failure & retry.
	var sold_eq: String = forge.products("weapon", retry_state)[0].item_id
	var legacy_snap := retry_state.snapshot()
	legacy_snap.shop_stocks[forge.definition.id].sold = [sold_eq]
	legacy_snap.shop_stocks[forge.definition.id].erase("material_purchases")
	check(retry_state.restore(legacy_snap).is_empty(), "legacy shelf without material_purchases loads")
	check(not forge.ensure_stock(retry_state, OUTPUT + "missing/legacy-fail.json").is_empty() and not retry_state.shop_stocks[forge.definition.id].has("material_purchases") and sold_eq in retry_state.shop_stocks[forge.definition.id].sold, "failed legacy migration keeps old record and sold item")
	check(forge.ensure_stock(retry_state, retry_path).is_empty() and retry_state.shop_stocks[forge.definition.id].has("material_purchases") and forge.available_quantity(retry_state, sold_eq) == 0, "legacy migration retry adds material_purchases and preserves sold item")
	# 5. MapShopStock.valid, MapShop.configure, and Stock.generate boundary defenses.
	check(not Stock.valid({"base.shop.": {"month": 0, "items": [], "sold": []}}, base_state.records), "empty shop_id suffix rejected")
	check(not Stock.valid({forge.definition.id: {"month": Stock.MAX_MONTH + 1, "items": [], "sold": []}}, base_state.records), "month above MAX_MONTH rejected")
	check(not Stock.valid({forge.definition.id: {"month": -1, "items": [], "sold": []}}, base_state.records), "negative month rejected")
	check(not Stock.valid({forge.definition.id: {"month": 0, "items": [sold_eq, sold_eq], "sold": []}}, base_state.records), "duplicate items rejected")
	check(not Stock.valid({forge.definition.id: {"month": 0, "items": [], "sold": [sold_eq]}}, base_state.records), "sold absent from items rejected")
	var bad_quota := forge.definition.duplicate(true)
	bad_quota.monthly_stock.mortal_quotas = [1, 6, 2]
	check(not MapShop.new().configure(bad_quota, base_state).is_empty(), "nonzero mortal low quota rejected")
	var bad_cat := forge.definition.duplicate(true)
	bad_cat.monthly_stock.categories.append("material")
	check(not MapShop.new().configure(bad_cat, base_state).is_empty(), "material category in monthly_stock rejected")
	var ungraded_records := base_state.records.duplicate()
	var ungraded_def := forge.definition.duplicate(true)
	ungraded_def.products.append({"item_id": "base.map_item.broken_mirror", "category": "weapon"})
	var zero_stock := Stock.generate(ungraded_def, ungraded_records, 0, base_state.calendar, 12345)
	check("base.map_item.broken_mirror" not in zero_stock.items, "rank 0 offset 0 ignores ungraded quality_index -1")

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
