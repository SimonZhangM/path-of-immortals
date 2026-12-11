extends "res://tests/map_shop_tests.gd"

const CATALOGS := ["qingshizhen_shop","qingshizhen_herbalist","qingshizhen_sect","qingshizhen_blacksmith","qingshizhen_alchemy"]
const LABELS := ["武器|防具|食物|杂货","药材|诱饵","法器|防具|符箓|材料","武器|防具|材料|暗器","丹药|丹方"]

func verify_data(state: MapLoadoutState) -> Array[MapShop]:
	var shops: Array[MapShop] = []
	for index in CATALOGS.size():
		var shop := MapShop.new()
		check(shop.load_catalog("res://data/shops/%s.json" % CATALOGS[index],state).is_empty(),"catalog valid "+CATALOGS[index])
		shops.append(shop)
		check("|".join(shop.categories().map(func(row): return row.label))==LABELS[index],"approved ordered tabs")
		check(not shop.products().is_empty(),"catalog has stocked products "+CATALOGS[index])
		for row: Dictionary in shop.products():
			check(shop.category_for(state.records[row.item_id])==row.category,"stock matches venue scope")
			if not row.has("fixed_buy_price"):
				check(shop.buy_quote(row.item_id).original_unit==shop.pricing.buy_unit_price(row.item_id),"undiscounted stock quote uses approved base price")
				check(shop.pricing.sell_unit_price(row.item_id)>0,"stock has an approved sale quote")
			else:
				check(shop.buy_unit_price(row.item_id)==int(row.fixed_buy_price),"fixed buy price honored "+row.item_id)
	var throwable_count := 0
	for record: Dictionary in state.records.values():
		var venues := shops.filter(func(shop): return not shop.category_for(record).is_empty())
		var cat: String = record.category
		var sub: String = record.get("subcategory","")
		if cat == "throwable":
			throwable_count += 1
			check(venues.size()==1 and venues[0]==shops[3] and shops[3].category_for(record)=="throwable","throwable routed to blacksmith "+record.name)
		elif cat == "board" or cat in ["book","spell","food"]:
			check(venues.is_empty(),"non-town-shop category stays unrouted "+record.name)
		elif cat == "weapon":
			check(venues.size()==2 and shops[0] in venues and shops[3] in venues,"weapon accepted by general and blacksmith "+record.name)
		elif cat == "armor":
			check(venues.size()==3 and shops[0] in venues and shops[2] in venues and shops[3] in venues,"armor accepted by general/sect/blacksmith "+record.name)
		elif cat in ["artifact","talisman"]:
			check(venues.size()==1 and venues[0]==shops[2],"sect item routed to sect "+record.name)
		elif cat in ["pill","pill_recipe"]:
			check(venues.size()==1 and venues[0]==shops[4],"alchemy item routed to alchemy "+record.name)
		elif cat == "plant" and sub == "药材":
			check(venues.size()==3 and shops[1] in venues and shops[2] in venues and shops[3] in venues,"herb accepted by herbalist and broad material shops "+record.name)
		elif cat == "plant" and sub == "木材":
			check(venues.size()==2 and shops[1] not in venues and shops[2] in venues and shops[3] in venues,"lumber excluded from herbalist "+record.name)
		elif cat == "plant" and sub == "布料":
			check(venues.size()==3 and shops[1] not in venues and shops[0] in venues and shops[2] in venues and shops[3] in venues,"cloth excluded from herbalist "+record.name)
		elif cat == "key":
			if sub in ["采药工具","采矿工具"]:
				check(venues.size()==1 and venues[0]==shops[0],"gathering tool scoped to general "+record.name)
			else:
				check(venues.is_empty(),"other key items stay unrouted "+record.name)
	check(throwable_count==14,"all 14 throwables routed to blacksmith")
	var raw := shops[0].definition.duplicate(true)
	raw.products.append({"item_id":"base.map_item.t01_0111","category":"weapon"})
	check(not MapShop.new().configure(raw,state).is_empty(),"general rejects blacksmith throwable")
	raw = shops[0].definition.duplicate(true)
	raw.products[0].category = "food"
	check(not MapShop.new().configure(raw,state).is_empty(),"reserved category cannot smuggle an item")
	raw = shops[0].definition.duplicate(true)
	raw.products = []
	check(MapShop.new().configure(raw,state).is_empty(),"empty future stock is valid")
	return shops

