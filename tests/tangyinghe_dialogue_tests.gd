extends "res://tests/qingheyuan_tests.gd"

const NPC := "base.npc.tangyinghe"
const P := "base.dialogue.tangyinghe."
const F := "base.story.tangyinghe."
const SHOP_POINT := "base.map.quyu.qinglanzong.point.n05"

func finish(n: Dictionary, lib: NpcDialogueLibrary, day := 0) -> void:
	for i in 40:
		if not DialogueJournal.view(n,lib,{}).can_continue: return
		check(DialogueJournal.advance(n,lib,day).is_empty(), "advance model")
	check(false,"finite conversation")

func read_topic(n: Dictionary, lib: NpcDialogueLibrary, topic: String, day := 0) -> void:
	check(DialogueJournal.select(n,lib,topic,day,{}).is_empty(),"select "+topic)
	finish(n,lib,day)

func drawing_checks(state: MapLoadoutState, lib: NpcDialogueLibrary) -> void:
	var probe: MapLoadoutState = MapLoadoutStore.candidate(state).state
	var cargo := NpcDialogueLibrary.new()
	check(cargo.load_file("res://data/dialogues/liangshoucheng.json").is_empty(), "load cargo dialogue")
	DialogueJournal.visit(probe.narrative,cargo,0)
	finish(probe.narrative,cargo)
	for i in 2: read_topic(probe.narrative,cargo,"chat")
	check(not probe.narrative.npcs.has(NPC) and not probe.narrative.flags.has(F+"name_known"), "cargo story cannot introduce Tang")
	DialogueJournal.visit(probe.narrative,lib,0)
	finish(probe.narrative,lib)
	var record: Dictionary = probe.narrative.npcs[NPC]
	record.greeting = DialogueGreetings.initial()
	DialogueGreetings.start(record,P+"greeting.daily.03")
	var path := save_path+".drawing"
	var before := probe.snapshot()
	check(not NpcDialogueActions.command(probe,lib,"visit",path+"/blocked").is_empty() and before==probe.snapshot(), "failed return preserves old active greeting")
	check("勾上" in DialogueJournal.view(probe.narrative,lib,{}).rows[0].text, "stored greeting does not reveal artwork")
	for index in 2:
		var sid := P+"chat.0"+str(index+1)
		var label := "账本下的纸角" if index==0 else "想编的一本书"
		check(DialogueJournal.view(probe.narrative,lib,{}).topics[2].label==label, "next button reflects current knowledge")
		DialogueJournal.select(probe.narrative,lib,"chat",0,{})
		for i in 9: DialogueJournal.advance(probe.narrative,lib,0)
		check(DialogueJournal.view(probe.narrative,lib,{}).topics[2].label==label, "half-read title stays put")
		var greetings: Dictionary = lib.definition.greetings.entries
		check(DialogueConditions.eligible(probe.narrative,greetings[P+"greeting.daily.03"],NPC)==(index==0), "account greeting before drawing")
		check(DialogueConditions.eligible(probe.narrative,greetings[P+"greeting.daily.03_drawing"],NPC)==(index==1), "drawing greeting only after chat one")
		check(not DialogueConditions.eligible(probe.narrative,greetings[P+"greeting.daily.05"],NPC), "portfolio waits for chat two")
		check(MapLoadoutStore.save(probe,path).is_empty(), "save partial chat")
		before = probe.snapshot()
		var stamp := FileAccess.get_sha256(path)
		check(not NpcDialogueActions.command(probe,lib,"advance",path+"/blocked").is_empty(), "final save fails")
		check(not sid in probe.narrative.npcs[NPC].done and probe.snapshot()==before and FileAccess.get_sha256(path)==stamp, "no early greeting or history")
		check(NpcDialogueActions.command(probe,lib,"advance",path).is_empty() and MapLoadoutStore.load_into(probe,path).is_empty() and sid in probe.narrative.npcs[NPC].done, "retry last line and reload")
	check(DialogueConditions.eligible(probe.narrative,lib.definition.greetings.entries[P+"greeting.daily.05"],NPC), "completed book greeting")
	check(DialogueJournal.view(probe.narrative,lib,{}).topics[2].label=="灵兽与画册", "archive uses full title")

