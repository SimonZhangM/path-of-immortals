extends "res://tests/qingheyuan_tests.gd"

const NPC := "base.npc.chengsuning"
const P := "base.dialogue.chengsuning."
const F := "base.story.chengsuning."
const POINT := "base.map.quyu.qinglanzong.point.n02"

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
	for i in 40:
		if not dialog._view.get("can_continue", false):
			dialog.request_continue()
			await settle()
			return
		dialog.request_continue()
		await settle()
	check(false, "finite conversation")

func finish_model(n: Dictionary, lib: NpcDialogueLibrary) -> void:
	for i in 40:
		if not DialogueJournal.view(n, lib, {}).can_continue: return
		check(DialogueJournal.advance(n, lib, 0).is_empty(), "model advances")
	check(false, "finite model dialogue")

func model_checks(lib: NpcDialogueLibrary) -> void:
	var n := DialogueJournal.initial()
	n.identity = {"surname":"欧阳", "given_name":"明月"}
	check(DialogueJournal.visit(n, lib, 0).is_empty(), "neutral initial visit")
	check(not n.npcs[NPC].get("variants", {}).has(P+"welcome"), "pre-registration does not claim settlement")
	check(not str(lib.segment_for(n.npcs[NPC], P+"welcome").lines).contains("已经安顿"), "early welcome contains no invented residence")
	check(DialogueJournal.next_segment(n, lib, "chat", {}).is_empty(), "welcome precedes topics")
	finish_model(n, lib)
	check(str(DialogueJournal.view(n,lib,{}).rows).contains("欧阳明月"), "player name interpolated")
	check(n.flags.get(F+"name_known", false) and not n.flags.get(F+"brother_known", false), "introduction knows name but not brother")
	check(not DialogueConditions.eligible(n,lib.segments[P+"chat.02"],NPC), "brother memories require explanation")
	for topic: Dictionary in lib.definition.topics:
		for id: String in topic.initial:
			check(DialogueJournal.next_segment(n, lib, topic.id, {})==id, "authored topic order "+id)
			check(DialogueJournal.select(n, lib, topic.id, 0, {}).is_empty(), "select topic")
			finish_model(n, lib)
		check(DialogueJournal.next_segment(n,lib,topic.id,{}).is_empty(), "initial topic exhausted")
	check(n.npcs[NPC].done.size()==11 and n.npcs[NPC].visits.is_empty(), "all initial segments; no calendar cadence")
	check(n.flags.get(F+"brother_known",false), "brother fact after explanation")
	check(n.story_revision==0, "chat facts do not advance other NPC revisit clocks")
	check(not n.npcs[NPC].has("greeting"), "return conversation does not interrupt same visit")
	DialogueJournal.visit(n, lib, 0)
	DialogueGreetings.arrive(n, lib, {})
	check(n.npcs[NPC].greeting.active==P+"greeting.visit.01", "same-day next visit starts return scene")
	DialogueJournal.advance(n, lib, 0)
	var seen: int = n.npcs[NPC].greeting.seen
	DialogueJournal.visit(n, lib, 0)
	DialogueGreetings.arrive(n, lib, {})
	check(n.npcs[NPC].greeting.seen==seen, "interrupted return scene resumes")
	finish_model(n, lib)
	check(P+"greeting.visit.01" in n.npcs[NPC].greeting.once_done, "return scene finishes once")
	DialogueJournal.select(n, lib, "chat", 0, {})
	check(str(DialogueJournal.view(n,lib,{}).rows).contains("今天不问了"), "return scene archived in chat")
	DialogueJournal.visit(n, lib, 0)
	DialogueGreetings.arrive(n, lib, {})
	check(n.npcs[NPC].greeting.active!=P+"greeting.visit.01", "completed return scene not replayed")
	check(lib.journal_error(n.npcs[NPC]).is_empty(), "valid complete persistent journal")
	var settled := DialogueJournal.initial()
	settled.flags["base.story.qinglanchujie.residence_settled"] = true
	DialogueJournal.visit(settled, lib, 0)
	check(settled.npcs[NPC].variants[P+"welcome"]=="settled", "settled welcome uses authoritative story flag")
	check(str(lib.segment_for(settled.npcs[NPC],P+"welcome").lines).contains("已经安顿好了"), "settled lines acknowledge residence")
	for segment: Dictionary in lib.segments.values():
		for line: Dictionary in segment.lines:
			if line.text.begins_with("（"): check(line.speaker=="player", "observations remain player narration")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/chengsuning-dialogue-20261123"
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
	var error := lib.load_file("res://data/dialogues/chengsuning.json")
	check(error.is_empty(), "valid library and portrait: "+error)
	if not error.is_empty(): quit(1); return
	model_checks(lib)
	var map := await boot("qinglanzong",POINT)
	current_scene = map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	place(map,POINT)
	var before: Dictionary = canonical(map.loadout.snapshot())
	check(map._try_start_event(POINT,"click",true), "N02 opens adopted interface")
	var dialog: MapClinicDialog = map.clinic_dialog
	check(dialog.library.definition.id==NPC and not dialog.empty_conversation.visible, "placeholder replaced by independent dialogue")
	check(dialog.illustration.texture.resource_path=="res://assets/tanchuang-qinglanzong-waimenzongyuan-boss.webp" and dialog.illustration.texture.get_size()==Vector2(716,1075), "indoor art preserved")
	check((dialog.title_icon.texture as AtlasTexture).atlas.get_size()==Vector2(376,376), "gate logo preserved")
	check(dialog.inner_frame.get_global_rect()==dialog.backing.get_global_rect(), "shared frame preserved")
	check(not dialog.treatment_tab.visible and not dialog.conversation_tab.visible, "chat-only service")
	check(dialog._view.rows[0].text.contains("顿住"), "first glance foreshadow visible")
	await capture("01-first-meeting")
	await finish_ui(dialog)
	for i in 3:
		check(dialog.topic_buttons[i].visible and not dialog.topic_buttons[i].disabled and dialog.topic_buttons[i].text==lib.definition.topics[i].label, "three enabled fixed topics")
	for i in 3:
		var topic: Dictionary = lib.definition.topics[i]
		for id: String in topic.initial:
			await click(dialog.topic_buttons[i])
			check(dialog._view.selected==topic.id, "real topic click "+id)
			if id==P+"chat.01":
				dialog.request_continue()
				await settle()
				await capture("02-brother-explanation")
				var saved: Dictionary = map.loadout.narrative.npcs[NPC].duplicate(true)
				var blocker := FileAccess.open(output+"/blocked",FileAccess.WRITE)
				blocker.store_string("test"); blocker.close()
				var old_path: String = map.inventory_save_path
				map.inventory_save_path = output+"/blocked/child.json"
				var snapshot: Dictionary = map.loadout.snapshot()
				dialog.request_continue()
				check(map.loadout.snapshot()==snapshot, "failed write does not publish next line")
				map.inventory_save_path = old_path
				map._close_clinic()
				check(MapLoadoutStore.load_into(map.loadout,save_path).is_empty(), "reload real disk history")
				check(canonical(map.loadout.narrative.npcs[NPC].seen)==canonical(saved.seen), "mid-topic read position preserved")
				check(map._try_start_event(POINT,"click",true), "reopen after load")
				await finish_ui(dialog)
				await click(dialog.topic_buttons[i])
			await finish_ui(dialog)
			check(id in map.loadout.narrative.npcs[NPC].done, "real segment completed "+id)
	check(map.loadout.narrative.npcs[NPC].done.size()==11, "all initial dialogue saved")
	await click(dialog.leave_button)
	check(not dialog.visible and not map.event_state.is_active(), "leave returns to map")
	check(map._try_start_event(POINT,"click",true), "return visit opens")
	check(dialog._view.rows[0].segment_id==P+"greeting.visit.01", "return scene starts at actual next visit")
	await finish_ui(dialog)
	await click(dialog.topic_buttons[2])
	check(str(dialog._view.rows).contains("今天不问了"), "return scene readable in history")
	await capture("03-chat-history")
	map._close_clinic()
	check(MapLoadoutStore.load_into(map.loadout,save_path).is_empty(), "completed history reloads")
	check(map._try_start_event(POINT,"click",true), "reopen completed history")
	check(dialog._view.rows[0].segment_id!=P+"greeting.visit.01", "return scene not repeated after load")
	map._close_clinic()
	place(map,"base.map.quyu.qinglanzong.point.n19")
	check(map._try_start_event(map.travel.current_node_id,"click",true), "existing hall remains accessible")
	check(dialog.library.definition.id=="base.npc.peizhaoheng", "shared view switches back to other NPC")
	map._close_clinic()
	var after: Dictionary = canonical(map.loadout.snapshot())
	for key in ["quests","owned_units","spirit_stones","growth","calendar"]:
		check(before[key]==after[key], "chat preserves "+key)
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("CHENGSUNING DIALOGUE: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
