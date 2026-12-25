extends "res://tests/qinglan_trial_rest_tests.gd"
const REST_EVENT := "base.map_event.qinglanzong.rest_n32"
const SHOP_EVENT := "base.map_event.qinglanzong.sect_shop"
const SHOP_POINT := SECT+".point.n05"

func click(control: Control) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=control.get_global_rect().get_center()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		Input.parse_input_event(event)
		await settle()

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	output="res://artifacts/qinglanzong-services-20261123/run-%d"%Time.get_ticks_usec()
	if DirAccess.make_dir_recursive_absolute(output)!=OK:
		push_error("无法建立宗门服务测试目录")
		quit(1)
		return
	save_path=output+"/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path=output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(1920,1080)
	var map := await boot("qinglanzong",PUPPET)
	current_scene=map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	check(map.event_registry.events.has(REST_EVENT) and map.shops.has(SHOP_EVENT) and map.event_registry.events.values().filter(func(e): return e.type=="location_view").size()==7,"two new service events alongside seven peak views")
	check(map.sign_motion.signs[REST].category=="rest","new N32 sign uses common outdoor rest profile")
	var raw: Dictionary=map.loadout.snapshot()
	var saved := Departure.initial()
	saved.accepted_location=Departure.data.accepted_location
	saved.done=["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro"]
	saved.token_received=true
	raw.quests[Departure.ID]=saved
	raw.quest_tracking.ids=[Departure.ID]
	raw.quest_tracking.shown=true
	raw.spirit_stones=10000
	check(map.loadout.restore(raw).is_empty(),"isolated trial and shop fixture")
	place(map,PUPPET)
	Departure.record_timeout(map.loadout,Departure.data.battle.id)
	map.qinglan_departure_controller.try_arrival(PUPPET)
	finish_story(map)
	check(map.travel.request_destination(REST),"new rest service reachable")
	map.travel.advance(10.0)
	await settle()
	check(map.event_state.phase=="rest" and map.rest_dialog.visible,"first arrival opens common rest dialog")
	var rest=map.rest_dialog
	check(rest.percentage.text=="100%" and rest.days.text=="1" and rest.location_kind.text=="室外休息点","full outdoor recovery and existing duration")
	check(rest.illustration.texture!=null and rest.title_icon.visible and rest.rest_icon.visible,"three approved art slots populated")
	check(rest.food_button.visible,"existing optional food slot available")
	await capture("rest-pending-art-1920")
	var before: Dictionary=map.loadout.snapshot()
	await click(rest.later_button)
	check(not rest.visible and map.loadout.snapshot()==before and Departure.needs_trial_rest(map.loadout),"cancel changes no state and keeps rest objective")
	check(map._try_start_event(REST,"click",true),"rest can reopen at occupied node")
	map.player_status.resources.hp=map.player_status.maxima.hp*0.2
	var hp_before: float=map.player_status.resources.hp
	var day_before := WorldCalendar.current_day(map.loadout.calendar)
	before=map.loadout.snapshot()
	map.inventory_save_path=output+"/missing/fail.json"
	await click(rest.start_button)
	check(rest.visible and not rest.error_label.text.is_empty() and map.loadout.snapshot()==before and is_equal_approx(map.player_status.resources.hp,hp_before),"failed save keeps dialog and rolls back resources date and task")
	map.inventory_save_path=save_path
	await click(rest.start_button)
	check(not rest.visible and is_equal_approx(map.player_status.resources.hp,map.player_status.maxima.hp),"actual start button fully recovers")
	check(WorldCalendar.current_day(map.loadout.calendar)==day_before+1 and not Departure.needs_trial_rest(map.loadout),"one day and rest completion commit together")
	check(objective(map).targets[0].point_id==PUPPET and not bool(disk().quests[Departure.ID].trial_needs_rest),"saved objective returns to puppet")
	# Full resources still permit a real rest for the next failed assessment.
	Departure.record_timeout(map.loadout,Departure.data.battle.id)
	map.player_status.resources=map.player_status.maxima.duplicate()
	check(map._try_start_event(REST,"click",true),"full status can open rest")
	check(not rest.start_button.disabled,"full status does not block required rest")
	day_before=WorldCalendar.current_day(map.loadout.calendar)
	await click(rest.start_button)
	check(not Departure.needs_trial_rest(map.loadout) and WorldCalendar.current_day(map.loadout.calendar)==day_before+1,"full status rest completes task once")
	# Other rest sites retain their baked-in icons after blank-slot presentation.
	var river: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshihewan_rest_n05.json"))
	rest.present(river,false,map.loadout)
	check(not rest.empty_title_icon.visible and rest.inner_frame.visible and rest.illustration.texture!=null,"ordinary rest artwork resets correctly")
	rest.hide()
	# Complete the gated entry corridor so N05 sect shop service is unlocked.
	var shop_ready: Dictionary = map.loadout.snapshot()
	var dep_done: Array = shop_ready.quests[Departure.ID].done
	for step in ["trial_battle", "trial_passed", "registration", "residence"]:
		if step not in dep_done: dep_done.append(step)
	check(map.loadout.restore(shop_ready).is_empty(),"unlock sect shop after residence")
	place(map,SHOP_POINT)
	check(map._try_start_event(SHOP_POINT,"click",true),"sect shop opens common trading dialog")
	var dialog=map.shop_dialog
	var shop: MapShop=map.shops[SHOP_EVENT]
	check(dialog.visible and dialog.title_label.text=="宗门商铺" and dialog.illustration.texture!=null,"shop displays with approved portrait")
	check(dialog.conversation_tab.visible and dialog.conversation_view.library.definition.id=="base.npc.tangyinghe","approved Tang dialogue has independent NPC identity")
	dialog.set_selling(false)
	var town := MapShop.new()
	check(town.load_catalog("res://data/shops/qingshizhen_sect.json",map.loadout).is_empty(),"town reference catalog remains valid")
	check(town.definition.id!=shop.definition.id and town.products("material").is_empty() and shop.products("book").is_empty(),"town books and mountain materials have independent stock")
	check(town.ensure_stock(map.loadout,save_path).is_empty(),"independent town stock fixture")
	var town_stock: Dictionary=map.loadout.shop_stocks[town.definition.id].duplicate(true)
	dialog.set_category("material")
	check(dialog._visible_products.size()>0,"materials available for purchase")
	await click(dialog.slots[0])
	var item: String=dialog.selected_id
	var price: int=shop.buy_unit_price(item)
	var wallet: int=map.loadout.spirit_stones
	var quantity_before: int=shop.available_quantity(map.loadout,item)
	var forge := MapShop.new()
	check(forge.load_catalog("res://data/shops/qingshizhen_blacksmith.json",map.loadout).is_empty(),"town forge reference")
	check(price>0 and price==forge.buy_unit_price(item) and not dialog.buy_button.disabled,"shared jade price and valid order")
	await capture("shop-pending-portrait-1920")
	await click(dialog.buy_button)
	check(map.loadout.spirit_stones==wallet-price and shop.available_quantity(map.loadout,item)==quantity_before-1,"real shop purchase debits currency and stock")
	check(map.loadout.shop_stocks[town.definition.id]==town_stock,"purchase does not consume town inventory")
	var reloaded: MapLoadoutState=MapLoadoutStore.candidate(map.loadout).state
	var reload_error := MapLoadoutStore.load_into(reloaded,save_path)
	check(reload_error.is_empty() and shop.available_quantity(reloaded,item)==quantity_before-1
		and reloaded.shop_stocks==map.loadout.shop_stocks
		and reloaded.spirit_stones==wallet-price,"new shop stock and wallet persist: "+reload_error)
	# Monthly equipment (artifact) purchase also isolates Qinglanzong from Qingshizhen.
	var eq_fixture: Dictionary = map.loadout.snapshot()
	eq_fixture.growth = CultivationGrowth.initial(1)
	eq_fixture.spirit_stones = 10000
	eq_fixture.shop_stocks = {}
	check(map.loadout.restore(eq_fixture).is_empty(),"qi-refining sect equipment fixture")
	check(town.ensure_stock(map.loadout,save_path).is_empty() and shop.ensure_stock(map.loadout,save_path).is_empty(),"initialize both sect equipment shelves")
	var town_eq_stock: Dictionary = map.loadout.shop_stocks[town.definition.id].duplicate(true)
	dialog.set_selling(false)
	dialog.set_category("artifact")
	check(dialog._visible_products.size()>0,"sect artifacts available for purchase")
	var eq_item: String = dialog._visible_products[0].item_id
	var eq_wallet: int = map.loadout.spirit_stones
	check(shop.purchase(map.loadout,eq_item,1,save_path).is_empty(),"sect monthly artifact purchase commits")
	check(map.loadout.spirit_stones==eq_wallet-shop.buy_unit_price(eq_item) and shop.available_quantity(map.loadout,eq_item)==0,"artifact debited and sold out")
	check(map.loadout.shop_stocks[town.definition.id]==town_eq_stock,"artifact purchase leaves town sect shelf untouched")
	var eq_reloaded: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	var eq_reload_error := MapLoadoutStore.load_into(eq_reloaded,save_path)
	check(eq_reload_error.is_empty() and eq_reloaded.shop_stocks==map.loadout.shop_stocks and shop.available_quantity(eq_reloaded,eq_item)==0,"artifact ledger survives reload: "+eq_reload_error)
	await click(dialog.sell_button)
	check(dialog.selling,"existing sell page opens")
	await click(dialog.leave_button)
	check(not dialog.visible and not map.event_state.is_active() and not map.travel.paused,"leave returns to current map")
	# Missing paths remain rejected even though deliberate empty portraits are valid.
	var bad: Dictionary=map.event_registry.events[SHOP_EVENT].duplicate(true)
	bad.presentation.illustration="res://assets/nonexistent-portrait.webp"
	var registry := MapEventRegistry.new()
	check(not registry.configure([bad],[SHOP_POINT]).is_empty(),"missing shop art still rejected")
	bad=map.event_registry.events[REST_EVENT].duplicate(true)
	bad.presentation.hide_title_icon="yes"
	check(not registry.configure([bad],[REST]).is_empty(),"invalid hide-title option rejected")
	FileAccess.open(output+"/validation.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"rest_percent":100,"rest_days":1,"shop_products":shop.definition.products.size(),"pending_rest_images":0,"pending_shop_portrait":false},"\t"))
	map.deactivate_location()
	map.queue_free()
	current_scene = null
	await settle()
	print("QINGLAN SERVICES: ",checks," checks; ",failures," failures")
	quit(1 if failures else 0)
