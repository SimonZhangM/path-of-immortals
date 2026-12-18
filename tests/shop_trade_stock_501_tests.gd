extends SceneTree
## Core regression for 5-01: MapShop, MapShopStock, MapTradePricing, MapShopDialog, and MapScreen shop guards.

const Stock = preload("res://scripts/map/map_shop_stock.gd")
const ShopDialog = preload("res://scripts/map/map_shop_dialog.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func settle(frames := 3) -> void:
	for _i in frames:
		await process_frame

func run() -> void:
	create_timer(40).timeout.connect(func():
		push_error("TIMEOUT: shop_trade_stock_501_tests")
		quit(2))
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)

	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "fixture registry loads")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "fixture loadout created")
	var state: MapLoadoutState = created.state

	_test_a1_shop_and_stock(state)
	_test_a5_pricing_guards(state)
	await _test_a2_a3_a4_dialog_and_screen()

	await settle()
	print("SHOP_TRADE_STOCK_501: %d checks; %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_a1_shop_and_stock(state: MapLoadoutState) -> void:
	var sect := MapShop.new()
	check(sect.load_catalog("res://data/shops/qingshizhen_sect.json", state).is_empty(), "A1: qingshizhen_sect loads")
	check(sect._needs_books({}), "A1: _needs_books tolerates stock dict without items key")

	var stock := {"month": Stock.month(state.calendar), "sold": []}
	var def_with_empty: Dictionary = sect.definition.duplicate(true)
	def_with_empty.book_groups["empty_group"] = []
	Stock.append_books(stock, def_with_empty, state.calendar)
	var count_once: int = stock.items.size()
	check(count_once == 14, "A1: append_books adds 14 unique monthly books and ignores empty group")
	Stock.append_books(stock, def_with_empty, state.calendar)
	check(stock.items.size() == count_once, "A1: append_books is idempotent on repeat call")

	# Protected key/quest items cannot be sold.
	var general := MapShop.new()
	check(general.load_catalog("res://data/shops/qingshizhen_shop.json", state).is_empty(), "A1: qingshizhen_shop loads")
	for protected_id: String in ["base.map_item.fishing_net", "base.map_item.broken_mirror", "base.map_item.warm_jade"]:
		check(not general._sale_allowed(state, protected_id) and not sect._sale_allowed(state, protected_id), "A1: protected item blocked from sale: " + protected_id)

func _test_a5_pricing_guards(state: MapLoadoutState) -> void:
	check(MapTradePricing._round_ratio(100, 0, true) == 0, "A5: zero denominator returns 0 (ceil)")
	check(MapTradePricing._round_ratio(100, -5, false) == 0, "A5: negative denominator returns 0 (floor)")
	check(MapTradePricing._round_ratio(10, 4, true) == 3 and MapTradePricing._round_ratio(10, 4, false) == 2, "A5: normal integer ceil/floor intact")
	var pricing := MapTradePricing.new()
	check(pricing.configure({"buy_factor_bps": 15000, "sell_factor_bps": 5000, "buy_rounding": "ceil", "sell_rounding": "floor"}, {"prices": {"base.test.cheap": 1}}).is_empty(), "A5: configure valid pricing")
	check(pricing.sell_unit_price("base.test.cheap") == 1, "A5: positive base price keeps 1-stone sell floor")

func _test_a2_a3_a4_dialog_and_screen() -> void:
	# Detached dialog guards (A3)
	var detached := ShopDialog.new()
	var missing_tex := detached._trimmed("res://assets/nonexistent_501.webp")
	check(missing_tex != null and missing_tex.atlas == null, "A3: _trimmed tolerates missing texture")
	detached.alchemy_panel.recipe_selection_requested.emit()
	check(true, "A3: recipe_selection_requested tolerates null state")
	detached.free()

	# Live map integration for A2/A3/A4
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	await settle(4)
	check(map.startup_error.is_empty(), "A2: qingshizhen map boots cleanly")
	if not map.startup_error.is_empty():
		map.queue_free()
		return

	var dialog: MapShopDialog = map.shop_dialog
	var alchemy_event: Dictionary = map.event_registry.events["base.map_event.qingshizhen.alchemy"]
	var alchemy_shop: MapShop = map.shops[alchemy_event.id]
	dialog.present(alchemy_event, alchemy_shop, map.loadout, map.player_status)
	await settle(2)
	var first_filter := dialog.pill_function_filter
	dialog.present(alchemy_event, alchemy_shop, map.loadout, map.player_status)
	await settle(2)
	check(dialog.pill_function_filter == first_filter, "A2: repeat present reuses pill_function_filter instead of recreating")

	# Buy -> filter pill_function -> open alchemy_picker -> switch to Sell resets pill_function and hides picker
	dialog.set_selling(false)
	dialog.pill_function_filter.select(1)
	dialog.pill_function_filter.item_selected.emit(1)
	check(not dialog.pill_function.is_empty(), "A2: pill_function set in buy mode")
	dialog.alchemy_picker.show()
	dialog.set_selling(true)
	check(dialog.pill_function.is_empty() and dialog.pill_function_filter.selected == 0, "A2: set_selling resets pill_function filter")
	check(not dialog.alchemy_picker.visible, "A2: set_selling hides alchemy_picker")

	# Stale selected_storage_id & unknown selected_id guards (A3)
	dialog.selected_id = "base.map_item.hemostatic_pill"
	dialog.selected_storage_id = "stale.storage.id.501"
	dialog._refresh_selection()
	dialog._request_sale()
	check(not dialog.sale_confirmation.visible, "A3: stale selected_storage_id handled without crash in selection/sale")
	dialog.set_selling(false)
	dialog.selected_id = "base.unknown.item.501"
	dialog._refresh_selection()
	check(true, "A3: unknown selected_id handled safely in buying _refresh_selection")

	# Quick purchase blocked when confirmation visible (A2)
	dialog.purchase_confirmation.show()
	var rclick := InputEventMouseButton.new()
	rclick.button_index = MOUSE_BUTTON_RIGHT
	rclick.pressed = true
	check(not dialog.handle_quick_purchase_input(rclick), "A2: handle_quick_purchase_input blocked while purchase_confirmation visible")
	dialog.purchase_confirmation.hide()

	# Busy locks conversation_view cancelled & tab buttons (A2)
	var cancelled_count := [0]
	var on_cancel := func(): cancelled_count[0] += 1
	dialog.cancelled.connect(on_cancel)
	if is_instance_valid(dialog.conversation_view):
		dialog.set_busy(true)
		check(dialog.conversation_view.leave_button.disabled, "A2: set_busy disables conversation_view leave_button")
		var buy_btn := dialog.conversation_view.canvas.get_node_or_null("ShopBuyTab") as BaseButton
		check(buy_btn != null and buy_btn.disabled, "A2: set_busy disables conversation_view ShopBuyTab")
		dialog.conversation_view.cancelled.emit()
		check(cancelled_count[0] == 0, "A2: conversation_view.cancelled blocked while busy")
		dialog.set_busy(false)
		check(not dialog.conversation_view.leave_button.disabled, "A2: clearing busy re-enables conversation_view leave_button")
	dialog.cancelled.disconnect(on_cancel)

	# A4: MapScreen _purchase_shop_item / _sell_shop_item tolerate missing shop id
	map.event_state.phase = "shop"
	map.event_state.active_id = "base.map_event.missing_shop_501"
	dialog.set_selling(false)
	map._purchase_shop_item("base.map_item.hemostatic_pill", 1)
	dialog.set_selling(true)
	map._sell_shop_item("base.map_item.hemostatic_pill", 1)
	check(true, "A4: MapScreen buy/sell return safely when active_id absent from shops")

	# A2: _exit_tree disconnects shop.pricing.changed and state.changed (including child views)
	check(alchemy_shop.pricing.changed.is_connected(dialog._on_pricing_changed), "A2: pricing.changed connected while mounted")
	check(map.loadout.changed.is_connected(dialog._on_inventory_changed), "A2: state.changed connected while mounted")
	dialog.get_parent().remove_child(dialog)
	check(not alchemy_shop.pricing.changed.is_connected(dialog._on_pricing_changed), "A2: _exit_tree disconnects shop.pricing.changed")
	check(not map.loadout.changed.is_connected(dialog._on_inventory_changed), "A2: _exit_tree disconnects state.changed")
	check(not map.loadout.changed.is_connected(dialog.alchemy_picker._on_state_changed), "A2+502: _exit_tree also disconnects child alchemy_picker")
	if is_instance_valid(dialog.conversation_view):
		check(not map.loadout.changed.is_connected(dialog.conversation_view.treatment_content._on_state_changed), "A2+505: _exit_tree also disconnects child treatment_content")
	dialog.free()

	current_scene = null
	map.queue_free()
	await settle(3)
