extends "res://tests/fixtures/shop_test_base.gd"

const Harvest = preload("res://scripts/map/map_encounter_harvest.gd")
var output := "res://artifacts/herb-expansion-%d/" % Time.get_ticks_usec()

func run() -> void:
	var specs := preload("res://tests/fixtures/test_inputs.gd").manifest("res://docs/sources/herb-expansion-20261128.json", "items")
	if specs.is_empty():
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Cannot create " + output)
		quit(1)
		return
	create_timer(55).timeout.connect(func():quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var map=load("res://scenes/maps/diecuifeng.tscn").instantiate()
	map.inventory_save_path=""
	map.defer_map_music=true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"map startup "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1);return
	var state: MapLoadoutState=map.loadout
	state.spirit_stones=10000
	var shop:=MapShop.new()
	check(shop.load_catalog("res://data/shops/qingshizhen_herbalist.json",state).is_empty(),"herbalist registration")
	check(shop.products("herb",state).size()==14,"14 herbs offered")
	for spec: Dictionary in specs.items:
		var item: ItemData=state.registry.get_item(spec.id)
		check(item!=null and item.category=="plant" and item.quality==spec.quality,"registered "+spec.name)
		check(count(state,spec.id)==0,"no initial gift "+spec.name)
		check(not state.inventory.equipment_allowed(item),"material cannot equip "+spec.name)
		check(shop.pricing.sell_unit_price(spec.id)==floori(spec.base_price*.5),"sell price "+spec.name)
		if spec.code=="jinsuiguo":
			check(shop.product(spec.id).is_empty(),"exclusive fruit")
			continue
		check(shop.buy_unit_price(spec.id)==ceili(spec.base_price*1.5),"halved buy price "+spec.name)
		check(shop.monthly_material(spec.id) and shop.available_quantity(state,spec.id)==50,"existing monthly50 stock "+spec.name)
		var money:=state.spirit_stones
		var issue := shop.purchase(state,spec.id,2,output+"trade.json")
		check(issue.is_empty(),"buy two "+spec.name+": "+issue)
		check(count(state,spec.id)==2 and state.spirit_stones==money-ceili(spec.base_price*1.5)*2,"exact units and cost "+spec.name)
		check(shop.available_quantity(state,spec.id)==48,"monthly stock deducted "+spec.name)
	var event: Dictionary=map.event_registry.events["base.map_event.diecuifeng.encounter_n30"]
	check(Harvest.reward(state,event).is_empty(),"live guardian blocks fruit")
	var day:=WorldCalendar.current_day(state.calendar)
	state.encounter_cooldowns[event.id]=day+20
	map._sync_calendar(false)
	check(not map.event_state.completed.has(event.id),"fruit accessible during guardian cooldown")
	var offer:=Harvest.reward(state,event)
	check(offer.quantity==1 and offer.item_id=="base.material.jinsuiguo","fixed one fruit")
	check(map.event_state.try_start(event.point_id,event.point_id,true,"click"),"tree click starts")
	check(map.event_state.phase=="reward" and map.event_state.active_event().reward==offer,"tree opens reward directly")
	map._ensure_event_views()
	map._present_event_progress()
	await settle()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"fruit-reward.png")
	var before:=state.snapshot()
	check(not Harvest.claim(state,event,offer,output+"missing/save.json").is_empty(),"failed save reports failure")
	check(state.snapshot()==before,"failed save preserves inventory and receipt")
	map.inventory_save_path=output+"harvest.json"
	map._accept_reward()
	check(count(state,offer.item_id)==1 and state.has_reward(offer.id),"actual UI claim deposits one fruit")
	check(not map.event_state.is_active(),"reward closes")
	check(WorldCalendar.current_day(state.calendar)==day,"zero days")
	check(Harvest.reward(state,event).is_empty(),"no second fruit")
	check(not Harvest.claim(state,event,offer,output+"harvest.json").is_empty(),"repeat rejected")
	var reloaded: MapLoadoutState=MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(reloaded,output+"harvest.json").is_empty(),"reload")
	check(Harvest.reward(reloaded,event).is_empty() and count(reloaded,offer.item_id)==1,"reload cannot duplicate")
	check(reloaded.advance_days(20,"test.next_cycle").is_empty(),"advance20")
	check(Harvest.reward(reloaded,event).is_empty(),"respawn requires another victory")
	reloaded.encounter_cooldowns[event.id]=WorldCalendar.current_day(reloaded.calendar)+20
	var next:=Harvest.reward(reloaded,event)
	check(next.id!=offer.id and next.quantity==1,"next victory one new fruit")
	var bad:=event.duplicate(true)
	bad.post_victory_harvest.quantity=0
	check(not Harvest.validation_error(bad).is_empty(),"invalid harvest quantity rejected")
	check(state.records["base.material.yanbilingyuan_shanlingguo"].quality=="凡品","old fruit unchanged")
	print("HERB EXPANSION: %d checks, %d failures"%[checks,failures])
	map.queue_free()
	await process_frame
	quit(1 if failures else 0)
