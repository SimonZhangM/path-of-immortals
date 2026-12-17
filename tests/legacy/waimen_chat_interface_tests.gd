extends "res://tests/qingheyuan_tests.gd"

func click_at(point: Vector2) -> void:
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=point
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		Input.parse_input_event(event)
		await settle()

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output="res://artifacts/qinglanzong-waimen-ui-20261123"
	DirAccess.make_dir_recursive_absolute(output)
	save_path=output+"/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path=output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var map:=await boot("qinglanzong","base.map.quyu.qinglanzong.point.n02")
	current_scene=map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	var point: String="base.map.quyu.qinglanzong.point.n02"
	place(map,point)
	var before: Dictionary=JSON.parse_string(JSON.stringify(map.loadout.snapshot()))
	await click_at(map.map_to_screen(map.travel.node_positions[point]))
	check(map.event_state.phase=="clinic","actual N02 click opens conversation interface")
	var dialog: MapClinicDialog=map.clinic_dialog
	if dialog==null or not dialog.visible: quit(1); return
	check(dialog.library!=null and dialog.library.definition.id=="base.npc.chengsuning","approved Cheng dialogue instantiated")
	check(not dialog.empty_conversation.visible and dialog.continue_button.visible,"real conversation replaces empty state")
	check(not dialog.conversation_tab.visible and not dialog.treatment_tab.visible and not dialog.herb_quest_button.visible,"conversation only")
	check(dialog.illustration.texture.get_size()==Vector2(1024,1536),"adopted indoor character art")
	check((dialog.title_icon.texture as AtlasTexture).atlas.get_size()==Vector2(376,376),"new transparent gate logo")
	check(dialog.inner_frame.get_global_rect()==dialog.backing.get_global_rect() and dialog.inner_frame.z_index>dialog.illustration.z_index,"shared centered inner frame")
	check(dialog.description_label.text.contains("程素宁"),"supervisor and location introduction")
	check(dialog._presentation.conversation_portrait=="res://assets/ui-portrait-npc-chengsuning.webp","portrait binding prepared")
	for i in 16:
		if dialog.topic_buttons[0].is_visible_in_tree(): break
		dialog.request_continue()
		await settle()
	for i in 3:
		var button: Button=dialog.topic_buttons[i]
		check(button.visible and not button.disabled and button.get_node("TopicFrame").visible,"authored framed topic enabled")
		await click_at(button.get_global_rect().get_center())
	check(map.loadout.narrative.npcs.has("base.npc.chengsuning"),"topic clicks persist independent chat history")
	await capture("waimen-1080")
	root.size=Vector2i(2560,1440)
	await settle()
	check(dialog.canvas.size==Vector2(1474,840) and is_equal_approx(dialog.canvas.scale.x,1.1),"current 1.1 native scale at 2K")
	await capture("waimen-2560")
	await click_at(dialog.leave_button.get_global_rect().get_center())
	check(not dialog.visible and not map.event_state.is_active(),"leave returns to map")
	check(map._try_start_event(point,"click",true),"reopening available")
	map._close_clinic()
	# Reusing the component for an existing hall must retain its own topics.
	place(map,"base.map.quyu.qinglanzong.point.n07")
	check(map._try_start_event(map.travel.current_node_id,"click",true),"existing hall opens after empty interface")
	check(map.clinic_dialog.library!=null and not map.clinic_dialog.empty_conversation.visible,"real dialogue restored")
	for i in 12:
		if map.clinic_dialog.topic_buttons[0].is_visible_in_tree(): break
		map.clinic_dialog.request_continue()
		await settle()
	for button: Button in map.clinic_dialog.topic_buttons.values():
		check(button.visible and not button.disabled and button.modulate==Color.WHITE,"existing topics enabled without dimming")
	map._close_clinic()
	var after: Dictionary=JSON.parse_string(JSON.stringify(map.loadout.snapshot()))
	for key in ["quests","owned_units","spirit_stones","growth","calendar"]:
		check(after[key]==before[key],"interface preserves "+key)
	print("WAIMEN UI: %d checks; %d failures" % [checks,failures])
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
