extends "res://tests/female_dialogue_gender_tests.gd"

const Q = preload("res://scripts/quests/mountain_side_quests.gd")
const D = preload("res://scripts/quests/qinglan_departure_quest.gd")
const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")
const FAREWELL := "base.story.qinglanchujie.pharmacy_done"
const PATH := "user://dialogue-continuity-20261202/test-working.json"

func journal_versions() -> void:
	for npc: String in ["mother", "yesongnian"]:
		var library := NpcDialogueLibrary.new()
		check(library.load_file("res://data/dialogues/%s.json" % npc).is_empty(), "load chat library")
		var sid := "base.dialogue.mother.town" if npc == "mother" else "base.dialogue.yesongnian.chat.02"
		for gender: String in ["female", "male"]:
			for late: bool in [false, true]:
				var narrative := opening(library, gender)
				narrative.flags[FAREWELL] = late
				var journal: Dictionary = narrative.npcs[library.definition.id]
				journal.selected = library.segments[sid].topic
				DialogueJournal._reveal(narrative, library, sid, 0)
				check(journal.get("variants", {}).get(sid, "") == ("after_pharmacy" if late else ""), "version follows progress on first reading")
				if npc=="mother" and not late:
					for count in [1,2,3]:
						var partial := narrative.duplicate(true)
						for i in count-1: DialogueJournal.advance(partial,library,0)
						partial.flags[FAREWELL] = true
						partial.flags[D.JOINED_FLAG] = true
						var resumed := DialogueJournal.normalized(JSON.parse_string(JSON.stringify(partial)))
						check(resumed.npcs[library.definition.id].seen[sid]==count,"preserves the interrupted sentence")
						finish(resumed,library)
						var log_text := texts(DialogueJournal.view(resumed,library,{}))
						check("不能让叶伯等我" in log_text and "得赶着去药铺" not in log_text,"late continuation keeps the original topic without claiming current employment")
				narrative.flags[FAREWELL] = true
				var restored := DialogueJournal.normalized(JSON.parse_string(JSON.stringify(narrative)))
				finish(restored, library)
				var history := texts(DialogueJournal.view(restored, library, {}))
				var new_line := "隔壁一卸门板" if npc == "mother" else "哪样是白学的"
				var old_line := "去药铺可不能让叶伯等我呀" if npc == "mother" else "打杂的活儿"
				if npc == "yesongnian":
					check("还在药铺" not in history, "finishing either version after farewell never claims current employment")
				check(sid in restored.npcs[library.definition.id].done and history.contains(new_line if late else old_line), "reload and reread keep the original conversation")

