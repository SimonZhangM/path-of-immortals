extends "res://tests/fixtures/shop_test_base.gd"

const NPC := "base.npc.yesongnian"
const PREFIX := "base.dialogue.yesongnian."
const HERBALIST := "base.map_event.qingshizhen.herbalist"
const HERB_POINT := "base.map.quyu.qingshizhen.point.n14"
const RESCUE := "base.story.qingshihewan.cultivator_rescued"
const KNOWN := "base.story.yesongnian.knows_rescue"
const WATER := "base.story.qingshihewan.water_observed"
const FAILURE_PATH := "res://artifacts/no-yesongnian-directory/save.json"

func finish(n: Dictionary, lib: NpcDialogueLibrary, day := 0) -> void:
	var guard := 0
	while DialogueJournal.view(n,lib,{}).can_continue and guard<40:
		DialogueJournal.advance(n,lib,day)
		guard += 1
	check(guard<40,"finite dialogue")

func read_stage(n: Dictionary, lib: NpcDialogueLibrary, topic: String, day := 0) -> void:
	check(DialogueJournal.select(n,lib,topic,day,{}).is_empty(),"topic selectable: "+topic)
	finish(n,lib,day)

func new_story(lib: NpcDialogueLibrary) -> Dictionary:
	var n := DialogueJournal.initial()
	check(DialogueJournal.visit(n,lib,0).is_empty(),"first welcome starts")
	finish(n,lib)
	return n

