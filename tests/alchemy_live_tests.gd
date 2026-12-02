extends "res://tests/map_shop_tests.gd"

const Alchemy = preload("res://scripts/map/map_alchemy.gd")
const OUT := "res://artifacts/alchemy-integration-20261201/"

func screenshot(name: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png")

func grant(state: MapLoadoutState, id: String, amount: int) -> void:
	var error := state.add_reward({"id":"base.map_reward.alchemy_live."+id,"item_id":id,"quantity":amount})
	check(error.is_empty(),"grant "+id+": "+error)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	var map: Node = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path=""
	map.defer_map_music=true
	root.add_child(map)
	await settle()
	check(map.startup_error.is_empty(),"actual town startup: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	var state: MapLoadoutState = map.loadout
	var empty := state.snapshot()
	empty.owned_units={}; empty.placements=[]; empty.unit_enhancements={}
	check(state.restore(empty).is_empty(),"isolated empty bag")
	state.spirit_stones=10000
	for row: Dictionary in Alchemy.recipes(): grant(state,row.id,1)
	var recipe: Dictionary = Alchemy.recipes()[0]
	for part: Dictionary in recipe.materials: grant(state,part.item_id,50)
	var event_id := "base.map_event.qingshizhen.alchemy"
	check(map.event_registry.events.has(event_id),"alchemy event exists")
	var event: Dictionary = map.event_registry.events[event_id]
	map.event_state.phase="shop"; map.event_state.active_id=event_id
	map.shop_dialog.present(event,map.shops[event_id],state)
	await settle()
	var dialog: MapShopDialog = map.shop_dialog
	check(dialog.alchemy_panel.execution_available,"production enabled in real shop")
	await click(dialog.buy_tab)
	check(dialog.pill_function_filter.visible,"shop function filter visible")
	dialog.set_category("pill_recipe")
	check(dialog._products().size()==22,"all recipes sold in town")
	await screenshot("recipe-shop")
	dialog.pill_function_filter.select(3)
	dialog.pill_function_filter.item_selected.emit(3)
	check(dialog._products().size()==2,"shop cleanse recipe filter")
	dialog.pill_function_filter.select(0)
	dialog.pill_function_filter.item_selected.emit(0)
	await click(dialog.craft_tab)
	await click(dialog.alchemy_panel.choose_button)
	check(dialog.alchemy_picker.visible and dialog.alchemy_picker.recipes.size()==22,"owned recipe picker through button")
	check(dialog.alchemy_picker.filter_categories==["全部","回复调养","增益辅助","净化解厄"],"shared approved classification order")
	await screenshot("recipe-picker")
	dialog.alchemy_picker.set_category("净化解厄")
	check(dialog.alchemy_picker.filtered.size()==2,"both cleanse recipes filter")
	dialog.alchemy_picker.set_category("全部")
	dialog.alchemy_picker.selected_id=recipe.id
	dialog.alchemy_picker._refresh()
	await click(dialog.alchemy_picker.confirm_button)
	check(not dialog.alchemy_picker.visible and dialog.alchemy_panel.recipe.id==recipe.id,"selection returns formal recipe")
	check(dialog.alchemy_panel.can_craft(),"valid materials permit execution")
	await screenshot("preparation")
	var before := WorldCalendar.current_day(state.calendar)
	await click(dialog.alchemy_panel.start_button)
	check(not dialog.alchemy_panel.result.is_empty(),"map callback publishes authoritative result")
	check(WorldCalendar.current_day(state.calendar)==before+1,"map transaction advances date")
	await screenshot("production-result")
	await click(dialog.alchemy_panel.again_button)
	check(dialog.alchemy_panel.recipe.id==recipe.id and dialog.alchemy_panel.result.is_empty(),"again preserves reusable recipe")
	map.deactivate_location(); map.queue_free(); await settle()
	for spec in [["qinglanshandao","n36","jinwenjue"],["diecuifeng","n35","houtuling"]]:
		MapEventState.session_completed.clear()
		map=load("res://scenes/maps/"+spec[0]+".tscn").instantiate()
		map.inventory_save_path="";map.defer_map_music=true
		root.add_child(map);await settle()
		check(map.startup_error.is_empty(),"herb map starts "+spec[0]+": "+map.startup_error)
		var point: String = "base.map.quyu."+spec[0]+".point."+spec[1]
		var harvest: Dictionary = map.event_registry.events[map.event_registry.by_point[point]]
		check(harvest.item_id=="base.material."+spec[2],"new herb point "+spec[2])
		var origin: String = map.travel.adjacency[point][0].to
		map._visit_exploration(origin);map._visit_exploration(point)
		check(not map.travel.shortest_path(origin,point).is_empty() and not map.travel.shortest_path(point,origin).is_empty(),"two-way connected herb branch")
		for route: MapRoute in map.content.get_node("Routes").get_children():
			check(route.get_node(route.start_point).position.distance_to(route.curve.get_point_position(0))<0.01 and route.get_node(route.end_point).position.distance_to(route.curve.get_point_position(route.curve.point_count-1))<0.01,"route endpoints "+route.route_id)
		await screenshot(spec[2]+"-map")
		map.deactivate_location();map.queue_free();await settle()
	print("ALCHEMY LIVE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