func verify_prices(state: MapLoadoutState, shop: MapShop) -> void:
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MapShop.RULES_PATH))
	var id := "base.map_item.qingshi_short_sword"
	var priced := MapShop.new()
	check(priced.configure(shop.definition,state,rules,{"prices":{id:101}}).is_empty(),"isolated base table accepted")
	check(priced.buy_unit_price(id)==152 and priced.pricing.sell_unit_price(id)==50,"101 base: buy ceil 151.5 sell floor 50.5")
	check(priced.pricing.set_factors(12500,6500).is_empty(),"future effective-factor entry")
	check(priced.buy_unit_price(id)==127 and priced.pricing.sell_unit_price(id)==65,"same base with modified buy/sell factors")
	for factor in [0,-1,1000001]:
		check(not priced.pricing.set_factors(factor,5000).is_empty(),"invalid factor refused")
		check(priced.buy_unit_price(id)==127,"invalid factor does not corrupt quote")
	var before := state.snapshot()
	state.spirit_stones = 10000
	var units := count(state,id)
	var monthly_id := "base.map_item.qingbing_yaochan"
	check(priced.configure(shop.definition,state,rules,{"prices":{monthly_id:101}}).is_empty(),"isolated non-monthly base table accepted")
	check(priced.pricing.set_factors(12500,6500).is_empty(),"set factors for multi-unit purchase")
	var tool_units := count(state,monthly_id)
	check(priced.purchase(state,monthly_id,3,"").is_empty(),"purchase uses authoritative factor")
	check(state.spirit_stones==9619 and count(state,monthly_id)==tool_units+3,"rounded unit price multiplied by quantity")
	check(state.restore(before).is_empty(),"restore isolated fixture")
	var missing := shop.definition.duplicate(true)
	for row: Dictionary in missing.products:
		row.erase("preview_buy_price")
		row.erase("fixed_buy_price")
	var unpriced := MapShop.new()
	check(unpriced.configure(missing,state,rules,{"prices":{}}).is_empty(),"unpriced catalog allowed")
	check(unpriced.buy_unit_price(monthly_id)==-1 and not unpriced.purchase(state,monthly_id,1,"").is_empty(),"missing price cannot be purchased as free")
	check(state.snapshot()==before,"missing price leaves state intact")
	var bad_rules := rules.duplicate(true)
	bad_rules.pricing.buy_factor_bps = 15000.5
	check(not MapShop.new().configure(shop.definition,state,bad_rules).is_empty(),"fractional basis point rejected")
	bad_rules = rules.duplicate(true)
	bad_rules.profiles[shop.definition.profile].categories[0].id = "all"
	check(not MapShop.new().configure(shop.definition,state,bad_rules).is_empty(),"all category disallowed")
	check(not MapShop.new().configure(shop.definition,state,rules,{"prices":{"base.unknown":100}}).is_empty(),"unknown base-price item rejected")
	check(not MapShop.new().configure(shop.definition,state,rules,{"prices":{id:-1}}).is_empty(),"negative base price rejected")
	check(priced.configure(shop.definition,state,rules,{"prices":{id:100}}).is_empty(),"whole base table")
	check(priced.buy_unit_price(id)==150 and priced.pricing.sell_unit_price(id)==50,"100 base: exact 150/50")
	check(priced.configure(shop.definition,state,rules,{"prices":{id:1}}).is_empty(),"base 1 table")
	check(priced.pricing.sell_unit_price(id)==1,"positive base price floors sell quote at 1")

func run() -> void:
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(2560,1440)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"town startup: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	var map_before: Dictionary = map.loadout.snapshot()
	var fixture: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	var rank_fix := fixture.snapshot()
	rank_fix.growth = CultivationGrowth.initial(1)
	rank_fix.shop_stocks = {}
	check(fixture.restore(rank_fix).is_empty(),"qi-refining trade fixture")
	var shops := verify_data(fixture)
	check(shops[0].ensure_stock(fixture,"").is_empty(),"general shop monthly stock seeded")
	var before := fixture.snapshot()
	var dialog: MapShopDialog = map.shop_dialog
	var event: Dictionary = map.event_registry.events[EVENT]
	# Other shops reuse the general art only in this isolated UI fixture.
	# They are not bound to map nodes without their own approved presentation.
	for index in shops.size():
		dialog.present(event,shops[index],fixture)
		dialog.set_selling(false)
		check("|".join(dialog.filters.values().map(func(button): return button.text))==LABELS[index],"dialog uses configured labels")
		check(not dialog.filters.has("all") and dialog.category==shops[index].categories()[0].id,"first category default without all")
		check(not dialog.sell_button.disabled,"sale page available")
	dialog.present(event,shops[0],fixture)
	dialog.set_selling(false)
	await settle()
	if DisplayServer.get_name()=="headless":
		verify_prices(fixture,shops[0])
		transactions(map)
		for key in ["armor","food","grocery","weapon"]:
			await click(dialog.filters[key])
			check(dialog.category==key,"new native category click "+key)
			if key == "food":
				check(dialog.selected_id.is_empty() and dialog.details.get_child_count()==0 and dialog.buy_button.disabled and dialog.empty_label.visible,"empty category clears checkout and shows hint")
			elif key == "grocery":
				check(not dialog._visible_products.is_empty(),"grocery category lists stocked items")
		var id := dialog.selected_id
		var expected_120 := MapTradePricing._round_ratio(int(shops[0].pricing._base_prices[id])*12000,10000,true)
		check(shops[0].pricing.set_factors(12000,5000).is_empty(),"effective buy factor changes from 150 to 120 percent")
		await settle()
		check(dialog.price_label.text==str(expected_120) and dialog.total_label.text==str(expected_120),"UI refreshes on buy factor change")
		fixture.spirit_stones = 1000
		check(shops[0].purchase(fixture,id,1,"").is_empty() and fixture.spirit_stones==1000-expected_120,"checkout quote equals actual debit")
		check(fixture.restore(before).is_empty(),"isolated purchase cleanup")
	else:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/shop-final-categories.png")
		dialog.set_category("food")
		await settle()
		check(dialog.empty_label.visible and dialog.buy_button.disabled,"empty static preview")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/shop-empty-category.png")
	check(fixture.snapshot()==before and map.loadout.snapshot()==map_before,"no persistent wallet, inventory, bag taxonomy or calendar changes")
	map.queue_free()
	await settle()
	print("SHOP TRADE RULES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