func model_checks(map: Node, lib: NpcDialogueLibrary) -> void:
	var n := new_story(lib)
	check(lib.segments.size()==24 and lib.definition.greetings.entries.size()==9,"full supplied content loaded")
	check(DialogueJournal.view(n,lib,{}).topics.map(func(t): return t.label)==["药铺近况","请教药理","闲聊"],"initial topic labels")
	DialogueJournal.select(n,lib,"shop",0,{})
	DialogueJournal.advance(n,lib,0)
	DialogueJournal.select(n,lib,"medicine",0,{})
	DialogueJournal.select(n,lib,"shop",0,{})
	check(n.npcs[NPC].seen[PREFIX+"shop.01"]==2 and n.npcs[NPC].seen[PREFIX+"medicine.01"]==1,"independent interrupted cursors")
	for stage in 3: read_stage(n,lib,"shop")
	check(n.clues.get("base.clue.qingshihewan.herb_changes")=="河湾药材变化","shop completion grants only authored clue")
	check(DialogueJournal.next_segment(n,lib,"shop",{}).is_empty(),"no observations or medical knowledge assumed")
	var history := n.duplicate(true)
	read_stage(n,lib,"shop")
	check(n==history,"completed topic is history only")
	n.flags[WATER] = true
	check(DialogueJournal.next_segment(n,lib,"shop",{})==PREFIX+"shop.water","water evidence unlocks followup")
	read_stage(n,lib,"shop")
	var su := NpcDialogueLibrary.new()
	check(su.load_file("res://data/dialogues/suqinghe.json").is_empty(),"clinic library valid")
	var elder: Dictionary = n.npcs[NPC].duplicate(true)
	DialogueJournal.visit(n,su,0)
	finish(n,su)
	read_stage(n,su,"medical")
	check(DialogueJournal.next_segment(n,lib,"shop",{}).is_empty(),"recovery alone without drug-batch explanation cannot unlock merge")
	read_stage(n,su,"medical")
	check(n.npcs[NPC]==elder,"clinic reading preserves elder journal")
	check(DialogueJournal.next_segment(n,lib,"shop",{})==PREFIX+"shop.merge","hearing recovery and batch investigation unlocks relay before all clinic topics end")
	DialogueJournal.select(n,lib,"shop",0,{})
	var view := DialogueJournal.view(n,lib,{})
	check(view.rows[-1].speaker=="player" and "清禾姐也在查" in view.rows[-1].text,"player supplies information before elder responds")
	finish(n,lib)
	for stage in 3: read_stage(n,lib,"medicine")
	check(not n.flags.get(KNOWN,false),"hypothetical rescue never makes elder know")
	check(lib.segment_for(n.npcs[NPC],PREFIX+"medicine.02").lines.any(func(l): return "那若是在山里" in l.text),"before-rescue branch preserved")
	n.flags["base.story.qingshihewan.rescue_completed"] = true
	check(DialogueJournal.next_segment(n,lib,"medicine",{}).is_empty(),"merchant rescue alone does not unlock the report")
	n.flags[RESCUE] = true
	DialogueGreetings.arrive(n,lib,{})
	check(n.npcs[NPC].greeting.active.begins_with(PREFIX+"greeting.daily."),"rescue completion alone cannot trigger informed greeting")
	var report: Array = lib.segments[PREFIX+"medicine.report"].lines
	check(DialogueJournal.select(n,lib,"medicine",0,{}).is_empty(),"start the separate rescue report")
	for i in report.size()-2: DialogueJournal.advance(n,lib,0)
	check(not n.flags.get(KNOWN,false),"partial report does not mark elder as informed")
	DialogueJournal.advance(n,lib,0)
	check(n.flags.get(KNOWN,false),"completed report records elder knowledge")
	DialogueGreetings.arrive(n,lib,{})
	check(n.npcs[NPC].greeting.active==PREFIX+"greeting.rescue","known rescue greeting now eligible")
	DialogueGreetings.arrive(n,lib,{})
	check(n.npcs[NPC].greeting.active!=PREFIX+"greeting.rescue","special greeting occurs once")
	check(lib.segment_for(n.npcs[NPC],PREFIX+"medicine.02").lines.any(func(l): return "那若是在山里" in l.text),"later rescue does not rewrite old history")
	var after := new_story(lib)
	after.flags[RESCUE] = true
	read_stage(after,lib,"medicine")
	DialogueJournal.select(after,lib,"medicine",0,{})
	check(after.npcs[NPC].variants[PREFIX+"medicine.02"]=="after_rescue","already rescued chooses retrospective branch")
	after.flags.erase(RESCUE)
	finish(after,lib)
	check(after.flags.get(KNOWN,false),"started branch stays fixed while flags change")
	check(DialogueJournal.next_segment(after,lib,"medicine",{})!=PREFIX+"medicine.report","reported rescue is not offered twice")
	check(not lib.segment_for(after.npcs[NPC],PREFIX+"medicine.02").lines.any(func(l): return "那若是在山里" in l.text),"retrospective has no hypothetical rescue")
	var account: Array = lib.segment_for(after.npcs[NPC],PREFIX+"medicine.02").lines
	check(account[4].text==report[0].text and account[6].text==report[2].text,"both reports describe the same rescue")
	check("沈砚舟" in report[0].text and "止血草" in report[2].text and "包扎" in report[2].text and "青藤根" in report[2].text and "清禾姐" in report[2].text,"distinguish the injured disciple from the merchant")
	var during := new_story(lib)
	read_stage(during,lib,"medicine")
	DialogueJournal.select(during,lib,"medicine",0,{})
	during.flags[RESCUE] = true
	finish(during,lib)
	check(not during.flags.get(KNOWN,false) and not during.npcs[NPC].get("variants",{}).has(PREFIX+"medicine.02"),"unfinished hypothetical freezes even if rescue completes")
	read_stage(during,lib,"medicine")
	check(during.flags.get(KNOWN,false),"separate followup reports rescue after old branch")
	for stage in 2: read_stage(n,lib,"chat")
	DialogueJournal.visit(n,lib,0)
	check(DialogueJournal.next_segment(n,lib,"chat",{}).is_empty(),"same-day revisit cannot consume pool")
	DialogueJournal.visit(n,lib,90)
	DialogueJournal.visit(n,lib,600)
	check(n.npcs[NPC].visits.chat.unlocked==2,"unread revisit pair retained without accumulating")
	read_stage(n,lib,"chat",600)
	DialogueJournal.visit(n,lib,600)
	check(DialogueJournal.next_segment(n,lib,"chat",{})==PREFIX+"revisit.02","same batch second chat is available")
	read_stage(n,lib,"chat",600)
	for day in [690,780]:
		DialogueJournal.visit(n,lib,day)
		read_stage(n,lib,"chat",day)
		read_stage(n,lib,"chat",day)
	check(n.npcs[NPC].visits.chat.unlocked==6 and DialogueJournal.next_segment(n,lib,"chat",{}).is_empty(),"all six revisits archived")
	n.flags["base.story.qinglanchujie.pharmacy_done"] = true
	var departure_id := PREFIX+"story.travel_medicine"
	var unread := n.duplicate(true)
	unread.flags["base.story.qinglan.joined"] = true
	DialogueJournal.select(unread,lib,"chat",12,{})
	check(DialogueJournal.view(unread,lib,{}).rows.all(func(row): return row.segment_id!=departure_id),"unread farewell is absent from history after enrollment")
	var partial := n.duplicate(true)
	check(DialogueJournal.select(partial,lib,"chat",12,{}).is_empty() and partial.npcs[NPC].cursor.chat==departure_id,"pharmacy completion immediately unlocks new farewell")
	partial.flags["base.story.qinglan.joined"] = true
	DialogueJournal.select(partial,lib,"chat",12,{})
	DialogueJournal.advance(partial,lib,12)
	check(DialogueJournal.view(partial,lib,{}).rows.filter(func(row): return row.segment_id==departure_id).size()==1 and not DialogueJournal.view(partial,lib,{}).can_continue,"retired half-read farewell keeps just the seen line")
	DialogueGreetings.arrive(n,lib,{})
	check(n.npcs[NPC].greeting.active==PREFIX+"greeting.departure","departure greeting uses real story fact")
	read_stage(n,lib,"chat",12)
	check(departure_id in n.npcs[NPC].done,"farewell completed before joining")
	n.flags["base.story.qinglan.joined"] = true
	check(DialogueJournal.next_segment(n,lib,"chat",{}).is_empty(),"joining alone does not imply returning")
	n.flags["base.story.qinglan.first_town_return"] = true
	DialogueGreetings.arrive(n,lib,{})
	check(n.npcs[NPC].greeting.active==PREFIX+"greeting.return","first return welcome")
	read_stage(n,lib,"chat",13)
	check(DialogueJournal.valid_record(n) and lib.journal_error(n.npcs[NPC]).is_empty(),"full played journal remains valid")
	var daily := new_story(lib)
	for i in 7:
		DialogueGreetings.arrive(daily,lib,{"resources":{"hp":50},"maxima":{"hp":100}})
		check(daily.npcs[NPC].greeting.active==PREFIX+"greeting.daily.%02d"%[i%5+1],"five normal greetings cycle at healthy threshold")
	var index: int = daily.npcs[NPC].greeting.ordinary_index
	DialogueGreetings.arrive(daily,lib,{"resources":{"hp":49},"maxima":{"hp":100}})
	check(daily.npcs[NPC].greeting.active==PREFIX+"greeting.injured" and daily.npcs[NPC].greeting.ordinary_index==index,"injury welcome below half does not consume daily pool")
	var snapshot: Dictionary = map.loadout.snapshot()
	var state: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	var farewell: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	farewell.narrative = new_story(lib)
	var chapter := QinglanDepartureQuest.story(farewell)
	chapter.accepted_location = QinglanDepartureQuest.data.accepted_location
	chapter.done = ["mother"]
	chapter.active = "pharmacy"
	chapter.line = QinglanDepartureQuest.data.scenes.pharmacy.lines.size()-1
	chapter.location = QuestStory.data.shop.duplicate()
	farewell.set_map_location(chapter.location.map_id,chapter.location.point_id)
	var farewell_path := "user://pharmacy-farewell.json"
	check(QinglanDepartureQuest.command(farewell,farewell_path,"advance").is_empty() and "pharmacy" in QinglanDepartureQuest.story(farewell).done,"complete the actual pharmacy farewell")
	check(NpcDialogueActions.command(farewell,lib,"select",farewell_path,"chat").is_empty() and farewell.narrative.npcs[NPC].cursor.chat==departure_id,"the same session opens the new farewell without reload")
	state.narrative = n
	QuestState.sync_flags(state)
	var path := "res://artifacts/yesongnian-model.json"
	check(MapLoadoutStore.save(state,path).is_empty(),"isolated journal saves")
	check(MapLoadoutStore.load_into(state,path).is_empty() and state.narrative==n,"both NPC histories and knowledge reload")
	var before: Dictionary = state.snapshot()
	check(not NpcDialogueActions.command(state,lib,"visit",FAILURE_PATH).is_empty() and state.snapshot()==before,"failed save rolls back welcome rotation")
	state.narrative = during
	before = state.snapshot()
	check(not NpcDialogueActions.command(state,lib,"select",FAILURE_PATH,"medicine").is_empty() and state.snapshot()==before,"failed save does not reveal next segment")
	state.narrative = after
	QuestState.sync_flags(state)
	check(MapLoadoutStore.save(state,path).is_empty() and MapLoadoutStore.load_into(state,path).is_empty() and state.narrative==after,"frozen variant reloads with correct length")
	state.narrative = after.duplicate(true)
	state.narrative.npcs[NPC].seen[PREFIX+"medicine.02"] -= 1
	state.narrative.npcs[NPC].done.erase(PREFIX+"medicine.02")
	state.narrative.flags.erase(KNOWN)
	before = state.snapshot()
	check(not NpcDialogueActions.command(state,lib,"advance",FAILURE_PATH).is_empty() and state.snapshot()==before,"failed final report save leaves knowledge and final line unpublished")
	check(NpcDialogueActions.command(state,lib,"advance",path).is_empty() and state.narrative.flags.get(KNOWN,false),"retry final report publishes knowledge only after save")
	var invalid := after.duplicate(true)
	invalid.npcs[NPC].variants[PREFIX+"medicine.02"] = "missing"
	check(not lib.journal_error(invalid.npcs[NPC]).is_empty(),"unknown saved variant rejected")
	var bad := lib.definition.duplicate(true)
	bad.segments[PREFIX+"medicine.02"].variants[0].requires_flags = ["not-a-fact"]
	check(not NpcDialogueLibrary.new().configure(bad).is_empty(),"malformed branch condition rejected")
	check(map.loadout.snapshot()==snapshot,"model tests never alter map fixture")

