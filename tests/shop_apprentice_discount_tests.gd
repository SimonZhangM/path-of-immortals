extends "res://tests/fixtures/shop_test_base.gd"

const HERBAL_EVENT := "base.map_event.qingshizhen.herbalist"
const HERBAL_POINT := "base.map.quyu.qingshizhen.point.n14"
const HERB := "base.material.zhixuecao"
const FULL_PRICE_HERB := "base.material.jinwenjue"

func prices(map: Node) -> void:
	var shop: MapShop = map.shops[HERBAL_EVENT]
	var discounted_ids: Array = shop.definition.purchase_discount.item_ids
	var base_prices: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MapShop.PRICES_PATH)).prices
	check(discounted_ids.size()==4 and shop.products().size()==14,"four apprentice-discounted herbs out of fourteen")
	for row: Dictionary in shop.products():
		var original := shop.pricing.buy_unit_price(row.item_id)
		var is_discounted: bool = row.item_id in discounted_ids
		for quantity: int in ([1,2,3,10,999] if is_discounted else [1,999]):
			var quote := shop.buy_quote(row.item_id,quantity)
			check(quote.original_unit==original and quote.original_total==original*quantity and quote.discounted==is_discounted,"original quote and discount flag preserved "+row.item_id)
			var expected_unit: int = MapTradePricing._round_ratio(original*8000,MapTradePricing.BPS,true) if is_discounted else original
			var expected_total: int = MapTradePricing._round_ratio(original*quantity*8000,MapTradePricing.BPS,true) if is_discounted else original*quantity
			check(quote.unit_price==expected_unit and quote.total==expected_total,"separate unit/order rounding "+row.item_id+" x"+str(quantity))
		check(shop.pricing.sell_unit_price(row.item_id)==int(base_prices[row.item_id])/2,"discount never changes sale quote "+row.item_id)
	check(shop.buy_unit_price(HERB)==5 and shop.buy_quote(HERB,10).total==48,"6 quoted as 5 singly, ten cost 48 not 50")
	check(shop.buy_quote(HERB,2).total==10 and shop.buy_quote(HERB,3).total==15,"fractional order rounds upward")
	check(shop.buy_unit_price(FULL_PRICE_HERB)==6 and shop.buy_quote(FULL_PRICE_HERB,1).total==6 and shop.buy_quote(FULL_PRICE_HERB,2).total==12 and shop.buy_quote(FULL_PRICE_HERB,10).total==60 and not shop.buy_quote(FULL_PRICE_HERB,10).discounted,"non-discounted herb stays full price")
	check(shop.buy_quote("base.unknown").is_empty() and shop.buy_quote(HERB,0).is_empty() and shop.buy_quote(HERB,1000).is_empty(),"invalid quote rejected")
	var snapshot: Dictionary = map.loadout.snapshot()
	shop.pricing.set_factors(16000,5000)
	check(shop.buy_quote(HERB,10).original_unit==7 and shop.buy_quote(HERB,10).total==56,"discount applies to current full-price quote after factor rounding")
	shop.pricing.set_factors(15000,5000)
	for other: MapShop in map.shops.values():
		if other==shop: continue
		check(not other.definition.has("purchase_discount"),"other shop has no apprentice benefit")
		# Exercise the fixed and computed quote paths once per unaffected venue.
		var quoted := {}
		for product: Dictionary in other.products():
			var fixed := product.has("fixed_buy_price")
			if quoted.has(fixed): continue
			quoted[fixed] = true
			var quote := other.buy_quote(product.item_id,10)
			var expected_unit: int = int(product.fixed_buy_price) if product.has("fixed_buy_price") else other.pricing.buy_unit_price(product.item_id)
			check(not quote.discounted and quote.total==expected_unit*10,"other shop still full price")
	for field in ["factor_bps","label","tooltip","item_ids"]:
		var invalid := shop.definition.duplicate(true)
		invalid.purchase_discount[field] = 10001 if field=="factor_bps" else ([] if field=="item_ids" else "")
		check(not MapShop.new().configure(invalid,map.loadout).is_empty(),"invalid discount rejected "+field)
	var invalid := shop.definition.duplicate(true)
	invalid.purchase_discount.item_ids.append(HERB)
	check(not MapShop.new().configure(invalid,map.loadout).is_empty(),"duplicate eligible ID rejected")
	var unlisted := shop.definition.duplicate(true)
	unlisted.purchase_discount.item_ids.erase(HERB)
	var no_discount := MapShop.new()
	check(no_discount.configure(unlisted,map.loadout).is_empty() and no_discount.buy_quote(HERB,10).total==60,"unlisted items excluded even in same shop")
	var missing := MapShop.new()
	check(missing.configure(shop.definition,map.loadout,null,{"prices":{}}).is_empty() and missing.buy_quote(HERB).is_empty(),"missing price not discounted into free item")
	# Herbalist accepts only herb-subcategory plants, never lumber or cloth.
	check(shop.category_for(map.loadout.records[HERB])=="herb" and shop.category_for(map.loadout.records["base.material.yingmu"]).is_empty() and shop.category_for(map.loadout.records["base.material.cumabu"]).is_empty(),"herbalist profile excludes lumber and cloth")
	# A future map's herbalist without purchase_discount stays full price.
	var other_herbalist_def := shop.definition.duplicate(true)
	other_herbalist_def.id = "base.shop.other.herbalist"
	other_herbalist_def.erase("purchase_discount")
	var other_herbalist := MapShop.new()
	check(other_herbalist.configure(other_herbalist_def,map.loadout).is_empty() and not other_herbalist.buy_quote(HERB,10).discounted and other_herbalist.buy_quote(HERB,10).total==60,"future herbalist without discount stays full price")
	check(map.loadout.snapshot()==snapshot,"quoting leaves player state untouched")
	var state: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	var with_wood := state.snapshot()
	with_wood.owned_units["test.wood.0"] = "base.material.yingmu"
	with_wood.owned_units["test.cloth.0"] = "base.material.cumabu"
	check(state.restore(with_wood).is_empty() and not shop.sale_items(state,"herb").any(func(r): return r.item_id in ["base.material.yingmu","base.material.cumabu"]) and not shop.sell(state,"base.material.yingmu",1,"").is_empty() and not shop.sell(state,"base.material.cumabu",1,"").is_empty(),"herbalist rejects selling lumber and cloth")
	state.spirit_stones = 47
	snapshot = state.snapshot()
	check(not shop.purchase(state,HERB,10,"").is_empty() and state.snapshot()==snapshot,"47 cannot pay 48; no mutation")
	state.spirit_stones = 48
	snapshot = state.snapshot()
	check(not shop.purchase(state,HERB,10,"res://artifacts/no-apprentice-directory/save.json").is_empty() and state.snapshot()==snapshot,"discounted purchase save failure stays atomic")

