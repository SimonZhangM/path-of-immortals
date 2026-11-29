extends "res://tests/qingheyuan_tests.gd"
const POINT := "base.map.quyu.qinglanzong.point.n22"
const EVENT := "base.map_event.qinglanzong.changqingfeng_view"

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await settle()
	event = InputEventKey.new()
	event.keycode = code
	Input.parse_input_event(event)
	await settle()

func click_at(position: Vector2) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		await settle()

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output="res://artifacts/sect-first-visit-integrated-20261122"
	DirAccess.make_dir_recursive_absolute(output)
	save_path=output+"/session.json"
	MapLoadoutStore.GameSaveSession.index_path=output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(1920,1080)
	var map := await boot("qinglanzong",POINT)
	if not map.startup_error.is_empty(): quit(1); return
	var raw: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qinglanzong_changqingfeng_view.json"))
	var archived: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://docs/sources/qinglanzong-changqingfeng-recovery-deferred-20261122.json"))
	var registry := MapEventRegistry.new()
	check(registry.configure([archived.event],[POINT]).is_empty(),"deferred recovery config remains valid with its artwork")
	check(map.event_registry.by_point[POINT]==EVENT,"original stable N22 binding retained")
	check(not map._try_start_event(POINT,"click",false),"travelling cannot open peak")
	check(map._try_start_event(POINT,"click",true),"standing at peak opens scene")
	var view: Control=map.location_view
	check(view.marker_buttons.size()==6,"all six Changqing markers now interactive")
	var original_day := WorldCalendar.current_day(map.loadout.calendar)
	var original_revision: int=map.loadout.revision
	var original_completed: Dictionary=map.event_state.completed.duplicate(true)
	for resource: String in map.player_status.resources:
		map.player_status.set_resource(resource,map.player_status.maxima[resource]*0.5)
	var original_resources: Dictionary=map.player_status.resources.duplicate(true)
	# Mouse checks cover only the six newly enabled/converted interactions.
	await settle()
	for marker: Dictionary in raw.presentation.markers:
		await click_at(view.marker_buttons[marker.id].get_global_rect().get_center())
		check(view.detail_layer.visible and view.detail_body.text==marker.inspect.description,"new marker opens approved copy "+marker.id)
		check(view.detail_title.text==marker.text.replace("\n","") and view.detail_title.get_line_count()==1,"vertical plaque opens horizontal popup title")
		check(map.event_state.phase=="location_view" and (map.rest_dialog==null or not map.rest_dialog.visible) and view.visible and map.travel.paused,"inspection keeps parent without starting recovery")
		if marker.id.ends_with(".recovery"): await capture("recovery-observation-1920")
		if marker.id.ends_with(".male"): await capture("male-elder-1920")
		await click_at(view.detail_close.get_global_rect().get_center())
		check(not view.detail_layer.visible and view.visible,"return closes only observation")
	check(WorldCalendar.current_day(map.loadout.calendar)==original_day and map.loadout.revision==original_revision,"observations do not consume time or mutate save")
	check(map.player_status.resources==original_resources,"former recovery point does not restore resources")
	check(map.event_state.completed==original_completed,"observations do not complete events or award progress")
	await click_at(view.marker_buttons[raw.presentation.markers[0].id].get_global_rect().get_center())
	await key(KEY_ESCAPE)
	check(not view.detail_layer.visible and view.visible,"Escape closes only observation")
	await click_at(view.return_button.get_global_rect().get_center())
	check(not view.visible and not map.event_state.is_active() and not map.travel.paused,"return exits peak normally")
	check(map.travel.current_node_id==POINT,"leaving peak retains map node")
	# The other peaks change prose only: inspect the actual rendered labels,
	# without repeating their mouse flows.
	var approved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://docs/sources/qinglanzong-first-visit-copy-review-20261122.json"))
	var expected := {}
	for row: Dictionary in approved.points: expected[row.marker_id]=row.draft_description
	var seen := {}
	var render_metrics := []
	for peak in ["changqingfeng","yunlanfeng","bilanfeng","liuyunfeng","baicaofeng","yunzhuanfeng","lingqifeng"]:
		var event: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qinglanzong_"+peak+"_view.json"))
		view.present(event)
		for dimensions: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
			root.size=dimensions
			await settle()
			for marker: Dictionary in event.presentation.markers:
				check(marker.has("inspect") and not marker.has("rest"),"initial visit is observation only "+marker.id)
				check(marker.inspect.description==expected[marker.id],"runtime prose matches approved v2 "+marker.id)
				seen[marker.id]=true
				view._show_detail(marker)
				await process_frame
				await process_frame
				check(view.detail_body.get_global_rect().end.y<view.detail_close.get_global_rect().position.y,"body clears return button "+marker.id)
				check(view.detail_title.get_line_count()==1,"popup heading remains one line "+marker.id)
				render_metrics.append({"id":marker.id,"resolution":dimensions.x,"lines":view.detail_body.get_line_count(),"body_bottom":view.detail_body.get_global_rect().end.y,"button_top":view.detail_close.get_global_rect().position.y})
				if peak=="baicaofeng" and marker.id.ends_with(".gardener"): await capture("long-copy-"+str(dimensions.x))
				view.dismiss_detail()
	check(seen.size()==36 and expected.size()==36,"all 36 approved points verified")
	FileAccess.open(output+"/validation.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"points":seen.size(),"mouse_scope":"six changed Changqing markers, close/back, Escape","render_metrics":render_metrics},"\t"))
	print("FIRST VISIT: %d checks, %d failures"%[checks,failures])
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