func check_reviewed_chats(map: Node, talk: MapClinicDialog, lib: NpcDialogueLibrary) -> void:
	var original: Dictionary = map.loadout.narrative.duplicate(true)
	for pair: Array in [["base.story.yesongnian.apprentice_discount_seen","chat.apprentice_price"],["base.story.qinglanchujie.pharmacy_done","story.travel_medicine"]]:
		var journal := new_story(lib)
		journal.identity = original.identity.duplicate()
		journal.flags[pair[0]] = true
		map.loadout.narrative = journal
		map._shop_dialogue_command("select","chat")
		var id: String = PREFIX+pair[1]
		check(map.loadout.narrative.npcs[NPC].cursor.get("chat","")==id,"real shop opens "+lib.segments[id].label)
		await finish_ui(map)
		var rows: Array = talk._view.rows.filter(func(row): return row.segment_id==id)
		check(rows.size()==lib.segments[id].lines.size() and rows.all(func(row): return "{" not in row.text),"full chat history with resolved names: "+id)
		var fits := true
		for bubble: DialogueBubble in talk.dialogue_rows.get_children():
			if bubble.line_count>3 or bubble.text_label.get_line_count()>3 or bubble.text_label.get_line_height()*bubble.line_count>bubble.text_label.size.y+1: fits = false
		check(fits and talk.dialogue_scroll.get_v_scroll_bar().max_value>talk.dialogue_scroll.size.y,"shop bubbles fit and history scrolls: "+id)
	map.loadout.narrative = original
	talk.refresh_dialogue()