func home_visits(state: MapLoadoutState) -> void:
	var seed := state.snapshot()
	state.growth = CultivationGrowth.initial(1)
	var chapter := D.story(state)
	chapter.accepted_location = D.data.accepted_location
	chapter.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed","registration"]
	chapter.token_received = true
	state.map_location = D.data.locations.clinic.duplicate()
	QuestState.sync_flags(state)
	var registered := state.snapshot()
	for who in ["suqinghe","yesongnian"]:
		var library := NpcDialogueLibrary.new()
		check(library.load_file("res://data/dialogues/%s.json"%who).is_empty(),"load reunion")
		var sid := "base.dialogue.%s.story.return"%who
		for mode in (4 if who=="suqinghe" else 1):
			for peak in [false,true]:
				for entrusted in [false,true]:
					check(state.restore(registered).is_empty(),"fresh registration")
					state.narrative = opening(library,"female" if peak else "male")
					chapter = D.story(state)
					if peak:
						chapter.done.append("residence")
						chapter.visited_peaks.append("baicaofeng")
					if entrusted: chapter.message_entrusted = true
					QuestState.sync_flags(state)
					var npc: Dictionary = state.narrative.npcs[library.definition.id]
					if mode>=2: state.narrative.flags[Q.QINGHE_MET] = true
					if mode%2==1:
						npc.greeting = DialogueGreetings.initial()
						npc.greeting.once_done = ["base.dialogue.suqinghe.greeting.return_injured"]
					check(DialogueJournal.select(state.narrative,library,"chat",0,{}).is_empty() and npc.seen.has(sid),"start reunion")
					var archived := state.narrative.duplicate(true)
					# Lack of a selected ending means this was opened before the update.
					var old: Dictionary = archived.npcs[library.definition.id]
					old.erase("endings")
					if who=="yesongnian": old.erase("variants")
					finish(archived,library)
					check(library.journal_error(old).is_empty() and "托我" not in texts(DialogueJournal.view(archived,library,{})),"legacy conversation finishes without new lines")
					if not peak:
						chapter.done.append("residence")
						chapter.visited_peaks.append("baicaofeng")
					chapter.message_entrusted = true
					QuestState.sync_flags(state)
					var restored := DialogueJournal.normalized(JSON.parse_string(JSON.stringify(state.narrative)))
					finish(restored,library)
					var journal: Dictionary = restored.npcs[library.definition.id]
					var text := texts(DialogueJournal.view(restored,library,{}))
					check(DialogueJournal.valid_record(restored) and library.journal_error(journal).is_empty() and sid in journal.done,"resume and archive selected lines")
					check(("托我" in text)==entrusted,"only pass on a real message")
					if who=="suqinghe":
						check(("哪儿疼" in text)==(mode%2==1) and ("离药园不远" in text)==peak and ("先来看我" in text)!=peak and "医案" in text,"hurt first, then actual mountain news")
					else:
						check("小秤" in text and ("窗外" in text)==peak and ("还没顾上" in text)!=peak,"scale and actual residence")
					if journal.has("endings"):
						journal.endings[sid] = "unknown"
						check(not library.journal_error(journal).is_empty(),"reject invalid ending")
	var mother := NpcDialogueLibrary.new()
	check(mother.load_file("res://data/dialogues/mother.json").is_empty(),"load family talk")
	const MEAL := "base.dialogue.mother.home_meal"
	for topic in ["","trial","desk"]:
		check(state.restore(registered).is_empty(),"reset family visit")
		state.map_location = HomecomingQuest.data.home.duplicate()
		state.narrative = opening(mother,"female" if topic=="desk" else "male")
		if topic=="desk":
			for _i in mother.topics.chat.initial.size():
				DialogueJournal.select(state.narrative,mother,"chat",0,{})
				finish(state.narrative,mother)
			check("base.dialogue.mother.dinner" in state.narrative.npcs[HomecomingQuest.MOTHER].done,"previous family dinner was read")
		chapter = D.story(state)
		chapter.done.append_array(["residence","letters"])
		chapter.visited_peaks = D.data.exploration.peaks.map(func(p): return p.id)
		if not topic.is_empty(): chapter.letter_topic = topic
		QuestState.sync_flags(state)
		check(DialogueJournal.next_segment(state.narrative,mother,"chat",{})==MEAL,"the letter precedes ordinary conversation")
		check(NpcDialogueActions.command(state,mother,"visit",PATH).is_empty() and MapLoadoutStore.load_into(state,PATH).is_empty(),"reload meal in progress")
		var first := DialogueJournal.view(state.narrative,mother,{})
		check(first.can_continue and first.topics.is_empty() and first.rows[-1].segment_id==MEAL and "信" in first.rows[-1].text,"first line acknowledges the letter")
		finish(state.narrative,mother)
		var history := texts({"rows":DialogueJournal.view(state.narrative,mother,{}).rows.filter(func(row): return row.segment_id==MEAL)})
		check(("旧木片" in history)==(topic=="desk") and ("手心全是汗" in history)==(topic=="trial") and ("鱼干" in history)==topic.is_empty(),"family meal matches the letter")
		check(NpcDialogueActions.command(state,mother,"visit",PATH).is_empty() and not DialogueJournal.view(state.narrative,mother,{}).can_continue and DialogueJournal.next_segment(state.narrative,mother,"chat",{})!=MEAL,"no second meal")
	clinic_letters(state,registered)
	check(state.restore(seed).is_empty(),"restore initial state")

