extends "res://tests/map_shop_tests.gd"

const Grant = preload("res://tools/prepare_test_enhancement_inventory.gd")
const OUTPUT := "res://artifacts/test-inventory-stock-20261115/"

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	AudioServer.set_bus_mute(0, true)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "normal town startup loads all catalogs")
	if not map.startup_error.is_empty(): quit(1); return
	var state: MapLoadoutState = map.loadout
	if OS.get_environment("MATERIAL_STOCK_VISUAL_ONLY") == "1":
		await render_material_stock(map, state)
		map.queue_free()
		await settle()
		print("MATERIAL STOCK VISUAL: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	var next := state.snapshot()
	next.spirit_stones = 100000
	check(state.restore(next).is_empty(), "fund isolated state")
	var uninitialized: MapLoadoutState = MapLoadoutStore.candidate(state).state
	var general: MapShop = map.shops["base.map_event.qingshizhen.shop"]
	check(uninitialized.shop_stocks.is_empty() and general.purchase(uninitialized, general.material_ids[0], 1, "").is_empty() and general.available_quantity(uninitialized, general.material_ids[0]) == 49, "first purchase initializes missing old-save stock atomically")
	for shop: MapShop in map.shops.values():
		if shop.material_ids.is_empty(): continue
		check(shop.ensure_stock(state, "").is_empty(), "initialize monthly materials " + shop.definition.id)
		for item_id: String in shop.material_ids:
			check(shop.available_quantity(state, item_id) == 50, "fifty per material " + item_id)
		var id: String = shop.material_ids[0]
		var before := state.snapshot()
		check(not shop.purchase(state, id, 51, "").is_empty() and state.snapshot() == before, "reject fifty-one atomically")
		check(not shop.purchase(state, id, 3, OUTPUT + "missing/save.json").is_empty() and state.snapshot() == before, "failed write preserves material shelf")
		var amount := count(state, id)
		check(shop.purchase(state, id, 3, OUTPUT + "purchase.json").is_empty(), "buy three materials")
		check(count(state, id) == amount + 3 and state.spirit_stones == before.spirit_stones - shop.buy_quote(id, 3).total, "exact ownership and whole-order fee")
		check(shop.available_quantity(state, id) == 47, "remaining stock decremented")
		check(shop.ensure_stock(state, "").is_empty() and shop.available_quantity(state, id) == 47, "reopen keeps purchases")
		var loaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
		check(MapLoadoutStore.load_into(loaded, OUTPUT + "purchase.json").is_empty() and shop.available_quantity(loaded, id) == 47, "reload keeps purchases")
		check(typeof(loaded.shop_stocks[shop.definition.id].material_purchases[id]) == TYPE_INT and loaded.shop_stocks == state.shop_stocks, "reload normalizes material_purchases to int")
		check(shop.sell(state, id, 1, "").is_empty() and shop.available_quantity(state, id) == 47, "selling does not replenish monthly purchase quota")
		check(shop.purchase(state, id, 47, "").is_empty() and shop.available_quantity(state, id) == 0, "exhaust monthly stock")
		check(not shop.products("all", state).any(func(row): return row.item_id == id), "sold-out material hidden")
		before = state.snapshot()
		check(not shop.purchase(state, id, 1, "").is_empty() and state.snapshot() == before, "stale purchase cannot exceed quota")
		WorldCalendar.advance(state.calendar, 30, "test.material_restock")
		check(shop.ensure_stock(state, "").is_empty() and shop.available_quantity(state, id) == 50, "new month replenishes to fifty")
	# Shared material IDs across two distinct shops maintain isolated monthly ledgers.
	var town_sect: MapShop = map.shops["base.map_event.qingshizhen.sect"]
	var mountain_sect := MapShop.new()
	check(mountain_sect.load_catalog("res://data/shops/qinglanzong_sect.json", state).is_empty(), "load mountain sect catalog for isolation check")
	var shared_material := "base.material.culingyu"
	check(town_sect.ensure_stock(state, "").is_empty() and mountain_sect.ensure_stock(state, "").is_empty(), "initialize both sect ledgers")
	check(town_sect.purchase(state, shared_material, 50, OUTPUT + "isolation.json").is_empty() and town_sect.available_quantity(state, shared_material) == 0, "exhaust shared material in town sect")
	check(mountain_sect.available_quantity(state, shared_material) == 50, "same material in mountain sect remains at full quota")
	var iso_loaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(iso_loaded, OUTPUT + "isolation.json").is_empty() and town_sect.available_quantity(iso_loaded, shared_material) == 0 and mountain_sect.available_quantity(iso_loaded, shared_material) == 50, "cross-shop material isolation survives reload")
	var forge: MapShop = map.shops["base.map_event.qingshizhen.blacksmith"]
	next = state.snapshot()
	next.shop_stocks[forge.definition.id] = MapShop.Stock.generate(forge.definition, state.records, 1, state.calendar, 12345)
	check(state.restore(next).is_empty(), "equipment fixture uses existing qi-tier catalog")
	check(forge.ensure_stock(state, "").is_empty(), "initialize equipment shelf")
	var equipment: String = forge.products("weapon", state)[0].item_id
	check(forge.purchase(state, equipment, 1, "").is_empty() and forge.available_quantity(state, equipment) == 0, "equipment retains one-copy quota")
	next = state.snapshot()
	next.shop_stocks[forge.definition.id].erase("material_purchases")
	check(state.restore(next).is_empty() and forge.ensure_stock(state, "").is_empty() and forge.available_quantity(state, equipment) == 0, "old shelf migration preserves equipment sales")
	next = state.snapshot()
	next.shop_stocks[forge.definition.id].material_purchases[forge.material_ids[0]] = -1
	var before := state.snapshot()
	check(not state.restore(next).is_empty() and state.snapshot() == before, "negative purchase count rejected")
	next = state.snapshot()
	next.shop_stocks[forge.definition.id].material_purchases[forge.material_ids[0]] = MapShop.MAX_QUANTITY + 1
	check(not state.restore(next).is_empty() and state.snapshot() == before, "purchase count above max quantity rejected")
	# Forward compatibility: saves remain loadable if monthly_material_quantity is tuned down, and custom trade_rules above 50 work.
	var rules_raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MapShop.RULES_PATH))
	var lowered_rules := rules_raw.duplicate(true)
	lowered_rules.monthly_material_quantity = 30
	var lowered_forge := MapShop.new()
	check(lowered_forge.configure(forge.definition, state, lowered_rules).is_empty(), "configure lowered monthly quota")
	var saved_fifty := state.snapshot()
	saved_fifty.shop_stocks[forge.definition.id].material_purchases[forge.material_ids[0]] = 50
	var lowered_state: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(lowered_state.restore(saved_fifty).is_empty() and lowered_forge.available_quantity(lowered_state, forge.material_ids[0]) == 0, "lowered quota keeps existing 50-purchase save loadable with zero remaining")
	var raised_rules := rules_raw.duplicate(true)
	raised_rules.monthly_material_quantity = 60
	var raised_forge := MapShop.new()
	check(raised_forge.configure(forge.definition, state, raised_rules).is_empty(), "configure raised monthly quota")
	var raised_state: MapLoadoutState = MapLoadoutStore.candidate(state).state
	raised_state.shop_stocks.erase(forge.definition.id)
	check(raised_forge.purchase(raised_state, forge.material_ids[0], 55, "").is_empty() and raised_forge.available_quantity(raised_state, forge.material_ids[0]) == 5, "custom trade_rules quota above 50 commits cleanly")
	# Test running exemption is saved per character and requires test identity.
	state.storage_capacity_rules = state.storage_capacity_rules.duplicate()
	state.storage_capacity_rules.test_capacity_override = 0
	next = state.snapshot()
	next.bag_capacity = 1
	next.is_test_save = true
	next.test_allow_overcapacity_running = true
	check(state.restore(next).is_empty() and state.storage_over_capacity() and map.travel.running_allowed, "current test save can run over capacity")
	var copy: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(copy.is_test_save and copy.test_allow_overcapacity_running, "transaction candidate preserves test preference")
	check(MapLoadoutStore.save(state, OUTPUT + "running.json").is_empty() and MapLoadoutStore.load_into(state, OUTPUT + "running.json").is_empty() and map.travel.running_allowed, "running preference survives disk reload")
	next.erase("test_allow_overcapacity_running")
	check(state.restore(next).is_empty() and not map.travel.running_allowed, "test save without preference still obeys running limit")
	next.is_test_save = false
	next.test_allow_overcapacity_running = true
	check(state.restore(next).is_empty() and not state.test_allow_overcapacity_running and not map.travel.running_allowed, "ordinary save cannot enable test running")
	check(not state.snapshot().has("test_allow_overcapacity_running"), "ordinary snapshot omits test preference")
	check(not Grant.prepare(state).error.is_empty(), "grant rejects ordinary saves")
	next.is_test_save = true
	check(state.restore(next).is_empty(), "restore test fixture")
	before = state.snapshot()
	var prepared := Grant.prepare(state)
	check(prepared.error.is_empty() and state.snapshot() == before, "grant preparation preserves live state")
	check(state.restore(prepared.snapshot).is_empty(), "test inventory candidate validates")
	var counts := {}
	for item_id: String in state.carried_owned().values(): counts[item_id] = int(counts.get(item_id, 0)) + 1
	for item_id: String in prepared.targets:
		check(counts[item_id] >= prepared.targets[item_id], "test carried quantity " + item_id)
	check(state.snapshot().placements == before.placements and state.warehouses == before.get("warehouses", {}), "grant preserves equipped positions and warehouses")
	check(Grant.prepare(state).added == 0, "repeated preparation is idempotent")
	map.queue_free()
	await settle()
	print("TEST INVENTORY / MATERIAL STOCK: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func render_material_stock(map: Node, state: MapLoadoutState) -> void:
	var forge: MapShop = map.shops["base.map_event.qingshizhen.blacksmith"]
	check(forge.ensure_stock(state, "").is_empty(), "material shelf initializes for preview")
	var dialog: MapShopDialog = map.shop_dialog
	dialog.present(map.event_registry.events["base.map_event.qingshizhen.blacksmith"], forge, state, map.player_status)
	dialog.set_selling(false)
	dialog.set_category("material")
	await settle()
	check(dialog._quantity_limit() == 50, "material quantity selector caps at fifty")
	check(dialog.details.get_node("MonthlyMaterialStock").size.x <= dialog.detail_scroll.size.x, "monthly material caption fits detail column")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUTPUT + "monthly-material-1920.png")