func check_interrupted_chat(map: Node, talk: MapClinicDialog, lib: NpcDialogueLibrary) -> void:
	var settings := root.get_node("GameSettings")
	var original: Dictionary = map.loadout.snapshot()
	var path: String = map.inventory_save_path
	var current := PREFIX+"chat.01"
	var priority := PREFIX+"chat.apprentice_price"
	map.inventory_save_path = "user://interrupted-ye.json"
	map.loadout.narrative.npcs[NPC] = new_story(lib).npcs[NPC]
	map.loadout.narrative.flags.erase("base.story.yesongnian.apprentice_discount_seen")
	map._shop_dialogue_command("select","chat")
	await click(talk.canvas.get_node("ShopBuyTab"))
	map._shop_benefit_tooltip_shown()
	await click(map.shop_dialog.conversation_tab)
	check(talk._view.topics[2].new and talk._view.can_continue,"new discount story appears over partial chat")
	settings.apply_values({"dialogue_speed":"slow"})
	talk.request_continue()
	check(talk.playback.is_revealing() and map.loadout.narrative.npcs[NPC].seen[current]==2,"body continues original chat before priority story")
	talk._activate_topic(2)
	check(not talk.playback.is_revealing() and not map.loadout.narrative.npcs[NPC].seen.has(priority),"first confirmation completes the revealing speech")
	settings.apply_values({"dialogue_speed":"instant"})
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	talk.handle_continue_input(key)
	check(map.loadout.narrative.npcs[NPC].cursor.chat==priority and map.loadout.narrative.npcs[NPC].seen[current]==2,"confirming highlighted new topic starts priority story")
	await finish_ui(map)
	var order: Array = map.loadout.narrative.npcs[NPC].order.duplicate()
	check(MapLoadoutStore.load_into(map.loadout,map.inventory_save_path).is_empty(),"reload before resuming earlier chat")
	await click(talk.topic_buttons[2])
	check(map.loadout.narrative.npcs[NPC].cursor.chat==current and talk.playback.labels[0]==talk.dialogue_rows.get_child(1).text_label,"resume targets earlier speech")
	settings.apply_values({"dialogue_speed":"slow"})
	talk.request_continue()
	await settle()
	var row: DialogueBubble = talk.dialogue_rows.get_child(2)
	check(talk.playback.labels[0]==row.text_label and talk.dialogue_scroll.get_global_rect().encloses(row.text_label.get_global_rect()),"revealed speech is on screen after interruption")
	check(map.loadout.narrative.npcs[NPC].seen[current]==3 and map.loadout.narrative.npcs[NPC].order==order and talk._view.rows[-1].segment_id==priority,"advance preserves history order")
	settings.apply_values({"dialogue_speed":"instant","dialogue_auto":true})
	talk.playback.finish_reveal()
	var working: String = map.inventory_save_path
	var hash_before := FileAccess.get_sha256(working)
	map.inventory_save_path = FAILURE_PATH
	talk._process(2.1)
	map.inventory_save_path = working
	talk.refresh_dialogue()
	talk._process(4.2)
	check(talk.dialogue_note.text.contains("保存") and map.loadout.narrative.npcs[NPC].seen[current]==3 and hash_before==FileAccess.get_sha256(working),"save error survives refresh without automatic retry")
	talk.request_continue()
	check(talk.dialogue_note.text.is_empty() and map.loadout.narrative.npcs[NPC].seen[current]==4,"manual retry clears error and advances once")
	talk._process(2.1)
	check(map.loadout.narrative.npcs[NPC].seen[current]==5,"auto playback resumes after successful retry")
	settings.apply_values({"dialogue_auto":false})
	await finish_ui(map)
	var last: int = lib.segments[current].lines.size()-1
	check(talk.playback.labels[0]==talk.dialogue_rows.get_child(last).text_label,"last resumed speech keeps focus when marked done")
	map.inventory_save_path = path
	check(map.loadout.restore(original).is_empty(),"restore original shop fixture")
	talk.refresh_dialogue()

