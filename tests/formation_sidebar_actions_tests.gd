extends SceneTree

const OUTPUT := "res://artifacts/formation-actions-20261116"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func settle() -> void:
	for frame in range(8): await process_frame

func click(control: Control, button := MOUSE_BUTTON_LEFT) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	await settle()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await settle()

func capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUTPUT + "/" + label + ".png")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "registry loads")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "isolated loadout initializes")
	var state: MapLoadoutState = created.state
	check(state.set_bag_capacity(maxi(state.storage_capacity_limit(), state.storage_used_slots())).is_empty(), "give test inventory room to return the sword")
	var unit: Dictionary = state.storage.get_entry("owned.base.map_item.qingshi_short_sword.0")
	check(state.place(state.drag_data("storage", unit.instance_id), Vector2i.ZERO), "place owned fixture")
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json"))
	check(state.save_formation("进攻阵", config.formation_icons[0].icon).is_empty(), "save populated fixture")
	var first: String = state.formations[0].id
	var saved_layout: Dictionary = state.find_formation(first).layout
	check(state.take_back(state.drag_data("board", unit.instance_id)), "actual board now differs from saved formation")
	check(state.save_formation("防御阵", config.formation_icons[1].icon).is_empty(), "save empty fixture")
	var second: String = state.formations[1].id
	var catalog := MapInventoryCatalog.new()
	catalog.configure(config)
	catalog.replace_entries(state.storage_records())
	var ui := MapInventoryScreen.new()
	ui.configure(catalog, config, state.board, state)
	root.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.show()
	ui.formation_save_callback = func() -> String: return MapLoadoutStore.save(state, OUTPUT + "/saved.json")
	for dimensions: Vector2i in [Vector2i(1920,1080), Vector2i(2560,1440)]:
		root.size = dimensions
		await settle()
		var sidebar = ui.sidebar_formations
		sidebar.select_formation("")
		check(sidebar.action_buttons.preview.disabled and sidebar.action_buttons.delete.disabled and sidebar.action_buttons.configure.disabled, "selection required for actions")
		var before := state.snapshot()
		await click(sidebar.rows.get_child(0).find_child("SelectFormation", true, false))
		check(sidebar.selected_id == first, "row mouse click selects first")
		check(state.snapshot() == before, "selection does not alter state")
		await click(sidebar.rows.get_child(1).find_child("SelectFormation", true, false))
		check(sidebar.selected_id == second and not sidebar.rows.get_child(0).find_child("SelectFormation", true, false).button_pressed, "selection is exclusive")
		await click(sidebar.rows.get_child(0).find_child("SelectFormation", true, false))
		await click(sidebar.action_buttons.preview)
		check(is_instance_valid(ui._formation_preview) and not ui.board_art.visible, "call shows separate preview")
		if is_instance_valid(ui._formation_preview):
			check(ui._formation_preview.entries.size() == 1 and ui._formation_preview.entries[0].cell == Vector2i.ZERO, "preview displays saved item and position")
			check(not ui._formation_preview._can_drop_data(Vector2.ZERO, state.drag_data("storage", unit.instance_id)), "preview rejects inventory drops")
			await click(ui._formation_preview, MOUSE_BUTTON_RIGHT)
			check(state.snapshot() == before, "preview right click cannot take equipment")
		check(state.snapshot() == before and state.inventory.get_instances().is_empty(), "preview leaves actual equipment and storage intact")
		await capture("preview-%d" % dimensions.x)
		await click(sidebar.action_buttons.restore)
		check(not is_instance_valid(ui._formation_preview) and ui.board_art.visible and state.snapshot() == before, "restore displays actual board without mutation")
		await click(sidebar.action_buttons.preview)
		await click(sidebar.action_buttons.configure)
		check(not is_instance_valid(ui._formation_preview) and ui.board_art.visible and state.snapshot() == before, "configure shows the actual layout behind the editor")
		check(ui.is_formation_dialog_open() and ui.formation_dialog.title_label.text == "阵型配置", "configure opens correct title")
		check(ui.formation_name_input.text == "进攻阵" and ui._formation_dialog_options[ui._selected_formation_icon].icon == state.find_formation(first).icon, "configure reads selected record")
		check(not ui.formation_replace_layout.button_pressed, "edit preserves layout by default")
		await capture("configure-%d" % dimensions.x)
		await click(ui.formation_cancel_button)
		await click(sidebar.action_buttons.preview)
		await click(sidebar.new_button)
		check(not is_instance_valid(ui._formation_preview) and ui.board_art.visible and state.snapshot() == before, "new formation shows the actual layout it will capture")
		check(ui.formation_dialog.title_label.text == "新建阵型" and ui.formation_name_input.text.is_empty(), "new opens blank editor and title")
		check(ui.formation_dialog.find_child("FormationDialogArtwork", true, false).texture.resource_path.ends_with("UI-chuwudai-left-zhenxing.webp"), "latest blank-title artwork used")
		await capture("new-%d" % dimensions.x)
		await click(ui.formation_cancel_button)
	# Editing changes this record, without overwriting its saved layout or creating another.
	await click(ui.sidebar_formations.action_buttons.configure)
	ui.formation_name_input.text = "改名阵型"
	ui.formation_name_input.text_changed.emit("改名阵型")
	await click(ui.formation_icon_buttons[3])
	await click(ui.formation_create_button)
	check(state.formations.size() == 2 and state.find_formation(first).name == "改名阵型", "edit updates selected stable ID")
	check(state.find_formation(first).layout == saved_layout and state.inventory.get_instances().is_empty(), "edit preserves saved and actual layouts")
	var before_delete := state.snapshot()
	ui.formation_save_callback = func() -> String: return "测试保存失败"
	await click(ui.sidebar_formations.action_buttons.delete)
	check(state.snapshot() == before_delete and ui.sidebar_formations.selected_id == first, "failed delete persistence restores data and selection")
	check(ui._formation_status.text == "测试保存失败", "delete failure visible")
	ui.formation_save_callback = func() -> String: return MapLoadoutStore.save(state, OUTPUT + "/saved.json")
	await click(ui.sidebar_formations.action_buttons.preview)
	await click(ui.sidebar_formations.action_buttons.delete)
	check(state.find_formation(first).is_empty() and state.formations.size() == 1 and state.formations[0].id == second, "delete only removes selected record")
	check(not is_instance_valid(ui._formation_preview) and ui.board_art.visible and ui.sidebar_formations.selected_id.is_empty(), "deleting preview clears stale view and selection")
	check(state.formation_snapshot().placements.is_empty() and state.storage.entries().size() > 0, "delete preserves actual items")
	var persisted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUTPUT + "/saved.json"))
	check(persisted.formations.size() == 1 and persisted.formations[0].id == second, "deletion persisted")
	ui.sidebar_formations.select_formation(second)
	await click(ui.sidebar_formations.action_buttons.preview)
	check(is_instance_valid(ui._formation_preview) and ui._formation_preview.entries.is_empty(), "empty saved layout previews as empty")
	ui.hide()
	check(not is_instance_valid(ui._formation_preview) and ui.board_art.visible, "leaving screen ends preview")
	ui.queue_free()
	await settle()
	print("FORMATION SIDEBAR ACTIONS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