func clinic_letters(state: MapLoadoutState, registered: Dictionary) -> void:
	var su := NpcDialogueLibrary.new()
	check(su.load_file("res://data/dialogues/suqinghe.json").is_empty(),"load clinic letters")
	for mode: String in ["plain","sleeve","hurt","tired"]:
		check(state.restore(registered).is_empty(),"reset clinic visit")
		state.narrative = identity("female" if mode in ["plain","tired"] else "male")
		var chapter := D.story(state)
		chapter.done.append("residence")
		chapter.visited_peaks = D.data.exploration.peaks.map(func(p): return p.id)
		if mode=="sleeve":
			state.narrative = opening(su,"male")
			QuestState.sync_flags(state)
			check(DialogueJournal.select(state.narrative,su,"chat",0,{}).is_empty(),"meet before letters")
			finish(state.narrative,su)
			check(Q.CLINIC_RETURN in state.narrative.npcs[su.definition.id].done,"earlier reunion finished")
		if mode!="plain": chapter.done.append_array(D.GARDEN_SCENES)
		chapter.active = "letters"
		chapter.location = D.data.locations.letters.duplicate()
		state.map_location = chapter.location.duplicate()
		chapter.letter_topic = "desk"
		chapter.line = D.event("letters",state).lines.size()-1
		var issue := D.command(state,PATH,"advance")
		check(issue.is_empty(),"finish actual letters: "+issue)
		if not issue.is_empty(): return
		if mode=="plain": D.story(state).done.append_array(D.GARDEN_SCENES)
		state.set_map_location(RiverQuest.TOWN,D.data.locations.clinic.point_id)
		check(Q.clinic_letter_pending(state) and not Q.scene_ready(state,Q.QINGHE,"invite"),"letter before invitation")
		var context := {"resources":{"hp":1 if mode=="hurt" else 100,"stamina":1 if mode=="tired" else 100},"maxima":{"hp":100,"stamina":100}}
		check(NpcDialogueActions.command(state,su,"visit",PATH,"",context).is_empty(),"visit clinic")
		var view := DialogueJournal.view(state.narrative,su,{})
		check(view.can_continue and view.topics.is_empty() and view.rows[-1].segment_id==Q.CLINIC_LETTER and "信" in view.rows[-1].text,"letter before greetings "+mode)
		check(not NpcDialogueActions.command(state,su,"select",PATH,"chat").is_empty(),"cannot skip a letter by changing topic")
		check(NpcDialogueActions.command(state,su,"advance",PATH).is_empty() and MapLoadoutStore.load_into(state,PATH).is_empty() and NpcDialogueActions.command(state,su,"visit",PATH).is_empty(),"resume clinic visit")
		var npc: Dictionary = state.narrative.npcs[su.definition.id]
		check(npc.seen.get(Q.CLINIC_LETTER)==2 and npc.get("variants",{}).get(Q.CLINIC_LETTER,"plain")==mode,"same line and same health or journey variant")
		finish(state.narrative,su)
		var history := texts({"rows":DialogueJournal.view(state.narrative,su,{}).rows.filter(func(row): return row.segment_id==Q.CLINIC_LETTER)})
		check(("袖子" in history)==(mode=="sleeve") and ("到时候换我带你走" in history)==(mode=="plain"),"mention only what was in the letter")
		check(not Q.clinic_letter_pending(state) and Q.scene_ready(state,Q.QINGHE,"invite"),"next visit can start the outing")
		check(NpcDialogueActions.command(state,su,"visit",PATH).is_empty() and DialogueJournal.next_segment(state.narrative,su,"chat",{}) not in [Q.CLINIC_LETTER,Q.CLINIC_RETURN],"no repeated letter or outdated surprise")
		check(state.narrative.npcs[su.definition.id].greeting.phase=="sect_return","either reunion enables later sect greetings")

