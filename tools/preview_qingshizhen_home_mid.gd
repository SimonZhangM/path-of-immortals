extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_home_rest.json"))
	var dialog := MapRestDialog.new()
	var registry := ContentRegistry.new()
	registry.load_base_content()
	var created := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	var state: MapLoadoutState = created.state
	MapLoadoutStore.load_into(state,"")
	root.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.present(event,true,state)
	for i in 4: await process_frame
	var atlas := dialog.rest_icon.texture as AtlasTexture
	var valid := dialog.rest_icon.visible and atlas != null and atlas.atlas.resource_path == "res://assets/tanchuang-huifu-shandaoxieshe-mid.webp"
	valid = valid and dialog.warehouse_button.visible and dialog.percentage.text == "100%"
	valid = valid and dialog.food_button.visible and dialog.food_plus.visible and not dialog.warehouse_hint.visible
	valid = valid and not dialog.warning.get_global_rect().intersects(dialog.warehouse_button.get_global_rect())
	print("HOME CHECKS: icon=",dialog.rest_icon.visible," atlas=",atlas.atlas.resource_path if atlas else "none"," warehouse=",dialog.warehouse_button.visible," recovery=",dialog.percentage.text," food=",dialog.food_button.visible," plus=",dialog.food_plus.visible," hint=",dialog.warehouse_hint.visible," warning=",dialog.warning.get_global_rect()," button=",dialog.warehouse_button.get_global_rect())
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/qingshizhen-home-mid-20261129/preview.png")
	# Hidden render windows do not dispatch native input; test the entry headlessly.
	if DisplayServer.get_name() == "headless":
		for pressed in [true,false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = dialog.food_button.get_global_rect().get_center()
			click.pressed = pressed
			root.push_input(click,true)
			await process_frame
		print("MEAL ENTRY OPEN: ",dialog.food_choice.visible)
		valid = valid and dialog.food_choice.visible
		dialog.food_choice.close()
	print("HOME MID PREVIEW: ", "PASS" if valid else "FAIL")
	dialog.queue_free()
	await process_frame
	quit(0 if valid else 1)