func open_herbalist(map: Node) -> void:
	map.travel.current_node_id = HERB_POINT
	map.travel.map_position = map.travel.node_positions[HERB_POINT]
	map.travel.stop_at_current_node()
	map._visit_exploration(HERB_POINT)
	map.content.position = map.map_viewport.size*0.5-map.travel.map_position*map.content.scale
	map._select_destination(map.map_to_screen(map.travel.map_position))
	await settle()
	check(map.event_state.active_id==HERBALIST and map.shop_dialog.conversing,"town click opens talk first")

func finish_ui(map: Node) -> void:
	var guard := 0
	while map.shop_dialog.conversation_view._view.can_continue and guard<40:
		map._shop_dialogue_command("advance","")
		guard += 1
	await settle()
	check(guard<40,"UI dialogue terminates")

func capture(label: String) -> void:
	await settle()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://artifacts/"+label+".png")

func bridge_checks() -> void:
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	await settle()
	var point := "base.map.quyu.qingshihewan.point.n37"
	check(not map.event_state.try_start(point,point,true,"arrival"),"retired bridge dialogue stays retired")
	check(not map.loadout.narrative.flags.get(WATER,false) and not map.loadout.narrative.flags.get(RESCUE,false),"a bridge visit alone supplies neither observation nor rescue")
	map.free()
	await settle()