func model_checks(lib: NpcDialogueLibrary) -> void:
	check(lib.segments.size()==13 and lib.topics.size()==3,"welcome plus six initial and six revisit segments")
	var n := DialogueJournal.initial()
	n.milestone_days = {QinglanDepartureQuest.JOINED_FLAG:0}
	n.identity={"surname":"欧阳","given_name":"岚"}
	check(DialogueJournal.visit(n,lib,0).is_empty(),"new independent journal")
	check(not n.flags.get(F+"name_known",false),"name is not known before introduction")
	finish(n,lib)
	check(n.flags.get(F+"name_known",false),"introduction records name")
	check("欧阳岚" in str(DialogueJournal.view(n,lib,{}).rows),"player name uses identity")
	check(not n.flags.get(F+"knows_arrival",false),"welcome cannot infer arrival")
	DialogueJournal.select(n,lib,"life",0,{})
	DialogueJournal.advance(n,lib,0)
	check(DialogueJournal.view(n,lib,{}).rows[-1].text=="你呢，什么时候入的门？","Tang asks before comparing")
	DialogueJournal.advance(n,lib,0)
	check(DialogueJournal.view(n,lib,{}).rows[-1].text=="我今年才来的。","player supplies arrival time")
	DialogueJournal.advance(n,lib,0)
	check(DialogueJournal.view(n,lib,{}).rows[-1].text=="哦，那我入门比你早两年。","comparison follows answer")
	finish(n,lib)
	check(n.flags.get(F+"knows_arrival",false),"finished exchange records disclosed knowledge")
	read_topic(n,lib,"life")
	read_topic(n,lib,"chat")
	check(DialogueJournal.view(n,lib,{}).rows[0].speaker=="player" and DialogueJournal.view(n,lib,{}).rows[0].text.begins_with("（账本"),"painting narration remains player and parenthesized")
	read_topic(n,lib,"chat")
	var pending := n.duplicate(true)
	DialogueJournal.visit(pending,lib,90)
	read_topic(pending,lib,"chat",90)
	read_topic(pending,lib,"chat",90)
	DialogueJournal.visit(pending,lib,180)
	read_topic(pending,lib,"chat",180)
	check(DialogueJournal.next_segment(pending,lib,"chat",{}).is_empty(),"shop-dependent revisit waits for actual shop conversation")
	for i in 2: read_topic(n,lib,"shop")
	var before := n.duplicate(true)
	read_topic(n,lib,"shop")
	check(n==before,"rereading history grants no new effects")
	n.story_revision+=1
	DialogueJournal.visit(n,lib,89)
	check(n.npcs[NPC].visits.chat.unlocked==0,"89 days or story revision do not unlock visits")
	DialogueJournal.visit(n,lib,90)
	check(n.npcs[NPC].visits.chat.unlocked==2,"90 days opens exactly two")
	read_topic(n,lib,"chat",90)
	DialogueJournal.visit(n,lib,900)
	check(n.npcs[NPC].visits.chat.unlocked==2,"unread visits do not accumulate")
	read_topic(n,lib,"chat",900)
	DialogueJournal.visit(n,lib,989)
	check(n.npcs[NPC].visits.chat.unlocked==2,"period restarts after finishing pair")
	for day in [990,1080]:
		DialogueJournal.visit(n,lib,day)
		if day==990:
			check(DialogueJournal.next_segment(n,lib,"chat",{})==P+"visit.03", "batch two opens with hearsay and evidence")
			check("圆耳朵" in lib.segments[P+"visit.03"].lines[3].text, "why reports need verification")
		read_topic(n,lib,"chat",day)
		read_topic(n,lib,"chat",day)
	check(n.npcs[NPC].done.size()==13,"all six visits can finish")
	check(lib.journal_error(n.npcs[NPC]).is_empty() and DialogueJournal.valid_record(n),"completed journal valid")
	var early := DialogueJournal.initial()
	DialogueJournal.visit(early,lib,0)
	finish(early,lib)
	for i in 8:
		DialogueGreetings.arrive(early,lib,{})
		check(early.npcs[NPC].greeting.active!=P+"greeting.daily.05","painting greeting waits for actual discussion")
	check(not early.npcs.has("base.npc.xieyunshu"),"Tang does not write Xie records")

func click(control: Control) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=control.get_global_rect().get_center()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		Input.parse_input_event(event)
		await settle()

