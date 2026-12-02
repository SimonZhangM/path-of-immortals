extends "res://tests/female_dialogue_gender_tests.gd"

const Q = preload("res://scripts/quests/mountain_side_quests.gd")
const D = preload("res://scripts/quests/qinglan_departure_quest.gd")
const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")
const FAREWELL := "base.story.qinglanchujie.pharmacy_done"
const PATH := "res://artifacts/dialogue-continuity-20261202/test-working.json"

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
				narrative.flags[FAREWELL] = true
				var restored := DialogueJournal.normalized(JSON.parse_string(JSON.stringify(narrative)))
				finish(restored, library)
				var history := texts(DialogueJournal.view(restored, library, {}))
				var new_line := "隔壁一卸门板" if npc == "mother" else "哪样是白学的"
				var old_line := "得赶着去药铺" if npc == "mother" else "我还在药铺里打杂"
				check(sid in restored.npcs[library.definition.id].done and history.contains(new_line if late else old_line), "reload and reread keep the original conversation")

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
	check(Q.command(state, PATH, Q.QINGHE, "begin", "invite").is_empty(), "open return invitation")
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

func patrol_progress(state: MapLoadoutState) -> void:
	state.quests[QuestState.ID].counts.deliver = 1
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
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	journal_versions()
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "load game content")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "create isolated game state")
	if created.error.is_empty():
		var state: MapLoadoutState = created.state
		outing_versions(state)
		receipts(state)
		patrol_progress(state)
	print("DIALOGUE CONTINUITY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