func first_page(state: MapLoadoutState) -> void:
	var seed := state.snapshot()
	var saved := Q.story(state,Q.MARKS)
	saved.accepted_location = Q.data.quests[Q.MARKS].accepted_location
	saved.done = ["intro","explain","shore","mine"]
	for mark: String in Q.data.quests[Q.MARKS].marks:
		saved.records[mark] = {"status":"interpreted" if mark=="landing" else "observed","observed_at":0}
	state.map_location = Q.data.quests[Q.MARKS].scenes.compile.location.duplicate()
	var fixture := state.snapshot()
	var cues := {"":"以后走到哪里","help":"担架","travel":"再厚点儿","father":"东海栈桥"}
	for motive: String in cues:
		check(state.restore(fixture).is_empty(),"reset first volume")
		HomecomingQuest.story(state).motive = motive
		if motive.is_empty(): HomecomingQuest.story(state).erase("motive")
		check(Q.command(state,PATH,Q.MARKS,"begin","compile").is_empty(),"open first volume "+motive)
		if Q.story(state,Q.MARKS).active.is_empty(): break
		var scene := Q.current_event(state,Q.MARKS)
		check(Q.story(state,Q.MARKS).variant==motive and cues[motive] in str(scene.lines),"match motive "+motive)
		if not motive.is_empty():
			var index := int(scene.female_lines.keys()[0])
			check(DialogueJournal.render_event_line(scene,index,identity("female"))!=scene.lines[index],"alternate voice "+motive)
			var interrupted := state.snapshot()
			interrupted.quests[Q.MARKS].erase("variant")
			check(state.restore(interrupted).is_empty() and cues[""] in str(Q.current_event(state,Q.MARKS).lines),"old open volume keeps original ending")
		check(MapLoadoutStore.load_into(state,PATH).is_empty(),"reload volume")
		Q.story(state,Q.MARKS).line = scene.lines.size()-2
		check(Q.command(state,PATH,Q.MARKS,"advance").is_empty() and not Q.dock_travel_unlocked(state),"last line precedes unlock")
		check(MapLoadoutStore.load_into(state,PATH).is_empty() and Q.current_event(state,Q.MARKS).lines.back()==scene.lines.back(),"persist branch tail")
		check(Q.command(state,PATH,Q.MARKS,"advance").is_empty() and Q.dock_travel_unlocked(state),"only finished volume unlocks dock")
	check(state.restore(seed).is_empty(),"restore before first volume")

func residence_notes(state: MapLoadoutState) -> void:
	var seed := state.snapshot()
	state.growth = CultivationGrowth.initial(1)
	var chapter := D.story(state)
	chapter.accepted_location = D.data.accepted_location
	chapter.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed","registration"]
	chapter.token_received = true
	state.map_location = D.data.locations.residence.duplicate()
	var fixture := state.snapshot()
	var book: Dictionary = RiverQuest.data.scenes.gift_book.reward
	for mode in ["pending","plain","guided"]:
		check(state.restore(fixture).is_empty(),"reset residence")
		if mode=="pending": RiverQuest.story(state).parcels.gift_book = book.duplicate()
		else: check(state.add_reward(book).is_empty(),"collect reading copy")
		if mode=="guided": HomecomingQuest.story(state).motive = "help"
		check(D.command(state,PATH,"begin","residence").is_empty(),"start residence "+mode)
		var scene := D.event("residence",state)
		check(scene.lines.size()==scene.line_speakers.size() and D.story(state).get("book_note_mode")==mode,"speaker alignment "+mode)
		check(("引气诀" in str(scene.lines))==(mode!="pending") and ("娘教你" in str(scene.lines))==(mode=="guided"),"book and lesson require their own history")
		check(("今日教习告假" in str(scene.lines))==(mode!="pending") and scene.illustration.end_line==8,"joke only after departure with book")
		D.story(state).line = scene.lines.size()-2
		check(D.command(state,PATH,"advance").is_empty() and MapLoadoutStore.load_into(state,PATH).is_empty() and D.story(state).line==scene.lines.size()-1,"resume last residence line")
		check(D.command(state,PATH,"advance").is_empty() and "residence" in D.story(state).done and not D.story(state).has("book_note_mode"),"settle once")
	check(state.restore(seed).is_empty(),"restore before residence")