func run() -> void:
	create_timer(40).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(2560,1440)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"town loaded")
	if not map.startup_error.is_empty(): quit(1); return
	if DisplayServer.get_name()=="headless": prices(map)
	map.travel.current_node_id = HERBAL_POINT
	map.travel.mode = "idle"
	map.loadout.spirit_stones = 48
	# First-open ensure_stock write failure shows player-facing error notice and closes cleanly.
	var blocked_open_path := "res://artifacts/no-apprentice-directory/open-blocked.json"
	map.inventory_save_path = blocked_open_path
	var open_before: Dictionary = map.loadout.snapshot()
	map._start_registered_event(HERBAL_POINT,"click",true)
	check(not map.shop_dialog.visible and map.event_state.phase.is_empty() and map.loadout.snapshot()==open_before,"blocked ensure_stock closes cleanly without mutating state")
	check(map.status_header._save_notice!=null and not map.status_header._save_notice.text.is_empty(),"blocked ensure_stock shows visible UI error notice")
	map.inventory_save_path = ""
	check(map._start_registered_event(HERBAL_POINT,"click",true),"actual herbalist entry")
	check(map._saved_loadout_revision==map.loadout.revision,"ensure_stock syncs saved revision on initialization")
	var dialog: Control = map.shop_dialog
	dialog.apprentice_badge.set_meta("unlock_error","stale error")
	dialog.present(map.event_registry.events[HERBAL_EVENT],map.shops[HERBAL_EVENT],map.loadout,map.player_status)
	check(dialog.apprentice_badge.get_meta("unlock_error","").is_empty(),"present clears stale tooltip unlock_error meta")
	dialog.set_selling(false)
	dialog.quantity = 10
	dialog.refresh_checkout()
	await settle()
	check(dialog.price_label.text=="5" and dialog.total_label.text=="48","UI uses single 5, order 48")
	check(dialog.price_label.get_meta("original_price_label").text=="6" and dialog.total_label.get_meta("original_price_label").text=="60","struck originals 6 and 60")
	for label: Label in [dialog.price_label,dialog.total_label]:
		var old: Label = label.get_meta("original_price_label")
		check(old.visible and old.get_node("PriceStrike").visible,"original strikethrough visible")
		check(label.get_theme_color("font_color")==dialog.apprentice_label.get_theme_color("font_color"),"discount price matches badge green")
		check(label.get_parent().get_combined_minimum_size().x<=145,"original and current price fit checkout")
	check(dialog.apprentice_badge.visible and dialog.apprentice_label.text=="学徒待遇","herbalist benefit badge")
	check(dialog.apprentice_badge.get_theme_stylebox("panel","TooltipPanel")==map.calendar_readout.get_theme_stylebox("panel","TooltipPanel"),"simple tooltip matches existing style")
	check(dialog.apprentice_badge.tooltip_text.contains("八折") and dialog.apprentice_label.mouse_filter==Control.MOUSE_FILTER_IGNORE,"authored benefit explanation")
	var tip: String = dialog.apprentice_badge.tooltip_text
	check("正在" not in tip and "丹药" not in tip and ["止血草","青藤根","苦艾叶","溪露苔"].all(func(herb): return herb in tip),"benefit describes the four discounted herbs even after departure")
	# Shortfall warning color takes precedence over discount green when balance cannot cover the discounted total.
	map.loadout.spirit_stones = 47
	dialog.refresh_checkout()
	check(dialog.total_label.get_theme_color("font_color")==Color("f1a598"),"insufficient funds overrides discount green on total")
	map.loadout.spirit_stones = 48
	dialog.refresh_checkout()
	check(dialog.total_label.get_theme_color("font_color")==dialog.apprentice_label.get_theme_color("font_color"),"sufficient funds restores discount green on total")
	# Non-discounted herb in the same herbalist shop clears strikethrough and stays at full price.
	dialog.page = 1
	dialog._refresh_page()
	var non_disc_index := -1
	for idx in dialog._visible_products.size():
		if dialog._visible_products[idx].item_id == FULL_PRICE_HERB:
			non_disc_index = idx
			break
	check(non_disc_index>=0,"non-discounted herb visible on page two")
	if non_disc_index>=0:
		dialog.select_slot(non_disc_index)
		dialog.quantity = 10
		dialog.refresh_checkout()
		check(dialog.price_label.text=="6" and dialog.total_label.text=="60" and not dialog.price_label.get_meta("original_price_label").visible and not dialog.total_label.get_meta("original_price_label").visible and dialog.total_label.get_theme_color("font_color")==Color("f1a598"),"non-discounted herb displays full price without strikethrough and warns on shortfall")
	dialog.page = 0
	dialog._refresh_page()
	dialog.select_slot(0)
	dialog.quantity = 10
	dialog.refresh_checkout()
	check(not dialog.balance_row.get_global_rect().intersects(dialog.sell_button.get_global_rect()),"wallet clear of third tab")
	check(dialog.apprentice_badge.get_global_rect().end.y<dialog.balance_row.get_global_rect().position.y,"benefit above wallet")
	var before: Dictionary = map.loadout.snapshot()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/shop-apprentice-ten.png")
	else:
		var move := InputEventMouseMotion.new()
		move.position = dialog.apprentice_badge.get_global_rect().get_center()
		root.push_input(move,true)
		await settle()
		check(root.gui_get_hovered_control()==dialog.apprentice_badge,"new badge can be hovered")
		var amount := count(map.loadout,HERB)
		var blocked_path := "res://artifacts/no-apprentice-directory/blocked.json"
		map.inventory_save_path = blocked_path
		await click(dialog.buy_button)
		check(count(map.loadout,HERB)==amount and map.loadout.spirit_stones==48 and dialog.quantity==10 and map.shops[HERBAL_EVENT].available_quantity(map.loadout,HERB)==50,"blocked save preserves quantity, balance, items and monthly stock")
		var save_path := "res://artifacts/shop-apprentice-%d.json" % Time.get_ticks_usec()
		map.inventory_save_path = save_path
		await click(dialog.buy_button)
		check(count(map.loadout,HERB)==amount+10 and map.loadout.spirit_stones==0 and map.shops[HERBAL_EVENT].available_quantity(map.loadout,HERB)==40,"actual map click buys ten for 48 after recovery")
		check(JSON.parse_string(FileAccess.get_file_as_string(save_path)).spirit_stones==0,"discounted payment saved")
		var reloaded: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
		check(MapLoadoutStore.load_into(reloaded,save_path).is_empty() and reloaded.spirit_stones==0 and count(reloaded,HERB)==amount+10 and map.shops[HERBAL_EVENT].available_quantity(reloaded,HERB)==40,"reloaded save matches balance, items and monthly stock")
		check(dialog.balance_label.text=="0","wallet refreshes after purchase")
		await click(dialog.buy_button)
		check(count(map.loadout,HERB)==amount+10 and map.loadout.spirit_stones==0,"insufficient repeat cannot buy again")
		# Tooltip unlock callback respects busy guard and never masks dirty revision when fact is already recorded.
		dialog.busy = true
		map._shop_benefit_tooltip_shown()
		check(not map.loadout.narrative.flags.get("base.story.yesongnian.apprentice_discount_seen",false),"busy shop blocks tooltip fact mutation")
		dialog.busy = false
		map._shop_benefit_tooltip_shown()
		check(map.loadout.narrative.flags.get("base.story.yesongnian.apprentice_discount_seen",false),"tooltip records fact once when idle")
		var dirty_saved_rev: int = map.loadout.revision - 1
		map._saved_loadout_revision = dirty_saved_rev
		map._shop_benefit_tooltip_shown()
		check(map._saved_loadout_revision==dirty_saved_rev,"no-op repeat tooltip never masks unsaved loadout revision")
		map._saved_loadout_revision = map.loadout.revision
	dialog.set_selling(true)
	await settle()
	check(not dialog.price_label.get_meta("original_price_label").visible and not dialog.total_label.get_meta("original_price_label").visible,"sale clears discount originals")
	var other_herbal_def: Dictionary = map.shops[HERBAL_EVENT].definition.duplicate(true)
	other_herbal_def.id = "base.shop.other_map.herbalist"
	other_herbal_def.erase("purchase_discount")
	var other_herbal := MapShop.new()
	check(other_herbal.configure(other_herbal_def,map.loadout).is_empty(),"configure non-qingshizhen herbalist")
	dialog.present(map.event_registry.events[HERBAL_EVENT],other_herbal,map.loadout,map.player_status)
	dialog.set_selling(false)
	await settle()
	check(not dialog.apprentice_badge.visible and not dialog.price_label.get_meta("original_price_label").visible,"other map herbalist hides apprentice badge and charges full price")
	for event_id: String in map.shops:
		if event_id==HERBAL_EVENT: continue
		dialog.present(map.event_registry.events[event_id],map.shops[event_id],map.loadout,map.player_status)
		await settle()
		check(not dialog.apprentice_badge.visible,"benefit never leaks to another shop")
		check(not dialog.price_label.get_meta("original_price_label").visible,"ordinary quote clears strikethrough")
		check(not dialog.balance_row.get_global_rect().intersects((dialog.craft_tab if dialog.craft_tab.visible else dialog.sell_button).get_global_rect()),"wallet avoids mode tabs")
		if DisplayServer.get_name()!="headless" and event_id==EVENT:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/shop-wallet-aligned.png")
	if DisplayServer.get_name()!="headless": check(map.loadout.snapshot()==before,"static views leave money/inventory unchanged")
	map.queue_free()
	await settle()
	print("SHOP APPRENTICE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
