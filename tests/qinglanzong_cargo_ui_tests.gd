extends "res://tests/qingheyuan_tests.gd"

const POINT := "base.map.quyu.qinglanzong.point.n17"

func click_at(point: Vector2) -> void:
	for down in [true,false]:
		var input:=InputEventMouseButton.new()
		input.position=point
		input.button_index=MOUSE_BUTTON_LEFT
		input.pressed=down
		root.push_input(input,true)
	await settle()

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output="res://artifacts/qinglanzong-cargo-art-20261123"
	save_path=output+"/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path=output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var map:=await boot("qinglanzong",POINT)
	current_scene=map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	place(map,POINT)
	var before: Dictionary=JSON.parse_string(JSON.stringify(map.loadout.snapshot()))
	check(not map._try_start_event(POINT,"arrival",true),"passing cargo depot does not open chat")
	await click_at(map.map_to_screen(map.travel.node_positions[POINT]))
	check(map.event_state.phase=="clinic" and map.clinic_dialog.visible,"actual N17 click opens chat popup")
	var dialog: MapClinicDialog=map.clinic_dialog
	if not dialog.visible: map.queue_free(); quit(1); return
	check(dialog.backing.texture.atlas.resource_path=="res://assets/tanchuang-qinglanzong-3tangtongyong.webp","three halls background")
	check(dialog.illustration.texture.get_size()==Vector2(1024,1536),"portrait cargo scene has 2:3 dimensions")
	check(dialog.illustration.texture.get_image().has_mipmaps(),"illustration mipmaps")
	check(dialog.title_icon.texture.atlas.get_size()==Vector2(376,376) and dialog.title_icon.texture.atlas.get_image().has_mipmaps(),"30 percent title icon with mipmaps")
	check(dialog.inner_frame.get_global_rect()==dialog.backing.get_global_rect() and dialog.inner_frame.z_index>dialog.illustration.z_index,"same centered inner frame above scene")
	check(dialog.description_label.text.contains("梁守诚") and dialog.leave_button.text=="离开货栈","steward and leave copy")
	check(not dialog.conversation_tab.visible and not dialog.treatment_tab.visible and not dialog.herb_quest_button.visible,"conversation-only interface")
	check(dialog.library!=null and dialog.library.definition.id=="base.npc.liangshoucheng" and not dialog.empty_conversation.visible,"approved steward dialogue")
	var portrait: Texture2D=load(dialog._presentation.conversation_portrait)
	check(portrait.get_size()==Vector2(502,502) and portrait.get_image().has_mipmaps(),"adopted steward portrait")
	for index in 3:
		check(dialog.topic_buttons[index].visible,"three dialogue topics retained")
	var after: Dictionary=JSON.parse_string(JSON.stringify(map.loadout.snapshot()))
	for key in ["quests","owned_units","spirit_stones","growth","calendar"]:
		check(after[key]==before[key],"opening chat preserves "+key)
	await capture("cargo-1080")
	await click_at(dialog.leave_button.get_global_rect().get_center())
	check(not dialog.visible and not map.event_state.is_active(),"leave returns to map")
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("QINGLAN CARGO: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
