extends "res://tests/map_shop_tests.gd"

const OUT := "res://artifacts/alchemy-furnace-20261202/"
const ALCHEMY := "base.map_event.qingshizhen.alchemy"
const HERBS := ["base.material.zhixuecao","base.material.qingtenggen","base.material.kuaiye"]
const PILL := "base.map_item.hemostatic_pill"
var choose_count := 0
var craft_count := 0

# Geometry fixtures only. These are not published recipes or gameplay values.
func fixture(ingredients: int) -> Dictionary:
	var rows: Array = []
	for i in ingredients: rows.append({"item_id":HERBS[i],"quantity":[3,2,4][i]})
	return {"id":"test.alchemy.layout","name":"止血丹丹方（下品）","output_item_id":PILL,"materials":rows,"stone_cost":14,"success_percent":80,"days":2}

func capture_ui(label: String) -> void:
	await settle()
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+label+".png")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path=OUT+"session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	MapLoadoutStore.SaveSlots.auto_path=OUT+"auto.json"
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
	seed.spirit_stones=1000
	for i in 3:
		for n in [30-count(map.loadout,HERBS[0]),2,15][i]: seed.owned_units["test.alchemy.%d.%d"%[i,n]]=HERBS[i]
	for n in 30-count(map.loadout,"base.material.baisuihua"):
		seed.owned_units["test.alchemy.flower.%d"%n]="base.material.baisuihua"
	check(map.loadout.restore(seed).is_empty(),"isolated material fixture")
	var event: Dictionary=map.event_registry.events[ALCHEMY]
	map.travel.current_node_id=event.point_id
	map.travel.mode="idle"
	check(map._try_start_event(event.point_id,"click",true),"actual alchemy event opens")
	var dialog: MapShopDialog=map.shop_dialog
	var ui=dialog.alchemy_panel
	var headless := DisplayServer.get_name()=="headless"
	if headless: await click(dialog.conversation_view.canvas.get_node("ShopCraftTab"))
	else: dialog.set_crafting()
	await settle()
	check(dialog.crafting and ui.visible and not dialog.crafting_panel.visible,"dedicated alchemy replaces enhancement page")
	check(dialog.backing.texture.atlas.resource_path.ends_with("tanchuang-tongyong-liandanfang-liandan.webp"),"new crafting background")
	check(dialog.backing.texture.atlas.get_image().has_mipmaps(),"new texture mipmaps")
	check(dialog.inner_frame.visible and dialog.inner_frame.z_index>dialog.illustration.z_index,"second frame covers portrait")
	check(dialog.trade_controls.all(func(c):return not c.visible),"old checkout/details hidden")
	check(ui.recipe_label.text.is_empty() and ui.start_button.disabled and ui.batch_duration.text=="—" and ui.furnace.texture==ui.THREE_MATERIAL_FURNACE,"empty recipe shows the original empty furnace layout")
	check(ui.material_counts.all(func(c):return not c.visible),"empty ingredient circles carry no stale labels")
	await capture_ui("empty-1080")
	var before: Dictionary=map.loadout.snapshot()
	dialog.alchemy_recipe_selection_requested.connect(func(): choose_count+=1)
	ui.craft_requested.connect(func(id,batches):
		check(id=="test.alchemy.layout" and batches==1,"future transaction receives recipe and batch count")
		craft_count+=1)
	if headless:
		await click(ui.choose_button)
		check(choose_count==1,"choose recipe mouse click emits integration signal")
		await click(dialog.alchemy_picker.cancel_button)
	for dimensions in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=dimensions
		await settle()
		for ingredients in [2,3]:
			check(ui.set_recipe(fixture(ingredients)).is_empty(),"accept %d-material recipe"%ingredients)
			await settle()
			check(ui.recipe_label.text=="止血丹丹方（下品）","recipe title only, no small subtitle")
			check(ui.material_ids==[HERBS[0],"",HERBS[1]] if ingredients==2 else ui.material_ids==HERBS,"two left/right; three left/middle/right")
			check(ui.material_counts[1].visible==(ingredients==3),"middle count hidden for two ingredients")
			check(ui.pill_holder.size.is_equal_approx(Vector2.ONE*70.4),"pill thumbnail 10 percent larger")
			check(ui.pill_tags.get_child_count()==2,"only quality/category chips")
			check(ui.unit_cost.text=="14" and ui.total_cost.text=="14" and ui.batch_duration.text=="1炉 · 共2日","single cost and authored duration")
			check(ui.furnace.texture==(ui.TWO_MATERIAL_FURNACE if ingredients==2 else ui.THREE_MATERIAL_FURNACE),"furnace matches recipe slots")
			check(ui.furnace.position==Vector2(606,362)-ui.FRAME.position and ui.furnace.size==ui.furnace.texture.get_size(),"furnace registered at the original position and native size")
			var item=map.loadout.registry.item_for_entry(map.loadout.records[PILL])
			check(ui.effects.text==ItemTooltip._colored(ItemTooltip.effect_text(item),ItemTooltip.highlighted_keywords(),17),"same functional description as purchase view")
			for slot in 3:
				if ui.material_ids[slot].is_empty():
					check(ui.material_holders[slot].get_child_count()==0 and ui.material_names[slot].text.is_empty(),"unused circle cleared")
					continue
				check(ui.material_holders[slot].get_child_count()==1,"exactly one material image")
				check(ui.material_holders[slot].get_rect().get_center().is_equal_approx(ui.CENTERS[slot]-ui.FRAME.position),"material centered on artwork circle")
				check(ui.material_counts[slot].get_child(0).get_theme_color("font_color")==Color.WHITE and ui.material_counts[slot].get_child(1).text=="／","required count precedes slash")
				check(ui.material_counts[slot].get_child(0).get_theme_font_size("font_size")==20 and ui.material_counts[slot].size.is_equal_approx(ui.material_counts[slot].get_combined_minimum_size()),"count mask uses the width of the smaller text")
				check(ui.material_counts[slot].get_child(2).get_theme_color("font_color")==ui.ENOUGH,"sufficient held count green")
			await capture_ui("%d-materials-%d"%[ingredients,dimensions.y])
			if headless: await click(ui.plus_button)
			else: ui.change_batches(1)
			check(ui.batches==2 and ui.total_cost.text=="28" and ui.unit_cost.text=="14" and ui.batch_duration.text=="2炉 · 共4日","batch count scales total cost and days")
			var slot := 2 if ingredients==2 else 1
			check(ui.material_counts[slot].get_child(0).text=="需求4" and ui.material_counts[slot].get_child(2).text=="2","batch requirement first, bag amount last")
			check(ui.material_counts[slot].get_child(2).get_theme_color("font_color")==ui.SHORT,"insufficient held count red")
			check(ui.start_button.disabled,"unconnected execution remains disabled")
			await capture_ui("%d-materials-batch2-%d"%[ingredients,dimensions.y])
			if headless: await click(ui.minus_button)
			else: ui.change_batches(-1)
			check(ui.batches==1 and ui.minus_button.disabled,"batch minimum and minus mouse hit")
			ui.change_batches(-1)
			check(ui.batches==1,"cannot choose zero batches")
			ui.change_batches(2000)
			check(ui.batches==MapShop.MAX_QUANTITY and ui.plus_button.disabled,"bounded batch input")
			check(ui.batch_duration.text=="999炉 · 共1998日" and ui.batch_duration.get_minimum_size().x<=142,"maximum batch duration fits the right compartment")
			ui.change_batches(-2000)
		check(map.loadout.snapshot()==before,"UI preview never spends materials/currency or advances time")
	check(ui.set_recipe(fixture(2)).is_empty(),"reset recipe")
	var malformed:=fixture(2)
	malformed.materials[1].item_id=HERBS[0]
	check(not ui.set_recipe(malformed).is_empty() and ui.recipe==fixture(2),"invalid repeated material rejected without changing view")
	var missing:=fixture(2)
	missing.erase("stone_cost")
	missing.erase("success_percent")
	missing.erase("days")
	check(ui.set_recipe(missing).is_empty() and ui.unit_cost.text=="—" and ui.batch_duration.text=="—" and ui.start_button.disabled,"unconfirmed values stay unset")
	if headless:
		ui.set_recipe(fixture(2))
		ui.execution_available=true
		ui.refresh()
		check(not ui.start_button.disabled,"future connected transaction can enable action")
		await click(ui.start_button)
		check(craft_count==1,"craft click emits once")
		ui.busy=true
		ui.refresh()
		ui.change_batches(1)
		check(ui.batches==1 and ui.choose_button.disabled and ui.start_button.disabled,"busy state blocks recipe and batch changes")
		ui.busy=false
		ui.execution_available=false
		ui.refresh()
		await click(dialog.buy_tab)
	else: dialog.set_selling(false)
	check(not ui.visible and not dialog.crafting_panel.visible and dialog.detail_scroll.visible,"buy restores trade only")
	check(dialog.backing.texture.atlas.resource_path.ends_with("liandanfang-jiaoyi.webp"),"buy background unchanged")
	if headless: await click(dialog.craft_tab)
	else: dialog.set_crafting()
	check(ui.visible and not dialog.detail_scroll.visible,"return to alchemy clears trade overlay")
	check(map.loadout.snapshot()==before,"all UI inputs leave authoritative state unchanged")
	check(ui.set_recipe(preload("res://scripts/map/map_alchemy.gd").recipe("base.pill_recipe.hemostatic_pill")).is_empty(),"authored hemostatic recipe")
	ui.change_batches(2)
	check(ui.material_counts[0].get_child(0).text=="需求6" and ui.material_counts[0].get_child(2).text=="30","hemostatic herb requirement and current stock")
	check(ui.material_counts[2].get_child(0).text=="需求3" and ui.material_counts[2].get_child(2).text=="30" and ui.batch_duration.text=="3炉 · 共3日","second herb and total furnace days")
	root.size=Vector2i(1920,1080)
	await capture_ui("hemostatic-three-batches")
	# Shared host still presents enhancement to blacksmith/sect shops.
	for id in ["base.map_event.qingshizhen.blacksmith","base.map_event.qingshizhen.sect"]:
		dialog.present(map.event_registry.events[id],map.shops[id],map.loadout,map.player_status)
		dialog.set_crafting()
		check(dialog.crafting_panel.visible and not ui.visible,"enhancement retained for "+id)
	MapLoadoutStore.SaveMetadata.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("ALCHEMY PAGE: %d checks; %d failures"%[checks,failures])
	quit(1 if failures else 0)
