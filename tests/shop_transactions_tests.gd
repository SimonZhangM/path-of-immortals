extends "res://tests/map_shop_tests.gd"

const SWORD := "base.map_item.qingshi_short_sword"
const KNIFE := "base.map_item.t01_0002"
const HOME := "base.warehouse.qingshizhen.home"

func clone(state: MapLoadoutState) -> MapLoadoutState:
	var copy: MapLoadoutState = MapLoadoutStore.candidate(state).state
	copy.records = copy.records.duplicate(true)
	return copy

func verify_prices(state: MapLoadoutState, shop: MapShop) -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MapShop.PRICES_PATH)).prices
	check(table.size()>=322,"complete current priced catalog loaded")
	for id: String in table:
		check(state.records.has(id),"priced item exists: "+id)
		var base := int(table[id])
		check(shop.pricing.buy_unit_price(id)==ceili(base*1.5) and shop.pricing.sell_unit_price(id)==maxi(1,floori(base*.5)),"ceil buy / floor-min-1 sell: "+id)
	check(shop.buy_unit_price(SWORD)==45 and shop.pricing.sell_unit_price(SWORD)==15,"current base price supersedes old sample quote")
	check(shop.pricing.buy_unit_price("base.map_item.hemostatic_pill")==14 and shop.pricing.sell_unit_price("base.map_item.hemostatic_pill")==4,"odd price rounding")
	var weapon_rows := shop.products("weapon")
	var armor_rows := shop.products("armor")
	check(weapon_rows.size()==9,"general shop weapon catalog count")
	check(armor_rows.size()==19 and armor_rows.all(func(r): return state.records[r.item_id].get("armor_type","")=="轻甲"),"general shop pure light armor catalog")
	for row: Dictionary in shop.products(): check(shop.buy_unit_price(row.item_id)>0 and not row.has("preview_buy_price"),"all stock uses approved prices")
	for name in ["qingshizhen_herbalist","qingshizhen_sect","qingshizhen_blacksmith","qingshizhen_alchemy"]:
		var other := MapShop.new()
		check(other.load_catalog("res://data/shops/%s.json" % name,state).is_empty(),"shared pricing catalog "+name)
		for row: Dictionary in other.products(): check(other.buy_unit_price(row.item_id)>0,"other catalog quote ready")