func local_objects(state: MapLoadoutState) -> void:
	var seed := state.snapshot()
	var han := NpcDialogueLibrary.new()
	check(han.load_file("res://data/dialogues/hantieshan.json").is_empty(),"Han content")
	state.narrative = opening(han,"female")
	const BURR := "base.dialogue.hantieshan.equipment.burr"
	for category in ["armor","throwable","artifact","talisman","weapon"]:
		for item: String in state.records:
			if state.records[item].get("category")==category:
				MapLoadoutState.Achievements.add_kind(state,"enhanced_kinds",item)
				break
		check(NpcDialogueActions.command(state,han,"select",PATH,"equipment").is_empty(),"select forge topic")
		check((BURR in state.narrative.npcs[han.definition.id].seen)==(category=="weapon"),"weapon only "+category)
		finish(state.narrative,han)
	check("还在擦什么呀" in texts(DialogueJournal.view(state.narrative,han,{})) and DialogueJournal.next_segment(state.narrative,han,"equipment",{})!=BURR,"female wording and one reading")
	check(state.restore(seed).is_empty(),"restore before bench")
	var bench := OldBenchQuest.story(state)
	bench.merge({"accepted_location":OldBenchQuest.data.accepted_location,"tools_received":true,"iron_used":true,"repaired":true,"tools_returned":true,"completed":true},true)
	state.map_location = OldBenchQuest.data.tree.duplicate()
	check(OldBenchQuest.command(state,PATH,"begin","after").is_empty() and OldBenchQuest.command(state,PATH,"advance").is_empty(),"first observation")
	check(MapLoadoutStore.load_into(state,PATH).is_empty() and OldBenchQuest.story(state).line==1 and not OldBenchQuest.story(state).after_seen,"resume before offered seat")
	check(OldBenchQuest.command(state,PATH,"advance").is_empty() and OldBenchQuest.story(state).after_seen and OldBenchQuest.interaction(state,state.map_location.map_id,state.map_location.point_id).is_empty(),"return tree to achievements")
	check(state.restore(seed).is_empty(),"restore before local stories")

func outing_versions(state: MapLoadoutState) -> void:
	var main := D.story(state)
	main.done = ["mother", "pharmacy", "clinic", "outpost"]
	main.accepted_location = D.data.accepted_location
	main.token_received = true
	state.narrative.flags[HomecomingQuest.COMPLETED_FLAG] = true
	check(Q._variant(state, Q.QINGHE, "tree") == "", "before gate uses plans for the future")
	main.done.append_array(["mountain_gate", "gate"])
	var invite: Dictionary = Q.data.quests[Q.QINGHE].scenes.invite
	state.map_location = invite.location.duplicate(true)
	check(not Q.command(state, PATH, Q.QINGHE, "begin", "invite").is_empty(), "visiting the gate alone no longer unlocks a walk")
	Q.story(state, Q.QINGHE).merge({"active":"invite","location":invite.location.duplicate(),"accepted_location":Q.data.quests[Q.QINGHE].accepted_location,"variant":"returned"},true)
	check(Q.command(state, PATH, Q.QINGHE, "begin", "invite").is_empty(), "resume a legacy invitation before settling")
	for i in int(invite.choice_line): check(Q.command(state, PATH, Q.QINGHE, "advance").is_empty(), "approach choice")
	check(Q.command(state, PATH, Q.QINGHE, "defer").is_empty() and Q.story(state, Q.QINGHE).deferred, "defer the invitation")
	check(Q.command(state, PATH, Q.QINGHE, "begin", "invite").is_empty() and Q.choosing(state, Q.QINGHE), "return to the invitation")
	check(Q.command(state, PATH, Q.QINGHE, "agree").is_empty(), "accept invitation")
	for i in invite.lines.size():
		if Q.story(state, Q.QINGHE).active.is_empty(): break
		check(Q.command(state, PATH, Q.QINGHE, "advance").is_empty(), "leave the clinic together")
	state.map_location = Q.data.quests[Q.QINGHE].scenes.tree.location.duplicate(true)
	check(Q.command(state, PATH, Q.QINGHE, "begin", "tree").is_empty() and Q.story(state, Q.QINGHE).variant == "gate_visit", "gate visit precedes settling in")
	check(Q.current_event(state, Q.QINGHE).lines[5].contains("走到山门"), "tree asks about the mountain road")
	check(MapLoadoutStore.load_into(state, PATH).is_empty() and state.narrative.flags.get(FAREWELL, false), "farewell receipt restores late chat for old saves")
	D.story(state).done.append_array(["reunion", "root_test", "trial_intro", "trial_battle", "trial_passed", "registration", "residence"])
	check(Q._variant(state, Q.QINGHE, "tree") == "returned" and Q.current_event(state, Q.QINGHE).lines[5].contains("走到山门"), "settling changes fresh conversations and preserves in-progress ones")
	check(Q.event(Q.QINGHE, "tree", false, false, "returned").lines[5].contains("住着"), "settled player can discuss residence")

