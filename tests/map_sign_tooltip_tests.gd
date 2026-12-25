extends "res://tests/qingheyuan_tests.gd"

func move_mouse(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	Input.parse_input_event(motion)
	await settle()

func run() -> void:
	output = "res://artifacts/map-sign-tooltip-20261122"
	save_path = output+"/session.json"
	DirAccess.make_dir_recursive_absolute(output)
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	var sign_count := 0
	for region in ["qingshihewan","qingshizhen","baishacun","xiyuanyaopo","wumingjiuci","diecuifeng","qinglanshandao","qingheyuan","qinglanzong"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/"+region+".json"))
		check(data.has("sign_motion"),"shared sign entry "+region)
		var layout: Node = load(data.layout_scene).instantiate()
		for point: MapRoutePoint in layout.get_node("Points").get_children():
			if not point.has_node("Sign"): continue
			sign_count += 1
			check(not point.location_note.strip_edges().is_empty(),"authored location name "+point.point_id)
		layout.free()
	var map := await boot("qinglanzong","base.map.quyu.qinglanzong.point.n09")
	if not map.startup_error.is_empty(): quit(1); return
	var tip: PanelContainer = map.sign_tooltip
	check(tip != null,"real map creates shared tooltip")
	check(tip.mouse_filter==Control.MOUSE_FILTER_IGNORE and tip.title_label.mouse_filter==Control.MOUSE_FILTER_IGNORE,"tooltip never blocks map input")
	for point: MapRoutePoint in map.content.get_node("Points").get_children(): point.show()
	map.sign_motion.set_process(false)
	var first: Sprite2D = map.content.get_node("Points/N10/Sign")
	var second: Sprite2D = map.content.get_node("Points/N13/Sign")
	map.content.position = map.map_viewport.size*0.5-first.get_parent().position*map.content.scale
	map._clamp_position()
	await settle()
	var a: Vector2 = first.global_position
	var b: Vector2 = second.global_position
	# Real GUI motion and wall-clock delay, rather than calling display directly.
	await move_mouse(a)
	check(root.gui_get_hovered_control()==map and tip.hovered_sign==first,"mouse over sign starts dwell")
	await create_timer(0.45).timeout
	check(not tip.visible,"not visible before 0.6 seconds")
	await create_timer(0.25).timeout
	check(tip.visible and tip.title_label.text=="灵栖峰","real 0.6 second dwell shows location only")
	await capture("lingqi-name-1920")
	await move_mouse(b)
	check(not tip.visible and tip.hovered_sign==second,"switching signs restarts dwell")
	# Boundary checks use the same update method with an explicit presentation clock.
	tip.set_process(false)
	var started: int = tip.started_usec
	tip.update_hover(b,true,started+tip.DELAY_USEC-1)
	check(not tip.visible,"one microsecond before deadline stays hidden")
	tip.update_hover(b,true,started+tip.DELAY_USEC)
	check(tip.visible and tip.title_label.text=="流云峰","deadline displays second name")
	second.hide()
	tip.update_hover(b,true,started+tip.DELAY_USEC+100000)
	check(not tip.visible and tip.hovered_sign==null,"hidden sign cancels hover")
	second.show()
	tip.update_hover(a,true,2000000)
	tip.update_hover(a,true,2000000+tip.DELAY_USEC)
	map._zoom_at(1.5,a)
	check(not tip.visible and tip.hovered_sign==null,"zoom cancels existing tooltip")
	a=first.global_position
	tip.update_hover(a,true,4000000)
	tip.update_hover(a,true,4000000+tip.DELAY_USEC)
	map._clear_hover()
	check(not tip.visible and tip.hovered_sign==null,"leave and focus clear tooltip")
	# A temporary quest overlay uses the same location and does not expose hidden base art.
	var quest_signs = load("res://scripts/map/map_quest_signs.gd").new()
	quest_signs.configure(map.content.get_node("Points"),map.sign_motion)
	var quest_points: Array[String] = ["base.map.quyu.qinglanzong.point.n10"]
	quest_signs.show_at(quest_points)
	var overlay: Sprite2D = quest_signs.entries["base.map.quyu.qinglanzong.point.n10"].overlay
	check(tip.sign_at(overlay.global_position)==overlay and tip.location_name(overlay)=="灵栖峰","runtime quest overlay shares location name")
	quest_points.clear()
	quest_signs.show_at(quest_points)
	# Actual drag/button input, modal blocking, and returning to the map reset timing.
	tip.set_process(true)
	await move_mouse(a)
	tip.started_usec=Time.get_ticks_usec()-tip.DELAY_USEC-100000
	await settle()
	var press := InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	press.position=a
	Input.parse_input_event(press)
	await settle()
	check(not tip.visible and map._pointer_down,"mouse press clears hover without intercepting input")
	var drag := InputEventMouseMotion.new()
	drag.position=a+Vector2(40,20)
	drag.relative=Vector2(40,20)
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(drag)
	await settle()
	check(map._dragging and not tip.visible,"map drag still works and suppresses tooltip")
	press.pressed=false
	press.position=drag.position
	Input.parse_input_event(press)
	await settle()
	a=first.global_position
	await move_mouse(a)
	tip.started_usec=Time.get_ticks_usec()-1600000
	await settle()
	place(map,"base.map.quyu.qinglanzong.point.n10")
	check(map._try_start_event("base.map.quyu.qinglanzong.point.n10","click",true),"open actual peak modal")
	await settle()
	check(not tip.visible and tip.hovered_sign==null,"modal state hides tooltip")
	map._close_location_view()
	await move_mouse(a)
	check(not tip.visible,"return from modal starts a fresh delay")
	# Plain route dots have no sign tooltip.
	var plain: MapRoutePoint = map.content.get_node("Points/N11")
	await move_mouse(plain.global_position)
	check(tip.hovered_sign==null and not tip.visible,"plain node is not a sign target")
	# Static edge placement at larger display scale.
	root.size=Vector2i(2560,1440)
	await settle()
	map.content.position=map.map_viewport.size-first.get_parent().position*map.content.scale-Vector2(90,40)
	map._clamp_position()
	a=first.global_position
	tip.set_process(false)
	tip.update_hover(a,true,7000000)
	tip.update_hover(a,true,8500000)
	check(tip.visible and map.map_viewport.get_rect().encloses(tip.get_rect()),"2K tooltip remains within map viewport")
	await capture("name-edge-2560")
	FileAccess.open(output+"/validation.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"maps":9,"authored_signs":sign_count,"delay_seconds":0.6,"mouse_checks":true},"\t"))
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("SIGN TOOLTIP: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