func verify_sales(map: Node, shop: MapShop) -> void:
	var state := clone(map.loadout)
	var next := state.snapshot()
	next.placements = []
	for index in 5: next.owned_units["sale-test.%d" % index] = SWORD
	next.placements = [{"instance_id":"sale-test.0","item_id":SWORD,"cell":[0,0],"unit_ids":["sale-test.0"]}]
	next.warehouses = {HOME:{"sale-test.1":SWORD}}
	check(state.restore(next).is_empty(),"fixture includes same item on board, at home and in bag")
	var before := state.snapshot()
	for qty in [0,-1,1000,count(state,SWORD)+1]:
		check(not shop.sell(state,SWORD,qty,"").is_empty(),"invalid/over-owned quantity rejected")
	for id in ["base.unknown","base.map_item.warm_jade"]:
		check(not shop.sell(state,id,1,"").is_empty(),"unknown / out of scope rejected")
	check(state.snapshot()==before,"rejection never changes money or ownership")
	state.inventory.locked = true
	check(not shop.sell(state,SWORD,1,"").is_empty(),"locked state rejected")
	state.inventory.locked = false
	for flag in ["favorite","key_item"]:
		state.records[SWORD][flag] = true
		check(not shop.sell(state,SWORD,1,"").is_empty(),"protected command rejected: "+flag)
		check(not shop.sale_items(state).any(func(r): return r.item_id==SWORD),"protected item absent from UI")
		state.records[SWORD][flag] = false
	check(not shop.sell(state,SWORD,2,"res://artifacts/no-shop-directory/sale.json").is_empty(),"save failure propagated")
	check(state.snapshot()==before,"save failure atomic")
	var missing := MapShop.new()
	check(missing.configure(shop.definition,state,null,{"prices":{}}).is_empty(),"missing-price fixture")
	check(not missing.sell(state,SWORD,1,"").is_empty() and state.snapshot()==before,"no free sale of unpriced item")
	state.spirit_stones = MapLoadoutState.MAX_INTEGER
	check(not shop.sell(state,SWORD,1,"").is_empty() and state.spirit_stones==MapLoadoutState.MAX_INTEGER,"wallet overflow prevented")
	check(state.restore(before).is_empty(),"restore wallet fixture")
	var path := "res://artifacts/shop-sale-%d.json" % Time.get_ticks_usec()
	var amount := count(state,SWORD)
	var wallet := state.spirit_stones
	check(shop.sell(state,SWORD,2,path).is_empty(),"sale commits")
	check(count(state,SWORD)==amount-2 and state.spirit_stones==wallet+2*shop.pricing.sell_unit_price(SWORD),"exact count removed / base-half credit")
	check(state.snapshot().placements==before.placements and state.warehouses==before.warehouses,"equipped and warehouse copies preserved")
	check(state.calendar==before.calendar and state.granted_rewards==before.get("granted_rewards",{}),"sale preserves date and reward receipts")
	var loaded := clone(map.loadout)
	check(MapLoadoutStore.load_into(loaded,path).is_empty() and loaded.snapshot()==state.snapshot(),"sale persists once across reload")
	check(typeof(loaded.map_shortcuts.get("version",0))==TYPE_INT,"reloaded map_shortcuts version stays int")
	check(shop.sell(state,SWORD,count(state,SWORD),path).is_empty(),"sell remaining carried copies")
	var sold_out := state.snapshot()
	check(not shop.sell(state,SWORD,1,path).is_empty() and state.snapshot()==sold_out,"stale repeat cannot sell equipped or stored copies")
	check(shop.product(KNIFE).is_empty() and count(state,KNIFE)>0,"non-stock weapon fixture")
	check(shop.sell(state,KNIFE,1,"").is_empty(),"accepts unstocked item in correct category")
	var priced := MapShop.new()
	check(priced.configure(shop.definition,state,null,{"prices":{SWORD:101}}).is_empty(),"isolated factor fixture")
	check(priced.pricing.set_factors(12500,6500).is_empty(),"effective factor hook")
	next = state.snapshot()
	next.owned_units["sale-factor.0"] = SWORD
	check(state.restore(next).is_empty(),"factor sale unit")
	wallet = state.spirit_stones
	check(priced.sell(state,SWORD,1,"").is_empty() and state.spirit_stones==wallet+65,"sale uses current factor with floor rounding")

func interaction_sales(map: Node, dialog: MapShopDialog) -> void:
	var snapshot: Dictionary = map.loadout.snapshot()
	dialog.set_selling(false)
	await settle()
	var buy_rect := dialog.buy_button.get_rect()
	await click(dialog.sell_button)
	check(dialog.selling and dialog.buy_label.text=="出售" and not dialog.buy_button.disabled,"actual sell tab/button")
	check("|".join(dialog.filters.values().map(func(b): return b.text))=="武器|防具|食物|杂货","categories unchanged")
	check(dialog._visible_products.size()==8 and not dialog.next_button.disabled,"eight-item sale pagination")
	check(dialog.buy_button.texture_normal.atlas.resource_path.ends_with("cangku1.webp") and dialog.buy_button.texture_hover.atlas.resource_path.ends_with("cangku2.webp"),"sale art pair")
	var motion := InputEventMouseMotion.new()
	motion.position = dialog.buy_button.get_global_rect().get_center()
	root.push_input(motion,true)
	await settle()
	check(dialog.buy_label.get_theme_color("font_color")==Color.BLACK,"sale hover black caption")
	await click(dialog.next_button)
	check(dialog.page==1,"sale next page")
	await click(dialog.previous_button)
	await click(dialog.slots[1])
	var id := dialog.selected_id
	var amount := count(map.loadout,id)
	var wallet: int = map.loadout.spirit_stones
	var shop: MapShop = map.shops[EVENT]
	var price := shop.pricing.sell_unit_price(id)
	check(dialog.details.get_node("AvailableQuantity").text=="可售数量：%d" % amount,"actual detail quantity")
	check(dialog.price_label.text==str(price),"actual sell price")
	dialog.change_quantity(10000)
	check(dialog.quantity==mini(amount,999) and dialog.plus_button.disabled,"owned quantity cap")
	var sold := dialog.quantity
	await click(dialog.buy_button)
	check(count(map.loadout,id)==amount-sold and map.loadout.spirit_stones==wallet+price*sold,"native sell callback changes money and units")
	check(dialog.message.text.contains("已出售") and map.player_status.spirit_stones==map.loadout.spirit_stones,"receipt and status header sync")
	check(dialog.selected_id.is_empty() and dialog.buy_button.disabled,"sold-out selection cleared, no automatic next-item sale")
	var after: Dictionary = map.loadout.snapshot()
	await click(dialog.buy_button)
	dialog.buy_button.pressed.emit()
	check(map.loadout.snapshot()==after,"extra click on sold-out checkout harmless")
	await click(dialog.buy_tab)
	check(not dialog.selling and dialog.buy_button.get_rect().is_equal_approx(buy_rect),"purchase mode geometry restored")
	var funded: Dictionary = map.loadout.snapshot()
	funded.spirit_stones = 10000
	check(map.loadout.restore(funded).is_empty(),"isolated purchase funds")
	await click(dialog.slots[0])
	id = dialog.selected_id
	amount = count(map.loadout,id)
	price = shop.buy_unit_price(id)
	await click(dialog.buy_button)
	check(count(map.loadout,id)==amount+1 and map.loadout.spirit_stones==10000-price,"newly priced stock can be purchased")
	await click(dialog.filters.food)
	check(dialog.selected_id.is_empty() and dialog.details.get_child_count()==0 and dialog.buy_button.disabled,"empty buy category food")
	await click(dialog.sell_button)
	check(dialog._visible_products.is_empty() and dialog.buy_button.disabled,"empty sell category food")
	await click(dialog.buy_tab)
	await click(dialog.filters.grocery)
	check(not dialog._visible_products.is_empty(),"stocked grocery category lists tools and materials")
	await click(dialog.filters.armor)
	await click(dialog.sell_button)
	check(dialog.category=="armor" and dialog._visible_products.all(func(r): return r.category=="armor"),"sell category retained")
	check(map.loadout.restore(snapshot).is_empty(),"restore isolated native-input fixture")
	await settle()

