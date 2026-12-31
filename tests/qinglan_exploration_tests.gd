extends "res://tests/qinglan_registration_tests.gd"

func open_peak(map: Control, peak: Dictionary) -> void:
	place(map,peak.point_id)
	check(map._try_start_event(peak.point_id,"arrival",true),"first arrival opens "+peak.name)
	check(map.event_state.phase=="location_view" and map.location_view.visible,"actual second-level view "+peak.name)

func click_document(button: Control) -> void:
	await click_at_position(button.get_global_rect().get_center())

func click_at_position(position: Vector2) -> void:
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

func verify_letters(source: MapLoadoutState) -> void:
	var branch: MapLoadoutState = MapLoadoutStore.candidate(source).state
	var raw := branch.snapshot()
	var file := output+"/letter-variants.json"
	check(not Departure.command(branch,file,"advance").is_empty() and not Departure.command(branch,file,"choose","other").is_empty(),"cannot bypass writing choice")
	check(not Departure.command(branch,output+"/blocked/child.json","choose","trial").is_empty() and branch.snapshot()==raw,"choice is atomic on write failure")
	var letter_view := preload("res://scripts/map/map_story_document.gd").new()
	root.add_child(letter_view)
	letter_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for topic in ["trial","desk"]:
		check(branch.restore(raw).is_empty() and Departure.command(branch,file,"choose",topic).is_empty(),"choose "+topic)
		check(MapLoadoutStore.load_into(branch,file).is_empty() and Departure.story(branch).letter_topic==topic and Departure.story(branch).line==3,"reload first selected line")
		check(not Departure.command(branch,file,"choose","desk").is_empty(),"letter choice cannot repeat")
		var saved := Departure.story(branch)
		var at := 5 if topic=="trial" else 4
		var basic := Departure.event("letters",branch)
		var first: Dictionary = basic.documents[str(at)]
		var second: Dictionary = basic.documents[str(at+3)]
		check("我考过了" in second.body and "这就补上" not in second.body,"no in-person visit invented")
		check(("木傀" in first.body and "不肯收我" in first.body)==(topic=="trial") and ("桌角" in first.body)==(topic=="desk"),"two distinct letters to mother")
		check("先把吐纳练熟" in second.body and "替我向叶伯问好" in second.body and "衣袖" not in second.body,"no old promise or flight invented")
		letter_view.present(first)
		await settle()
		check(letter_view.body.get_content_height()<=letter_view.body.size.y,"mother's complete letter fits "+topic)
		saved.done.append_array(Departure.GARDEN_SCENES)
		saved.message_entrusted = true
		for met in [false,true]:
			for tree in [false,true]:
				# Vary only the scenes heard, independent of taking or tracking the quests.
				MountainSideQuests.story(branch,MountainSideQuests.PARCEL).done = ["meet"] if met else []
				MountainSideQuests.story(branch,MountainSideQuests.QINGHE).done = ["tree"] if tree else []
				var scene := Departure.event("letters",branch)
				var page: Dictionary = scene.documents[str(at+3)]
				check(("杜明川" in str(scene.lines))==(met and topic=="trial"),"the dock memory only affects the trial letter")
				check(("头一回飞的剑" in page.body)==tree and "攥着" in page.body and "他哥哥还特意托我" in page.body,"sword trip and brother's thanks")
				if not met and topic=="trial":
					letter_view.present(page)
					await settle()
					check(letter_view.body.get_content_height()<=letter_view.body.size.y,"Qinghe's complete letter fits, outing="+str(tree))
		branch.narrative.npcs["base.npc.suqinghe"] = {"done":["base.dialogue.suqinghe.story.return"]}
		check("这就补上" in Departure.event("letters",branch).documents[str(at+3)].body,"reporting in person changes the opening")
		branch.narrative.npcs.erase("base.npc.suqinghe")
		branch.narrative.flags[MountainSideQuests.QINGHE_MET] = true
		check("这就补上" in Departure.event("letters",branch).documents[str(at+3)].body,"an outing together after registration also changes the opening")
	letter_view.free()
	for line in [2,4,8]:
		var old := raw.duplicate(true)
		old.quests[Departure.ID].dialogue_revision = 5
		old.quests[Departure.ID].line = line
		check(branch.restore(old).is_empty(),"legacy page restores")
		var legacy := Departure.event("letters",branch)
		check(not legacy.has("replies") and legacy.documents==Departure.data.legacy_scenes.letters.documents,"old scenes retain both original letters")
		check(Departure.display_entry(branch,{}).objectives[-1].current==[2,4,8].find(line),"legacy counts after confirmations")
		check(Departure.command(branch,file,"advance").is_empty() and MapLoadoutStore.load_into(branch,file).is_empty(),"legacy page continues on disk")

