extends SceneTree

const Tools = preload("res://scripts/map/map_gathering_tools.gd")
const LOW_H := "base.map_item.qingbing_yaochan"
const HIGH_H := "base.map_item.hugen_lingchan"
const LOW_M := "base.map_item.wutie_kuanggao"
const HIGH_M := "base.map_item.lieyan_linggao"
const HERB := "base.material.zhixuecao"
const ORE := "base.material.cutiekuang"
const HOME := "base.warehouse.qingshizhen.home"
var checks := 0
var failures := 0
var source: MapLoadoutState
var directory := "res://artifacts/gathering-tools-20261115/"

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func fixture(ids: Array = [], realm := 3) -> MapLoadoutState:
	var state: MapLoadoutState = MapLoadoutStore.candidate(source).state
	var next := state.snapshot()
	next.board_id = "base.board.bag"
	next.placements = []
	next.formations = []
	next.owned_units = {}
	next.warehouses = {}
	next.gathering_offers = {}
	next.growth = CultivationGrowth.initial(realm)
	next.erase("learning")
	for i in ids.size(): next.owned_units["tools.test.%d" % i] = ids[i]
	check(state.restore(next).is_empty(), "fixture restores with explicit realm and carried tools")
	return state

func event_for(material: String, suffix := "") -> Dictionary:
	var kind := "herb" if material == HERB else "ore"
	return {"id":"base.map_event.tools_"+kind+suffix, "item_id":material,"reward_prefix":"base.map_reward.tools_"+kind+suffix}

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(directory)
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0,true)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "base content loads")
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(made.error.is_empty(), "four tool definitions load: "+made.error)
	if not made.error.is_empty(): quit(1); return
	source = made.state
	if OS.get_environment("TOOL_SHOP_GATE_ONLY")=="1":
		test_shop_gate()
		print("TOOL SHOP GATE: %d checks, %d failures" % [checks,failures])
		quit(1 if failures else 0)
		return
	if DisplayServer.get_name() != "headless":
		await render_preview()
		print("GATHERING TOOLS VISUAL: %d checks, %d failures" % [checks,failures])
		quit(1 if failures else 0)
		return
	var state := fixture()
	check(Tools.best(state, state.records[HERB]).is_empty(), "no tool keeps baseline")
	for id in [LOW_H,HIGH_H,LOW_M,HIGH_M]:
		check(state.records[id].category == "key" and not MapLoadoutState.counts_toward_bag_capacity(state.registry.get_item(id)), "tool is capacity-free key: "+id)
		check(not state.carried_owned().values().has(id), "no unsolicited tool grant")
		check(not state.inventory.add_item("invalid.equip",id,Vector2i.ZERO), "tools cannot equip")
		var bad: Dictionary = state.records[id].duplicate(true)
		bad.gathering_tool.bonus_percent = 999
		check(not Tools.valid_definition(bad), "reject unsupported tier bonus")
	var all := [LOW_H,HIGH_H,LOW_M,HIGH_M,HIGH_H]
	for realm in [0,1,2,3,4,5]:
		state = fixture(all,realm)
		check(Tools.best(state,state.records[HERB]).get("id", "") == ("" if realm == 0 else (LOW_H if realm < 3 else HIGH_H)), "highest usable herb tool for realm %d" % realm)
		check(Tools.best(state,state.records[ORE]).get("id", "") == ("" if realm == 0 else (LOW_M if realm < 3 else HIGH_M)), "highest usable ore tool for realm %d" % realm)
		check(state.storage_used_slots()==0, "duplicate key tools do not consume capacity")
		check(state.can_use_item(LOW_H)==(realm>=1) and state.can_use_item(HIGH_H)==(realm>=3), "tooltips use the same realm requirements")
	state = fixture([HIGH_H],0)
	check(Tools.best(state,state.records[HERB]).is_empty(), "unusable advanced tool alone has no bonus")
	state = fixture([LOW_M],3)
	check(Tools.best(state,state.records[HERB]).is_empty(), "ore tool cannot increase herbs")
	state = fixture([LOW_H,HIGH_H])
	check(not preload("res://scripts/map/map_warehouse_transfer.gd").execute(state,HOME,HIGH_H,false,directory+"warehouse.json").is_empty(), "key tool deposit blocked")
	var legacy := state.snapshot()
	legacy.warehouses = {HOME: {}}
	for unit_id: String in legacy.owned_units:
		if legacy.owned_units[unit_id] == HIGH_H: legacy.warehouses[HOME][unit_id] = HIGH_H
	check(state.restore(legacy).is_empty(), "legacy stored tool fixture")
	check(Tools.best(state,state.records[HERB]).id==LOW_H, "warehouse tools excluded; lower carried tool selected")
	var options := MapGatheringOptions.new()
	check(options.load_options().is_empty(), "herb methods load")
	var rng := RandomNumberGenerator.new()
	rng.seed = 171115
	for material in [HERB,ORE]:
		check(options.load_options(MapGatheringOptions.path_for_record(source.records[material])).is_empty(), "matching collection profile loads")
		var legacy_event := event_for(material)
		var legacy_offer := {"id":legacy_event.reward_prefix+".1","item_id":material,"quantity":3,"method_id":options.methods[2].id,"days":3}
		check(MapGatheringRewards.validate_offers({legacy_event.id:legacy_offer},source.records), "pre-multiplier harvest stays valid")
		for tool in ["",LOW_H if material==HERB else LOW_M,HIGH_H if material==HERB else HIGH_M]:
			var multiplier := 2 * (1 if tool.is_empty() else (2 if tool in [LOW_H,LOW_M] else 6))
			for index in 3:
				state = fixture([] if tool.is_empty() else [tool])
				var event := event_for(material)
				var forecast := Tools.forecast(options,index,state,state.records[material])
				check(forecast.total_min==(index+1)*multiplier and forecast.total_max==(index+2)*multiplier and forecast.days==index+1, "forecast multiplier and unchanged days")
				var day := WorldCalendar.current_day(state.calendar)
				var path := directory+"batch.json"
				check(MapGatheringRewards.prepare(state,event,options.methods[index].id,path,rng).is_empty(), "prepare batch and save")
				var offer := MapGatheringRewards.pending(state,event)
				check(offer.quantity>=forecast.total_min and offer.quantity<=forecast.total_max and int(offer.quantity)%multiplier==0, "real roll multiplied once with valid integer steps")
				check(WorldCalendar.current_day(state.calendar)==day+index+1, "only selected days advanced")
				var frozen := state.snapshot()
				check(MapGatheringRewards.prepare(state,event,options.methods[(index+1)%3].id,path,rng).is_empty() and state.snapshot()==frozen, "pending batch cannot reroll or charge days twice")
				var restored: MapLoadoutState = MapLoadoutStore.candidate(source).state
				var load_error := MapLoadoutStore.load_into(restored,path)
				var loaded_offer := MapGatheringRewards.pending(restored,event)
				check(load_error.is_empty() and JSON.parse_string(JSON.stringify(loaded_offer))==JSON.parse_string(JSON.stringify(offer)), "snapshot survives disk reload: "+load_error)
				check(MapGatheringRewards.claim(restored,event,path).is_empty(), "claim awarded quantity")
				check(restored.carried_owned().values().count(material)==int(offer.quantity), "inventory receives exact multiplied quantity")
				var claimed := restored.snapshot()
				check(MapGatheringRewards.claim(restored,event,path).is_empty() and restored.snapshot()==claimed, "repeat claim gives nothing")
	# A prepared result is immutable even after a tool leaves the bag.
	state = fixture([HIGH_H])
	var event := event_for(HERB)
	check(MapGatheringRewards.prepare(state,event,"base.gathering.quick",directory+"frozen.json",rng).is_empty(), "prepare advanced snapshot")
	var offer := MapGatheringRewards.pending(state,event)
	var changed := state.snapshot()
	changed.owned_units = {}
	check(state.restore(changed).is_empty() and MapGatheringRewards.pending(state,event)==offer, "removing tool preserves already-produced output")
	var tampered := state.snapshot()
	tampered.gathering_offers[event.id].tool_bonus_percent=100
	check(not state.restore(tampered).is_empty(), "reject altered snapshot bonus")
	tampered=state.snapshot()
	tampered.gathering_offers[event.id].quantity=int(offer.quantity)+1
	check(not state.restore(tampered).is_empty(), "reject non-multiple output")
	state = fixture([HIGH_H])
	var before := state.snapshot()
	check(not MapGatheringRewards.prepare(state,event,"base.gathering.deep",directory+"missing/save.json",rng).is_empty() and state.snapshot()==before, "save failure changes no days, inventory or pending batch")
	state = fixture([HIGH_M])
	var stone := MapGatheringRewards.record_for(state.records,MapGatheringRewards.SPIRIT_STONE_ID)
	check(Tools.best(state,stone).get("id") == HIGH_M, "spirit stones use the best eligible carried pickaxe")
	state = fixture(all)
	state.storage_capacity_rules = state.storage_capacity_rules.duplicate()
	state.storage_capacity_rules.test_capacity_override = 0
	var full := state.snapshot()
	full.bag_capacity = 100
	var kinds := 0
	for id: String in state.records:
		if not MapLoadoutState.counts_toward_bag_capacity(state.registry.get_item(id)): continue
		full.owned_units["full."+id] = id
		kinds += 1
		if kinds == 100: break
	check(state.restore(full).is_empty() and state.storage_used_slots()==100, "full bag fixture")
	for id in [LOW_H,HIGH_H,LOW_M,HIGH_M]:
		check(MapLoadoutStore.claim_reward(state,{"id":"base.map_reward.full_tool_"+id.get_slice(".",2),"item_id":id,"quantity":2},directory+"full.json").is_empty() and state.storage_used_slots()==100, "full bag accepts tool reward without increasing capacity")
	check(not preload("res://scripts/map/map_warehouse_transfer.gd").execute(state,HOME,HIGH_H,false,directory+"full.json").is_empty(), "full bag still cannot deposit key tool")
	check(state.storage_used_slots()==100 and state.carried_owned().values().has(HIGH_H), "key tool stays carried and free of capacity")
	var shop := MapShop.new()
	check(shop.load_catalog("res://data/shops/qingshizhen_shop.json", state).is_empty(), "general shop loads tool groceries")
	state.spirit_stones = 10000
	for id in [LOW_H,HIGH_H,LOW_M,HIGH_M]:
		check(shop.products("grocery",state).any(func(row): return row.item_id==id), "tool stocked in groceries")
		var price := 30 if id in [LOW_H,LOW_M] else 600
		check(shop.buy_unit_price(id)==price, "tool fixed price")
		var money := state.spirit_stones
		var count_before := state.carried_owned().values().count(id)
		check(shop.purchase(state,id,1,directory+"shop.json").is_empty() and state.spirit_stones==money-price and state.carried_owned().values().count(id)==count_before+1 and state.storage_used_slots()==100, "full bag purchase commits money and capacity-free tool")
		if id in [LOW_H,LOW_M]:
			check(shop.sale_items(state).any(func(row): return row.item_id==id), "entry gathering tool is explicitly sellable")
		else:
			check(shop.sale_items(state).all(func(row): return row.item_id!=id), "higher key tool retains sale protection")
	var bought := MapLoadoutStore.candidate(source).state as MapLoadoutState
	check(MapLoadoutStore.load_into(bought,directory+"shop.json").is_empty() and bought.spirit_stones==state.spirit_stones and bought.carried_owned()==state.carried_owned(), "bought tools persist")
	var purchase_before := state.snapshot()
	check(not shop.purchase(state,LOW_H,1,directory+"missing/shop.json").is_empty() and state.snapshot()==purchase_before, "failed purchase save is atomic")
	state = fixture(all)
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json"))
	check(config.categories.key=="关键" and config.collections.key=="关键", "category and collection labels updated")
	var catalog := MapInventoryCatalog.new()
	catalog.configure(config)
	check(catalog.replace_entries(state.storage_records()).is_empty(), "tool storage records valid")
	catalog.set_filter("collection","key")
	check(catalog.visible_entries().size()==4, "all four tools found under key filter, duplicates stacked")
	for id in [LOW_H,HIGH_H,LOW_M,HIGH_M,"base.book.yinqijue","base.map_item.yesongnian_letter"]:
		var labels := ItemTooltip.classification_tags(state.registry.get_item(id))
		check("任务物品" not in labels and "关键物品" in labels, "tooltip key caption including legacy quest tags")
	var dialog := MapGatheringDialog.new()
	root.add_child(dialog)
	dialog.bind_herb(state.records[HERB],state)
	dialog.select_method(2)
	check(dialog.value_labels[3].text.contains("护根灵铲"), "fourth forecast row shows selected advanced tool")
	check(dialog.yield_labels[2].text.contains("36～48") and dialog.value_labels[1].text.contains("0或12"), "card and breakdown show same doubled base with sixfold tool bonus")
	dialog.queue_free()
	await process_frame
	print("GATHERING TOOLS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func test_shop_gate() -> void:
	var shop := MapShop.new()
	check(shop.load_catalog("res://data/shops/qingshizhen_shop.json",source).is_empty(), "realm-gated shop loads")
	for realm in [0,1,2,3,4,5]:
		var state := fixture([],realm)
		state.spirit_stones=10000
		for id in [HIGH_H,HIGH_M]:
			var listed := shop.products("grocery",state).any(func(row): return row.item_id==id)
			check(listed==(realm>=3), "advanced tools listed only at golden core or higher")
			var before := state.snapshot()
			var error := shop.purchase(state,id,1,directory+"gate.json")
			if realm<3:
				check(not error.is_empty() and state.snapshot()==before, "direct under-realm purchase rejected atomically")
			else:
				check(error.is_empty() and state.spirit_stones==int(before.spirit_stones)-600 and id in state.carried_owned().values(), "eligible purchase pays and grants")
		for id in [LOW_H,LOW_M]:
			check(shop.products("grocery",state).any(func(row): return row.item_id==id), "basic tool purchase availability unchanged")
	var invalid := shop.definition.duplicate(true)
	invalid.products[1].required_purchase_realm="base.cultivation.missing"
	check(not MapShop.new().configure(invalid,source).is_empty(), "invalid purchase realm rejected")

func render_preview() -> void:
	root.size=Vector2i(1920,1080)
	var state := fixture([LOW_H,HIGH_H,LOW_M,HIGH_M,"base.map_item.yesongnian_letter","base.book.yinqijue"])
	var dialog := MapGatheringDialog.new()
	root.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.bind_herb(state.records[HERB],state)
	dialog.present("林间草坡")
	dialog.select_method(2)
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory+"herb-1920.png")
	dialog.queue_free()
	await process_frame
	var mining := MapGatheringDialog.new("res://data/ui/mining_options.json")
	root.add_child(mining)
	mining.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mining.bind_herb(state.records[ORE],state)
	mining.present("溪湾砂矿")
	mining.select_method(2)
	root.size=Vector2i(2560,1440)
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory+"mining-2560.png")
	mining.queue_free()
	await process_frame
	root.size=Vector2i(1920,1080)
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json"))
	var catalog := MapInventoryCatalog.new()
	catalog.configure(config)
	check(catalog.replace_entries(state.storage_records()).is_empty(), "render tool records")
	catalog.set_filter("collection","key")
	var ui := MapInventoryScreen.new()
	ui.configure(catalog,config,state.board,state)
	root.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.show()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory+"key-inventory-1920.png")
	ui.queue_free()
	await process_frame
	var shop := MapShop.new()
	check(shop.load_catalog("res://data/shops/qingshizhen_shop.json",state).is_empty(), "render grocery catalog")
	var shop_dialog := MapShopDialog.new()
	root.add_child(shop_dialog)
	shop_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_shop.json"))
	shop_dialog.present(event,shop,state)
	shop_dialog.set_selling(false)
	shop_dialog.set_category("grocery")
	check(shop_dialog._visible_products.size()==6 and shop_dialog.slot_frames[0].is_visible_in_tree() and not shop_dialog.conversing, "four tools and two materials visibly in grocery shelf")
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory+"grocery-1920.png")
	var lower := fixture([],2)
	shop_dialog.present(event,shop,lower)
	shop_dialog.set_selling(false)
	shop_dialog.set_category("grocery")
	check(shop_dialog._visible_products.size()==4, "foundation shelf omits both golden-core tools")
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory+"grocery-foundation-1920.png")
	shop_dialog.queue_free()
	await process_frame
