extends "res://tests/river_quest_tests.gd"
const Q = preload("res://scripts/quests/mountain_side_quests.gd")

func finish_side(id: String, accept := true) -> void:
	var count := 0
	while not Q.story(state,id).active.is_empty() and count<90:
		if Q.story(state,id).reward_pending:
			if not accept: break
			map._accept_reward()
		else: map._advance_dialogue()
		count += 1
	check(count<90,"side dialogue terminates: "+id)

func isolated_command(id: String, action: String, key := "", save_path := "") -> String:
	return Q.command(state,path if save_path.is_empty() else save_path,id,action,key)

func side_entry(id: String) -> Dictionary:
	for entry: Dictionary in QuestTracking.entries(state):
		if entry.id==id: return entry
	return {}

func verify_pending_transfer(id: String) -> void:
	var pending := state.snapshot()
	var saved: Dictionary = pending.quests[id]
	var key: String = saved.active
	check(saved.reward_pending and Q.valid(id,saved),"valid confirmation at "+key)
	var bad := pending.duplicate(true)
	var record: Dictionary = bad.quests[id]
	record.reward_pending = false
	check(Q.valid(id,record),"can resume before confirmation at "+key)
	record.transfers.append(key)
	check(not state.restore(bad).is_empty() and state.snapshot()==pending,"reject receipt on transfer line at "+key)
	if record.line>0:
		record.line = 0
		check(not Q.valid(id,record),"reject early receipt at "+key)

func verify_shore_commit() -> void:
	var shore: String = state.map_location.point_id
	var neighbor: String = map.definition.id+".point.n31"
	state.changed.connect(func(): state.set_map_location(map.definition.id,neighbor),CONNECT_ONE_SHOT)
	map._advance_dialogue()
	var committed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var quick: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Slots.quick_path()))
	check(committed.map_location.point_id==shore and quick.map_location.point_id==shore and quick.quests[Q.MARKS].line==1,"both files reflect the committed shore line")
	check(state.map_location.point_id==neighbor and map._saved_loadout_revision!=state.revision,"later listener movement remains dirty")
	check(map._save_loadout()=="" and JSON.parse_string(FileAccess.get_file_as_string(path)).map_location.point_id==neighbor,"next save includes listener movement")
	check(state.restore(committed)=="" and map._save_loadout(true)=="","resume committed shore scene")

