extends "res://tests/qingheyuan_tests.gd"

const NPC := "base.npc.liangshoucheng"
const P := "base.dialogue.liangshoucheng."
const POINT := "base.map.quyu.qinglanzong.point.n17"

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

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/liangshoucheng-dialogue-20261123"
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
	var error := lib.load_file("res://data/dialogues/liangshoucheng.json")
	check(error.is_empty(), "valid steward library: "+error)
	if not error.is_empty(): quit(1); return
	var n := DialogueJournal.initial()
	n.identity = {"surname":"欧阳","given_name":"明月"}
	check(DialogueJournal.visit(n,lib,0).is_empty(), "first visit before registration")
	check(DialogueJournal.next_segment(n,lib,"cargo",{}).is_empty(), "welcome first")
	finish_model(n,lib)
	check(str(DialogueJournal.view(n,lib,{}).rows).contains("欧阳明月"), "actual player name")
	check(n.flags.get("base.story.liangshoucheng.name_known",false), "name learned after introduction")
	var tea: Dictionary = lib.definition.greetings.entries[P+"greeting.daily.04"]
	check(not DialogueConditions.eligible(n,tea,NPC), "tea greeting waits for bench conversation")
	for topic: Dictionary in lib.definition.topics:
		for id: String in topic.initial:
			check(DialogueJournal.next_segment(n,lib,topic.id,{})==id, "ordered topic "+id)
			check(DialogueJournal.select(n,lib,topic.id,0,{}).is_empty(), "select topic")
			finish_model(n,lib)
		check(DialogueJournal.next_segment(n,lib,topic.id,{}).is_empty(), "no unapproved timed revisits")
	check(n.npcs[NPC].done.size()==10 and n.npcs[NPC].visits.is_empty(), "all ten segments without days")
	check(DialogueConditions.eligible(n,tea,NPC), "tea greeting after relevant conversation")
	check(n.story_revision==0 and not n.npcs.has("base.npc.tangyinghe"), "independent knowledge and story clocks")
	check(lib.journal_error(n.npcs[NPC]).is_empty(), "valid completed journal")
	for segment: Dictionary in lib.segments.values():
		for line: Dictionary in segment.lines:
			if line.text.begins_with("（"): check(line.speaker=="player", "player observations")
	var map := await boot("qinglanzong",POINT)
	current_scene=map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	place(map,POINT)
	var before: Dictionary = canonical(map.loadout.snapshot())
	check(not map._try_start_event(POINT,"arrival",true), "no forced arrival dialogue")
	check(map._try_start_event(POINT,"click",true), "N17 opens conversation")
	var dialog: MapClinicDialog = map.clinic_dialog
	check(dialog.library.definition.id==NPC and not dialog.empty_conversation.visible, "real dialogue replaces placeholder")
	check(dialog.illustration.texture.resource_path=="res://assets/tanchuang-qinglanzong-huozhan-boss.webp" and dialog.illustration.texture.get_size()==Vector2(716,1075), "adopted art retained")
	check(dialog.inner_frame.get_global_rect()==dialog.backing.get_global_rect(), "shared frame retained")
	check(not dialog.treatment_tab.visible and not dialog.conversation_tab.visible, "chat only")
	await capture("01-introduction")
	await finish_ui(dialog)
	for i in 3:
		check(dialog.topic_buttons[i].visible and not dialog.topic_buttons[i].disabled and dialog.topic_buttons[i].text==lib.definition.topics[i].label,"enabled topic labels")
	await click(dialog.topic_buttons[1])
	dialog.request_continue()
	await settle()
	await capture("02-tianhe-trade")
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
	check(P+"visitors.01" in map.loadout.narrative.npcs[NPC].done,"resumed trade segment completes")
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
	check(str(dialog._view.rows).contains("天河商域"),"trade conversation retained in history")
	await capture("03-history")
	map._close_clinic()
	var after: Dictionary=canonical(map.loadout.snapshot())
	for key in ["quests","owned_units","spirit_stones","growth","calendar"]:
		check(before[key]==after[key],"chat preserves "+key)
	check(not map.loadout.narrative.npcs.has("base.npc.tangyinghe"),"does not introduce player to Tang")
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("LIANGSHOUCHENG DIALOGUE: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
