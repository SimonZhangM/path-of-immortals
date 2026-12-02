extends "res://tests/map_shop_tests.gd"
const Model = preload("res://scripts/map/map_enhancement_model.gd")
const DAGGER := "base.map_item.t01_0005"
const ORE := "base.material.jingtiekuang"

func capture(name: String) -> void:
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/enhancement-execution/"+name+".png")

func choose(panel: Control, uid: String) -> void:
	var candidate: Button
	for button: Button in panel.picker.buttons:
		if button.get_meta("unit_id") == uid: candidate = button; break
	check(candidate != null, "picker contains " + uid)
	if candidate == null: return
	panel.picker.grid.get_parent().ensure_control_visible(candidate)
	await settle()
	await click(candidate)
	await click(panel.picker.confirm_button)

func click_slot_interior(panel: Control, slot: int) -> void:
	var bounds: Rect2 = panel.slot_buttons[slot].get_global_rect()
	for point in [bounds.position + Vector2(6, 6), bounds.end - Vector2(6, 6)]:
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			root.push_input(event, true)
		await settle()
		check(panel.picker.visible and panel.picker_slot == slot, "slot interior corner opens picker %d" % slot)
		await click(panel.picker.cancel_button)
		check(not panel.picker.visible, "artwork cancel button dismisses picker")

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var map=load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path=""
	map.defer_map_music=true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"map startup " + map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	var state: MapLoadoutState=map.loadout
	var seed:=state.snapshot()
	seed.placements=[]
	seed.spirit_stones=165
	for i in 4: seed.owned_units["ui.enhance.%d" % i]=DAGGER
	seed.unit_enhancements["ui.enhance.3"]=1
	for i in 20: seed.owned_units["ui.ore.%d" % i]=ORE
	check(state.restore(seed).is_empty(),"isolated flow fixture")
	map.travel.current_node_id="base.map.quyu.qingshizhen.point.n23"
	map.travel.mode="idle"
	check(map._try_start_event(map.travel.current_node_id,"click",true),"open blacksmith")
	var dialog: MapShopDialog=map.shop_dialog
	await click(dialog.conversation_view.canvas.get_node("ShopCraftTab"))
	var panel: Control=dialog.crafting_panel
	check(panel.plus_buttons.all(func(button): return button.visible) and panel.refresh_buttons.all(func(button): return not button.visible), "empty slots show three plus buttons and no refresh buttons")
	for slot in 3:
		var frame: Rect2 = panel.SELECTION_SLOT_RECTS[slot]
		var expected: Vector2 = (frame.get_center() - panel.FRAME.position) / panel.FRAME.size * panel.size
		check(panel.plus_buttons[slot].get_rect().get_center().distance_to(expected) < 0.1, "plus centered in source slot %d" % slot)
		check(panel.plus_buttons[slot].size.is_equal_approx(Vector2.ONE * (56.0 if slot == 0 else 22.4)), "requested main and auxiliary plus sizes %d" % slot)
	await capture("empty-slots-1920")
	if OS.get_environment("ENHANCEMENT_SLOT_VISUAL_ONLY") == "1":
		panel.open_picker(0)
		var picker_style: StyleBox = panel.picker.get_node("PickerPanel").get_theme_stylebox("panel")
		check(picker_style is StyleBoxTexture and picker_style.texture.resource_path == "res://assets/UI-battle-item-info.webp", "picker uses original item-info artwork")
		check(panel.picker.tabs.get_children().all(func(button): return button.get_theme_stylebox("normal") is StyleBoxTexture and button.get_theme_stylebox("normal").texture.resource_path == "res://assets/UI-start-button1.webp" and button.alignment == HORIZONTAL_ALIGNMENT_CENTER), "four category labels centered on button artwork")
		check(panel.picker.buttons.all(func(button): return button.get_parent().get_theme_stylebox("panel") is StyleBoxEmpty and button.get_theme_stylebox("pressed") is StyleBoxEmpty), "candidate card backgrounds and selection borders removed")
		for button: Button in panel.picker.tabs.get_children():
			check(button.get_theme_stylebox("hover").texture.resource_path == "res://assets/UI-start-button2.webp" and button.get_theme_stylebox("pressed").texture.resource_path == "res://assets/UI-start-button2.webp" and button.get_theme_color("font_hover_color") == Color.BLACK and button.get_theme_color("font_pressed_color") == Color.BLACK, "category hover and selected artwork with black text")
		await settle()
		var popup: Control = panel.picker.get_node("PickerPanel")
		var inverse := popup.get_global_transform().affine_inverse()
		check(is_equal_approx((inverse * panel.picker.title_label.global_position).y, 57.0), "heading moves thirteen pixels down in total")
		check((inverse * panel.picker.cancel_button.global_position).is_equal_approx(Vector2(530, 488)) and (inverse * panel.picker.confirm_button.global_position).is_equal_approx(Vector2(656, 488)), "footer buttons keep previous positions")
		check(panel.picker.confirm_button.get_theme_stylebox("normal").texture.resource_path == "res://assets/button-queren.webp" and panel.picker.cancel_button.get_theme_stylebox("normal").texture.resource_path == "res://assets/button-quxiao.webp", "footer uses board confirmation artwork")
		await capture("picker-main-1920")
		panel.close_picker()
		panel.main_record = Model.bag_units(state).filter(func(row): return row.unit_id == "ui.enhance.0")[0]
		panel.refresh()
		await capture("main-only-slot-1920")
		panel.open_picker(1)
		await capture("picker-auxiliary-1920")
		panel.close_picker()
		panel.auto_select()
		await capture("filled-slots-1920")
		root.size = Vector2i(2560, 1440)
		panel.configure(state)
		await capture("empty-slots-2560")
		for slot in 3:
			var frame: Rect2 = panel.SELECTION_SLOT_RECTS[slot]
			var expected: Vector2 = (frame.get_center() - panel.FRAME.position) / panel.FRAME.size * panel.size
			check(panel.plus_buttons[slot].get_rect().get_center().distance_to(expected) < 0.1, "plus stays centered at 2K %d" % slot)
		map.queue_free()
		await settle()
		print("ENHANCEMENT SLOT VISUAL: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	await click_slot_interior(panel, 0)
	await click(panel.plus_buttons[0])
	check(panel.picker.visible and panel.picker_slot == 0, "main plus opens item picker")
	panel.close_picker()
	check(panel.main_record.is_empty() and panel.plus_buttons[0].visible and not panel.refresh_buttons[0].visible, "cancel keeps empty slot plus")
	await click(panel.plus_buttons[0])
	await choose(panel,"ui.enhance.0")
	check(panel.main_record.get("unit_id")=="ui.enhance.0","main selection confirmed")
	check(not panel.plus_buttons[0].visible and panel.refresh_buttons[0].visible, "confirmed main replaces plus with refresh")
	check(panel.plus_buttons[1].visible and panel.plus_buttons[2].visible and not panel.refresh_buttons[1].visible and not panel.refresh_buttons[2].visible, "unselected auxiliaries keep plus buttons")
	if OS.get_environment("ENHANCEMENT_SLOT_INPUT_ONLY") == "1":
		await slot_inputs(panel)
		map.queue_free()
		await settle()
		print("ENHANCEMENT SLOT INPUT: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	await click(panel.material_button)
	check(panel.picker.visible,"material area opens picker")
	await choose(panel,ORE)
	check(panel.selected_material==ORE and panel.material_name.text=="精铁矿","selected alternative displayed")
	check(panel.material_quantity.text=="需求3 / 20","per-material requirement displayed")
	await click(panel.automatic_button)
	check(not panel.start_button.disabled,"lower quality execution enabled")
	await capture("first-preview-1920")
	await click(panel.start_button)
	check(state.unit_enhancements.get("ui.enhance.0")==1 and state.spirit_stones==163,"real button commits first upgrade")
	check(count(state,ORE)==17,"selected material exact consumption")
	if panel.animating: await panel.effect.finished
	await settle()
	check(panel.main_record.is_empty() and panel.result_record.get("enhancement_level")==1 and not panel.slot_badges[0].visible,"success clears main and retains achieved result")
	await click(panel.plus_buttons[0])
	await choose(panel,"ui.enhance.0")
	panel.selected_material = ORE
	await click(panel.automatic_button)
	await capture("second-preview-1920")
	await click(panel.start_button)
	check(state.unit_enhancements.get("ui.enhance.0")==2 and state.spirit_stones==159,"real button commits second upgrade")
	if panel.animating: await panel.effect.finished
	await settle()
	check(panel.start_button.disabled and panel.main_record.is_empty() and panel.result_record.get("enhancement_level")==2,"completed inputs cleared and execution disabled")
	check(panel.slot_badges[3].visible and not panel.refresh_buttons[1].visible,"completed result retains star and disables auxiliary slots")
	await capture("completed-1920")
	dialog.set_selling(true)
	dialog.set_category("weapon")
	var rows: Array=dialog._products()
	var index:=rows.find_custom(func(row):return row.get("enhancement_level",0)==2)
	check(index>=0,"enhanced copy on sale shelf")
	if index>=0:
		dialog.page=index/8
		dialog._refresh_page()
		await click(dialog.slots[index%8])
		check(dialog.selected_storage_id=="ui.enhance.0","sale selection uses stage stack identity")
		await capture("sale-stage-1920")
	dialog.set_crafting()
	panel.open_picker(0)
	var mortal:=Model.bag_units(state).filter(func(row):return row.id=="base.map_item.t01_0054")
	if not mortal.is_empty():
		panel._confirm_selection(mortal[0])
		check(panel.material_name.text!="材料待确认" and EquipmentEnhancement.available(mortal[0].id,1),"mortal materials and enhancement values ready")
		check(panel.start_label.text=="开始强化","mortal enhancement now available; inputs still required")
		await capture("mortal-materials-1920")
	map.queue_free()
	await settle()
	print("ENHANCEMENT FLOW: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func slot_inputs(panel: Control) -> void:
	await click(panel.refresh_buttons[0])
	await click(panel.picker.tabs.get_child(1))
	check(panel.picker.category == "weapon" and not panel.picker.buttons.is_empty(), "artwork category button filters weapons")
	check(panel.picker.tabs.get_child(1).button_pressed and not panel.picker.tabs.get_child(0).button_pressed, "selected category persists with exclusive pressed state")
	await click(panel.picker.tabs.get_child(0))
	check(panel.picker.category == "all", "artwork all-category button restores candidates")
	panel.close_picker()
	for slot in [1, 2]:
		await click_slot_interior(panel, slot)
		await click(panel.plus_buttons[slot])
		check(panel.picker.visible and panel.picker_slot == slot, "auxiliary plus opens matching picker %d" % slot)
		await choose(panel, "ui.enhance.%d" % slot)
		check(not panel.plus_buttons[slot].visible and panel.refresh_buttons[slot].visible, "confirmed auxiliary replaces plus with refresh %d" % slot)
	await capture("filled-slots-1920")
	for slot in 3: await click_slot_interior(panel, slot)
	await click(panel.refresh_buttons[1])
	check(panel.picker.visible and panel.picker_slot == 1, "auxiliary refresh still opens replacement picker")
	panel.close_picker()
	await click(panel.refresh_buttons[0])
	check(panel.picker.visible and panel.picker_slot == 0, "main refresh still opens replacement picker")
	await choose(panel, "ui.enhance.3")
	check(panel.refresh_buttons[0].visible and panel.plus_buttons[1].visible and not panel.refresh_buttons[1].visible, "changing main clears auxiliaries back to empty state")
	check(not panel.plus_buttons[2].visible and not panel.refresh_buttons[2].visible, "second enhancement hides unused auxiliary controls")
	await capture("second-empty-slot-1920")
	await click(panel.refresh_buttons[0])
	await choose(panel, "ui.enhance.0")
	await click(panel.automatic_button)
	check(panel.refresh_buttons[1].visible and panel.refresh_buttons[2].visible and not panel.plus_buttons[1].visible and not panel.plus_buttons[2].visible, "auto-selected auxiliaries show replacement controls")
	panel.configure(panel.state)
	check(panel.plus_buttons.all(func(button): return button.visible) and panel.refresh_buttons.all(func(button): return not button.visible), "reopening starts with empty plus controls")
