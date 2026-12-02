extends "res://tests/alchemy_page_tests.gd"

const PICKER_OUT := "res://artifacts/alchemy-picker-20261201/"

func capture_picker(label: String) -> void:
	await settle()
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(PICKER_OUT+label+".png")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(PICKER_OUT)
	MapLoadoutStore.GameSaveSession.index_path=PICKER_OUT+"session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	MapLoadoutStore.SaveSlots.auto_path=PICKER_OUT+"auto.json"
	AudioServer.set_bus_mute(0,true)
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	root.get_node("GameSettings").set_application_focus(true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path=""
	map.defer_map_music=true
	map.defer_optional_views=true
	root.add_child(map)
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(),"actual town startup")
	if not map.startup_error.is_empty(): quit(1); return
	var seed: Dictionary=map.loadout.snapshot()
	for n in 12: seed.owned_units["test.picker.herb.%d"%n]=HERBS[0]
	check(map.loadout.restore(seed).is_empty(),"isolated bag fixture")
	var event: Dictionary=map.event_registry.events[ALCHEMY]
	map.travel.current_node_id=event.point_id
	map.travel.mode="idle"
	check(map._try_start_event(event.point_id,"click",true),"actual alchemy opens")
	var dialog: MapShopDialog=map.shop_dialog
	dialog.set_crafting()
	var picker=dialog.alchemy_picker
	var ui=dialog.alchemy_panel
	var before: Dictionary=map.loadout.snapshot()
	var headless:=DisplayServer.get_name()=="headless"
	if headless: await click(ui.choose_button)
	else: ui.choose_button.pressed.emit()
	check(picker.visible and picker.recipes.is_empty() and picker.confirm_button.disabled,"real selector opens empty, invents no owned recipes")
	check(picker.backing.texture.get_image().has_mipmaps(),"picker art mipmapped")
	await capture_picker("empty-1080")
	if headless: await click(picker.cancel_button)
	else: picker.hide()
	check(not picker.visible and dialog.visible and ui.recipe.is_empty(),"cancel closes only nested selector")
	# Layout-only fixture; never add these recipe definitions to runtime data.
	var samples: Array=[]
	var outputs: Array=[PILL,"base.map_item.t01_0101","base.map_item.t01_0103","base.map_item.t01_0102","base.map_item.t01_0104","base.map_item.detox_powder","base.map_item.sinew_pill"]
	for i in 7:
		var recipe:=fixture(2 if i==1 else 3)
		recipe.id="test.picker.%d"%i
		recipe.output_item_id=outputs[i]
		recipe.name=map.loadout.records[outputs[i]].name+"方"
		recipe.description="以药材炼成%s，药性与功效见下方详情。"%map.loadout.records[outputs[i]].name
		recipe.category=picker.CATEGORIES[1+i%(picker.CATEGORIES.size()-1)]
		recipe.success_percent=[80,25,70,90,30,60,75][i]
		recipe.yield_min=2
		recipe.yield_max=4
		samples.append(recipe)
	check(picker.set_recipes(samples).is_empty(),"accept supplied owned list")
	var invalid:=samples.duplicate(true)
	invalid[1].id=invalid[0].id
	check(not picker.set_recipes(invalid).is_empty() and picker.recipes==samples,"duplicate recipe list rejected atomically")
	invalid=samples.duplicate(true)
	invalid[0].yield_max=1
	check(not picker.set_recipes(invalid).is_empty(),"invalid yield range rejected")
	for dimensions in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=dimensions
		picker.present()
		await settle()
		check(picker.cards.size()==6 and picker.contents.size()==6,"fixed six reusable cards")
		for index in 6:
			check(picker.cards[index].get_rect()==picker.CARD_RECTS[index],"card matches saved source rectangle")
		check(picker.bag_count(HERBS[0])==12 and picker.bag_count(HERBS[1])==0,"material owns count bag only")
		check(picker.selected_id==samples[0].id and not picker.confirm_button.disabled,"first visible recipe selected")
		await capture_picker("six-cards-"+str(dimensions.y))
		if headless: await click(picker.cards[1])
		else: picker._select_slot(1)
		check(picker.selected_id==samples[1].id,"card selection")
		await capture_picker("two-materials-"+str(dimensions.y))
		if headless: await click(picker.confirm_button)
		else: picker._confirm()
		check(not picker.visible and ui.recipe==samples[1] and ui.material_ids[1].is_empty(),"confirm fills preparation and two-material layout")
		picker.present(ui.recipe.id)
		check(picker.selected_id==samples[1].id,"reopen retains confirmed selection")
		if headless: await click(picker.next_button)
		else: picker.page=1; picker._refresh()
		check(picker.page==1 and picker.cards[1].disabled,"seventh recipe on next page, empty slots disabled")
		if headless: await click(picker.cards[0])
		else: picker._select_slot(0)
		check(picker.selected_id==samples[6].id,"page selection maps actual recipe")
		var last_category: String=picker.CATEGORIES.back()
		if headless: await click(picker.filters.back())
		else: picker.set_category(last_category)
		var expected: Array=samples.filter(func(r):return r.category==last_category)
		check(picker.filtered.size()==expected.size() and picker.selected_id==expected[0].id,"category filter and detail selection stay coherent")
		picker.quality_filter.select(5)
		picker.quality_filter.item_selected.emit(5)
		check(picker.filtered.is_empty() and picker.selected_id.is_empty() and picker.confirm_button.disabled,"empty quality filter clears selection/details")
		await capture_picker("filtered-empty-"+str(dimensions.y))
		picker.present(samples[0].id)
		if headless:
			var inside := InputEventMouseButton.new()
			inside.button_index=MOUSE_BUTTON_RIGHT
			inside.pressed=true
			inside.position=picker.canvas.get_global_rect().get_center()
			root.push_input(inside,true)
			await settle()
			check(picker.visible and dialog.visible,"right click inside keeps both dialogs")
			var escape:=InputEventKey.new()
			escape.keycode=KEY_ESCAPE
			escape.pressed=true
			root.push_input(escape,true)
			await settle()
			check(not picker.visible and dialog.visible,"escape closes selector only")
			picker.present()
			inside.position=Vector2(1,1)
			root.push_input(inside,true)
			await settle()
			check(not picker.visible and dialog.visible,"outside right click closes selector only")
		else: picker.hide()
		check(ui.recipe==samples[1],"cancel/filter/browse leave prepared recipe unchanged")
	check(map.loadout.snapshot()==before,"selector never changes items/currency/time/ownership")
	picker.present()
	dialog.hide()
	check(not picker.visible,"parent close hides selector")
	MapLoadoutStore.SaveMetadata.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("ALCHEMY PICKER: %d checks; %d failures"%[checks,failures])
	quit(1 if failures else 0)
