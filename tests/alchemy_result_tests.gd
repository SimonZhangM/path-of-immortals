extends "res://tests/alchemy_page_tests.gd"

const RESULT_OUT := "res://artifacts/alchemy-result-20261201/"

func capture_result(label: String) -> void:
	await settle()
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(RESULT_OUT+label+".png")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(RESULT_OUT)
	MapLoadoutStore.GameSaveSession.index_path=RESULT_OUT+"session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	MapLoadoutStore.SaveSlots.auto_path=RESULT_OUT+"auto.json"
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
	check(map.startup_error.is_empty(),"actual town startup and result assets validated")
	if not map.startup_error.is_empty(): quit(1); return
	var event: Dictionary=map.event_registry.events[ALCHEMY]
	map.travel.current_node_id=event.point_id
	map.travel.mode="idle"
	check(map._try_start_event(event.point_id,"click",true),"actual alchemy opens")
	var dialog: MapShopDialog=map.shop_dialog
	var ui=dialog.alchemy_panel
	dialog.set_crafting()
	var before: Dictionary=map.loadout.snapshot()
	check(not ui.show_result(1).is_empty(),"result requires a recipe")
	check(ui.set_recipe(fixture(3)).is_empty(),"isolated layout fixture")
	ui.change_batches(1)
	ui.craft_requested.connect(func(_id,_batches): craft_count+=1)
	var headless := DisplayServer.get_name()=="headless"
	for dimensions in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=dimensions
		await settle()
		for quantity in [3,0]:
			check(ui.show_result(quantity).is_empty(),"show settlement")
			await settle()
			var suffix: String="ok" if quantity>0 else "no"
			check(dialog.backing.texture.atlas.resource_path.ends_with("liandan-"+suffix+".webp"),"correct result background")
			check(dialog.backing.texture.atlas.get_image().has_mipmaps(),"result mipmaps")
			check(ui.form_controls.all(func(c):return not c.visible),"preparation overlays hidden")
			check(ui.result_controls.all(func(c):return c.visible),"result overlays visible")
			check(ui.result_name.text=="止血丹" and ui.result_multiply.text=="×" and ui.result_quantity.text==str(quantity),"output name and actual quantity")
			check(ui.result_body.text==("炼制成功！\n共获得 止血丹 ×3。" if quantity>0 else "炼制失败！\n本次炼制未产出任何丹药。"),"exact requested two-line copy")
			check(ui.result_batches.text=="炼制次数：2" and ui.result_chance.text=="成丹率：80%","settlement metadata")
			check(dialog.inner_frame.visible and dialog.inner_frame.z_index>dialog.illustration.z_index,"portrait remains under inner frame")
			check(ui.result_pill.get_child_count()==1,"one output image only")
			check(ui.again_button.texture_normal.atlas.resource_path.ends_with("dakai1.webp") and ui.again_button.texture_hover.atlas.resource_path.ends_with("dakai2.webp"),"requested retry textures")
			for label in [ui.result_name,ui.result_body,ui.result_recipe,ui.result_batches]:
				check(label.get_minimum_size().x<=label.size.x,"result label fits: "+label.text)
			await capture_result(suffix+"-"+str(dimensions.y))
			if headless:
				var motion := InputEventMouseMotion.new()
				motion.position=ui.again_button.get_global_rect().get_center()
				Input.parse_input_event(motion)
				await settle()
				check(ui.again_button.is_hovered() and ui.again_label.get_theme_color("font_color")==Color.BLACK,"retry mouse hover black text")
				motion=InputEventMouseMotion.new()
				motion.position=Vector2(1,1)
				Input.parse_input_event(motion)
				await settle()
				check(ui.again_label.get_theme_color("font_color")==Color.WHITE,"retry mouse exit white text")
				await click(ui.again_button)
			else: ui.return_to_preparation()
			check(ui.result.is_empty() and ui.batches==2 and ui.recipe==fixture(3),"retry retains selected recipe and batches")
			check(dialog.backing.texture.atlas.resource_path.ends_with("liandanfang-liandan.webp") and ui.choose_button.visible and not ui.again_button.visible,"retry returns to preparation")
			check(craft_count==0 and map.loadout.snapshot()==before,"retry cannot repeat transaction or grant/spend items")
	ui.show_result(3,1)
	check(ui.result_batches.text=="炼制次数：2","requested batch count shown without denominator")
	var result_before: Dictionary=ui.result.duplicate(true)
	check(not ui.show_result(-1).is_empty() and not ui.show_result(1,0).is_empty() and not ui.show_result(1,3).is_empty() and ui.result==result_before,"invalid result rejected atomically")
	dialog.set_selling(false)
	check(dialog.backing.texture.atlas.resource_path.ends_with("liandanfang-jiaoyi.webp") and not ui.visible,"buy page unaffected")
	dialog.set_crafting()
	check(dialog.backing.texture.atlas.resource_path.ends_with("liandan-ok.webp"),"result survives tab switch")
	check(ui.set_recipe(fixture(2)).is_empty() and ui.result.is_empty() and ui.material_ids==[HERBS[0],"",HERBS[1]],"new recipe clears result and restores two slots")
	ui.show_result(0)
	dialog.present(event,map.shops[ALCHEMY],map.loadout,map.player_status)
	dialog.set_crafting()
	check(ui.result.is_empty() and ui.recipe.is_empty() and ui.start_button.disabled,"reopen clears stale settlement")
	check(map.loadout.snapshot()==before,"display never mutates authoritative state")
	MapLoadoutStore.SaveMetadata.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("ALCHEMY RESULT: %d checks; %d failures"%[checks,failures])
	quit(1 if failures else 0)
