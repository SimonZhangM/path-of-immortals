extends "res://tests/qingheyuan_tests.gd"
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const ROAD := "base.map.quyu.qinglanshandao"
const SECT := "base.map.quyu.qinglanzong"
const GATE_POINT := ROAD+".point.n22"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "user://qinglan-gate/run-%d"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/session.json"
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1920,1080)
	var road := await boot("qinglanshandao",GATE_POINT)
	if not road.startup_error.is_empty(): quit(1); return
	road.activate_location()
	check(Departure.configuration_error().is_empty(),"gate dialogue configuration valid")
	var original: Dictionary = road.loadout.snapshot()
	check(road._try_open_exit(GATE_POINT) and road.exit_dialog.confirm_button.disabled,"unprepared visitor gets locked transfer explanation")
	await road._complete_exit()
	check(find_map(SECT)==null and road.loadout.snapshot()==original,"direct completion cannot bypass permission")
	road._cancel_exit()
	var fixture: Dictionary = original.duplicate(true)
	fixture.growth.realm = 1
	var saved := Departure.initial()
	saved.accepted_location = Departure.data.accepted_location
	saved.done = ["mother","pharmacy","clinic","outpost"]
	saved.token_received = true
	saved.dialogue_revision = 9
	fixture.quests[Departure.ID] = saved
	check(road.loadout.restore(fixture).is_empty(),"old four-conversation save loads unchanged")
	check(Departure.has_town_token(road.loadout) and not Departure.town_cleared(road.loadout) and Departure.arrival(road.loadout,ROAD,GATE_POINT).is_empty(),"uninspected pass cannot skip the town guard")
	saved.done.append("road_departure")
	check(road.loadout.restore(fixture).is_empty() and Departure.town_cleared(road.loadout),"legacy traveller who already walked up the mountain keeps permission")
	check(Departure.display_entry(road.loadout,{}).stage_id=="road","legacy traveller remains on travel stage")
	check(QuestTracking.targets(Departure.display_entry(road.loadout,{}))[0].point_id==GATE_POINT,"travel objective targets actual exit")
	var untouched: Dictionary = road.loadout.snapshot()
	check(not Departure.command(road.loadout,output+"/missing/fail.json","begin","gate").is_empty() and road.loadout.snapshot()==untouched,"failed begin save does not record arrival")
	place(road,ROAD+".point.n21")
	check(Departure.command(road.loadout,save_path,"begin","gate")!="","cannot begin away from gate")
	# Arrival gives the story first refusal before the transfer dialog.
	place(road,GATE_POINT)
	road._on_node_arrived(GATE_POINT)
	check(Departure.story(road.loadout).active=="gate" and not road.is_exit_open(),"arrival starts 4-6 before exit modal")
	check(road.travel.paused and road.dialogue.speaker_name.text=="守门弟子","guard speaks and movement pauses")
	check(road.dialogue.portrait.visible and road.dialogue.portrait.texture.atlas.resource_path=="res://assets/ui-portrait-npc-shanmenzhishou.webp","guard uses the approved 502px portrait")
	check(Departure.story(road.loadout).done.has("mountain_gate") and not Departure.story(road.loadout).done.has("gate"),"arrival and permission are separate")
	await capture("guard-dialogue")
	road._advance_dialogue()
	await settle()
	check(not road.dialogue.text_label.get_parsed_text().contains("{player.full_name}"),"player name substituted")
	road.queue_free()
	await settle()
	road = await boot("qinglanshandao",GATE_POINT)
	road.activate_location()
	await settle()
	check(Departure.story(road.loadout).line==1 and road.event_state.is_active() and not road.is_exit_open(),"mid-dialogue save resumes exact line before transfer")
	while Departure.story(road.loadout).line<Departure.data.scenes.gate.lines.size()-1: road._advance_dialogue()
	var before: Dictionary = road.loadout.snapshot()
	check(not Departure.command(road.loadout,output+"/missing/fail.json","advance").is_empty() and road.loadout.snapshot()==before,"failed final save cannot grant gate permission")
	road._advance_dialogue()
	check(Departure.story(road.loadout).done.has("gate") and road.loadout.narrative.flags.get(Departure.GATE_FLAG,false),"final line commits gate permission")
	check(road.is_exit_open() and not road.exit_dialog.confirm_button.disabled,"permission opens normal confirmable transfer")
	check(not road.loadout.narrative.flags.get("base.story.qinglan.joined",false) and Departure.display_entry(road.loadout,{}).stage_id=="gate_passed","permission is not sect membership or quest completion")
	check(MountainSideQuests.available(road.loadout,MountainSideQuests.PARCEL) and MountainSideQuests.available(road.loadout,MountainSideQuests.MARKS),"additional gate steps retain mountain side quest prerequisites")
	check(Departure.display_entry(road.loadout,{}).objectives.back().text=="入宗后与沈砚舟会合","tracker retains next story objective after permission")
	await capture("gate-transfer")
	road._cancel_exit()
	check(Departure.story(road.loadout).active.is_empty() and not road.travel.paused,"cancel keeps permission and restores movement")
	check(road._try_open_exit(GATE_POINT) and not road.event_state.is_active(),"repeat gate click opens transfer without replay")
	await road._complete_exit()
	await settle()
	var sect := find_map(SECT)
	check(sect!=null,"actual transfer enters sect")
	if sect==null: quit(1); return
	check(sect.travel.current_node_id==SECT+".point.n01" and not sect.is_exit_open(),"sect arrival at N01 without bounce")
	var returned := await transfer(sect,SECT+".point.n01",ROAD,GATE_POINT)
	if returned==null: quit(1); return
	check(Departure.story(returned.loadout).done.count("gate")==1 and Departure.arrival(returned.loadout,ROAD,GATE_POINT).is_empty(),"return preserves one-time permission without replay")
	check(returned._try_open_exit(GATE_POINT) and not returned.exit_dialog.confirm_button.disabled,"permission survives transfer and save reload")
	returned._cancel_exit()
	var invalid := Departure.story(returned.loadout).duplicate(true)
	invalid.done.erase("clinic")
	check(not Departure.valid(invalid),"reject gate completion lacking prerequisites")
	invalid = Departure.initial()
	invalid.accepted_location = Departure.data.accepted_location
	invalid.done = ["mother","pharmacy","clinic","outpost","gate"]
	invalid.token_received = true
	check(not Departure.valid(invalid),"reject permission without arrival")
	var result := {"checks":checks,"failures":failures,"output":output}
	FileAccess.open(output+"/validation.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("QINGLAN_GATE "+JSON.stringify(result))
	returned.queue_free()
	quit(1 if failures else 0)
