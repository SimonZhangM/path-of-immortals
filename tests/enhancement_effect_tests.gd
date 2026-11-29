extends "res://tests/enhancement_flow_tests.gd"
## Focused coverage for presentation timing, repeat input and interruption.
const OUTPUT := "res://artifacts/enhancement-effect-20261115/"
var output_directory := OUTPUT

func capture_effect(filename: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output_directory + filename + ".png")

func record_effect(panel: Control) -> void:
	panel.effect._tween.pause()
	panel._consumption_tween.pause()
	for frame in 49:
		if is_instance_valid(panel._consumption_tween): panel._consumption_tween.custom_step(1.0 / 30.0)
		if panel.effect.running: panel.effect._tween.custom_step(1.0 / 30.0)
		await process_frame
		await capture_effect("frame-%03d" % frame)

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	if OS.get_environment("ENHANCEMENT_RESULT_ONLY") == "1": output_directory = "res://artifacts/enhancement-result-20261115/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_directory))
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "map startup " + map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	var state: MapLoadoutState = map.loadout
	var seed := state.snapshot()
	seed.placements = []
	seed.spirit_stones = 165
	for index in 4: seed.owned_units["effect.main.%d" % index] = DAGGER
	seed.owned_units["effect.result.other"] = DAGGER
	seed.unit_enhancements["effect.main.3"] = 1
	for index in 20: seed.owned_units["effect.ore.%d" % index] = ORE
	check(state.restore(seed).is_empty(), "isolated animation fixture")
	map.travel.current_node_id = "base.map.quyu.qingshizhen.point.n23"
	map.travel.mode = "idle"
	check(map._try_start_event(map.travel.current_node_id, "click", true), "normal blacksmith entry")
	var dialog: MapShopDialog = map.shop_dialog
	if OS.get_environment("ENHANCEMENT_RESULT_ONLY") == "1":
		await result_checks(map)
		return
	await click(dialog.conversation_view.canvas.get_node("ShopCraftTab"))
	var panel: Control = dialog.crafting_panel
	await click(panel.plus_buttons[0])
	await choose(panel, "effect.main.0")
	check(panel.main_record.get("unit_id") == "effect.main.0", "main equipment selection commits")
	panel.selected_material = ORE
	await click(panel.automatic_button)
	await capture_effect("before-1920")
	await click(panel.start_button)
	if not panel.animating:
		check(false, "normal click starts animation")
		map.queue_free()
		await settle()
		quit(1)
		return
	check(state.unit_enhancements.get("effect.main.0") == 1 and state.spirit_stones == 163, "normal click saves first enhancement before animation")
	check(dialog.balance_label.text == "163", "shop wallet reads committed funds during playback")
	check(panel.animating and panel.effect.running and dialog.busy, "success starts bounded presentation and keeps shop busy")
	check(panel.effect.input_rects.size() == 3, "first enhancement gathers main and two auxiliary slots")
	check(panel.start_button.disabled and panel.material_button.disabled and panel.slot_buttons.all(func(button): return button.disabled), "animation locks repeated actions and selection")
	var revision: int = state.revision
	panel._on_start()
	panel.open_picker(0)
	panel.open_material_picker()
	panel.auto_select()
	map._enhance_shop_item("effect.main.0", [], ORE, 1)
	dialog.set_selling(true)
	map._close_shop()
	check(state.revision == revision and not panel.picker.visible, "repeated commands leave saved state and picker unchanged")
	check(dialog.crafting and dialog.visible and map.event_state.phase == "shop", "tab and leave stay locked during playback")
	if OS.get_environment("ENHANCEMENT_EFFECT_RECORD") == "1" and DisplayServer.get_name() != "headless":
		await record_effect(panel)
	else:
		await create_timer(0.2).timeout
		await capture_effect("gather-1920")
		if panel.effect.elapsed < panel.effect.REVEAL_TIME: await panel.effect.revealed
		check(panel.main_record.enhancement_level == 1, "reveal reads committed enhancement")
		check(panel.slot_badges[3].texture.atlas.resource_path.ends_with("ui-item-upgrade-level1.webp"), "success result shows attained stage")
		check(panel.auxiliaries.all(func(record): return record.is_empty()), "consumed auxiliary cards clear at reveal")
		await create_timer(0.15).timeout
		await capture_effect("success-1920")
		if panel.effect.running: await panel.effect.finished
	await settle()
	check(not panel.animating and not panel.effect.running and not panel.effect.visible and not dialog.busy, "playback completes and releases shop")
	check(panel.stage_label.text == "二次强化" and not panel.start_button.disabled, "next enhancement is available after success")
	check(panel.slot_backgrounds.all(func(item): return item.modulate == Color.WHITE), "slot opacity resets after playback")
	check(panel.slot_badges[3].texture.atlas.resource_path.ends_with("ui-item-upgrade-level1.webp"), "completed playback retains attained stage")
	map._enhance_shop_item("effect.main.0", [], ORE, 1)
	check(not panel.animating and not dialog.busy and state.revision == revision, "rejected transaction has no success animation or extra cost")
	check(panel.status_label.visible and panel.status_label.text != "强化成功", "transaction failure remains visible")
	root.size = Vector2i(2560, 1440)
	await settle()
	await click(panel.automatic_button)
	await click(panel.start_button)
	check(state.unit_enhancements.get("effect.main.0") == 2 and state.spirit_stones == 159, "second enhancement commits through normal button")
	check(panel.effect.input_rects.size() == 2, "second enhancement uses one auxiliary source")
	check(panel.effect.output_rect.is_equal_approx(panel.slot_backgrounds[3].get_rect()), "effect remains aligned with 2K result slot")
	if panel.effect.elapsed < panel.effect.REVEAL_TIME: await panel.effect.revealed
	await create_timer(0.15).timeout
	await capture_effect("success-2560")
	dialog.hide()
	await settle()
	check(not panel.animating and not panel.effect.running and not dialog.busy, "hiding shop cancels motion and releases lock")
	check(state.unit_enhancements.get("effect.main.0") == 2, "animation interruption preserves committed stage")
	check(panel.slot_bodies.all(func(item): return item.modulate == Color.WHITE), "interruption restores card opacity")
	dialog.show()
	panel.configure(state)
	await settle()
	check(panel.main_record.is_empty() and not panel.effect.visible and not panel.slot_buttons[0].disabled, "reopen clears transient motion and restores selection")
	panel.main_record = Model.bag_units(state).filter(func(row): return row.unit_id == "effect.main.0")[0]
	panel.refresh()
	check(panel.stage_label.text == "已完成强化" and panel.start_button.disabled, "reopen reads final stage")
	var closing_seed := state.snapshot()
	for index in 3: closing_seed.owned_units["effect.close.%d" % index] = DAGGER
	check(state.restore(closing_seed).is_empty(), "active-close fixture")
	panel.main_record = Model.bag_units(state).filter(func(row): return row.unit_id == "effect.close.0")[0]
	panel.refresh()
	panel.auto_select()
	await click(panel.start_button)
	check(panel.animating, "scene can be released during active motion")
	map.queue_free()
	await settle()
	print("ENHANCEMENT EFFECT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func result_checks(map: Node) -> void:
	var dialog: MapShopDialog = map.shop_dialog
	dialog.set_crafting()
	var panel: Control = dialog.crafting_panel
	var state: MapLoadoutState = map.loadout
	panel.picker_slot = 0
	panel._confirm_selection(Model.bag_units(state).filter(func(row): return row.unit_id == "effect.main.0")[0])
	panel.selected_material = ORE
	panel.auto_select()
	check(panel.result_record.is_empty() and not panel.slot_backgrounds[3].visible and not panel.slot_badges[3].visible, "before enhancement result artwork and badge are hidden")
	check(panel.slot_bodies[3].get_child_count() == 1 and panel.slot_bodies[3].get_child(0).text == "强化后显示", "empty result slot gives reveal instruction")
	check(panel.attribute_rows.get_child_count() == 1 and panel.attribute_rows.get_child(0).text == "强化后显示属性变化", "future attribute values are hidden")
	await settle()
	await capture_effect("before-1920")
	var first_rows: Array = panel.model.preview(panel.main_record, ORE).rows.duplicate(true)
	panel._on_start()
	check(state.unit_enhancements.get("effect.main.0") == 1 and panel.animating, "normal command commits first enhancement")
	check(panel.result_record.is_empty() and not panel.slot_backgrounds[3].visible, "gather phase keeps result hidden")
	await panel.effect.revealed
	check(panel.result_record.enhancement_level == 1 and panel.result_rows == first_rows, "reveal contains first achieved result and comparison")
	check(panel.slot_badges[3].texture.atlas.resource_path.ends_with("ui-item-upgrade-level1.webp"), "first success badge matches attained stage")
	check(panel.attribute_rows.get_child_count() == first_rows.size() + 1, "comparison appears after success")
	await create_timer(0.12).timeout
	await capture_effect("first-success-1920")
	if panel.effect.running: await panel.effect.finished
	await settle()
	check(panel.result_record.enhancement_level == 1 and panel.result_rows == first_rows, "success remains visible after animation")
	check(panel.slot_badges[3].texture.atlas.resource_path.ends_with("ui-item-upgrade-level1.webp"), "next-stage badge stays undisclosed")
	root.size = Vector2i(2560, 1440)
	panel.auto_select()
	await settle()
	check(panel.result_record.enhancement_level == 1 and panel.result_rows == first_rows, "selecting second-stage materials retains only achieved result")
	await capture_effect("second-ready-2560")
	var second_rows: Array = panel.model.preview(panel.main_record, ORE).rows.duplicate(true)
	panel._on_start()
	check(panel.result_record.is_empty() and not panel.slot_backgrounds[3].visible, "second gather clears previous result before reveal")
	await panel.effect.revealed
	check(panel.result_record.enhancement_level == 2 and panel.result_rows == second_rows, "second reveal shows actual second result")
	await create_timer(0.12).timeout
	await capture_effect("second-success-2560")
	if panel.effect.running: await panel.effect.finished
	await settle()
	check(panel.result_record.enhancement_level == 2 and panel.start_button.disabled, "final success remains visible")
	panel.picker_slot = 0
	panel._confirm_selection(Model.bag_units(state).filter(func(row): return row.unit_id == "effect.result.other")[0])
	check(panel.result_record.is_empty() and panel.result_rows.is_empty() and not panel.slot_backgrounds[3].visible, "changing main clears previous result")
	panel._on_start()
	check(not panel.animating and panel.result_record.is_empty(), "rejected enhancement reveals no result")
	panel.configure(state)
	check(panel.result_record.is_empty() and panel.result_rows.is_empty(), "reopen resets transient success display")
	map.queue_free()
	await settle()
	print("ENHANCEMENT RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