func run() -> void:
	create_timer(240).timeout.connect(func(): quit(2))
	directory = "res://artifacts/mountain-sides-20261119/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"quick_save":true,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,RiverQuest.TOWN,6)
	await switch_to("qingshizhen",6)
	if not map.startup_error.is_empty(): quit(1); return
	check(Q.configuration_error().is_empty(),"all dialogue and transfer data valid")
	check(not Q.available(state,Q.PARCEL) and not Q.available(state,Q.NAME),"initial side gates locked")
	var legacy := state.snapshot()
	for id: String in Q.IDS: legacy.quests.erase(id)
	check(state.restore(legacy).is_empty(),"legacy save adds three untouched states")
	for id: String in Q.IDS: check(Q.story(state,id)==Q.initial(),"no invented progress "+id)
	var fixture := state.snapshot()
	for goal: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	fixture.quests[HomecomingQuest.ID].accepted_location = HomecomingQuest.data.shop.map_id
	fixture.quests[HomecomingQuest.ID].letter_received = true
	fixture.quests[HomecomingQuest.ID].home_reunited = true
	fixture.quests[HomecomingQuest.ID].guidance_completed = true
	fixture.quests[HomecomingQuest.ID].motive = "help"
	fixture.quests[QinglanDepartureQuest.ID].accepted_location = QinglanDepartureQuest.data.accepted_location
	fixture.quests[QinglanDepartureQuest.ID].done = ["mother","outpost"]
	fixture.quests[QinglanDepartureQuest.ID].token_received = true
	check(state.restore(fixture).is_empty(),"token-only fixture")
	check(Q.available(state,Q.NAME) and not Q.available(state,Q.PARCEL),"borrowed name opens with token before other farewells")
	fixture = state.snapshot()
	fixture.quests[QinglanDepartureQuest.ID].done = ["mother","outpost","pharmacy","clinic"]
	check(state.restore(fixture).is_empty(),"mountain-open fixture")
	check(MapLoadoutStore.save(state,path).is_empty(),"save fixture")
	var main_track: Array = state.quest_tracking.ids.duplicate()
	arrive(6)
	check(Q.story(state,Q.PARCEL).active=="intro","north street arrival starts father dialogue")
	finish_side(Q.PARCEL)
	check(state.quest_tracking.ids==main_track,"optional quest does not steal main tracking")
	await switch_to("qinglanshandao",25)
	check(Q.story(state,Q.PARCEL).active=="meet","cross-map son dialogue starts")
	check(map.dialogue.picture.visible,"son illustration shown")
	map._advance_dialogue()
	await switch_to("qinglanshandao",25)
	check(Q.story(state,Q.PARCEL).line==1,"saved son cursor resumes")
	await shot("parcel-son")
	finish_side(Q.PARCEL)
	check(side_entry(Q.PARCEL).summary==Q.data.quests[Q.PARCEL].report_summary,"report before receiving parcel")
	await switch_to("qingshizhen",6)
	finish_side(Q.PARCEL,false)
	check(Q.story(state,Q.PARCEL).reward_pending,"parcel waits for actual receipt")
	verify_pending_transfer(Q.PARCEL)
	var before := state.snapshot()
	check(not isolated_command(Q.PARCEL,"accept","",directory+"missing/file.json").is_empty(),"failed parcel save reported")
	check(state.snapshot()==before,"save failure preserves inventory and cursor")
	map._accept_reward()
	check(not Q.parcel_unit(state).is_empty() and "parcel" in Q.story(state,Q.PARCEL).done,"parcel actually granted")
	check(side_entry(Q.PARCEL).summary==Q.data.quests[Q.PARCEL].parcel_summary,"parcel delivery after receipt")
	# Simulate an older save with the parcel displaced before the first visit.
	var parcel_id := Q.parcel_unit(state)
	var warehouse: String = state.warehouse_rules.keys()[0]
	var displaced := state.snapshot()
	displaced.warehouses = {warehouse:{parcel_id:Q.data.quests[Q.PARCEL].item_id}}
	check(state.restore(displaced)=="" and MapLoadoutStore.save(state,path)=="","save displaced parcel")
	await switch_to("qinglanshandao",25)
	var written: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)).quests[Q.PARCEL]
	check(written.active=="deliver" and written.line==0 and not written.reward_pending and written.transfers==["parcel"],"first visit saves only cursor")
	check(map.dialogue.text_label.get_parsed_text()==Q.MISSING_PARCEL and not map.dialogue.picture.visible,"first visit shows no handover")
	var stamp := FileAccess.get_sha256(path)
	var blocked := state.snapshot()
	map._advance_dialogue()
	await settle()
	check(not map.event_state.is_active() and not map.travel.paused and blocked==state.snapshot() and stamp==FileAccess.get_sha256(path),"dismiss without changes")
	check(state.transfer_warehouse(warehouse,Q.data.quests[Q.PARCEL].item_id,true)=="" and Q.parcel_unit(state)==parcel_id,"return same unit")
	check(MapLoadoutStore.save(state,path)=="","save recovery")
	await switch_to("qinglanshandao",25)
	finish_side(Q.PARCEL,false)
	check(not Q.completed(state,Q.PARCEL),"no completion before handover")
	var unit := Q.parcel_unit(state)
	verify_pending_transfer(Q.PARCEL)
	var with_parcel := state.snapshot()
	var missing := with_parcel.duplicate(true)
	missing.owned_units.erase(unit)
	check(state.restore(missing).is_empty(),"missing carried parcel fixture")
	check(not isolated_command(Q.PARCEL,"accept").is_empty(),"cannot deliver absent parcel")
	check(state.restore(with_parcel).is_empty(),"restore parcel")
	finish_side(Q.PARCEL)
	check(Q.completed(state,Q.PARCEL) and Q.parcel_unit(state).is_empty(),"handover consumes parcel and completes after thanks")
	var settled := state.snapshot()
	check(isolated_command(Q.PARCEL,"accept").is_empty() and state.snapshot()==settled,"repeat parcel confirmation is inert")
	await switch_to("qingshizhen",34)
	check(Q.story(state,Q.NAME).active=="intro","alley starts after token")
	finish_side(Q.NAME)
	check(side_entry(Q.NAME).people.any(func(person): return person.name=="青年"), "journal does not reveal the young man before his introduction")
	arrive(1)
	check(Q.story(state,Q.NAME).active=="help","outpost help precedes shop")
	await shot("yunshu-help")
	finish_side(Q.NAME)
	check(Q.xie_away(state),"Yunshu absent until snack ending")
	check(map._try_start_event(map.travel.current_node_id,"click",true),"shop stays available while Gu watches")
	check(map.shop_dialog.conversation_view==null and map.shop_dialog.conversation_tab.visible and map.shop_dialog.conversation_tab.disabled,"no duplicate Yunshu counter conversation")
	await shot("gu-counter")
	map._close_shop()
	arrive(34)
	finish_side(Q.NAME,false)
	verify_pending_transfer(Q.NAME)
	var coins := state.spirit_stones
	check(Q.story(state,Q.NAME).reward_pending,"gratitude has its own receipt")
	check(Q.reward_record(state,Q.NAME).quantity==6,"gratitude preview shows six coins")
	map._accept_reward()
	check(state.spirit_stones==coins+6,"gratitude grants exactly six coins")
	var after_reward := state.snapshot()
	check(isolated_command(Q.NAME,"accept").is_empty() and state.snapshot()==after_reward,"repeat gift does not mint coins")
	finish_side(Q.NAME)
	check(side_entry(Q.NAME).people.any(func(person): return person.name=="陆行远"), "journal names him after confrontation")
	arrive(9)
	finish_side(Q.NAME,false)
	check(Q.transfer_kind(state,Q.NAME)=="spend_coins","snacks have separate payment")
	verify_pending_transfer(Q.NAME)
	var payable := state.snapshot()
	var poor := payable.duplicate(true)
	poor.spirit_stones = 0
	check(state.restore(poor).is_empty(),"zero-wallet fixture")
	check(isolated_command(Q.NAME,"accept").is_empty() and state.spirit_stones==0 and "snacks" in Q.story(state,Q.NAME).sponsored_transfers,"no funds selects Xie treat without deduction")
	map.mountain_side_controller.present()
	check(map.reward_dialog.canvas.get_children().filter(func(child): return child is BaseButton and child.visible).size()==1,"no snack deferral")
	check(state.restore(payable).is_empty(),"restore payable receipt")
	map.mountain_side_controller.present()
	await shot("snack-payment")
	map._accept_reward()
	check(state.spirit_stones==coins+5,"snack consumes exactly one coin")
	await switch_to("qingshizhen",9)
	check(not Q.story(state,Q.NAME).reward_pending,"reload after payment does not charge twice")
	finish_side(Q.NAME)
	check(Q.completed(state,Q.NAME) and not Q.xie_away(state),"snacks complete and restore counter presence")
	await switch_to("qinglanshandao",26)
	check(Q.story(state,Q.MARKS).active=="intro" and not Q.story(state,Q.MARKS).unmet,"Xu is already a village acquaintance")
	finish_side(Q.MARKS)
	check(Q.story(state,Q.MARKS).records.landing.status=="observed","discovery does not invent interpretation")
	await switch_to("baishacun",14)
	check(Q.story(state,Q.MARKS).active=="explain" and not Q.story(state,Q.MARKS).unmet,"mark discussion does not require the unrelated fishing quest")
	finish_side(Q.MARKS)
	check(Q.story(state,Q.MARKS).records.landing.status=="interpreted","Xu decodes landing only")
	var partial := state.snapshot()
	partial.quests[Q.MARKS].records.landing.status = "observed"
	check(state.restore(partial)=="" and Q.story(state,Q.MARKS).records.landing.status=="interpreted","legacy explanation restores landing only")
	# Xu can also start the net errand at this dock. Don't teleport away with
	# its opening still on screen and then resume it over the volume's ending.
	await settle()
	for i in FishingNetQuest.data.scenes.intro.lines.size():
		if FishingNetQuest.story(state).active!="intro": break
		map._advance_dialogue()
	check(FishingNetQuest.story(state).active.is_empty(),"finish any queued dock conversation before leaving")
	await switch_to("qinglanshandao",32)
	verify_shore_commit()
	finish_side(Q.MARKS)
	check(Q.story(state,Q.MARKS).records.has("return") and not Q.story(state,Q.MARKS).records.has("tide"),"shore-first order supported")
	var premature := state.snapshot()
	premature.quests[Q.MARKS].records["return"].status = "interpreted"
	check(not state.restore(premature).is_empty(),"cannot decode shore before compilation")
	arrive(33)
	check(Q.story(state,Q.MARKS).active=="mine","mine observation bound to new N33")
	await shot("mine-mark")
	finish_side(Q.MARKS)
	check(Q.story(state,Q.MARKS).records.size()==3,"three unique records")
	check(Q.interaction(state,map.definition.id,map.definition.id+".point.n32").is_empty(),"revisit cannot increment record")
	check(Q.interaction(state,map.definition.id,map.definition.id+".point.n30").is_empty() and Q.interaction(state,map.definition.id,map.definition.id+".point.n31").is_empty(),"mine and chest remain independent")
	await switch_to("baishacun",14)
	check(Q.story(state,Q.MARKS).variant=="help" and "担架" in str(Q.current_event(state,Q.MARKS).lines),"first page remembers the river rescue")
	finish_side(Q.MARKS)
	check(Q.completed(state,Q.MARKS),"local record story complete")
	var old_volume: Dictionary = JSON.parse_string(JSON.stringify(state.snapshot()))
	for row: Dictionary in old_volume.quests[Q.MARKS].records.values(): row.status = "observed"
	check(state.restore(old_volume).is_empty(),"recover existing observations in completed volume")
	for row: Dictionary in Q.story(state,Q.MARKS).records.values():
		check(row.status=="interpreted" and row.observed_at is int,"decoded record retains an integer day")
	var journal := {}
	for entry: Dictionary in QuestTracking.entries(state):
		if entry.id==Q.JOURNAL: journal = entry
	check(journal.objectives.map(func(row): return row.id)==["landing","tide","return","explore"] and not journal.objectives[-1].completed, "volume order and open exploration")
	check(not journal.is_empty() and journal.stage_id=="ongoing","long-term task stays open")
	check("已记录3处，已解读3处" in journal.introductions.ongoing,"journal preserves decoded counts")
	check(not "%" in journal.introductions.ongoing,"no invented world total")
	# The map header stays locked until the final illustration has faded out.
	if map.dialogue.picture.visible and not map.dialogue.picture.requested_visible: await map.dialogue.picture.dismissed
	await process_frame
	map.set_task_open(true)
	if not map.is_task_open():
		check(false,"journal unavailable after volume completion")
		quit(1)
		return
	map.task_screen.task_list.select_task(Q.JOURNAL)
	await shot("ongoing-journal")
	map.task_screen.task_list.select_task(Q.NAME)
	await shot("completed-borrowed-name")
	map.set_task_open(false)
	var invalid := state.snapshot()
	invalid.quests[Q.MARKS].done.append("mine")
	check(not state.restore(invalid).is_empty(),"duplicate stage rejected")
	invalid = state.snapshot()
	invalid.quests[Q.MARKS].records.erase("landing")
	check(not state.restore(invalid).is_empty(),"missing first record rejected")
	check(state.restore(JSON.parse_string(JSON.stringify(state.snapshot()))).is_empty(),"final JSON snapshot round-trip")
	Meta.stop()
	map.deactivate_location()
	map.free()
	print("Mountain side quests: %d checks, %d failures; artifacts: %s"%[checks,failures,directory])
	quit(1 if failures else 0)
