extends "res://tests/qingheyuan_tests.gd"

const NPC := "base.npc.fangzhili_mission"
const P := "base.dialogue.fangzhili_mission."
const POINT := "base.map.quyu.qinglanzong.point.n18"

func canonical(value: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(value))

func click(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await settle()

func finish_ui(dialog: MapClinicDialog) -> void:
	for i in 30:
		var more: bool = dialog._view.get("can_continue", false)
		dialog.request_continue()
		await settle()
		if not more: return
	check(false, "finite conversation")

func finish_model(n: Dictionary, lib: NpcDialogueLibrary) -> void:
	for i in 30:
		if not DialogueJournal.view(n, lib, {}).can_continue: return
		check(DialogueJournal.advance(n, lib, 0).is_empty(), "advance narrative")
	check(false, "finite model dialogue")

const THIRD := P+"chat.03"
const HEARD := "base.story.fangzhili_mission.delivery_heard"

func history_checks(seed: Dictionary, lib: NpcDialogueLibrary) -> void:
	for legacy in [true,false]:
		var progress := seed.duplicate(true)
		for pos in 11:
			if pos==1:
				DialogueJournal.select(progress,lib,"chat",0,{})
				if legacy: progress.npcs[NPC].variants.erase(THIRD)
			elif pos>1:
				DialogueJournal.advance(progress,lib,0)
			var n := DialogueJournal.normalized(canonical(progress))
			var npc: Dictionary = n.npcs[NPC]
			var delivery: bool = not legacy or pos==0
			check(lib.journal_error(npc).is_empty() and npc.seen.get(THIRD,0)==pos, "restore third story at %d"%pos)
			check(n.flags.has(HEARD)==(delivery and pos==10), "no early knowledge")
			check(DialogueJournal.select(n,lib,"chat",0,{}).is_empty(), "resume or review third story")
			finish_model(n,lib)
			var rows: Array = DialogueJournal.view(n,lib,{}).rows.filter(func(row): return row.segment_id==THIRD)
			var segment: Dictionary = lib.segments[THIRD]
			var expected: Array = segment.variants[0].lines if delivery else segment.lines
			check(rows.map(func(row): return row.text)==expected.map(func(row): return row.text), "all ten lines keep the original story")
			check(n.flags.has(HEARD)==delivery and npc.variants.get(THIRD,"")==("delivery" if delivery else ""), "ending matches the recorded variant")
			for suffix in ["04","04_delivery"]:
				var entry: Dictionary = lib.definition.greetings.entries[P+"greeting.daily."+suffix]
				check(DialogueConditions.eligible(n,entry,NPC)==(delivery==(suffix=="04_delivery")), "only heard story enters greeting rotation")

func save_checks(state: MapLoadoutState, lib: NpcDialogueLibrary) -> void:
	var probe: MapLoadoutState = MapLoadoutStore.candidate(state).state
	var n := probe.narrative
	DialogueJournal.visit(n,lib,0)
	finish_model(n,lib)
	for i in 2:
		DialogueJournal.select(n,lib,"chat",0,{})
		finish_model(n,lib)
	var path := save_path+".delivery"
	for action in ["select","advance"]:
		if action=="advance":
			for i in 8: DialogueJournal.advance(probe.narrative,lib,0)
		var before := probe.snapshot()
		check(MapLoadoutStore.save(probe,path).is_empty(), "save prior progress")
		var stamp := FileAccess.get_sha256(path)
		check(not NpcDialogueActions.command(probe,lib,action,path+"/blocked","chat").is_empty(), "blocked first or final line")
		check(probe.snapshot()==before and FileAccess.get_sha256(path)==stamp and not probe.narrative.flags.has(HEARD), "failed save publishes nothing")
		check(NpcDialogueActions.command(probe,lib,action,path,"chat").is_empty() and MapLoadoutStore.load_into(probe,path).is_empty(), "retry and reload")
		check(probe.narrative.npcs[NPC].variants.get(THIRD)=="delivery" and probe.narrative.flags.has(HEARD)==(action=="advance"), "only the saved last line records delivery")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/fangzhili-mission-dialogue-20261124"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var lib := NpcDialogueLibrary.new()
	var error := lib.load_file("res://data/dialogues/fangzhili_mission.json")
	check(error.is_empty(), "valid steward library: "+error)
	if not error.is_empty(): quit(1); return
	check((load(lib.definition.portrait) as Texture2D).get_image().has_mipmaps(), "restored original portrait mipmaps")
	var n := DialogueJournal.initial()
	n.identity = {"surname":"欧阳","given_name":"明月"}
	var old_lib := NpcDialogueLibrary.new()
	check(old_lib.load_file("res://data/dialogues/fangzhili.json").is_empty(), "legacy Shen library still loads")
	check(old_lib.definition.name=="沈知州" and old_lib.definition.portrait=="res://assets/ui-portrait-npc-shenzhizhou.webp", "Shen name and art unchanged")
	check(DialogueJournal.visit(n,old_lib,0).is_empty(), "existing Shen journal")
	finish_model(n,old_lib)
	var old_record: Dictionary = n.npcs["base.npc.fangzhili"].duplicate(true)
	check(DialogueJournal.visit(n,lib,0).is_empty(), "first visit before registration")
	check(DialogueJournal.next_segment(n,lib,"commission",{}).is_empty(), "welcome first")
	finish_model(n,lib)
	check(str(DialogueJournal.view(n,lib,{}).rows).contains("欧阳明月"), "actual player name")
	check(n.flags.get("base.story.fangzhili_mission.name_known",false), "name learned after introduction")
	var hammer: Dictionary = lib.definition.greetings.entries[P+"greeting.daily.04"]
	check(not DialogueConditions.eligible(n,hammer,NPC), "hammer greeting waits for tools conversation")
	for topic: Dictionary in lib.definition.topics:
		for id: String in topic.initial:
			if id==THIRD: history_checks(n,lib)
			check(DialogueJournal.next_segment(n,lib,topic.id,{})==id, "ordered topic "+id)
			check(DialogueJournal.select(n,lib,topic.id,0,{}).is_empty(), "select topic")
			finish_model(n,lib)
		check(DialogueJournal.next_segment(n,lib,topic.id,{}).is_empty(), "no unapproved timed revisits")
	check(n.npcs[NPC].done.size()==11 and n.npcs[NPC].visits.is_empty(), "all eleven segments without days")
	check(not DialogueConditions.eligible(n,hammer,NPC) and n.flags.has(HEARD), "new stories retire the hammer greeting")
	check(n.story_revision==0 and n.npcs["base.npc.fangzhili"]==old_record, "independent knowledge and story clocks")
	check(lib.journal_error(n.npcs[NPC]).is_empty(), "valid completed journal")
	for segment: Dictionary in lib.segments.values():
		for line: Dictionary in segment.lines:
			if line.text.begins_with("（"): check(line.speaker=="player", "player observations")
	var map := await boot("qinglanzong",POINT)
	current_scene=map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	place(map,POINT)
	save_checks(map.loadout,lib)
	var before: Dictionary = canonical(map.loadout.snapshot())
	check(not map._try_start_event(POINT,"arrival",true), "no forced arrival dialogue")
	check(map._try_start_event(POINT,"click",true), "N18 opens conversation")
	var dialog: MapClinicDialog = map.clinic_dialog
	check(dialog.library.definition.id==NPC and not dialog.empty_conversation.visible, "real dialogue replaces placeholder")
	check(dialog.illustration.texture.resource_path=="res://assets/tanchuang-qinglanzong-renwutang-boss.webp" and dialog.illustration.texture.get_size()==Vector2(716,1075), "adopted art retained")
	check(dialog.inner_frame.get_global_rect()==dialog.backing.get_global_rect(), "shared frame retained")
	check(not dialog.treatment_tab.visible and dialog.conversation_tab.visible, "chat only")
	await capture("01-introduction")
	await finish_ui(dialog)
	for i in 3:
		check(dialog.topic_buttons[i].visible and not dialog.topic_buttons[i].disabled and dialog.topic_buttons[i].text==lib.definition.topics[i].label,"enabled topic labels")
	await click(dialog.topic_buttons[1])
	dialog.request_continue()
	await settle()
	await capture("02-contribution")
	var saved: Dictionary=map.loadout.narrative.npcs[NPC].duplicate(true)
	var blocker:=FileAccess.open(output+"/blocked",FileAccess.WRITE)
	blocker.store_string("test"); blocker.close()
	var old_path: String=map.inventory_save_path
	map.inventory_save_path=output+"/blocked/child.json"
	var snapshot: Dictionary=map.loadout.snapshot()
	dialog.request_continue()
	check(map.loadout.snapshot()==snapshot,"failed save does not publish progress")
	map.inventory_save_path=old_path
	map._close_clinic()
	check(MapLoadoutStore.load_into(map.loadout,save_path).is_empty(),"reload real saved narrative")
	check(canonical(map.loadout.narrative.npcs[NPC].seen)==canonical(saved.seen),"mid-dialogue position preserved")
	check(map._try_start_event(POINT,"click",true),"reopen after loading")
	await finish_ui(dialog)
	await click(dialog.topic_buttons[1])
	await finish_ui(dialog)
	check(P+"contribution.01" in map.loadout.narrative.npcs[NPC].done,"resumed contribution segment completes")
	for i in [0,2]:
		await click(dialog.topic_buttons[i])
		await finish_ui(dialog)
		check(P+str(lib.definition.topics[i].id)+".01" in map.loadout.narrative.npcs[NPC].done,"other topic buttons work")
	await click(dialog.leave_button)
	check(not dialog.visible and not map.event_state.is_active(),"return to map")
	check(map._try_start_event(POINT,"click",true),"revisit")
	check(dialog._view.rows[0].segment_id!=P+"welcome","introduction not repeated")
	await finish_ui(dialog)
	await click(dialog.topic_buttons[1])
	check(str(dialog._view.rows).contains("宗门贡献"),"contribution conversation retained in history")
	await capture("03-history")
	map._close_clinic()
	var after: Dictionary=canonical(map.loadout.snapshot())
	for key in ["quests","owned_units","spirit_stones","growth","calendar"]:
		check(before[key]==after[key],"chat preserves "+key)
	check(not map.loadout.narrative.npcs.has("base.npc.fangzhili"),"does not overwrite Shen Zhizhou")
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("FANGZHILI MISSION DIALOGUE: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
