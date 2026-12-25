extends "res://tests/qingheyuan_tests.gd"
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const SECT := "base.map.quyu.qinglanzong"
const SPECS := [["fangzhili","n07"],["peizhaoheng","n19"],["wenjianxi","n20"]]

func click(control: Control) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await settle()

func finish_chat(dialog: MapClinicDialog) -> void:
	for i in 30:
		if not dialog._view.get("can_continue",false):
			dialog.request_continue()
			await settle()
			return
		dialog.request_continue()
		await settle()
	check(false,"finite conversation")

func canonical(value: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(value))

func check_late_visits() -> void:
	var cases := [
		["chengsuning", "overview", 2, "宗里地方多"],
		["fangzhili", "life", 1, "沈堂主，平日在宗里"],
		["peizhaoheng", "rules", 1, "平日在宗里"],
		["yesongnian", "", 0, "是想跟我说说话吧"],
	]
	for item: Array in cases:
		var library := NpcDialogueLibrary.new()
		check(library.load_file("res://data/dialogues/%s.json" % item[0]) == "", "late visit library")
		var narrative := DialogueJournal.initial()
		narrative.flags = {"base.story.qinglan.joined": true, "base.story.qinglan.first_town_return": true,
			"base.story.qinglanchujie.pharmacy_done": true, "base.story.qinglanchujie.residence_settled": true}
		narrative.milestone_days = {"base.story.qinglan.joined": 12}
		var day := 1093
		check(DialogueJournal.visit(narrative, library, day) == "", "first visit three years later")
		DialogueGreetings.arrive(narrative, library, {}, day)
		var npc: Dictionary = narrative.npcs[library.definition.id]
		for i in int(item[2]) + 1:
			var sid: String = library.definition.welcome
			if i > 0:
				sid = DialogueJournal.next_segment(narrative, library, item[1], {}, day)
				check(not sid.is_empty() and DialogueJournal.select(narrative, library, item[1], day, {}) == "", "late topic " + sid)
			for step in 50:
				if sid in npc.done: break
				DialogueJournal.advance(narrative, library, day)
			check(sid in npc.done, "late visit completes " + sid)
		var restored := DialogueJournal.normalized(JSON.parse_string(JSON.stringify(narrative)))
		var rows: Array = DialogueJournal.view(restored, library, {}, day + 360).rows
		check(rows.any(func(row): return item[3] in row.text), "history retains neutral greeting " + item[0])
		for phrase in ["刚入门", "才入门", "初来宗里", "事事赶着做完"]:
			check(not rows.any(func(row): return phrase in row.text), "no stale assumption " + phrase)

