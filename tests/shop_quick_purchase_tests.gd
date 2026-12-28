extends SceneTree
const OUT := "res://artifacts/shop-quick-purchase-20261130/"
const FORGE := "base.map_event.qingshizhen.blacksmith"
const Frames = preload("res://scripts/map/map_large_dialog.gd")
var checks := 0
var failures := 0
var map: Node
var warnings := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)
func settle() -> void:
	for i in 5: await process_frame
func click_at(point: Vector2, button := MOUSE_BUTTON_RIGHT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
		event.pressed = pressed
		root.push_input(event,true)
	await settle()
func click(control: Control) -> void:
	await click_at(control.get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
func count(id: String) -> int:
	var amount := 0
	for entry: Dictionary in map.loadout.storage.entries():
		if entry.item_id==id: amount+=entry.units.size()
	return amount
func load_map(name: String) -> void:
	if is_instance_valid(map):
		MapLoadoutStore.SaveMetadata.stop()
		map.queue_free()
		await settle()
	MapLoadoutStore.GameSaveSession.clear_selection()
	map = load("res://scenes/maps/"+name+".tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(),"actual "+name+" startup: "+map.startup_error)
func open_event(id: String, phase := "") -> void:
	map.event_state.active_id = id
	map.event_state.phase = phase if not phase.is_empty() else map.event_registry.events[id].type
	map.travel.current_node_id = map.event_registry.events[id].point_id
	map.travel.map_position = map.travel.node_positions[map.travel.current_node_id]
	map.travel.paused = true
	map._present_event_progress()
	await settle()
func boundary(view: Control, label: String) -> void:
	var phase: String = map.event_state.phase
	var before: Dictionary = map.loadout.snapshot()
	await click_at(view.canvas.get_global_rect().get_center())
	check(view.visible and map.event_state.phase==phase,"inside right keeps "+label)
	check(map.loadout.snapshot()==before,"inside right has no side effect: "+label)
	await click_at(Vector2(4,4))
	check(not view.visible,"outside right closes "+label)
func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path = OUT+"index.json"
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	await load_map("qingshizhen")
	var forge: MapShop = map.shops[FORGE]
	map.loadout.shop_stocks[forge.definition.id] = forge.Stock.generate(forge.definition,map.loadout.records,1,map.loadout.calendar,12345)
	await open_event(FORGE)
	var view: MapShopDialog = map.shop_dialog
	var sounds := []
	root.get_node("UiButtonAudio").cue_played.connect(func(kind): sounds.append(kind))
	root.get_node("UiButtonAudio").click_played.connect(func(): sounds.append(&"click"))
	view.set_selling(false)
	view.set_category("armor")
	await settle()
	view.trade_audio.sound_played.connect(func(kind):
		if kind=="invalid": warnings+=1
	)
	check(not view._visible_products.is_empty(),"actual armor stock")
	if view._visible_products.is_empty(): quit(1); return
	var id: String = view._visible_products[0].item_id
	var price := view.shop.buy_unit_price(id)
	map.loadout.spirit_stones = 0
	var before: Dictionary = map.loadout.snapshot()
	await click_at(view.slots[0].get_global_rect().get_center())
	check(warnings==1 and not view.purchase_confirmation.visible,"insufficient funds warn once without confirmation")
	check(view.visible and map.loadout.snapshot()==before,"insufficient funds do not close or transact")
	map.loadout.spirit_stones = price
	before = map.loadout.snapshot()
	await click_at(view.slots[0].get_global_rect().get_center())
	check(view.purchase_confirmation.visible and view.purchase_confirmation.message.text.contains(map.loadout.records[id].name),"right item opens named confirmation")
	check(view.purchase_confirmation.backing.texture.atlas.resource_path.ends_with("UI-jiaohu-size-tiny.png"),"actual tiny artwork")
	check(map.loadout.snapshot()==before,"opening confirmation does not transact")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT+"confirmation.png")
	await click(view.purchase_confirmation.cancel_button)
	check(not view.purchase_confirmation.visible and view.visible and map.loadout.snapshot()==before,"cancel preserves wallet, stock, items and shop")
	await click_at(view.slots[0].get_global_rect().get_center())
	await click_at(Vector2(4,4))
	check(not view.purchase_confirmation.visible and view.visible,"right cancels tiny only, no parent click-through")
	await click_at(view.slots[0].get_global_rect().get_center())
	check(view.purchase_confirmation.visible,"mode-switch check opens confirmation")
	view.set_selling(true)
	check(not view.purchase_confirmation.visible and view._quick_purchase.is_empty(),"mode switch to sell cancels quick confirmation")
	view.set_selling(false)
	view._confirm_quick_purchase()
	check(map.loadout.snapshot()==before,"returning to buy cannot confirm stale quick purchase")
	await click_at(view.slots[0].get_global_rect().get_center())
	view.set_conversation()
	check(not view.purchase_confirmation.visible and view._quick_purchase.is_empty(),"mode switch to conversation cancels quick confirmation")
	view.set_selling(false)
	await click_at(view.slots[0].get_global_rect().get_center())
	view.set_category("weapon")
	check(not view.purchase_confirmation.visible and view._quick_purchase.is_empty(),"category switch cancels quick confirmation")
	view.set_category("armor")
	await settle()
	await click_at(view.slots[0].get_global_rect().get_center())
	map.loadout.spirit_stones = 0
	before = map.loadout.snapshot()
	await click(view.purchase_confirmation.confirm_button)
	check(map.loadout.snapshot()==before and warnings==2,"confirmation rechecks changed wallet")
	map.loadout.spirit_stones = price
	before = map.loadout.snapshot()
	map.inventory_save_path = OUT+"missing/failed.json"
	await click_at(view.slots[0].get_global_rect().get_center())
	await click(view.purchase_confirmation.confirm_button)
	check(map.loadout.snapshot()==before and warnings==3,"failed save rolls back money, stock and bag; warns")
	check(not sounds.has(&"trade"),"no sale sound for warnings, cancellations or failed saves")
	map.inventory_save_path = OUT+"purchase.json"
	var amount := count(id)
	await click_at(view.slots[0].get_global_rect().get_center())
	sounds.clear()
	await click(view.purchase_confirmation.confirm_button)
	check(sounds == [&"trade"],"quick checkout plays one trade sound without a button click")
	check(map.loadout.spirit_stones==0 and count(id)==amount+1,"confirm debits exactly one and adds carried item")
	check(view.shop.available_quantity(map.loadout,id)==0 and not view._visible_products.any(func(row):return row.item_id==id),"monthly equipment removed from shelf")
	check(map.player_status.spirit_stones==0 and view.visible,"wallet header refreshed and shop remains open")
	# Sold-out error takes priority over insufficient funds in _quick_purchase_error.
	check(view._quick_purchase_error(id)=="本期库存不足或已售罄。","sold-out error precedes balance check")
	var committed: Dictionary = map.loadout.snapshot()
	view._confirm_quick_purchase()
	check(map.loadout.snapshot()==committed,"duplicate confirm is ignored")
	# N16 general shop: qingbing_yaochan (base 20 -> buy 30, key item exempt from capacity),
	# sidebar batch quantity independence, price-increase priority over shortfall, and realm check.
	await open_event("base.map_event.qingshizhen.shop")
	view.set_selling(false)
	view.set_category("grocery")
	await settle()
	var yaochan_slot := view._visible_products.find_custom(func(row): return row.item_id=="base.map_item.qingbing_yaochan")
	check(yaochan_slot>=0,"N16 grocery shows qingbing_yaochan")
	if yaochan_slot>=0:
		view.select_slot(yaochan_slot)
		view.quantity = 5
		view.refresh_checkout()
		map.loadout.spirit_stones = 0
		var prev_rank: String = map.loadout.cultivation_rank_id
		map.loadout.cultivation_rank_id = "base.cultivation.mortal"
		check(view._quick_purchase_error("base.map_item.hugen_lingchan")=="尚未达到此商品要求的购买境界。","realm error precedes shortfall")
		map.loadout.cultivation_rank_id = prev_rank
		await click_at(view.slots[yaochan_slot].get_global_rect().get_center())
		check(not view.purchase_confirmation.visible and view.quantity==5,"shortfall quick-click preserves sidebar quantity")
		map.loadout.spirit_stones = 30
		await click_at(view.slots[yaochan_slot].get_global_rect().get_center())
		check(view.purchase_confirmation.visible and view.quantity==5,"opening quick confirmation preserves sidebar quantity")
		await click(view.purchase_confirmation.cancel_button)
		check(not view.purchase_confirmation.visible and view.quantity==5,"cancelling quick confirmation preserves sidebar quantity")
		# Price increase while balance equals old price must report price change rather than shortfall.
		await click_at(view.slots[yaochan_slot].get_global_rect().get_center())
		check(view.purchase_confirmation.visible,"reopen confirmation for price-change check")
		view.shop.pricing.set_factors(20000,5000)
		var pre_change: Dictionary = map.loadout.snapshot()
		await click(view.purchase_confirmation.confirm_button)
		check(map.loadout.snapshot()==pre_change and view.message.text=="价格已变化，请重新选择。","price rise with exact old balance reports price change")
		view.shop.pricing.set_factors(15000,5000)
		# Confirmed quick-buy of qingbing_yaochan: buys 1 for 30, increments serial, exempt from bag capacity, preserves sidebar quantity 5.
		var bag_before: int = map.loadout.storage_used_slots()
		var serial_before: int = map.loadout.purchase_serial
		await click_at(view.slots[yaochan_slot].get_global_rect().get_center())
		await click(view.purchase_confirmation.confirm_button)
		var unit_key := "purchase.%d.0" % (serial_before + 1)
		check(map.loadout.spirit_stones==0 and map.loadout.purchase_serial==serial_before+1 and map.loadout.snapshot().owned_units.get(unit_key,"")=="base.map_item.qingbing_yaochan","N16 qingbing_yaochan debits 30 and mints purchase serial unit")
		check(map.loadout.storage_used_slots()==bag_before and view.quantity==5,"key item exempt from bag capacity and sidebar quantity stays 5")
		# Unified shelf quote supports provisional preview_buy_price.
		var prov := MapShop.new()
		var prov_def := {"id":"base.shop.test.provisional","profile":"base.shop_profile.general","title":"暂定铺","description":"测试","provisional":true,"preview_buy_factor_bps":15000,"products":[{"item_id":"base.map_item.qingbing_yaochan","category":"grocery","preview_buy_price":77}]}
		check(prov.configure(prov_def,map.loadout,null,{"prices":{}}).is_empty(),"configure provisional preview_buy_price shop")
		view.present(map.event_registry.events["base.map_event.qingshizhen.shop"],prov,map.loadout,map.player_status)
		view.set_selling(false)
		view.set_category("grocery")
		await settle()
		var prov_row: HBoxContainer = view.slot_contents[0].get_child(view.slot_contents[0].get_child_count()-1)
		check(prov_row.get_child(1).text=="77","shelf uses unified buy_quote original_unit including preview_buy_price")
	await open_event(FORGE)
	view.set_selling(false)
	view.set_category("armor")
	await settle()
	committed = map.loadout.snapshot()
	var restored: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	check(MapLoadoutStore.load_into(restored,map.inventory_save_path).is_empty(),"purchase save reloads")
	var persisted := restored.snapshot()
	check(persisted.spirit_stones==committed.spirit_stones and persisted.shop_stocks==committed.shop_stocks and persisted.owned_units==committed.owned_units and persisted.purchase_serial==committed.purchase_serial,"wallet, stock and item persist together")
	view.set_selling(true)
	await settle()
	if not view._visible_products.is_empty(): await click_at(view.slots[0].get_global_rect().get_center())
	check(not view.purchase_confirmation.visible and map.loadout.snapshot()==committed,"sale mode cannot quick-buy or quick-sell")
	await boundary(view,"shop")
	map.inventory_save_path = ""
	# The same boundary works when the authoring canvas is scaled to 1440p.
	root.size = Vector2i(2560,1440)
	await settle()
	await open_event(FORGE)
	view.set_selling(false)
	view.set_crafting()
	view.crafting_panel.open_picker(0)
	await settle()
	var picker: Control = view.crafting_panel.picker
	check(picker.visible,"enhancement picker opens")
	await click_at(picker.get_node("PickerPanel").get_global_rect().get_center())
	check(picker.visible and view.visible,"right inside picker keeps nested dialog")
	await click_at(Vector2(4,4))
	check(not picker.visible and view.visible,"right outside picker closes only nested dialog")
	view.set_selling(false)
	await boundary(view,"shop 1440p")
	for event: Dictionary in map.event_registry.events.values():
		if event.type not in ["service_panel","achievement_panel"]: continue
		await open_event(event.id)
		await boundary(map.get(event.type),event.type)
	root.size = Vector2i(1920,1080)
	await settle()
	for event: Dictionary in map.event_registry.events.values():
		if event.type in ["clinic","inn","rest"]:
			await open_event(event.id)
			var dialog: Control = {"clinic":map.clinic_dialog,"inn":map.inn_dialog,"rest":map.rest_dialog}[event.type]
			if event.type=="inn":
				map.loadout.spirit_stones = 30
				await open_event(event.id)
				map.inn_dialog.set_mode("lodging")
				map._confirm_inn_lodging("base.lodging.qingshizhen.premium")
				map.inn_dialog.set_mode("food")
				await settle()
				var food: MapShopDialog = map.inn_dialog.food_view
				check(food.balance_label.text=="0" and food.total_label.get_theme_color("font_color")==Color("f1a598") and food.message.text.is_empty(),"food tab refreshes balance and shortfall color after lodging")
				map.loadout.spirit_stones = 1000
				map.inn_dialog.set_mode("food")
				await settle()
				check(map.inn_dialog.food_shop==map.inn_food_shops[event.id],"inn reuses startup-validated food_shop without reloading disk")
				map.inn_dialog.set_mode("conversation")
				var dirty_rev: int = map.loadout.revision - 1
				map._saved_loadout_revision = dirty_rev
				map._inn_dialogue_command("visit","")
				check(map._saved_loadout_revision==dirty_rev,"no-op inn dialogue command never masks unsaved revision")
				map._saved_loadout_revision = map.loadout.revision
				map.inn_dialog.set_mode("food")
				await settle()
				check(food.balance_label.text=="1000" and not food._visible_products.is_empty(),"inn food available")
				if not food._visible_products.is_empty():
					food.quantity = 4
					food.refresh_checkout()
					var tea_bag_before: int = map.loadout.storage_used_slots()
					var tea_serial: int = map.loadout.purchase_serial
					await click_at(food.slots[0].get_global_rect().get_center())
					check(food.purchase_confirmation.visible and food.quantity==4,"inn food shared confirmation preserves sidebar quantity")
					sounds.clear()
					await click(food.purchase_confirmation.confirm_button)
					check(sounds == [&"trade"],"inn checkout replaces the confirmation click")
					var tea_unit := "purchase.%d.0" % (tea_serial + 1)
					check(map.loadout.spirit_stones==998 and map.loadout.purchase_serial==tea_serial+1 and map.loadout.snapshot().owned_units.get(tea_unit,"")=="base.food.qingcha","N13 qingcha uses fixed_buy_price 2 and mints purchase serial unit")
					check(map.loadout.storage_used_slots()==tea_bag_before+1 and food.quantity==4,"ordinary food consumes bag capacity and preserves sidebar quantity")
					food.set_busy(true)
					map.inn_dialog.sync_busy()
					map.inn_dialog.set_mode("lodging")
					map._close_inn()
					check(map.inn_dialog.leave_button.disabled and map.inn_dialog.mode=="food" and map.inn_dialog.visible,"inn busy blocks mode switch and close")
					food.set_busy(false)
					map.inn_dialog.sync_busy()
			await boundary(dialog,event.type)
	# Other shop catalogs reuse exactly the same right-click route and tiny modal.
	for event: Dictionary in map.event_registry.events.values():
		if event.type!="shop" or event.id==FORGE: continue
		await open_event(event.id)
		view.set_selling(false)
		map.loadout.spirit_stones = 100000
		await settle()
		for key in view.filters:
			view.set_category(key)
			if not view._visible_products.is_empty(): break
		if not view._visible_products.is_empty():
			await click_at(view.slots[0].get_global_rect().get_center())
			check(view.purchase_confirmation.visible,"shared quick purchase: "+event.id)
			if event.id=="base.map_event.qingshizhen.alchemy":
				view.pill_function_filter.item_selected.emit(1)
				check(not view.purchase_confirmation.visible and view._quick_purchase.is_empty(),"alchemy pill filter cancels quick confirmation")
			else:
				await click(view.purchase_confirmation.cancel_button)
		await click_at(Vector2(4,4))
	await load_map("qingshihewan")
	var tested := {}
	for event: Dictionary in map.event_registry.events.values():
		if event.type not in ["gathering","chest","encounter","cultivation"] or tested.has(event.type): continue
		tested[event.type] = true
		await open_event(event.id,"chest_observation" if event.type=="chest" else event.type)
		var dialog: Control = {"gathering":map.gathering_dialog,"chest":map.chest_observation_dialog,"encounter":map.encounter_dialog,"cultivation":map.cultivation_dialog}[event.type]
		await boundary(dialog,event.type)
		if event.type=="chest":
			await open_event(event.id,"chest")
			await boundary(map.chest_dialog,"chest result")
	check(tested.size()==4,"covered gathering/chest/encounter/cultivation")
	# Medium exit prompts obey the same geometry; tiny confirmation keeps its cancel shortcut.
	var exit_view := MapExitDialog.new()
	map.add_child(exit_view)
	exit_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	exit_view.use_map_exit_art()
	exit_view.present("离开区域")
	var cancelled := [0]
	exit_view.cancelled.connect(func(): cancelled[0]+=1)
	await settle()
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	right.position = exit_view.backing.get_global_rect().get_center()
	exit_view.handle_confirmation_input(right)
	check(cancelled[0]==0,"medium confirmation ignores inside right")
	right.position = Vector2(4,4)
	exit_view.handle_confirmation_input(right)
	check(cancelled[0]==1,"medium confirmation closes outside")
	exit_view.queue_free()
	MapLoadoutStore.SaveMetadata.stop()
	map.queue_free()
	await settle()
	print("SHOP QUICK PURCHASE: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
