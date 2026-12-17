extends "res://tests/qingheyuan_tests.gd"

func click_at(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await settle()

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglanzong-mission-ui-20261124"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var point := "base.map.quyu.qinglanzong.point.n18"
	var map := await boot("qinglanzong",point)
	current_scene = map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	place(map,point)
	var before: Dictionary = JSON.parse_string(JSON.stringify(map.loadout.snapshot()))
	await click_at(map.map_to_screen(map.travel.node_positions[point]))
	check(map.event_state.phase=="clinic","N18 actual click opens chat-only hall")
	var dialog: MapClinicDialog = map.clinic_dialog
	if dialog==null or not dialog.visible: quit(1); return
	check(dialog.title_label.text=="任务堂" and dialog.leave_button.text=="离开任务堂","hall title and leave label")
	check(dialog.library!=null and dialog.library.definition.id=="base.npc.fangzhili_mission" and not dialog.empty_conversation.visible,"independent mission dialogue bound")
	check(dialog.conversation_tab.visible and not dialog.treatment_tab.visible and not dialog.herb_quest_button.visible,"only conversation tab")
	for index in 3:
		var button: Button = dialog.topic_buttons[index]
		check(not button.visible,"topic choice waits for introduction")
	await click_at(dialog.conversation_tab.get_global_rect().get_center())
	check(dialog.mode=="conversation" and not dialog.empty_conversation.visible,"conversation tab shows real dialogue")
	await capture("mission-1080")
	await click_at(dialog.leave_button.get_global_rect().get_center())
	check(not dialog.visible and not map.event_state.is_active(),"leave returns to map")
	check(map._try_start_event(point,"click",true),"hall can reopen")
	map._close_clinic()
	var after: Dictionary = JSON.parse_string(JSON.stringify(map.loadout.snapshot()))
	for key in ["quests","owned_units","spirit_stones","growth","calendar"]:
		check(after[key]==before[key],"UI only preserves "+key)
	print("MISSION UI: %d checks; %d failures" % [checks,failures])
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