func verify_peak_saves(map: Control, peaks: Array) -> void:
	const Policy = preload("res://scripts/entry/save_slot_policy.gd")
	const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
	var state: MapLoadoutState = map.loadout
	var original := state.snapshot()
	var old_auto: String = Policy.auto_path
	Policy.auto_path = output+"/checkpoints-%d/auto.json"%Time.get_ticks_usec()
	check(DirAccess.make_dir_recursive_absolute(Policy.auto_path.get_base_dir())==OK,"isolated checkpoints")
	var working := Policy.working_path()
	var quick := Policy.quick_path()
	map.inventory_save_path = working
	var first: Dictionary = peaks[0]
	var guest := original.duplicate(true)
	guest.quests[Departure.ID] = Departure.initial()
	check(state.restore(guest).is_empty(),"standalone sect visit")
	place(map,first.point_id)
	check(state.advance_days(1,"test").is_empty() and map._save_loadout(true).is_empty(),"day-one guest save")
	var stamp := FileAccess.get_sha256(working)
	open_peak(map,first)
	check(Departure.story(state).visited_peaks.is_empty() and map.location_view.progress_notice.text.is_empty(),"unaccepted quest allows scenery only")
	map._close_location_view()
	check(FileAccess.get_sha256(working)==stamp and MapLoadoutStore.load_into(state,working).is_empty(),"guest working save unchanged and readable")

	fixture(map,PRIOR+["registration"])
	check(not Departure.record_peak_visit(state,working,first.event_id).is_empty() and FileAccess.get_sha256(working)==stamp,"direct command respects closed stage")
	fixture(map,PRIOR+["registration","residence"])
	check(Checkpoints.write(state,working,"quick","baseline").is_empty(),"seed quick save")
	var initial := FileAccess.get_sha256(quick)
	state.changed.connect(func(): state.set_map_location(SECT,HOUSE),CONNECT_ONE_SHOT)
	open_peak(map,first)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(quick))
	check(saved.quests[Departure.ID].visited_peaks==[first.id] and saved.map_location.point_id==first.point_id,"checkpoint only the committed visit")
	check(map._saved_loadout_revision!=state.revision and map._save_loadout().is_empty(),"later edit still dirty")
	check(JSON.parse_string(FileAccess.get_file_as_string(working)).map_location.point_id==HOUSE,"normal save persists listener edit")
	map._close_location_view()
	var updated := FileAccess.get_sha256(quick)
	check(updated!=initial and Departure.record_peak_visit(state,working,peaks[1].event_id)!="","wrong location rejected")
	place(map,first.point_id)
	check(Departure.record_peak_visit(state,working,first.event_id)=="" and FileAccess.get_sha256(quick)==updated,"duplicate visit leaves 01 alone")
	root.get_node("GameSettings").apply_values({"quick_save":false})
	open_peak(map,peaks[1])
	map._close_location_view()
	check(Departure.story(state).visited_peaks.size()==2 and FileAccess.get_sha256(quick)==updated,"disabled quick save keeps previous snapshot")
	root.get_node("GameSettings").apply_values({"quick_save":true})
	place(map,peaks[2].point_id)
	check(Departure.record_peak_visit(state,output+"/blocked/child.json",peaks[2].event_id)!="" and FileAccess.get_sha256(quick)==updated and Checkpoints.pending_quick.is_empty(),"failed working save cannot schedule 01")
	check(DirAccess.make_dir_absolute(quick+".tmp")==OK,"obstruct only quick write")
	open_peak(map,peaks[2])
	map._close_location_view()
	check(FileAccess.get_sha256(quick)==updated and not Checkpoints.pending_quick.is_empty() and Departure.story(state).visited_peaks.size()==3,"quick failure keeps committed progress")
	check(DirAccess.remove_absolute(quick+".tmp")==OK and Checkpoints.flush_pending(working),"retry pending checkpoint")
	check(JSON.parse_string(FileAccess.get_file_as_string(quick)).quests[Departure.ID].visited_peaks==Departure.story(state).visited_peaks,"retry publishes all three visits")
	Policy.auto_path = old_auto
	map.inventory_save_path = save_path
	check(state.restore(original).is_empty(),"restore scenario baseline")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "user://qinglan-exploration-%d"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/session-%d.json"%Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"quick_save":true,"dialogue_speed":"instant","dialogue_auto":false})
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
	verify_peak_saves(map,peaks)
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
	await settle()
	check(controller.reply_row.visible and controller.reply_row.get_child(0).has_focus(),"two writing choices with first focused")
	await verify_letters(map.loadout)
	await click_document(controller.reply_row.get_child(1))
	check(Departure.story(map.loadout).get("letter_topic")=="desk" and not controller.reply_row.visible,"click chooses desk")
	map._advance_dialogue()
	if controller.document==null:
		check(false,"mother letter missing")
		quit(1)
		return
	check(controller.document.visible and controller.document.title.text=="给母亲的信","mother letter is a document")
	check("桌角" in controller.document.body.text and Departure.display_entry(map.loadout,{}).objectives[-1].current==0,"desk letter not counted before confirmation")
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
	check(Departure.story(map.loadout).line==letter_line and controller.document.visible and "桌角" in controller.document.body.text,"reading page resumes after reload")
	controller.document._reveal_tween.custom_step(60.0)
	var previous: Dictionary = map.loadout.snapshot()
	map.inventory_save_path = output+"/blocked/child.json"
	controller.document.action.pressed.emit()
	check(map.loadout.snapshot()==previous and controller.document.error_label.visible,"letter save failure stays on page")
	map.inventory_save_path = path
	await click_document(controller.document.action)
	check(Departure.story(map.loadout).line==letter_line+1 and not controller.document.visible,"mother page advances into narration")
	check(Departure.display_entry(map.loadout,{}).objectives[-1].current==1,"first letter persists one of two")
	for i in 2: map._advance_dialogue()
	check(controller.document.title.text=="给苏清禾的信" and not controller.document.body.text.contains("其他地方还没来得及看"),"Qinghe letter reflects seven-peak visit")
	controller.document._reveal_tween.custom_step(60.0)
	await capture("03-qinghe-letter")
	controller.document.action.pressed.emit()
	check(not map.loadout.narrative.flags.get("base.story.qinglanchujie.letters_ready",false),"reading the two pages does not seal them")
	map._advance_dialogue()
	check(map.loadout.narrative.flags.get("base.story.qinglanchujie.letters_ready",false),"sealed letters recorded as waiting to send")
	check(Departure.display_entry(map.loadout,{}).objectives[-1].current==2,"both letters counted once")
	map._advance_dialogue()
	map._advance_dialogue()
	check("照尘镜" in map.dialogue.text_label.get_parsed_text() and "温的" in map.dialogue.text_label.get_parsed_text(),"the chipped mirror warms after lights out")
	map._advance_dialogue()
	check(controller.document.visible and controller.document.title.text=="序章·青石凡尘 完","prologue end is visible")
	await capture("04-prologue-end")
	var evening := WorldCalendar.current_day(map.loadout.calendar)
	var quest_sign_position: Vector2 = controller.signs.entries[HOUSE].overlay.position
	check(evening==WorldCalendar.current_day(baseline.calendar),"reading both letters stays on the same day")
	controller.document.action.pressed.emit()
	check(controller.document.visible and controller.document.title.text=="试玩版主线暂告段落" and controller.document.action.text=="继续游历" and Departure.demo_version() in controller.document.body.text,"demo ending notice follows prologue end with dynamic version")
	check(Departure.story(map.loadout).active=="letters" and WorldCalendar.current_day(map.loadout.calendar)==evening,"wait for the final confirmation")
	var evening_hash := FileAccess.get_sha256(path)
	map.inventory_save_path = output+"/blocked/child.json"
	controller.document.action.pressed.emit()
	await create_timer(1.25).timeout
	check(controller.document.visible and controller.document.error_label.visible and controller.document.can_continue(),"overnight save error allows retry")
	check(Departure.story(map.loadout).active=="letters" and WorldCalendar.current_day(map.loadout.calendar)==evening and FileAccess.get_sha256(path)==evening_hash,"failed overnight leaves both progress and calendar intact")
	map.inventory_save_path = path
	controller.document.action.pressed.emit()
	controller.advance()
	check(map.event_state.phase=="overnight" and map.travel.paused and WorldCalendar.current_day(map.loadout.calendar)==evening,"fade blocks duplicate input before midnight")
	await create_timer(0.95).timeout
	var cover: ColorRect = map.get_node_or_null("ResidenceOvernight")
	check(is_instance_valid(cover) and is_equal_approx(cover.modulate.a,1.0) and cover.get_child_count()==1 and cover.get_child(0).text=="次日清晨","morning caption on black")
	check(WorldCalendar.current_day(map.loadout.calendar)==evening+1 and Departure.story(map.loadout).letters_day==evening,"exactly one day at full black")
	check(WorldCalendar.current_day(disk().calendar)==evening+1 and disk().quests[Departure.ID].reward_pending and "letters" not in disk().quests[Departure.ID].done,"dawn is saved together with the pending experience")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output+"/05-dawn.png")==OK,"saved dawn")
	await create_timer(1.6).timeout
	check(not controller.document.visible and map.reward_dialog.visible and map.reward_dialog.card.entry.quantity==50 and map.travel.paused,"the dawn reward awaits confirmation")
	check(MapLoadoutStore.load_into(map.loadout,path).is_empty() and map.loadout.growth==baseline.growth,"loading dawn does not grant experience")
	map._accept_reward()
	check(not map.event_state.is_active() and WorldCalendar.current_day(map.loadout.calendar)==evening+1,"confirm without spending another day")
	check("letters" in disk().quests[Departure.ID].done and disk().growth.experience==baseline.growth.experience+50,"one save for completion and experience")
	check(disk().narrative.chronicles["base.chronicle.two_letters"].completed_day==evening,"the chronicle preserves the date the letters were written")
	check(not map.has_node("ResidenceOvernight") and not map.travel.paused and map.travel.current_node_id==HOUSE and map.travel.mode=="idle","awake at the residence")
	var sign: Sprite2D = map.mountain_side_controller.signs.entries[HOUSE].overlay
	check(is_instance_valid(sign) and sign.visible and sign.get_meta("optional",false),"yellow Shen visit sign replaces the main sign")
	check(sign.position.is_equal_approx(quest_sign_position),"yellow sign stays at the shared quest sign position")
	check(WorldCalendar.current_day(map.player_status.calendar_record)==evening+1,"header date is refreshed")
	await capture("06-residence")
	check(Departure.display_entry(map.loadout,{}).stage_id=="completed","main four completes")
	check(map.loadout.narrative.flags.get(Departure.COMPLETED_FLAG,false),"prologue completed fact")
	check(Departure.marker_points(map.loadout,SECT).is_empty() and QuestTracking.targets(Departure.display_entry(map.loadout,{})).is_empty(),"completion clears markers and objectives")
	check(not map.qinglan_departure_controller.try_arrival(HOUSE),"letters do not replay")
	check(map.loadout.growth==baseline.growth.merged({"experience":baseline.growth.experience+50},true) and map.loadout.snapshot().owned_units==baseline.owned_units and map.loadout.spirit_stones==baseline.spirit_stones,"completion adds only quest experience")
	for id: String in baseline.quests:
		if id!=Departure.ID: check(map.loadout.quests[id]==baseline.quests[id],"other quest remains "+id)
	check(map.loadout.narrative.npcs==baseline.narrative.npcs,"remote NPC knowledge unchanged")
	await click_at_position(map.map_to_screen(map.travel.node_positions[HOUSE]))
	check(map.mountain_side_controller.revisit_options,"clicking the occupied node on waking opens the door menu")
	await click_document(map.mountain_side_controller.choices.get_child(0))
	check(map.event_state.phase=="rest","home service remains after ending")
	map._cancel_rest()
	map = await reload_map(map)
	check(Departure.display_entry(map.loadout,{}).stage_id=="completed" and WorldCalendar.current_day(map.loadout.calendar)==evening+1,"reload cannot spend another day")
	check(not map.event_state.is_active(),"Shen waits for a deliberate click")
	await click_at_position(map.map_to_screen(map.travel.node_positions[HOUSE]))
	check(map.mountain_side_controller.revisit_options,"clicking the residence node after reload opens the door menu")
	await click_document(map.mountain_side_controller.choices.get_child(1))
	check(MountainSideQuests.story(map.loadout,MountainSideQuests.SHEN).active=="invite","choosing to open the door starts Shen's invitation")
	await create_timer(MapEventPicture.FADE_IN_SECONDS+0.2).timeout
	check(map.dialogue.picture.requested_visible and map.dialogue.picture.is_visible_in_tree(),"opening the door reveals Shen at the residence")
	print("QINGLAN EXPLORATION: %d checks; %d failures"%[checks,failures])
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