func receipts(state: MapLoadoutState) -> void:
	var scenes: Dictionary = Q.data.quests[Q.NAME].scenes
	var saved := Q.story(state, Q.NAME)
	saved.accepted_location = Q.data.quests[Q.NAME].accepted_location
	saved.done = ["intro", "help"]
	saved.active = "confront"
	saved.location = scenes.confront.location.duplicate(true)
	state.map_location = saved.location.duplicate(true)
	saved.line = scenes.confront.transfer.line
	check(scenes.confront.lines[saved.line].contains("请口茶"), "the offer of tea opens the reward")
	var coins := state.spirit_stones
	check(Q.command(state, PATH, Q.NAME, "advance").is_empty() and Q.story(state, Q.NAME).reward_pending, "reward awaits confirmation")
	check(Q.command(state, PATH, Q.NAME, "accept").is_empty() and state.spirit_stones == coins+6, "receive the six stones")
	check(Q.command(state, PATH, Q.NAME, "accept").is_empty() and state.spirit_stones == coins+6, "receipt prevents repeat payment")
	for balance: int in [0, 1]:
		saved = Q.story(state, Q.NAME)
		saved.merge({"active":"snacks", "done":["intro","help","confront"], "transfers":["confront"], "sponsored_transfers":[], "line":scenes.snacks.transfer.line, "reward_pending":true, "location":scenes.snacks.location}, true)
		state.map_location = saved.location.duplicate(true)
		state.spirit_stones = balance
		check(Q.command(state, PATH, Q.NAME, "accept").is_empty() and state.spirit_stones == 0, "funded and empty purses settle correctly")
		check(("snacks" in Q.story(state, Q.NAME).sponsored_transfers) == (balance == 0), "Xie pays only for an empty purse")
		var event := Q.current_event(state,Q.NAME)
		check("拆开纸包" in event.lines[int(event.illustration.start_line)] and ("下次你可要补上" in str(event.lines))==(balance==0),"picture starts at sharing, only an empty purse prompts the joke")
		check("进来坐坐" in str(event.lines) and "进来坐坐" not in str(Q.event(Q.YUNSHU,"return").lines),"only the snack scene invites a return")

func patrol_progress(state: MapLoadoutState) -> void:
	state.growth = CultivationGrowth.initial(1)
	var saved := Patrol.story(state)
	saved.cycle = Patrol.month(state)
	saved.accepted_location = Patrol.data.accepted_location
	for i: int in [0, 0, 1]: Patrol.record_victory(state, Patrol.data.eligible_events[i].event_id)
	check(Patrol.event("reminder", state).lines[0].contains("记了2处，还差1处"), "repeat victory counts once in Zhou's reply")
	Patrol.record_victory(state, Patrol.data.eligible_events[2].event_id)
	check(Patrol.ready(state), "three separate victories allow collection")
	state.calendar.elapsed_days += 30
	Patrol.sync_month(state)
	check(not Patrol.accepted(state) and Patrol.available(state), "new month requires accepting again")

func run() -> void:
	preload("res://tests/fixtures/legacy_patrol.gd").enable()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH.get_base_dir()))
	journal_versions()
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "load game content")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "create isolated game state")
	if created.error.is_empty():
		var state: MapLoadoutState = created.state
		var original := state.snapshot()
		RiverQuest.story(state).accepted_location = RiverQuest.RIVER
		RiverQuest.story(state).done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
		HomecomingQuest.story(state).merge({"accepted_location":HomecomingQuest.data.shop.map_id,"letter_received":true,"home_reunited":true,"guidance_completed":true},true)
		first_page(state)
		residence_notes(state)
		check(state.restore(original).is_empty(),"restore original")
		local_objects(state)
		home_visits(state)
		var before_outing := state.snapshot()
		outing_versions(state)
		check(state.restore(before_outing).is_empty(), "start the separate Yunshu case without a companion")
		receipts(state)
		patrol_progress(state)
	print("DIALOGUE CONTINUITY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