func finish_ui(dialog: MapClinicDialog) -> void:
	for i in 40:
		if not dialog._view.can_continue: return
		dialog.request_continue()
		await settle()
	check(false,"finite UI dialogue")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output="res://artifacts/tangyinghe-dialogue-20261123"
	DirAccess.make_dir_recursive_absolute(output)
	save_path=output+"/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path=output+"/index-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var lib := NpcDialogueLibrary.new()
	var error := lib.load_file("res://data/dialogues/tangyinghe.json")
	check(error.is_empty(),"authored schema and portrait: "+error)
	if not error.is_empty(): quit(1); return
	model_checks(lib)
	var map := await boot("qinglanzong",SHOP_POINT)
	current_scene=map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	place(map,SHOP_POINT)
	drawing_checks(map.loadout,lib)
	var before: Dictionary=map.loadout.snapshot()
	check(map._try_start_event(SHOP_POINT,"click",true),"N05 opens real service")
	await settle()
	var dialog: MapClinicDialog=map.shop_dialog.conversation_view
	check(dialog!=null and dialog.library.definition.id==NPC,"conversation bound to Tang")
	if dialog==null: quit(1); return
	check(map.shop_dialog.conversing and dialog.visible,"conversation is first tab")
	check(dialog._view.rows[0].speaker=="player" and dialog._view.rows[0].text.begins_with("（"),"welcome observes from player's perspective")
	var texture: Texture2D=load(lib.definition.portrait)
	check(texture.get_size()==Vector2(502,502) and texture.get_image().has_mipmaps(),"full portrait and mipmaps")
	await finish_ui(dialog)
	check(dialog.continue_button.text=="点击开启话题","welcome gate preserved")
	await click(dialog.continue_button)
	check(dialog.topic_buttons.size()==3 and dialog.topic_buttons.values().all(func(b):return b.visible),"three topic buttons visible")
	await capture("01-topics-1080p")
	await click(dialog.topic_buttons[1])
	dialog.request_continue()
	await settle()
	check(dialog._view.rows[-1].text=="你呢，什么时候入的门？","real dialogue pauses at question")
	var saved_narrative: Dictionary=map.loadout.narrative.duplicate(true)
	check(not NpcDialogueActions.command(map.loadout,lib,"advance",output+"/missing/save.json").is_empty() and map.loadout.narrative==saved_narrative,"failed save leaves disclosure unread")
	map._close_shop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	map=await boot("qinglanzong")
	current_scene=map
	map.activate_location()
	check(map.loadout.narrative.npcs[NPC].seen[P+"life.01"]==2,"disk reload resumes before player answer")
	check(not map.loadout.narrative.flags.get(F+"knows_arrival",false),"reload cannot fabricate knowledge")
	check(map._try_start_event(SHOP_POINT,"click",true),"reopen existing shop")
	await settle()
	dialog=map.shop_dialog.conversation_view
	await finish_ui(dialog)
	dialog.request_continue()
	await settle()
	await click(dialog.topic_buttons[1])
	dialog.request_continue()
	await settle()
	check(map.loadout.narrative.npcs[NPC].variants[P+"life.01"]=="arrival_unknown", "no recorded enrollment day in legacy fixture")
	check(dialog._view.rows[-1].text=="我是在沈砚舟师兄引荐之后入门的。","resume does not invent an enrollment year")
	dialog.request_continue()
	await settle()
	check(dialog._view.rows[-1].text=="原来是沈师兄引荐的。论入门先后，你还得叫我一声师姐呢。","real UI responds to referral when the date is unknown")
	await capture("02-arrival-exchange-1080p")
	await finish_ui(dialog)
	await click(dialog.topic_buttons[2])
	check(dialog._view.rows[0].speaker=="player" and dialog._view.rows[0].text.begins_with("（账本"),"real painting scene is player narration")
	await capture("03-player-narration-1080p")
	await click(dialog.canvas.get_node("ShopBuyTab"))
	check(not map.shop_dialog.conversing and not map.shop_dialog.selling,"buy tab still available")
	await click(map.shop_dialog.sell_button)
	check(map.shop_dialog.selling,"sell tab still available")
	await click(map.shop_dialog.conversation_tab)
	check(map.shop_dialog.conversing,"return to dialogue")
	check(WorldCalendar.normalized(map.loadout.calendar)==WorldCalendar.normalized(before.calendar),"chat preserves normalized calendar across disk reload")
	for key in ["spirit_stones","growth","inventory"]:
		if before.has(key): check(map.loadout.snapshot()[key]==before[key],"chat preserves "+key)
	map._close_shop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	root.get_node("UiButtonAudio").player.stop()
	print("TANGYINGHE DIALOGUE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
