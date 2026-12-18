extends "res://tests/fixtures/shop_test_base.gd"

const POINT_ID := "base.map.quyu.qingshihewan.point.n32"
const EVENT_ID := "base.map_event.qingshihewan.cultivation_n32"

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(2560,1440)
	var map=load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path=""
	map.defer_map_music=true
	map.defer_optional_views=true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"river startup: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	map.loadout.narrative.flags[RiverQuest.CULTIVATION_UNLOCKED_FLAG]=true
	var event: Dictionary=map.event_registry.events[EVENT_ID]
	check(event.point_id==POINT_ID and map.content.get_node("Points/N32").location_note=="瀑下静台","correct waterfall node")
	map.travel.current_node_id=POINT_ID
	map.travel.map_position=map.travel.node_positions[POINT_ID]
	map.travel.stop_at_current_node()
	map.travel.node_arrived.emit(POINT_ID)
	await settle()
	var dialog: MapCultivationDialog=map.cultivation_dialog
	check(dialog.visible and map.event_state.phase=="cultivation" and map.travel.paused,"arrival opens phase one")
	var before: Dictionary=map.loadout.snapshot()
	var resources: Dictionary=map.player_status.resources.duplicate(true)
	check(dialog.selected_mode=="cultivation" and dialog.selected_days==10,"reference defaults")
	check(map.event_state.advance().is_empty() and not map.event_state.completed.has(EVENT_ID),"not treated as story completion")
	var render:=DisplayServer.get_name()!="headless"
	if render: await shot(dialog,"default")
	for index in 3:
		if render:
			dialog.select_mode(event.modes[index].id)
			dialog.select_days(event.durations[index])
		else:
			await click(dialog.mode_buttons[index])
			await click(dialog.duration_buttons[index])
		check(dialog.selected_mode==event.modes[index].id and dialog.selected_days==event.durations[index],"single selection "+str(index))
		for j in 3:
			var expected: String=event.modes[j].selected_image if j==index else event.modes[j].image
			check(dialog.mode_images[j].texture.atlas.resource_path==expected,"selected/idle image "+str(j))
		if render and index==1: await shot(dialog,"technique")
	if render:
		await shot(dialog,"balanced")
		map._close_cultivation()
	else:
		await click(dialog.start_button)
		check(not dialog.visible and map.cultivation_progress_dialog.visible,"CTA enters phase two")
		check(map.loadout.snapshot()==before and map.player_status.resources==resources,"no time, currency, resources or rewards changed")
		map._close_cultivation()
		check(map._try_start_event(POINT_ID,"click",true),"reopen phase one after phase two ends")
		await settle()
		# The baked arrow belongs to the same leave target, not just the text.
		for pressed in [true,false]:
			var input:=InputEventMouseButton.new()
			input.position=dialog.leave_button.get_global_rect().end-Vector2(12,20)
			input.button_index=MOUSE_BUTTON_LEFT
			input.pressed=pressed
			root.push_input(input,true)
		await settle()
		check(not dialog.visible and not map.event_state.is_active() and not map.travel.paused,"leave resumes map")
		for method in ["right","escape"]:
			check(map._try_start_event(POINT_ID,"click",true),"repeat opening at node")
			await settle()
			if method=="right":
				var input:=InputEventMouseButton.new()
				input.button_index=MOUSE_BUTTON_RIGHT
				input.pressed=true
				root.push_input(input,true)
			else:
				var input:=InputEventKey.new()
				input.keycode=KEY_ESCAPE
				input.pressed=true
				root.push_input(input,true)
			await settle()
			check(not dialog.visible and not map.travel.paused,"dismiss "+method)
		var registry:=MapEventRegistry.new()
		for key in ["default_mode","default_days","durations","modes"]:
			var bad:=event.duplicate(true)
			bad.erase(key)
			check(not registry.configure([bad],[POINT_ID]).is_empty(),"reject missing "+key)
	check(not map.event_state.completed.has(EVENT_ID),"site stays reusable")
	check(map.loadout.snapshot()==before and map.player_status.resources==resources,"selection and closing have no gameplay mutation")
	map.queue_free()
	await settle()
	root.get_node("UiButtonAudio").player.stop()
	print("CULTIVATION PHASE ONE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func shot(dialog: MapCultivationDialog, label: String) -> void:
	await settle()
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	image.save_png("res://artifacts/cultivation-phase1-"+label+".png")
	image.get_region(Rect2i(dialog.canvas.get_global_rect())).save_png("res://artifacts/cultivation-phase1-"+label+"-panel.png")