func verify_clj_5_04_regressions(map: Node, dialog: MapShopDialog, shop: MapShop) -> void:
	var Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
	var Slots = preload("res://scripts/entry/save_slot_policy.gd")
	var Files = preload("res://scripts/entry/save_file.gd")
	var Session = preload("res://scripts/entry/game_save_session.gd")
	var snapshot: Dictionary = map.loadout.snapshot()
	var state: MapLoadoutState = map.loadout
	var TALISMAN := "base.map_item.talisman_liejiafu"
	# 1. Floor-1 sell price guarantee for positive base prices; unpriced still -1.
	var low_shop := MapShop.new()
	check(low_shop.configure(shop.definition,state,null,{"prices":{SWORD:1}}).is_empty(),"base price 1 config")
	check(low_shop.pricing.sell_unit_price(SWORD)==1,"base 1 at 50% floors to 1 spirit stone")
	check(low_shop.configure(shop.definition,state,null,{"prices":{SWORD:2}}).is_empty(),"base price 2 config")
	check(low_shop.pricing.set_factors(15000,4000).is_empty(),"reduced sell factor 40%")
	check(low_shop.pricing.sell_unit_price(SWORD)==1,"base 2 at 40% floors to 1 spirit stone")
	check(low_shop.pricing.sell_unit_price(KNIFE)==-1,"unpriced item still returns -1")
	# 2. Deterministic sale_items ordering across +0/+1/+2 buckets of the same item regardless of owned_units order.
	var order_a := clone(state)
	var snap_a := order_a.snapshot()
	snap_a.placements = []
	snap_a.owned_units = {"ord.lv2":SWORD,"ord.lv0":SWORD,"ord.lv1":SWORD}
	snap_a.unit_enhancements = {"ord.lv2":2,"ord.lv1":1}
	check(order_a.restore(snap_a).is_empty(),"stage order fixture A")
	var order_b := clone(state)
	var snap_b := order_b.snapshot()
	snap_b.placements = []
	snap_b.owned_units = {"ord.lv0":SWORD,"ord.lv1":SWORD,"ord.lv2":SWORD}
	snap_b.unit_enhancements = {"ord.lv2":2,"ord.lv1":1}
	check(order_b.restore(snap_b).is_empty(),"stage order fixture B")
	var lv_a: Array = shop.sale_items(order_a,"weapon").map(func(r): return int(r.enhancement_level))
	var lv_b: Array = shop.sale_items(order_b,"weapon").map(func(r): return int(r.enhancement_level))
	check(lv_a==[0,1,2] and lv_b==[0,1,2],"same-item enhancement buckets sort deterministically 0,1,2")
	# 3. Empty storage_id sells only +0 and rejects when only +1/+2 remain; equipped & warehoused preserved.
	var mix := clone(state)
	var mix_snap := mix.snapshot()
	mix_snap.placements = [{"instance_id":"mix.eq","item_id":SWORD,"cell":[0,0],"unit_ids":["mix.eq"]}]
	mix_snap.warehouses = {HOME:{"mix.wh":SWORD}}
	mix_snap.owned_units = {"mix.eq":SWORD,"mix.wh":SWORD,"mix.enh":SWORD,"mix.norm":SWORD}
	mix_snap.unit_enhancements = {"mix.enh":2}
	check(mix.restore(mix_snap).is_empty(),"mixed protection fixture")
	check(shop.sell(mix,SWORD,1,"","").is_empty(),"empty storage_id sells +0 copy")
	check(mix.snapshot().owned_units.has("mix.enh") and not mix.snapshot().owned_units.has("mix.norm") and mix.unit_enhancements.get("mix.enh",0)==2,"empty storage_id protects +2 copy")
	var only_enh := mix.snapshot()
	check(not shop.sell(mix,SWORD,1,"","").is_empty() and mix.snapshot()==only_enh,"empty storage_id rejects when only enhanced copy remains")
	check(mix.inventory.get_instance("mix.eq").size()>0 and mix.warehouses[HOME].has("mix.wh"),"equipped and warehoused copies untouched")
	# 4. Partial sale keeps bucket selected in UI; full sell-out clears selection; +1/+2 requires tiny confirmation.
	var ui_snap := state.snapshot()
	ui_snap.placements = [{"instance_id":"ui.eq","item_id":SWORD,"cell":[0,0],"unit_ids":["ui.eq"]}]
	ui_snap.warehouses = {HOME:{"ui.wh":SWORD}}
	ui_snap.owned_units = {"ui.eq":SWORD,"ui.wh":SWORD,"ui.n0":SWORD,"ui.n1":SWORD,"ui.n2":SWORD,"ui.e1":SWORD}
	ui_snap.unit_enhancements = {"ui.e1":1}
	ui_snap.spirit_stones = 100
	check(state.restore(ui_snap).is_empty(),"UI partial and enhanced sale fixture")
	dialog.set_selling(true)
	dialog.set_category("weapon")
	await settle()
	var rows := shop.sale_items(state,"weapon")
	check(rows.size()==2 and rows[0].enhancement_level==0 and rows[1].enhancement_level==1,"two deterministic sword buckets")
	dialog.select_slot(0)
	var kept_storage_id := dialog.selected_storage_id
	await click(dialog.buy_button)
	check(not dialog.sale_confirmation.visible,"+0 sale commits directly without confirmation popup")
	check(dialog.selected_id==SWORD and dialog.selected_storage_id==kept_storage_id,"partial sale keeps surviving bucket selected")
	check(dialog.details.get_node("AvailableQuantity").text=="可售数量：2" and not dialog.buy_button.disabled,"partial sale updates quantity and stays enabled")
	check(state.spirit_stones==100+shop.pricing.sell_unit_price(SWORD),"partial sale credits exact price")
	# Sell remaining 2 copies -> sold out clears selection.
	dialog.change_quantity(1)
	check(dialog.quantity==2,"quantity incremented to remaining 2")
	await click(dialog.buy_button)
	check(dialog.selected_id.is_empty() and dialog.selected_storage_id.is_empty() and dialog.buy_button.disabled,"sold-out bucket clears selection")
	# Select +1 enhanced sword -> tiny confirmation required; cancel via button/ESC/right-click preserves state.
	var enh_idx := dialog._visible_products.find_custom(func(r): return r.item_id==SWORD and int(r.enhancement_level)==1)
	check(enh_idx>=0,"+1 sword bucket remains visible")
	dialog.select_slot(enh_idx)
	var before_enh: Dictionary = state.snapshot()
	await click(dialog.buy_button)
	check(dialog.sale_confirmation.visible,"+1 sale opens tiny confirmation dialog")
	check(dialog.sale_confirmation.backing.texture.atlas.resource_path.ends_with("UI-jiaohu-size-tiny.webp"),"confirmation uses tiny dialog art")
	check(dialog.sale_confirmation.message.text=="确定卖出青石短剑（强化+1）吗？","exact +1 confirmation copy: "+dialog.sale_confirmation.message.text)
	check(state.snapshot()==before_enh,"opening confirmation does not mutate state")
	await click(dialog.sale_confirmation.cancel_button)
	check(not dialog.sale_confirmation.visible and state.snapshot()==before_enh,"cancel button aborts enhanced sale")
	await click(dialog.buy_button)
	check(dialog.sale_confirmation.visible,"reopen confirmation for ESC check")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc,true)
	await settle()
	check(not dialog.sale_confirmation.visible and dialog.visible and state.snapshot()==before_enh,"ESC closes only tiny confirmation")
	await click(dialog.buy_button)
	check(dialog.sale_confirmation.visible,"reopen confirmation for right-click cancel check")
	var rclick := InputEventMouseButton.new()
	rclick.button_index = MOUSE_BUTTON_RIGHT
	rclick.pressed = true
	rclick.position = Vector2(8,8)
	root.push_input(rclick,true)
	await settle()
	check(not dialog.sale_confirmation.visible and dialog.visible and state.snapshot()==before_enh,"right-click cancels only tiny confirmation")
	# Price drift while confirmation open must reject confirmation.
	await click(dialog.buy_button)
	check(dialog.sale_confirmation.visible,"reopen confirmation for price drift check")
	check(shop.pricing.set_factors(15000,6000).is_empty(),"mutate sell factor while confirmation open")
	await click(dialog.sale_confirmation.confirm_button)
	check(not dialog.sale_confirmation.visible and state.snapshot()==before_enh and dialog.message.text=="价格已变化，请重新选择。","price drift rejects stale enhanced sale confirmation")
	check(shop.pricing.set_factors(15000,5000).is_empty(),"restore default sell factor")
	# Confirm selling +1 sword commits exact unit and clears enhancement stage; repeat confirm harmless.
	await click(dialog.buy_button)
	check(dialog.sale_confirmation.visible,"reopen confirmation to commit +1 sale")
	await click(dialog.sale_confirmation.confirm_button)
	check(not dialog.sale_confirmation.visible,"confirmation closes after confirm")
	check(not state.snapshot().owned_units.has("ui.e1") and not state.unit_enhancements.has("ui.e1"),"+1 unit and enhancement stage cleared")
	check(state.inventory.get_instance("ui.eq").size()>0 and state.warehouses[HOME].has("ui.wh"),"equipped and warehoused copies preserved on +1 sale")
	var after_enh := state.snapshot()
	dialog._confirm_enhanced_sale()
	check(state.snapshot()==after_enh,"repeated confirmation call harmless")
	# Multi-quantity +2 talisman partial sale in sect shop: prompt includes quantity & partial sale preserves selection.
	var sect_event_id := "base.map_event.qingshizhen.sect"
	var sect_shop: MapShop = map.shops[sect_event_id]
	var tal_snap := state.snapshot()
	tal_snap.placements = []
	tal_snap.owned_units["tal.0"] = TALISMAN
	tal_snap.owned_units["tal.1"] = TALISMAN
	tal_snap.owned_units["tal.2"] = TALISMAN
	tal_snap.unit_enhancements["tal.0"] = 2
	tal_snap.unit_enhancements["tal.1"] = 2
	tal_snap.unit_enhancements["tal.2"] = 2
	check(state.restore(tal_snap).is_empty(),"+2 talisman fixture")
	map._close_shop()
	map.travel.current_node_id = "base.map.quyu.qingshizhen.point.n01"
	map.travel.map_position = map.travel.node_positions["base.map.quyu.qingshizhen.point.n01"]
	map.travel.mode = "idle"
	check(map._try_start_event("base.map.quyu.qingshizhen.point.n01","click",true),"open town sect shop")
	await settle()
	dialog.set_selling(true)
	dialog.set_category("talisman")
	await settle()
	var tal_idx := dialog._visible_products.find_custom(func(r): return r.item_id==TALISMAN and int(r.enhancement_level)==2)
	check(tal_idx>=0,"+2 talisman visible in sect sell tab")
	dialog.select_slot(tal_idx)
	var tal_bucket := dialog.selected_storage_id
	dialog.change_quantity(1)
	check(dialog.quantity==2,"select 2 of 3 +2 talismans")
	await click(dialog.buy_button)
	check(dialog.sale_confirmation.visible and dialog.sale_confirmation.message.text=="确定卖出裂甲符（强化+2）×2吗？","multi-unit +2 confirmation text: "+dialog.sale_confirmation.message.text)
	await click(dialog.sale_confirmation.confirm_button)
	check(dialog.selected_id==TALISMAN and dialog.selected_storage_id==tal_bucket and dialog._available_quantity()==1,"partial +2 talisman sale preserves bucket selection")
	check(state.unit_enhancements.has(tal_bucket) and state.unit_enhancements.size()==1,"only sold talisman enhancement entries erased")
	# 5. UI hygiene: selected_storage_id cleared on mode switches; pricing.changed guarded when conversing/hidden.
	dialog.set_crafting()
	check(dialog.selected_storage_id.is_empty(),"set_crafting clears selected_storage_id")
	if dialog.conversation_view!=null:
		dialog.set_conversation()
		var before_sig := dialog.selected_id
		sect_shop.pricing.changed.emit()
		check(dialog.conversing and dialog.selected_id==before_sig,"pricing.changed guarded while conversing")
	map._close_shop()
	sect_shop.pricing.changed.emit()
	check(not dialog.visible,"pricing.changed guarded while hidden")
	# 6. Blacksmith buys back all 14 throwables while keeping throwables out of buy stock; broad materials retained.
	var forge: MapShop = map.shops["base.map_event.qingshizhen.blacksmith"]
	check(forge.products("throwable").is_empty(),"blacksmith buy stock has no throwables")
	var throwable_state := clone(state)
	var ts := throwable_state.snapshot()
	ts.placements = []
	ts.warehouses = {}
	ts.owned_units = {}
	ts.unit_enhancements = {}
	var throw_ids: Array[String] = []
	for id: String in throwable_state.records:
		if throwable_state.records[id].category=="throwable":
			throw_ids.append(id)
			ts.owned_units["thr."+id] = id
	ts.owned_units["herb.broad"] = "base.material.zhixuecao"
	check(throwable_state.restore(ts).is_empty(),"throwable and broad material fixture")
	check(throw_ids.size()==14,"14 throwables exist")
	var thr_rows := forge.sale_items(throwable_state,"throwable")
	check(thr_rows.size()==14,"blacksmith throwable sell tab lists all 14 throwables")
	for id: String in throw_ids:
		check(forge.pricing.sell_unit_price(id)>=1 and forge.sell(throwable_state,id,1,"").is_empty(),"blacksmith buys back throwable "+id)
	check(forge.sale_items(throwable_state,"material").any(func(r): return r.item_id=="base.material.zhixuecao"),"blacksmith broad material keeps herbs")
	check(sect_shop.sale_items(throwable_state,"material").any(func(r): return r.item_id=="base.material.zhixuecao"),"sect broad material keeps herbs")
	# 7. Over JSON_SAFE_STONES / MAX_INTEGER sell round-trip + quick-save-only failure retry.
	var qdir := "res://artifacts/clj-5-04-tx-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(qdir)
	var prev_auto: String = Slots.auto_path
	var prev_idx: String = Session.index_path
	Slots.auto_path = qdir+"auto.json"
	Session.index_path = qdir+"last.json"
	Session.clear_selection()
	var work: String = Slots.working_path()
	var hi := clone(state)
	var hi_snap := hi.snapshot()
	hi_snap.placements = []
	hi_snap.warehouses = {}
	hi_snap.owned_units = {"hi.0":SWORD,"hi.1":SWORD,"hi.2":SWORD}
	hi_snap.unit_enhancements = {"hi.2":2}
	hi_snap.spirit_stones = MapLoadoutState.JSON_SAFE_STONES
	check(hi.restore(hi_snap).is_empty() and MapLoadoutStore.save(hi,work).is_empty(),"seed working save at JSON_SAFE_STONES")
	check(Checkpoints.write(hi,work,"quick","baseline").is_empty(),"seed baseline quick")
	var old_quick_hash := FileAccess.get_sha256(Slots.quick_path())
	DirAccess.make_dir_recursive_absolute(Slots.quick_path()+".tmp")
	check(shop.sell(hi,SWORD,1,work,"hi.2").is_empty(),"sell commits working save even when quick target blocked")
	check(hi.spirit_stones==MapLoadoutState.JSON_SAFE_STONES+15 and not hi.unit_enhancements.has("hi.2"),"high-balance +2 sale exact in memory")
	check(FileAccess.get_sha256(Slots.quick_path())==old_quick_hash,"failed quick preserves old quick file")
	check(not Checkpoints.pending_quick.is_empty() and Checkpoints.pending_quick.save_info.checkpoint_reason=="trade_sell","failed quick queues trade_sell")
	var work_raw: Dictionary = Files.read(work)
	check(work_raw.spirit_stones is String and work_raw.spirit_stones==str(MapLoadoutState.JSON_SAFE_STONES+15),"over-safe stones encoded as string in working save")
	var work_reloaded := clone(state)
	check(MapLoadoutStore.load_into(work_reloaded,work).is_empty() and work_reloaded.snapshot()==hi.snapshot(),"over-safe working save reloads bit-for-bit equal")
	DirAccess.remove_absolute(Slots.quick_path()+".tmp")
	Checkpoints.retry_pending(6.0,work,true)
	var quick_raw: Dictionary = Files.read(Slots.quick_path())
	var quick_reloaded := clone(state)
	check(Checkpoints.pending_quick.is_empty() and quick_reloaded.restore(quick_raw).is_empty() and quick_reloaded.spirit_stones==MapLoadoutState.JSON_SAFE_STONES+15,"retry writes exact high-balance quick save")
	# Exact MAX_INTEGER sell succeeds, next sell overflows and rolls back.
	var cap_snap := hi.snapshot()
	cap_snap.spirit_stones = MapLoadoutState.MAX_INTEGER - 15
	check(hi.restore(cap_snap).is_empty(),"seed MAX_INTEGER - 15")
	check(shop.sell(hi,SWORD,1,work).is_empty() and hi.spirit_stones==MapLoadoutState.MAX_INTEGER,"exact MAX_INTEGER sale commits")
	var cap_reloaded := clone(state)
	check(MapLoadoutStore.load_into(cap_reloaded,work).is_empty() and cap_reloaded.spirit_stones==MapLoadoutState.MAX_INTEGER,"MAX_INTEGER survives reload")
	var at_cap := hi.snapshot()
	check(not shop.sell(hi,SWORD,1,work).is_empty() and hi.snapshot()==at_cap,"exceeding MAX_INTEGER rejected atomically")
	Checkpoints.cancel_pending_quick()
	Slots.auto_path = prev_auto
	Session.index_path = prev_idx
	Session.clear_selection()
	check(map.loadout.restore(snapshot).is_empty(),"restore state after CLJ-5-04 regressions")
	await settle()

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
	var rank_fix: Dictionary = map.loadout.snapshot()
	rank_fix.growth = CultivationGrowth.initial(1)
	rank_fix.shop_stocks = {}
	check(map.loadout.restore(rank_fix).is_empty(),"normalize isolated qi-refining state")
	var shop: MapShop = map.shops[EVENT]
	check(shop.ensure_stock(map.loadout,"").is_empty(),"seed general shop monthly stock")
	verify_prices(map.loadout,shop)
	map.travel.exploration_enabled = false
	map.travel.current_node_id = POINT
	map.travel.map_position = map.travel.node_positions[POINT]
	map.travel.mode = "idle"
	check(map._try_start_event(POINT,"click",true),"map shop entry opens")
	await settle()
	var before: Dictionary = map.loadout.snapshot()
	var dialog: MapShopDialog = map.shop_dialog
	if DisplayServer.get_name()=="headless":
		verify_sales(map,shop)
		transactions(map)
		await interaction_sales(map,dialog)
		await verify_clj_5_04_regressions(map,dialog,shop)
	else:
		dialog.set_selling(true)
		await settle()
		check(not dialog.buy_button.disabled and dialog.price_label.text!="待定","priced sale checkout")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/shop-sale-enabled.png")
		dialog.set_selling(false)
		await settle()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/shop-priced-stock.png")
	check(map.loadout.snapshot()==before,"player save untouched / fixture restored")
	map.queue_free()
	await settle()
	print("SHOP TRANSACTIONS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