func run() -> void:
	root.get_node("GameSettings").apply_values({"dialogue_speed":"instant","dialogue_auto":false,"background_pause":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(2560,1440)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"town starts: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"load ordinary player content")
	var created := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"林溪","gender":"female","root_selection":{"elements":["water"]}},registry)
	check(created.error.is_empty(),"create ordinary shop customer: "+created.error)
	if not created.error.is_empty(): quit(1); return
	var raw: Dictionary = created.state.snapshot()
	raw.quests[QuestState.ID].counts.talk = 1
	raw.quests[QuestState.ID].story = QuestStory.migrated({"counts":raw.quests[QuestState.ID].counts})
	raw.map_location = QuestStory.data.shop.duplicate()
	check(map.loadout.restore(raw).is_empty(),"shop visit after morning")
	await open_herbalist(map)
	var shop: MapShopDialog = map.shop_dialog
	var talk: MapClinicDialog = shop.conversation_view
	if talk==null: quit(1); return
	var lib: NpcDialogueLibrary = talk.library
	check(lib!=null,"shared clinic dialogue library loaded")
	if lib==null: quit(1); return
	check(talk.backing.texture.atlas.resource_path==map.event_registry.events[HERBALIST].presentation.conversation_background,"requested conversation background")
	check(not shop.canvas.visible and talk.visible and not talk.treatment_tab.visible,"one visible modal canvas")
	check(talk.title_label.text=="药材铺" and talk.description_label.text==shop.description_label.text,"trade title and introduction retained")
	check(talk.conversation_tab.position.x<talk.canvas.get_node("ShopBuyTab").position.x and talk.canvas.get_node("ShopBuyTab").position.x<talk.canvas.get_node("ShopSellTab").position.x,"talk buy sell order")
	check(talk.dialogue_rows.get_child(0) is DialogueBubble and talk.dialogue_rows.get_child(0).portrait.texture.resource_path.ends_with("ui-portrait-npc-yesongnian.webp"),"clinic bubble uses elder portrait")
	await check_reviewed_chats(map,talk,lib)
	if DisplayServer.get_name()=="headless":
		model_checks(map,lib)
		# Keep this legacy UI fixture on ordinary dialogue; first quest has its own test.
		map.loadout.quests[QuestState.ID].counts.talk = 1
		QuestState.sync_flags(map.loadout)
		map.inventory_save_path = "res://artifacts/yesongnian-ui.json"
		await click(talk.continue_button)
		var before: Dictionary = map.loadout.narrative.duplicate(true)
		await click(talk.canvas.get_node("ShopBuyTab"))
		check(not shop.conversing and not shop.selling and shop.canvas.visible and not talk.visible,"native buy tab switches from conversation")
		await click(shop.sell_button)
		await click(shop.conversation_tab)
		check(shop.conversing and map.loadout.narrative==before,"native page switches do not repeat or advance welcome")
		await click(talk.leave_button)
		await open_herbalist(map)
		talk = shop.conversation_view
		check(map.loadout.narrative.npcs[NPC].seen[PREFIX+"welcome"]==2,"interrupted first welcome resumes on next visit")
		await finish_ui(map)
		await click(talk.continue_button)
		await click(talk.topic_buttons[0])
		await click(talk.continue_button)
		await click(talk.topic_buttons[1])
		await click(talk.topic_buttons[0])
		check(map.loadout.narrative.npcs[NPC].seen[PREFIX+"shop.01"]==2,"native topic switches resume partial line")
		var key := InputEventKey.new()
		key.keycode = KEY_SPACE
		key.physical_keycode = KEY_SPACE
		key.pressed = true
		root.push_input(key,true)
		await settle()
		check(map.loadout.narrative.npcs[NPC].seen[PREFIX+"shop.01"]==3,"space advances shop conversation once")
		before = map.loadout.narrative.duplicate(true)
		map.inventory_save_path = FAILURE_PATH
		await click(talk.continue_button)
		check(map.loadout.narrative==before and not talk.dialogue_note.text.is_empty(),"visible save failure leaves read cursor unchanged")
		map.inventory_save_path = "res://artifacts/yesongnian-ui.json"
		await click(talk.canvas.get_node("ShopBuyTab"))
		map.loadout.spirit_stones = 1000
		shop._refresh_page()
		var item: String = shop.selected_id
		var quantity := count(map.loadout,item)
		var price := shop.shop.buy_unit_price(item)
		await click(shop.buy_button)
		check(count(map.loadout,item)==quantity+1 and map.loadout.spirit_stones==1000-price,"purchase works after talk switch")
		await click(shop.sell_button)
		var slot := shop._visible_products.find_custom(func(p): return p.item_id==item)
		check(slot>=0,"newly purchased herb is sellable")
		if slot>=0: await click(shop.slots[slot])
		await click(shop.buy_button)
		check(count(map.loadout,item)==quantity and map.loadout.spirit_stones==1000-price+shop.shop.pricing.sell_unit_price(item),"sale works after talk switch")
		await click(shop.conversation_tab)
		check(map.loadout.narrative==before,"actual transactions preserve conversation")
		await click(talk.leave_button)
		await open_herbalist(map)
		talk = shop.conversation_view
		check(map.loadout.narrative.npcs[NPC].greeting.active==PREFIX+"greeting.daily.01","greeting starts on real reentry")
		before = map.loadout.narrative.duplicate(true)
		await click(talk.canvas.get_node("ShopSellTab"))
		await click(shop.conversation_tab)
		check(map.loadout.narrative==before,"ordinary greeting never rotates on tab switches")
		var restored: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
		check(MapLoadoutStore.load_into(restored,map.inventory_save_path).is_empty() and restored.narrative==before,"actual UI journal reloads")
		await check_interrupted_chat(map,talk,lib)
		map._close_shop()
		var other: Dictionary = map.event_registry.events[EVENT]
		shop.present(other,map.shops[EVENT],map.loadout,map.player_status)
		check(shop.conversation_view!=null and shop.conversation_view.library!=null and shop.conversation_view.library.definition.id=="base.npc.qianwanshun" and shop.conversation_tab.visible and shop.buy_tab.position.x==828-MapShopDialog.FRAME.position.x,"general shop has independent merchant dialogue without herbalist dialogue")
		shop.hide()
		var invalid_event: Dictionary = map.event_registry.events[HERBALIST].duplicate(true)
		invalid_event.presentation = []
		check(not MapEventRegistry.new().configure([invalid_event],[HERB_POINT]).is_empty(),"malformed shop presentation rejected safely")
	else:
		await capture("yesongnian-welcome")
		await finish_ui(map)
		for stage in 2:
			map._shop_dialogue_command("select","medicine")
			await finish_ui(map)
		map._shop_dialogue_command("select","medicine")
		await finish_ui(map)
		# Review the longest topic label while retaining actual authored bubbles.
		var preview := new_story(lib)
		for stage in 2: read_stage(preview,lib,"medicine")
		map.loadout.narrative = preview
		talk.refresh_dialogue()
		await capture("yesongnian-topics")
		var button: Button = talk.topic_buttons[1]
		var style := button.get_theme_stylebox("normal")
		check(button.text=="药材与丹药有何不同？" and button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x<=button.size.x-style.content_margin_left-style.content_margin_right,"longest topic fits its frame")
		var narrative: Dictionary = map.loadout.narrative.duplicate(true)
		shop.set_selling(false)
		await capture("yesongnian-buy")
		shop.set_selling(true)
		await capture("yesongnian-sell")
		check(map.loadout.narrative==narrative,"static trade previews retain narrative")
	map.queue_free()
	await settle()
	if DisplayServer.get_name()=="headless": await bridge_checks()
	root.get_node("UiButtonAudio").player.stop()
	await create_timer(0.1).timeout
	print("YESONGNIAN: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
