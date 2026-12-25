extends SceneTree

var save_path := "res://artifacts/t01-entry-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + message)

func settle() -> void:
	for i in 8: await process_frame

func click(point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = button
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await settle()

func capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/t01-" + label + ".png")

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(2560,1440)
	var map: Control = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = save_path
	root.add_child(map)
	await settle()
	check(map.startup_error.is_empty(), "F5 actual map startup")
	if not map.startup_error.is_empty():
		quit(1)
		return
	var expected := {}
	for record: Dictionary in map.loadout.records.values():
		if record.get("grant_on_start", true):
			for index in int(record.quantity):
				expected["owned.%s.%d" % [record.id, index]] = record.id
	check(map.loadout.snapshot().owned_units == expected, "F5 only grants configured initial units")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = true
	root.push_input(key, true)
	await settle()
	check(map.is_inventory_open(), "I opens real inventory")
	map.inventory_catalog.reset_filters("all")
	var visible := {}
	for row: Dictionary in map.inventory_catalog.visible_entries():
		visible[row.storage_id] = row.quantity
	var stored := {}
	for row: Dictionary in map.loadout.storage.entries():
		stored[row.instance_id] = row.units.size()
	check(not stored.is_empty() and visible == stored, "all carried stacks and quantities listed")
	await capture("map-inventory")
	check(map.loadout.add_reward({"id":"base.map_reward.entry_fixture","item_id":"base.map_item.hemostatic_pill","quantity":11}).is_empty(), "isolated stack stock")
	var after_use: Dictionary = map.loadout.snapshot().owned_units.duplicate()
	check(after_use.size() == expected.size() + 11, "fixture adds exactly eleven units")
	map.inventory_catalog.set_filter("collection", "consumable")
	map.inventory_catalog.set_filter("category", "pill")
	map.inventory_catalog.set_filter("search", "止血丹")
	await settle()
	var card: MapInventoryItemCard
	for entry: MapInventoryItemCard in map.inventory_screen.grid.get_children():
		if entry.entry.id == "base.map_item.hemostatic_pill": card = entry
	check(card != null and card.quantity_picker != null, "map quantity picker present")
	if card == null or card.quantity_picker == null:
		quit(1)
		return
	card.quantity_picker.value = 4
	var rect := card.quantity_picker.get_global_rect()
	await click(rect.position + Vector2(rect.size.x-6,rect.size.y*0.25))
	check(card.selected_quantity() == 5 and not root.gui_is_dragging(), "map spin arrow selects5 without dragging card")
	await click(card.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	check(map.loadout.inventory.get_instances().size() == 1 and map.loadout.inventory.get_instances()[0].units.size() == 5, "map right click equips chosen quantity")
	var map_stats: Dictionary = map.player_status.battle_snapshot()
	map.set_inventory_open(false)
	await settle()
	map.queue_free()
	await settle()
	var scene: Node = load("res://scenes/main/main.tscn").instantiate()
	var manager: GameManager = scene.get_node("GameManager")
	manager.loadout_save_path = save_path
	root.add_child(scene)
	manager.set_process(false)
	await settle()
	var ui: Control = scene.get_node("MainUI")
	check(manager.startup_error.is_empty() and manager.simulation.t01 != null, "F6 loads shared rules and saved map layout")
	check(manager.party[0].spirit == map_stats.resources.spirit and manager.party[0].stamina == map_stats.resources.stamina, "battle restores map resources")
	check(manager.party[0].definition.max_stamina == map_stats.character.max_stamina, "battle restores map stamina limit")
	manager.set_adjustment(true)
	ui.storage_panel.catalog.set_filter("collection", "consumable")
	ui.storage_panel.catalog.set_filter("category", "pill")
	await settle()
	var stock_id := "owned.base.map_item.hemostatic_pill.0"
	check(after_use.erase(stock_id), "consumption fixture includes original unit")
	var storage_card: BattleInventoryItemCard
	for entry: BattleInventoryItemCard in ui.storage_panel.cards.values():
		if entry.entry.id == "base.map_item.hemostatic_pill": storage_card = entry
	check(storage_card != null and storage_card.quantity_picker != null, "battle quantity picker")
	if storage_card == null or storage_card.quantity_picker == null:
		quit(1)
		return
	(ui.storage_panel.grid.get_parent() as ScrollContainer).ensure_control_visible(storage_card)
	await settle()
	storage_card.quantity_picker.value = 1
	rect = storage_card.quantity_picker.get_global_rect()
	await click(rect.position + Vector2(rect.size.x-6,rect.size.y*0.25))
	check(storage_card.selected_quantity() == 2 and not root.gui_is_dragging(), "battle spin selects2 without dragging")
	await click(storage_card.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	check(manager.party[0].inventory.get_instances()[0].units.size() == 7, "battle chosen quantity merges into same item cell")
	ui.storage_panel.catalog.set_filter("category", "throwable")
	await settle()
	var thrown := {}
	for row: Dictionary in manager.storage.entries():
		if manager.registry.get_item(row.item_id).category == "throwable": thrown[row.instance_id] = true
	check(not thrown.is_empty() and ui.storage_panel.cards.size() == thrown.size() and ui.storage_panel.cards.values().all(func(item): return thrown.has(item.entry.storage_id)), "all carried throwables accessible")
	await capture("battle-storage")
	manager.set_adjustment(false)
	manager.party[0].hp = 20
	manager.start_battle()
	manager._process(0.001)
	check(manager.party[0].inventory.get_instances()[0].units.size() == 6, "actual first bottle consumes at0")
	manager._process(1.999)
	check(manager.party[0].hp == 23, "actual first recovery tick2s")
	manager.simulation.t01.apply_status(manager.party[0],"反锋",3,manager.party[0],manager.simulation.state.time_usec)
	manager.simulation.t01.apply_status(manager.party[0],"雷蕴",10,manager.party[0],manager.simulation.state.time_usec)
	manager._process(0)
	await settle()
	var icons: BattleStatusIcons = ui.ally_panel.status_icons
	var shield := EffectSystem.number_text(manager.party[0].thunder_shields.front()) if not manager.party[0].thunder_shields.is_empty() else ""
	check(icons.slots["反锋"].visible and icons.counts["反锋"].text == "3", "counter stacks displayed")
	check(not shield.is_empty() and icons.slots["雷盾"].visible and icons.counts["雷盾"].text == shield, "authoritative shield displayed")
	await capture("battle-state")
	var log_button: Button = ui.find_child("BattleLogButton",true,false)
	manager.pause_battle()
	await settle()
	await click(log_button.get_global_rect().get_center())
	check(ui._log_panel.visible and ui._battle_log.text().contains("止血丹") and ui._battle_log.text().contains("恢复%s点雷盾" % shield), "clickable battle log shows use/recovery/shield")
	await capture("battle-log")
	var content := ContentRegistry.new()
	content.load_base_content()
	var created := MapLoadoutStore.create_state(content,content.get_board("base.board.bag"))
	check(created.error.is_empty(), "reload catalog: " + created.error)
	if not created.error.is_empty():
		quit(1)
		return
	var reloaded: MapLoadoutState = created.state
	check(MapLoadoutStore.load_into(reloaded,save_path).is_empty(), "reload actual consumption save")
	check(reloaded.snapshot().owned_units == after_use, "only the consumed original unit is absent")
	check(reloaded.inventory.get_instances()[0].units.size() == 6, "battle transfer persists remaining equipped stack")
	check(MapLoadoutStore.load_into(reloaded,save_path).is_empty() and reloaded.snapshot().owned_units == after_use, "second reload does not regift")
	scene.queue_free()
	await settle()
	await create_timer(0.2).timeout
	print("T01 ENTRY CHECKS %d; FAILURES %d" % [checks,failures])
	quit(1 if failures else 0)