func run() -> void:
	check_late_visits()
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglan-hall-chats-20261123"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var map := await boot("qinglanzong",SECT+".point.n19")
	current_scene = map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	var before: Dictionary = canonical(map.loadout.snapshot())
	for spec: Array in SPECS:
		var slug: String = spec[0]
		var point: String = SECT+".point."+spec[1]
		place(map,point)
		check(map._try_start_event(point,"click",true),"hall opens "+slug)
		var dialog: MapClinicDialog = map.clinic_dialog
		check(map.event_state.phase=="clinic" and dialog.visible,"shared dialogue view opens "+slug)
		check(dialog.library.definition.id=="base.npc."+slug,"independent NPC library "+slug)
		check(not dialog.treatment_tab.visible and not dialog.conversation_tab.visible and not dialog.herb_quest_button.visible,"chat only; no unrelated service tabs")
		check(dialog.illustration.texture.resource_path==map.event_state.active_event().presentation.illustration and dialog.illustration.get_rect().is_equal_approx(Rect2(44,50,747 * dialog.illustration.texture.get_size().aspect(),747)),"authored hall interior in shared frame")
		if slug!="fangzhili": check(load(dialog.library.definition.portrait).get_image().has_mipmaps(),"new portrait has mipmaps")
		check(dialog.library.segments.size()==4 and dialog.library.topics.size()==3,"welcome and three short topics")
		for segment: Dictionary in dialog.library.segments.values():
			for line: Dictionary in segment.lines:
				if line.text.begins_with("（"): check(line.speaker=="player","observation is player narration")
		await finish_chat(dialog)
		for i in 3:
			var button: Button = dialog.topic_buttons[i]
			check(button.visible and button.get_node("TopicFrame").visible,"three bottom shop-style topic buttons")
			await click(button)
			check(dialog._view.selected==dialog.library.definition.topics[i].id,"actual mouse selects topic "+str(i))
			await finish_chat(dialog)
			if i==2: await capture(slug+"-chat")
		var npc: String = dialog.library.definition.id
		check(map.loadout.narrative.npcs[npc].done.size()==4,"all short dialogues persisted "+slug)
		var story_before: Dictionary = map.loadout.narrative.npcs[npc].duplicate(true)
		await click(dialog.leave_button)
		check(not map.event_state.is_active() and not dialog.visible,"leave returns to map")
		check(map._try_start_event(point,"click",true),"hall can be revisited")
		check(map.loadout.narrative.npcs[npc].done==story_before.done,"revisit preserves read history")
		map._close_clinic()
	var after: Dictionary = canonical(map.loadout.snapshot())
	for key: String in ["quests","owned_units","spirit_stones","growth","calendar"]:
		check(after[key]==before[key],"chat changes no gameplay resource or quest: "+key)
	check(MapLoadoutStore.load_into(map.loadout,save_path).is_empty(),"three NPC histories reload from disk")
	for spec: Array in SPECS:
		check(map.loadout.narrative.npcs["base.npc."+spec[0]].done.size()==4,"independent history survives disk reload")
	# Mid-topic persistence and failed-write rollback through the actual panel controller.
	var raw: Dictionary = map.loadout.snapshot()
	raw.narrative.npcs.erase("base.npc.peizhaoheng")
	check(map.loadout.restore(raw).is_empty(),"fresh isolated Pei conversation")
	place(map,SECT+".point.n19")
	map._try_start_event(map.travel.current_node_id,"click",true)
	await finish_chat(map.clinic_dialog)
	await click(map.clinic_dialog.topic_buttons[1])
	map.clinic_dialog.request_continue()
	var saved_journal: Dictionary = map.loadout.narrative.npcs["base.npc.peizhaoheng"].duplicate(true)
	map._close_clinic()
	check(MapLoadoutStore.load_into(map.loadout,save_path).is_empty(),"mid-topic disk reload")
	map._try_start_event(map.travel.current_node_id,"click",true)
	check(canonical(map.loadout.narrative.npcs["base.npc.peizhaoheng"].seen)==canonical(saved_journal.seen),"visit does not lose partially read lines")
	check(map.clinic_dialog._view.selected=="disputes","reopen directly resumes the active topic")
	check(map.clinic_dialog._view.can_continue,"failure fixture has an unread line")
	var blocker := FileAccess.open(output+"/blocked",FileAccess.WRITE)
	blocker.store_string("isolated"); blocker.close()
	var old_path: String = map.inventory_save_path
	map.inventory_save_path = output+"/blocked/child.json"
	var failed_before: Dictionary = map.loadout.snapshot()
	map.clinic_dialog.request_continue()
	check(map.loadout.snapshot()==failed_before,"failed write preserves prior conversation")
	map.inventory_save_path = old_path
	map._close_clinic()
	# 4-10 must take priority over routine Fang chat at the same hall.
	raw = map.loadout.snapshot()
	var saved := Departure.initial()
	saved.accepted_location = Departure.data.accepted_location
	saved.token_received = true
	saved.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed"]
	raw.quests[Departure.ID]=saved
	check(map.loadout.restore(raw).is_empty(),"eligible 4-10 fixture")
	place(map,SECT+".point.n07")
	check(map._try_start_event(map.travel.current_node_id,"click",true),"hall click starts main quest")
	check(Departure.story(map.loadout).active=="registration" and not map.clinic_dialog.visible,"main registration takes priority")
	for i in Departure.data.scenes.registration.lines.size()+1:
		if Departure.story(map.loadout).active.is_empty(): break
		map._advance_dialogue()
	map.travel.stop_at_current_node()
	place(map,SECT+".point.n07")
	raw=map.loadout.snapshot()
	raw.narrative.npcs.erase("base.npc.fangzhili")
	map.loadout.restore(raw)
	check(map._try_start_event(map.travel.current_node_id,"click",true),"registered Fang chat becomes available")
	check(map.event_state.phase=="clinic" and str(map.clinic_dialog._view.rows).contains("手续已经办妥"),"Fang uses known registration branch")
	map._close_clinic()
	print("QINGLAN HALL CHATS: %d checks; %d failures" % [checks,failures])
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
