extends "res://tests/qinglan_registration_tests.gd"

func open_peak(map: Control, peak: Dictionary) -> void:
	place(map,peak.point_id)
	check(map._try_start_event(peak.point_id,"arrival",true),"first arrival opens "+peak.name)
	check(map.event_state.phase=="location_view" and map.location_view.visible,"actual second-level view "+peak.name)

func click_document(button: Control) -> void:
	var position := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = position
	root.push_input(motion,true)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)
		await settle()

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglan-exploration-20261123"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/session-%d.json"%Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1920,1080)
	var blocker := FileAccess.open(output+"/blocked",FileAccess.WRITE)
	blocker.store_string("isolated save failure")
	blocker.close()
	var map := await boot("qinglanzong",HOUSE)
	current_scene = map
	check(map.startup_error.is_empty(),"map starts")
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	check(Departure.configuration_error().is_empty(),"quest configuration")
	var peaks: Array = Departure.data.exploration.peaks
	check(peaks.size()==7,"all seven current peaks")
	for peak: Dictionary in peaks:
		check(map.event_registry.events[peak.event_id].point_id==peak.point_id,"configured real peak "+peak.id)
	fixture(map,PRIOR+["registration"])
	place(map,peaks[0].point_id)
	check(not map._try_start_event(peaks[0].point_id,"arrival",true),"peaks remain locked until settlement")
	check(Departure.story(map.loadout).visited_peaks.is_empty(),"locked peak grants no visit")
	place(map,HOUSE)
	check(map.qinglan_departure_controller.try_arrival(HOUSE),"settlement opens at own home")
	finish_story(map)
	check(Departure.story(map.loadout).active.is_empty(),"4-10 never auto-chains into 4-11")
	check(Departure.display_entry(map.loadout,{}).stage_id=="settled","exploration stage starts")
	check(QuestTracking.targets(Departure.display_entry(map.loadout,{})).size()==7,"settlement opens all seven unvisited peak targets")
	fixture(map,PRIOR+["registration","residence"])
	check(not map.qinglan_departure_controller.try_arrival(HOUSE),"early return home does not start 4-11")
	check(map._try_start_event(HOUSE,"click",true) and map.event_state.phase=="rest","home rest service remains available")
	map._cancel_rest()
	var legacy := Departure.story(map.loadout).duplicate(true)
	legacy.erase("visited_peaks")
	check(Departure.valid(legacy) and Departure.normalized(legacy).visited_peaks.is_empty(),"old settled save gains empty exploration without invalidation")
	var baseline: Dictionary = map.loadout.snapshot()
	place(map,peaks[0].point_id)
	check(Departure.story(map.loadout).visited_peaks.is_empty(),"map point alone counts no view")
	var path: String = map.inventory_save_path
	map.inventory_save_path = output+"/blocked/child.json"
	open_peak(map,peaks[0])
	check(Departure.story(map.loadout).visited_peaks.is_empty() and map.location_view.progress_notice.text.contains("暂未保存"),"failed save grants no visit and reports retry")
	map._close_location_view()
	map.inventory_save_path = path
	for i in peaks.size():
		open_peak(map,peaks[i])
		check(Departure.story(map.loadout).visited_peaks.size()==i+1,"one persisted visit "+peaks[i].id)
		if i==6:
			check(map.location_view.progress_notice.text.contains("回到我的住所"),"last peak prompts home")
			await capture("01-all-peaks")
		map._close_location_view()
		check(not map._try_start_event(peaks[i].point_id,"arrival",true),"later passage does not reopen peak")
		check(map._try_start_event(peaks[i].point_id,"click",true),"deliberate click reopens peak")
		check(Departure.story(map.loadout).visited_peaks.size()==i+1,"repeat is idempotent")
		map._close_location_view()
		if i==2:
			map = await reload_map(map)
			check(Departure.story(map.loadout).visited_peaks.size()==3,"partial exploration survives disk reload")
			check(not map._try_start_event(peaks[i].point_id,"arrival",true),"first-view receipt survives reload")
			check(QuestTracking.targets(Departure.display_entry(map.loadout,{})).size()==4,"only four unvisited targets remain")
			map.set_task_open(true)
			map.task_screen.task_list.select_task(Departure.ID)
			await settle()
			check(map.task_screen.detail_body._entry.objectives[-1].current==3,"task detail shows partial peak count")
			check(map.task_screen.detail_body.objective_rows.get_node("Objective_explore_peaks/ProgressCount").text=="3/7","actual task label displays exploration count")
			await capture("00-partial-exploration")
			map.set_task_open(false)
	target(map,HOUSE)
	check(Departure.display_entry(map.loadout,{}).stage_id=="homeward","return-home stage")
	place(map,OLD_HOUSE)
	check(not map.qinglan_departure_controller.try_arrival(OLD_HOUSE),"N03 cannot trigger letters")
	await walk_to(map,HOUSE)
	check(map.travel.current_node_id==HOUSE and Departure.story(map.loadout).active=="letters","actual N33 arrival starts 4-11 after seven views")
	check(Departure.story(map.loadout).active=="letters","correct story")
	for i in 2: map._advance_dialogue()
	var controller = map.qinglan_departure_controller
	check(controller.document.visible and controller.document.title.text=="给母亲的信","mother letter is a document")
	var letter_line: int = Departure.story(map.loadout).line
	controller.advance()
	check(Departure.story(map.loadout).line==letter_line,"cannot advance while letter is revealing")
	map._open_system_menu()
	check(map.is_system_menu_open() and not controller.document.can_process(),"system menu suspends letter")
	var paper_alpha: float = controller.document.panel.modulate.a
	await create_timer(0.15).timeout
	check(is_equal_approx(controller.document.panel.modulate.a,paper_alpha),"letter reveal freezes under menu")
	map.system_menu_controller.close()
	check(controller.document.can_process(),"letter resumes after menu")
	controller.document._reveal_tween.custom_step(60.0)
	await capture("02-mother-letter")
	map = await reload_map(map)
	controller = map.qinglan_departure_controller
	check(Departure.story(map.loadout).line==2 and controller.document.visible,"reading page resumes after reload")
	controller.document._reveal_tween.custom_step(60.0)
	var previous: Dictionary = map.loadout.snapshot()
	map.inventory_save_path = output+"/blocked/child.json"
	controller.document.action.pressed.emit()
	check(map.loadout.snapshot()==previous and controller.document.error_label.visible,"letter save failure stays on page")
	map.inventory_save_path = path
	await click_document(controller.document.action)
	check(Departure.story(map.loadout).line==3 and not controller.document.visible,"mother page advances into narration")
	check(Departure.display_entry(map.loadout,{}).objectives[-1].current==1,"first letter persists one of two")
	map._advance_dialogue()
	check(controller.document.title.text=="给苏清禾的信" and not controller.document.body.text.contains("其他地方还没来得及看"),"Qinghe letter reflects seven-peak visit")
	controller.document._reveal_tween.custom_step(60.0)
	await capture("03-qinghe-letter")
	controller.document.action.pressed.emit()
	map._advance_dialogue()
	check(map.loadout.narrative.flags.get("base.story.qinglanchujie.letters_ready",false),"sealed letters recorded as waiting to send")
	check(Departure.display_entry(map.loadout,{}).objectives[-1].current==2,"both letters counted once")
	map._advance_dialogue()
	map._advance_dialogue()
	check(controller.document.visible and controller.document.title.text=="序章·青石凡尘 完","prologue end is visible")
	await capture("04-prologue-end")
	controller.document.action.pressed.emit()
	check(Departure.display_entry(map.loadout,{}).stage_id=="completed","main four completes")
	check(map.loadout.narrative.flags.get(Departure.COMPLETED_FLAG,false),"prologue completed fact")
	check(Departure.marker_points(map.loadout,SECT).is_empty() and QuestTracking.targets(Departure.display_entry(map.loadout,{})).is_empty(),"completion clears markers and objectives")
	check(not map.qinglan_departure_controller.try_arrival(HOUSE),"letters do not replay")
	check(map.loadout.calendar==baseline.calendar and map.loadout.growth==baseline.growth and map.loadout.snapshot().owned_units==baseline.owned_units and map.loadout.spirit_stones==baseline.spirit_stones,"story changes no days, cultivation, inventory or currency")
	for id: String in baseline.quests:
		if id!=Departure.ID: check(map.loadout.quests[id]==baseline.quests[id],"other quest remains "+id)
	check(map.loadout.narrative.npcs==baseline.narrative.npcs,"remote NPC knowledge unchanged")
	map = await reload_map(map)
	check(Departure.display_entry(map.loadout,{}).stage_id=="completed","completion survives reload")
	check(map._try_start_event(HOUSE,"click",true) and map.event_state.phase=="rest","home service remains after ending")
	map._cancel_rest()
	print("QINGLAN EXPLORATION: %d checks; %d failures"%[checks,failures])
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
