extends "res://tests/fixtures/shop_test_base.gd"

const DIR := "res://artifacts/sect-books-20261215/"
const SECT := "base.map_event.qingshizhen.sect"
const BOOK := "base.cultivation_book.metal_02"
const ELEMENTS := ["metal","wood","water","fire","earth","wind","thunder"]

func capture(label: String) -> void:
	await settle()
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(DIR+label+".png") == OK, label)

func check_month(shop: MapShop, state: MapLoadoutState, previous: Array) -> Array:
	var ids := shop.products("book", state).map(func(row): return row.item_id)
	check(ids.size() == 14, "14 books on a fresh shelf")
	var odd := int(WorldCalendar.date_parts(state.calendar).month) % 2 == 1
	for element: String in ELEMENTS:
		var prefix := "base.cultivation_book."+element
		var group := ids.filter(func(id): return state.registry.library.books[id].element == element)
		var expected := [prefix+"_02",prefix+"_04"] if odd else [prefix+"_03",prefix+"_05"]
		check(group == expected, "calendar pair for "+element)
		for id: String in group:
			check(id not in previous, "rotating book excluded next month "+id)
			check(shop.available_quantity(state,id) == 1 and shop.buy_unit_price(id) == 100, "single book price "+id)
	return ids

func right_click(card: Control) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = card.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		root.push_input(event,true)
	await settle()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := DIR+"town-"+str(Time.get_ticks_usec())+".json"
	root.size = Vector2i(1920,1080)
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false})
	MapLoadoutStore.GameSaveSession.index_path=DIR+"index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = path
	map.defer_map_music = true
	map.staged_startup = true
	root.add_child(map)
	current_scene = map
	await map.initialize_staged()
	await settle()
	check(map.startup_error.is_empty(), "town loads "+map.startup_error)
	if failures: quit(1); return
	var state: MapLoadoutState = map.loadout
	var shop: MapShop = map.shops[SECT]
	var forge: MapShop = map.shops["base.map_event.qingshizhen.blacksmith"]
	var sect := MapShop.new()
	check(sect.load_catalog("res://data/shops/qinglanzong_sect.json",state).is_empty(), "mountain shop")
	for id in ["base.material.culingyu","base.material.lingyu"]:
		check(shop.product(id).is_empty() and forge.buy_unit_price(id) == sect.buy_unit_price(id) and forge.buy_unit_price(id)>0, "jade moved "+id)
	check(sect.products("book").is_empty() and forge.products("material",state).size() == 7, "unrelated shop unaffected")
	var invalid := shop.definition.duplicate(true)
	invalid.monthly_books.odd_months[0] = invalid.monthly_books.even_months[0]
	check(not MapShop.new().configure(invalid,state).is_empty(), "same title in both months rejected")
	var snap := state.snapshot()
	snap.growth = CultivationGrowth.initial(0)
	snap.growth.experience = 199
	snap.learning = CultivationKnowledge.new().snapshot()
	snap.placements = []
	snap.owned_units = {}
	snap.unit_enhancements = {}
	snap.spirit_stones = 500
	snap.calendar = WorldCalendar.initial([1,30])
	snap.shop_stocks = {}
	var error := state.restore(snap, true)
	check(error.is_empty(), "fresh day 30 "+error)
	if failures: quit(1); return
	check(not state.map_shortcut_available("map_techniques"), "closed before first book")
	var legacy := shop._current_stock(state)
	legacy.items = legacy.items.filter(func(id): return state.records[id].category != "book")
	legacy.sold = [legacy.items.front()]
	legacy.material_purchases = {"base.material.culingyu":3}
	state.shop_stocks[shop.definition.id] = legacy
	check(shop.ensure_stock(state,path).is_empty() and state.shop_stocks[shop.definition.id].sold == legacy.sold, "upgrade without refreshing equipment")
	var first := check_month(shop,state,[])
	check(first.has(BOOK), "metal general book in first month")
	if failures: quit(1); return
	var before := state.snapshot()
	check(not shop.purchase(state,BOOK,2,path).is_empty() and not shop.purchase(state,BOOK,1,DIR+"missing/file.json").is_empty() and before==state.snapshot(), "overbuy and write failure roll back")
	state.spirit_stones = 99
	check(not shop.purchase(state,BOOK,1,path).is_empty() and count(state,BOOK)==0 and shop.available_quantity(state,BOOK)==1, "insufficient funds preserve stock")
	state.spirit_stones = 500
	var point := "base.map.quyu.qingshizhen.point.n01"
	map.travel.current_node_id = point
	map.travel.map_position = map.travel.node_positions[point]
	map.travel.mode = "idle"
	check(map._try_start_event(point,"click",true), "open town shop")
	var dialog = map.shop_dialog
	dialog.set_selling(false)
	dialog.set_category("book")
	check(dialog.selected_id == BOOK and dialog.plus_button.disabled and dialog.total_label.text == "100", "checkout limit and price")
	await capture("shop")
	dialog.change_page(1)
	check(dialog._visible_products.size() == 6, "six books on second page")
	dialog.set_selling(true)
	check(dialog.category == "material", "original material buyback")
	dialog.set_selling(false)
	check(dialog.category == "book" and dialog.selected_id == BOOK, "purchase tab restored")
	dialog.buy_button.pressed.emit()
	await settle()
	check(state.spirit_stones == 400 and count(state,BOOK)==1 and shop.products("book",state).size()==13, "one sale debited and delivered")
	check(not shop.purchase(state,BOOK,1,path).is_empty() and state.spirit_stones==400, "no repeat")
	check(not state.map_shortcut_available("map_techniques") and not state.knowledge.is_admitted(BOOK), "purchase alone never unlocks")
	var copy: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(copy,path).is_empty() and copy.shop_stocks == state.shop_stocks and count(copy,BOOK)==1, "reload sold stock and book")
	check_rotation_upgrade(shop,copy,path+".rotation.json")
	var old := copy.snapshot()
	old.map_shortcuts.technique_book_acquired = true
	old.map_shortcuts.observed.books = {BOOK:1}
	check(copy.restore(old).is_empty() and not copy.map_shortcut_available("map_techniques"), "obsolete acquisition cannot grant access")
	map._close_shop()
	map.set_technique_open(true)
	check(not map.is_technique_open(), "direct access blocked")
	map.set_inventory_open(true)
	var catalog: MapInventoryCatalog = map.inventory_screen.catalog
	catalog.set_filter("collection","cultivation")
	catalog.set_filter("category","book")
	check(catalog.visible_entries().any(func(row): return row.id==BOOK), "bag / techniques / books")
	await capture("bag")
	map._open_book_details(BOOK)
	check(map.is_inventory_open() and not map.is_technique_open(), "unlearned details blocked")
	var bag = map.inventory_screen
	var storage_id: String = bag.grid.get_child(0).entry.storage_id
	check(state.drag_data("storage",storage_id).is_empty() and not state.equip_random(storage_id), "books cannot be equipped")
	await right_click(bag.grid.get_child(0))
	check(bag.is_admission_open(), "right click opens small dialog")
	if not bag.is_admission_open(): quit(1); return
	var prompt = bag.admission_dialog
	check(prompt.panel.action.disabled and not prompt.cancel.disabled, "199 disables admission")
	await capture("insufficient")
	check(prompt.panel.body.text=="该本功法需要200点历练领悟。" and prompt.panel.action.text=="确认" and prompt.panel.body.get_line_count()==1,"single-line confirmation")
	await click(prompt.cancel)
	check(not bag.is_admission_open() and state.growth.experience==199, "cancel without paying")
	state.growth.experience = 200
	state.changed.emit()
	before = state.snapshot()
	check(not MapLoadoutStore.admit_book(state,BOOK,DIR+"missing/save.json").is_empty() and state.snapshot()==before, "failed save refunds experience")
	await settle()
	var card = bag.grid.get_child(0)
	var host := ItemTooltipHost.for_control(card)
	await click(card)
	var motion := InputEventMouseMotion.new()
	motion.position = card.get_global_rect().get_center()
	root.push_input(motion,true)
	host.show_item(card, BOOK)
	await settle()
	var tip = host.tooltip
	check(is_instance_valid(tip) and tip.admission_button != null and tip.details_button == null and tip.find_child("PracticeBar",true,false)==null,"unlearned tooltip has admission instead of practice")
	if not is_instance_valid(tip) or tip.admission_button == null: quit(1); return
	var button: TextureButton = tip.admission_button
	check(button.get_child(0).get_theme_color("font_color")==Color.WHITE and tip.size.x<=ItemTooltip.WIDTH,"white caption and original tooltip width")
	await capture("book-locked")
	motion = InputEventMouseMotion.new()
	motion.position = button.get_global_rect().get_center()
	root.push_input(motion,true)
	await settle()
	check(button.is_hovered() and button.get_child(0).get_theme_color("font_color")==Color.BLACK,"hover changes admission caption")
	await capture("book-hover")
	await click(button)
	check(not is_instance_valid(host.tooltip),"admission click dismisses tooltip")
	check(bag.is_admission_open() and not prompt.panel.action.disabled, "200 enables admission")
	await capture("admission")
	await click(prompt.cancel)
	check(not state.map_shortcut_available("map_techniques") and state.growth.experience==200,"cancel with sufficient experience")
	await right_click(bag.grid.get_child(0))
	await click(prompt.panel.action)
	check(not bag.is_admission_open() and state.knowledge.is_admitted(BOOK) and state.knowledge.level(BOOK)==0 and state.growth.experience==0 and map.player_status.experience==0, "200 spent on admission only")
	check(count(state,BOOK)==1 and state.spirit_stones==400 and state.map_shortcut_available("map_techniques"), "book retained, entry available")
	check(MapLoadoutStore.load_into(copy,path).is_empty() and copy.map_shortcut_available("map_techniques") and copy.growth.experience==0,"admission persists")
	await right_click(bag.grid.get_child(0))
	check(not bag.is_admission_open() and not state.equip_random(storage_id),"admitted book cannot be reactivated or equipped")
	host.show_item(bag.grid.get_child(0),BOOK)
	await settle()
	check(host.tooltip.admission_button==null and host.tooltip.details_button!=null and host.tooltip.find_child("PracticeBar",true,false)!=null,"admitted zero-stage book shows practice and details")
	await capture("book-admitted")
	host.dismiss()
	map._open_book_details(BOOK)
	check(map.is_technique_open() and map.technique_screen.book_cards.size()==1 and map.technique_screen.selected_book_id==BOOK, "one admitted book on technique page")
	if not map.is_technique_open(): quit(1); return
	await capture("technique")
	map.set_technique_open(false)
	check(map._try_start_event(point,"click",true), "reopen shop")
	dialog.set_selling(false)
	dialog.set_category("book")
	var wood := "base.cultivation_book.wood_04"
	var index: int = dialog._visible_products.find_custom(func(row): return row.item_id==wood)
	dialog._request_quick_purchase(index)
	check(dialog.purchase_confirmation.visible, "quick buy uses confirmation")
	dialog._confirm_quick_purchase()
	check(state.spirit_stones==300 and count(state,wood)==1, "second book via quick buy")
	map._close_shop()
	map.set_technique_open(true)
	check(map.technique_screen.book_cards.size()==1 and not map.technique_screen.focus_book(wood),"unlearned wood hidden")
	map.set_technique_open(false)
	state.growth.experience = 211
	check(not MapLoadoutStore.admit_book(state,BOOK,path).is_empty() and state.growth.experience==211,"no duplicate charge")
	check(MapLoadoutStore.admit_book(state,wood,path).is_empty() and state.growth.experience==11,"second admission")
	map.set_technique_open(true)
	check(map.technique_screen.book_cards.size()==2 and map.technique_screen.focus_book(wood), "reused technique view refreshes across elements")
	map.set_technique_open(false)
	check(forge.ensure_stock(state,path).is_empty(), "forge stock loads")
	dialog.present(map.event_registry.events["base.map_event.qingshizhen.blacksmith"],forge,state,map.player_status)
	dialog.set_selling(false)
	dialog.set_category("material")
	check(dialog._visible_products.size()==7, "both jades visible with five existing materials")
	await capture("forge")
	dialog.hide()
	WorldCalendar.advance(copy.calendar,1,"test.month")
	check(shop.ensure_stock(copy,path).is_empty(), "restock on day 1")
	var second := check_month(shop,copy,first)
	var combat := "base.cultivation_book.metal_05"
	check(shop.purchase(copy,combat,1,path).is_empty(), "second combat book available in even months")
	check(MapLoadoutStore.load_into(copy,path).is_empty() and count(copy,combat)==1 and shop.available_quantity(copy,combat)==0, "even month purchase persists")
	WorldCalendar.advance(copy.calendar,30,"test.month")
	check(shop.ensure_stock(copy,path).is_empty(), "following month")
	check(check_month(shop,copy,second)==first, "alternating complementary pairs")
	map.queue_free()
	await settle()
	print("SECT BOOKS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check_rotation_upgrade(shop: MapShop, state: MapLoadoutState, path: String) -> void:
	var copy: MapLoadoutState = MapLoadoutStore.candidate(state).state
	var stock: Dictionary = copy.shop_stocks[shop.definition.id]
	var equipment: Array = stock.items.filter(func(id): return not copy.registry.library.books.has(id))
	stock.items = equipment.duplicate()
	for element: String in ELEMENTS:
		for suffix in ["_04","_01","_02"]:
			stock.items.append("base.cultivation_book."+element+suffix)
	stock.sold = [equipment[0],BOOK,"base.cultivation_book.metal_01"]
	var before := copy.snapshot()
	check(not shop.ensure_stock(copy,DIR+"missing/upgrade.json").is_empty() and copy.snapshot()==before,"failed migration rolls back")
	check(shop.ensure_stock(copy,path).is_empty(),"replace legacy 21-book stock")
	var upgraded: Dictionary = copy.shop_stocks[shop.definition.id]
	check(upgraded.items.size()==equipment.size()+14 and upgraded.items.slice(0,equipment.size())==equipment,"preserve equipment without reroll")
	check(upgraded.sold==[equipment[0],BOOK] and shop.available_quantity(copy,BOOK)==0 and shop.products("book",copy).size()==13,"sold title stays sold after migration")
	check(shop.available_quantity(copy,"base.cultivation_book.metal_01")==0 and shop.available_quantity(copy,"base.cultivation_book.metal_05")==0,"no craft or off-month purchases")
	check(MapLoadoutStore.load_into(copy,path).is_empty() and shop.ensure_stock(copy,path).is_empty() and copy.shop_stocks[shop.definition.id]==upgraded,"same month reload stable")
	WorldCalendar.advance(copy.calendar,301,"test.skip")
	check(shop.ensure_stock(copy,path).is_empty(),"skip to twelfth month")
	var winter := check_month(shop,copy,[])
	WorldCalendar.advance(copy.calendar,30,"test.new_year")
	check(shop.ensure_stock(copy,path).is_empty(),"restock at new year")
	check_month(shop,copy,winter)
