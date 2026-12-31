extends "res://tests/character_outings_tests.gd"
## A recruited fox on the assessment terrace and on the return from field battles.
const Fox = Q.FoxReturn
const POINT := "base.map.quyu.qinglanzong.point.n31"

func run() -> void:
	create_timer(110).timeout.connect(func(): quit(2))
	directory = "user://fox-story-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1920,1080)
	seed_quest_save(path,D.data.locations.trial_intro.map_id,31)
	await switch_to("qinglanzong",31)
	if failures: quit(1); return
	var raw := state.snapshot()
	raw.growth.realm = 1
	raw.growth.layer = 1
	var chapter: Dictionary = raw.quests[D.ID]
	chapter.accepted_location = D.data.accepted_location
	chapter.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test"]
	chapter.token_received = true
	check(state.restore(raw).is_empty(),"prepare the individual exam")
	check(D.command(state,path,"begin","trial_intro")=="" and D.event("trial_intro",state).lines==D.data.scenes.trial_intro.lines,"solo script unchanged")
	raw.quests[Q.FOX].accepted_location = Q.data.quests[Q.FOX].accepted_location
	raw.quests[Q.FOX].done = Fox.STEPS.duplicate()
	Fox.Roster.recruit(raw.narrative,Fox.Roster.FOX)
	raw.narrative.flags[RiverQuest.CULTIVATION_UNLOCKED_FLAG] = true
	check(state.restore(raw)=="","recruited fixture")
	check(state.companion_growth[Fox.Roster.FOX] == MapLoadoutState.CompanionGrowth.initial(), "Legacy joined save initializes without historical awards")
	var corrupt := state.snapshot()
	corrupt.companion_growth[Fox.Roster.FOX].progress = -1
	check(not state.restore(corrupt).is_empty() and state.companion_growth[Fox.Roster.FOX].progress == 0, "Bad progress cannot replace live records")
	var board: Dictionary = RiverQuest.data.scenes.gift_board.reward
	check(state.add_reward(board)=="" and state.select_board(board.item_id)=="","equip Xiaolan")
	check(MapLoadoutStore.save(state,path)=="","save fixture")
	if not failures: await exam()
	if not failures: await field()
	Meta.stop()
	map.deactivate_location()
	map.free()
	print("FOX_COMPANION_STORY ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func exam() -> void:
	arrive(31)
	var intro := D.event("trial_intro",state)
	check(intro.lines.size()==8 and intro.lines.slice(0,4)==D.data.scenes.trial_intro.lines.slice(0,4),"four original lines then fox")
	if failures: return
	for i in 6: map._advance_dialogue()
	await switch_to("qinglanzong",31)
	check(D.story(state).line==6 and map.event_state.current_line()==intro.lines[6],"restore expanded introduction")
	map._advance_dialogue()
	check(map.event_state.current_speaker_id()=="base.npc.shenyanzhou","Shen talks to the fox")
	map._advance_dialogue()
	var controller = map.qinglan_departure_controller
	check(controller.choices.visible and D.battle_ready(state) and not D.story(state).has("trial_with_fox"),"one uninterrupted choice")
	controller.finish()
	check(not map.event_state.is_active() and controller.try_arrival(POINT,true) and controller.choices.visible,"defer and resume without the intro")
	if failures: return
	controller.choices.hide()
	controller._prepare_trial_encounter()
	await fight(true)
	if failures: return
	var result := D.event("trial_passed",state)
	check(D.story(state).active=="trial_passed" and result.lines[1]==D.data.trial_rules.excellent_line and result.lines[2]==D.data.trial_rules.fox_passed_line,"praise and reunion")
	state.narrative.flags.erase(D.EXCELLENT_FACT)
	check(D.event("trial_passed",state).lines[2]==result.lines[2],"same reunion after normal pass")
	for i in result.lines.size(): map._advance_dialogue()
	check(D.trial_replay_ready(state) and Fox.Roster.joined(state.narrative,Fox.Roster.FOX),"membership and timed rematch survive")

	check(controller.try_arrival(POINT,true) and controller.fight_button.text=="再次挑战","timed rematch has no new introduction")
	controller.choices.hide()
	controller._prepare_trial_encounter()
	await fight(true)
	if failures: return
	check(not map.event_state.is_active() and D.trial_replay_ready(state),"no story replay on the second victory")
	check(state.companion_growth[Fox.Roster.FOX].progress == 0, "Both timed trials exclude companion rewards")

	# The same opponent becomes a practice partner after the two letters.
	var chapter := D.story(state)
	chapter.done.append_array(["registration","residence","letters"])
	chapter.visited_peaks.assign(D.data.exploration.peaks.map(func(peak): return peak.id))
	D.sync_membership_flags(state)
	state.achievements.trial_best_usec = 56000000
	state.companion_growth[Fox.Roster.FOX].progress = 49000
	check(MapLoadoutStore.save(state,path).is_empty(), "Prepare a practice promotion")
	map._ensure_companion_view()
	check(is_equal_approx(map.companion_screen.progress.ratio, 0.98), "Read pre-promotion progress")
	check(controller.try_arrival(POINT,true) and D.training_ready(state),"practice opens after letters")
	await fight(false)
	map._ensure_companion_view()
	check(map.companion_screen.skill.value == 6 and map.companion_screen.progress.value == 1000 and map.companion_screen.progress.max_value == 65000, "Same-form screen refreshes after practice")
	check(not map.event_state.is_active() and not state.narrative.flags.has(Fox.SLASH_SEEN),"practice cannot trigger the field scene")
	check(state.achievements.trial_best_usec<=45000000,"practice retains personal best eligibility")
	check(controller.try_arrival(POINT,true), "Open a second practice")
	await map._start_encounter_battle(false)
	var game: GameManager = current_scene.get_node("GameManager")
	var flow = current_scene.get_node("MapBattleReturn")
	game.set_process(false)
	game.start_battle()
	game.enemies[0].hp = 250
	check(game.request_retreat() and flow.reward_error.is_empty(), "Settle partial practice")
	check(game.loot_companion_caption.is_empty() and not game.loot_summary.is_empty(), "Practice retreat rewards only the player")
	check((await flow.return_to_map()).is_empty() and state.companion_growth[Fox.Roster.FOX].progress == 1000, "No companion progress for retreat")
	await settle()

func fight(trial: bool, seconds := 5.2) -> void:
	check(map.event_state.phase=="encounter","ready to fight")
	if failures: return
	await map._start_encounter_battle(trial)
	check(current_scene!=map,"entered battle")
	if failures: return
	var game: GameManager = current_scene.get_node("GameManager")
	var ui = current_scene.get_node("MainUI")
	var flow = current_scene.get_node("MapBattleReturn")
	game.set_process(false)
	ui._refresh()
	var before: Dictionary = state.companion_growth[Fox.Roster.FOX].duplicate()
	if not trial:
		check(game.simulation.state.trait_runtime["run.trait.0.0.0"].trait.value == (5 if game.free_practice else 6), "Skill follows saved layer before combat")
	if seconds < 5.0:
		var boards := {}
		for item: Dictionary in game.storage.entries(): boards[item.item_id] = item.instance_id
		game.set_adjustment(true)
		check(game.change_board(boards["base.map_item.bag_board"]) and game.simulation.state.companions[0].is_empty(), "Switching to the bag removes support")
		check(game.change_board(boards["base.map_item.qinglan_board_1"]) and game.simulation.state.trait_runtime["run.trait.0.0.0"].trait.value == 6, "Re-deploy the saved layer")
		game.set_adjustment(false)
	check(ui.ally_panel.companion_cards.size()==int(not trial) and ui.infusion.visible!=trial,"support controls match this fight")
	game.set_speed(1)
	game.start_battle()
	game.simulation.advance(seconds,true)
	# Let the real skill timer run, then finish the fixture at a fixed time.
	if not game.simulation.state.is_finished(): game.simulation._finish("victory",roundi(seconds*1000000))
	if game.free_practice: flow.save_path = directory+"missing/rewards.json"
	game._process(0)
	if game.free_practice:
		check(not flow.reward_error.is_empty() and game.loot_companion_caption.is_empty() and game._durable_snapshot.companion_growth[Fox.Roster.FOX] == before,"A failed save does not publish a promotion")
		flow.save_path = path
		flow._record_result()
		check(game.loot_companion_caption == "小狐狸　修为 +20（升至二层）", "Retry shows exactly one promotion")
		check(game.simulation.state.trait_runtime["run.trait.0.0.0"].trait.value == 5 and game.companions[0].traits[0].value == 5, "Keep this battle's values for review")
	var expected := before.duplicate()
	if not trial:
		var points := 20 if game.free_practice else int(game.enemies[0].definition.progression_rewards.cultivation)
		MapLoadoutState.CompanionGrowth.award(expected,points * 100)
	check(flow._award_victory().is_empty() and game._durable_snapshot.companion_growth[Fox.Roster.FOX] == expected, "Revisiting a receipt cannot grant twice")
	check(Fox.won_with_slash(game.simulation.state)==(not trial and seconds>=5.0),"actual skill activation")
	check(flow.reward_error.is_empty() and flow._recorded,"battle settled "+flow.reward_error)
	check((await flow.return_to_map())=="","return to the original map")
	await settle()
	check(state.companion_growth[Fox.Roster.FOX] == expected,"Persist even before the first slash")

func field() -> void:
	await switch_to("hepandaotian",26)
	arrive(27)
	await fight(false,4.9)
	if failures: return
	check(not map.event_state.is_active() and not state.narrative.flags.has(Fox.SLASH_SEEN),"no speech on an early victory")
	var before := state.snapshot()
	arrive(28)
	await fight(false)
	if failures: return
	check(OldLampQuest.story(state).active=="yard" and not state.narrative.flags.has(Fox.SLASH_SEEN),"the yard story takes priority and does not spend the reaction")
	check(state.restore(before)=="" and MapLoadoutStore.save(state,path)=="","restore field entry")
	await switch_to("hepandaotian",26)
	arrive(26)
	await fight(false)
	if failures: return
	check(map.event_state.active_id==Fox.FIRST_SLASH and map.travel.paused,"first real slash opens the scene")
	var male := state.narrative.duplicate(true)
	male.identity.gender = "male"
	var lines: Array = Fox.first_slash_event(Q.data.quests[Q.FOX],Q.data.presentation,male).lines
	check(lines.back()=="哦，两只都有份啊。","male ending")
	for i in 4: map._advance_dialogue()
	check(map.event_state.current_line()=="好啦，这只也厉害。🤭" and not state.narrative.flags.has(Fox.SLASH_SEEN),"female ending before acknowledgement")
	map.inventory_save_path = directory+"missing/invalid.json"
	map._advance_dialogue()
	check(map.event_state.is_active() and not state.narrative.flags.has(Fox.SLASH_SEEN),"failed acknowledgement is retryable")
	map.inventory_save_path = path
	map._advance_dialogue()
	check(not map.event_state.is_active() and not map.travel.paused and MapLoadoutStore.load_into(state,path)=="" and state.narrative.flags.get(Fox.SLASH_SEEN,false),"resume and remember")
	map.mountain_side_controller.try_first_slash(map.travel.current_node_id)
	check(not map.event_state.is_active(),"no repeat after reload")
