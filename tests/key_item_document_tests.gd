extends "res://tests/world_map_discovery_tests.gd"
const LETTER := "base.map_item.yesongnian_letter"
const JADE := "base.map_item.warm_jade"
const GUIDE := "base.map_item.training_guide_stone"
const WAREHOUSE := "base.warehouse.qingshizhen.home"
const Transfer := preload("res://scripts/map/map_warehouse_transfer.gd")

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	output = "res://artifacts/key-item-document-20261125"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/isolated-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var map := await boot("qinglanzong", "base.map.quyu.qinglanzong.point.n33")
	current_scene = map
	var state: MapLoadoutState = map.loadout
	var fixture := state.snapshot()
	# Trim ordinary loose stock within home warehouse capacity (100) so bulk deposit tests real ordinary transfer.
	var placed_units := {}
	for p: Dictionary in fixture.get("placements", []):
		for uid: String in p.get("unit_ids", []): placed_units[uid] = true
	var ordinary_kept := 0
	for uid: String in fixture.owned_units.keys():
		var item_id: String = fixture.owned_units[uid]
		if placed_units.has(uid) or state.is_key_item(item_id) or item_id == GUIDE: continue
		ordinary_kept += 1
		if ordinary_kept > 20: fixture.owned_units.erase(uid)
	for id: String in state.records:
		if state.is_key_item(id) or id == GUIDE:
			fixture.owned_units["test.key." + id] = id
	check(state.restore(fixture).is_empty(), "key inventory fixture")
	var initial := state.snapshot()
	var shop := MapShop.new()
	check(shop.load_catalog("res://data/shops/qingshizhen_sect.json", state).is_empty(), "existing town sect shop")
	var key_count := 0
	for record: Dictionary in state.storage_records():
		if not state.is_key_item(record.id): continue
		key_count += 1
		var item := state.registry.get_item(record.id)
		check(not record.has("quest_item") and "任务物品" not in item.tags, "old identity removed: " + record.id)
		check(not MapLoadoutState.counts_toward_bag_capacity(item), "key free capacity: " + record.id)
		check(not state.transfer_warehouse(WAREHOUSE, record.id, false).is_empty(), "single deposit blocked: " + record.id)
		check(Transfer.preview(state, WAREHOUSE, record.id, false).blocked, "deposit preview blocked: " + record.id)
		check(not shop.sell(state, record.id, 1, save_path).is_empty(), "sale transaction blocked: " + record.id)
		if not record.get("allow_key_equipment", false):
			check(state.drag_data("storage", record.storage_id).is_empty(), "no key drag: " + record.id)
			check(not state.equip_random(record.storage_id) and state.inventory.available_cells(record.id).is_empty(), "key cannot equip: " + record.id)
	check(key_count >= 10 and state.snapshot() == initial, "all refusals preserve ownership, coins, layout and quest state")
	check(not state.ordinary_acquisition_allowed(JADE), "jade cannot be bought before return")
	check(state.registry.get_item(JADE).key_equipment_allowed(), "jade explicit equipment exception")
	var jade_entry: Dictionary = state.storage_records().filter(func(row): return row.id == JADE)[0]
	check(state.equip_random(jade_entry.storage_id), "jade can actually equip while key")
	check(state.restore(initial).is_empty(), "restore after equipment check")
	check(state.transfer_warehouse(WAREHOUSE, "", false, true).is_empty(), "bulk deposits ordinary items")
	check(state.warehouse_records(WAREHOUSE).all(func(row): return not state.is_key_item(row.id)), "bulk keeps every key carried")
	check(state.restore(initial).is_empty(), "restore before unlock test")
	var handover := state.snapshot()
	complete_scene(handover.quests[RiverQuest.ID].done, "medicine")
	handover.quests[RiverQuest.ID].active = "return_jade"
	handover.quests[RiverQuest.ID].line = RiverQuest.data.scenes.return_jade.lines.size() - 1
	handover.quests[RiverQuest.ID].reward_pending = true
	handover.map_location = {"map_id":RiverQuest.RIVER,"point_id":RiverQuest.data.scenes.return_jade.point_id}
	handover.quests[RiverQuest.ID].location = handover.map_location.duplicate(true)
	check(state.restore(handover).is_empty(), "real handover fixture")
	var before_handover := state.snapshot()
	check(not RiverQuest.command(state, output + "/missing/save.json", "accept").is_empty(), "failed handover save rejected")
	check(state.snapshot() == before_handover and state.is_key_item(JADE), "failed save retains protected jade and quest progress")
	check(RiverQuest.command(state, save_path, "accept").is_empty(), "actual return-jade transaction commits")
	check(RiverQuest.done(state,"return_jade") and not state.is_key_item(JADE) and state.carried_owned().values().count(JADE) == 0, "handover consumes loaned jade and unlocks ordinary jade")
	check(state.restore(initial).is_empty(), "restore before old-save unlock check")
	# Derive normal identity from the already-persisted scene completion, including old saves.
	var returned := state.snapshot()
	complete_scene(returned.quests[RiverQuest.ID].done, "return_jade")
	var restore_error := state.restore(returned)
	check(restore_error.is_empty(), "returned-jade save accepted: " + restore_error)
	check(not state.is_key_item(JADE) and not state.registry.get_item(JADE).is_key_item(), "jade key identity cleared in catalog and registry")
	check(MapLoadoutState.counts_toward_bag_capacity(state.registry.get_item(JADE)), "ordinary jade counts capacity")
	check(state.ordinary_acquisition_allowed(JADE) and shop._sale_allowed(state, JADE), "normal jade may buy and sell")
	check(state.transfer_warehouse(WAREHOUSE, JADE, false).is_empty(), "normal jade can deposit")
	check(state.transfer_warehouse(WAREHOUSE, JADE, true).is_empty(), "normal jade can withdraw")
	check(shop.sell(state, JADE, 1, save_path).is_empty(), "normal jade sale commits")
	state.spirit_stones = 10000
	check(shop.ensure_stock(state, save_path).is_empty(), "shop stock initialized")
	# Use an available monthly slot; normal generation remains unchanged.
	state.shop_stocks[shop.definition.id].items.append(JADE)
	check(shop.purchase(state, JADE, 1, save_path).is_empty(), "normal jade purchase commits")
	var copy := MapLoadoutStore.candidate(state)
	check(copy.error.is_empty() and not copy.state.is_key_item(JADE), "normal jade survives isolated save/candidate reload")
	state.cultivation_rank_id = "base.cultivation.mortal"
	state._refresh_key_item_status()
	check(state.is_key_item(GUIDE) and state.registry.get_item(GUIDE).key_equipment_allowed(), "mortal guide remains key and usable")
	state.cultivation_rank_id = "base.cultivation.qi_refining"
	state._refresh_key_item_status()
	check(not state.is_key_item(GUIDE), "qi guide becomes ordinary")
	check(state.restore(initial).is_empty(), "restore isolated UI fixture")
	map._ensure_inventory_view()
	var screen: MapInventoryScreen = map.inventory_screen
	screen.show()
	screen.catalog.set_filter("category", "key")
	screen.catalog.set_filter("search", "叶松年")
	await settle()
	var card: MapInventoryItemCard
	for child in screen.grid.get_children():
		if child is MapInventoryItemCard and child.entry.id == LETTER: card = child
	check(card != null, "letter card exists in real inventory")
	if card != null:
		var before_read := state.snapshot()
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.pressed = true
		click.position = card.get_global_rect().get_center()
		click.global_position = click.position
		Input.parse_input_event(click)
		await settle()
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output + "/click-debug.png")
		check(screen.is_item_document_open(), "real right-click opens letter")
		if screen.is_item_document_open():
			var reader: Control = screen.item_document
			check(reader.body.text.begins_with("晚晴：") and reader.page_label.text == "1 / 2", "first page uses approved letter")
			check(is_equal_approx(reader.page_label.get_rect().get_center().x, reader.action.get_rect().get_center().x), "page center follows button")
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(output + "/letter-page-1.png")
			reader.action.pressed.emit()
			await settle()
			check(reader.page_label.text == "2 / 2" and reader.body.text.contains("叶松年"), "next page works")
			check(reader.body.get_content_height() <= reader.body.size.y, "second page fits approved layout")
			reader.action.pressed.emit()
			check(not reader.visible and state.snapshot() == before_read, "close is read-only and does not consume letter or advance quest")
			screen._open_item_document(LETTER)
			check(reader.page_index == 0, "reopen starts at first page")
			var escape := InputEventKey.new()
			escape.keycode = KEY_ESCAPE
			escape.pressed = true
			root.push_input(escape)
			await settle()
			check(not reader.visible and screen.visible, "escape closes only letter")
			screen.set_warehouse(WAREHOUSE)
			await settle()
			check(screen._warehouse_drag(LETTER).is_empty(), "warehouse drag disabled for letter")
			for child in screen.grid.get_children():
				if child is MapInventoryItemCard and child.entry.id == LETTER: card = child
			click.position = card.get_global_rect().get_center()
			click.global_position = click.position
			Input.parse_input_event(click)
			await settle()
			check(screen.is_item_document_open(), "warehouse right-click reads letter instead of depositing")
			screen.item_document.hide()
	print("KEY ITEMS / LETTER: %d checks; %d failures" % [checks, failures])
	map.queue_free()
	await settle()
	quit(1 if failures else 0)

func complete_scene(done: Array, id: String) -> void:
	for required: String in RiverQuest.data.scenes[id].requires:
		complete_scene(done, required)
	if id not in done: done.append(id)
