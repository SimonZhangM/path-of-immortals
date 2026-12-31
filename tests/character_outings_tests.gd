extends "res://tests/river_quest_tests.gd"
const Q = preload("res://scripts/quests/mountain_side_quests.gd")
const D = preload("res://scripts/quests/qinglan_departure_quest.gd")

func entry(id: String) -> Dictionary:
	for row: Dictionary in QuestTracking.entries(state):
		if row.id==id: return row
	return {}

func until_choice(id: String) -> void:
	var limit := 0
	while not Q.choosing(state,id) and not Q.story(state,id).active.is_empty() and limit<80:
		map._advance_dialogue()
		limit += 1
	check(Q.choosing(state,id),"invitation stops for player choice "+id)

func finish_outing_scene(id: String, key: String) -> void:
	var limit := 0
	while Q.story(state,id).active==key and limit<80:
		if Q.story(state,id).reward_pending:
			var before := int(state.growth.experience)
			map._accept_reward()
			check(state.growth.experience==before+Q.completion_experience(id),"experience after confirmation: "+id)
		else: map._advance_dialogue()
		limit += 1
	check(limit<80,"scene terminates "+key)

func image_is(id: String, image: String) -> void:
	check(Q.current_event(state,id).illustration.image=="res://assets/"+image+".webp","correct art "+image)
	check(map.dialogue.picture.illustration.texture.resource_path=="res://assets/"+image+".webp","rendered art "+image)

func finish_deferral() -> void:
	while map.mountain_side_controller.deferral_line>=0: map._advance_dialogue()

func check_deferred_save(id: String) -> void:
	var destination := state.map_location.duplicate()
	var wrong := Q.story(state,id).duplicate(true)
	wrong.line = 1
	check(not Q.valid(id,wrong),"can only defer at choice "+id)
	state.set_map_location(RiverQuest.TOWN,RiverQuest.TOWN+".point.n02")
	check(map._save_loadout(true).is_empty(),"save prior stop")
	var prior := FileAccess.get_sha256(path)
	var revision: int = map._saved_loadout_revision
	state.set_map_location(destination.map_id,destination.point_id)
	map.inventory_save_path = directory+"missing/location.json"
	check(not map._save_loadout().is_empty(),"failed location write")
	map.inventory_save_path = path
	var before := state.snapshot()
	for action in ["agree","defer","advance"]:
		check(not Q.command(state,path,id,action).is_empty() and state.snapshot()==before,"reject stale "+action)
	check(map._try_start_event(map.travel.current_node_id,"click",true) and map.mountain_side_controller.revisit_options,"reopen after failed save")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	map.mountain_side_controller.handle_choice_input(cancel)
	check(not map.event_state.is_active() and FileAccess.get_sha256(path)==prior and map._saved_loadout_revision==revision and revision!=state.revision,"cancel leaves location unsaved")
	check(map._save_loadout().is_empty() and JSON.parse_string(FileAccess.get_file_as_string(path)).map_location==destination,"ordinary retry saves real location")

func check_companion_conflicts(fixture: Dictionary) -> void:
	var alley: Dictionary = Q.data.quests[Q.NAME].scenes.intro.location
	var both := fixture.duplicate(true)
	# This fixture predates registration and completion of the tree outing.
	for id: String in [Q.QINGHE,Q.YUNSHU]:
		var f := fixture.duplicate(true)
		f.map_location = alley.duplicate()
		var outing: Dictionary = f.quests[id]
		outing.accepted_location = Q.data.quests[id].accepted_location
		outing.outing_started = true
		check(not state.restore(f).is_empty(),"reject absence without invitation "+id)
		outing.done = ["invite"]
		both.quests[id] = outing.duplicate(true)
		check(state.restore(f).is_empty(),"one companion")
		check(not Q.available(state,Q.NAME) and Q.interaction(state,alley.map_id,alley.point_id,true).is_empty() and alley.point_id not in Q.marker_points(state,alley.map_id),"no alley opening during outing")
		var prior := FileAccess.get_sha256(path)
		check(not Q.command(state,path,Q.NAME,"begin","intro").is_empty() and FileAccess.get_sha256(path)==prior,"alley command blocked")
		var request: Dictionary = f.quests[Q.NAME]
		request.accepted_location = Q.data.quests[Q.NAME].accepted_location
		request.done = ["intro"]
		check(state.restore(f).is_empty(),"pending request kept")
		var row := entry(Q.NAME)
		check(not row.is_empty() and QuestTracking.targets(row)==QuestTracking.targets(entry(id)) and "先陪" in row.introductions.active,"pending request follows actual outing stop")
		request.done.append("help")
		check(not state.restore(f).is_empty(),"reject concurrent borrowed-name companion")
		request.done.pop_back()
		f.quests[id].done = Q.data.quests[id].scenes.keys()
		check(state.restore(f).is_empty() and Q.scene_ready(state,Q.NAME,"help") and QuestTracking.targets(entry(Q.NAME))[0].point_id.ends_with("n01"),"return restores counter help")
	check(not state.restore(both).is_empty(),"reject two companions")
	var invalid := fixture.duplicate(true)
	var invite: Dictionary = invalid.quests[Q.YUNSHU]
	invite.active = "invite"
	invite.accepted_location = Q.data.quests[Q.YUNSHU].accepted_location
	invite.location = Q.data.quests[Q.YUNSHU].scenes.invite.location
	invite.variant = "joined"
	invite.line = 2
	check(not state.restore(invalid).is_empty(),"joined speech needs registration")

func check_clinic_reunion(registered: Dictionary, library: NpcDialogueLibrary, after_letter: Dictionary) -> void:
	const NPC := "base.npc.suqinghe"
	const RETURN := "base.dialogue.suqinghe.story.return"
	var seed := registered.duplicate(true)
	seed.map_location = D.data.locations.clinic.duplicate()
	seed.narrative.npcs.erase(NPC)
	check(state.restore(seed).is_empty(),"registered clinic fixture")
	check(NpcDialogueActions.command(state,library,"visit",path).is_empty(),"first clinic visit")
	for i in 2: check(NpcDialogueActions.command(state,library,"advance",path).is_empty(),"welcome")
	var first := state.snapshot()
	check(NpcDialogueActions.command(state,library,"select",path,"chat").is_empty(),"open first return")
	check(not state.narrative.npcs[NPC].get("variants",{}).has(RETURN) and state.narrative.npcs[NPC].seen.get(RETURN)==1,"first meeting keeps surprise")
	var partial := state.snapshot()
	partial.narrative.flags[Q.QINGHE_MET] = true
	check(state.restore(partial).is_empty() and NpcDialogueActions.command(state,library,"advance",path).is_empty(),"resume original reunion")
	check("什么时候回来" in DialogueJournal.view(state.narrative,library,{}).rows[-1].text,"started opening never switches")
	check(state.restore(first).is_empty(),"unread return")
	check(not NpcDialogueActions.command(state,library,"visit",directory+"missing/revisit.json").is_empty() and state.snapshot()==first,"failed revisit does not mark meeting")
	check(NpcDialogueActions.command(state,library,"visit",path).is_empty() and state.narrative.flags.get(Q.QINGHE_MET,false),"later clinic visit remembered")
	# A pre-enrollment walk does not count. Resume the interrupted greeting
	# on the next visit, but no longer claim the player just got back.
	var old := seed.duplicate(true)
	old.quests[Q.QINGHE].accepted_location = Q.data.quests[Q.QINGHE].accepted_location
	old.quests[Q.QINGHE].outing_started = true
	old.quests[Q.QINGHE].done = ["invite","tree","river","skipping","return"]
	old.narrative.npcs[NPC] = first.narrative.npcs[NPC].duplicate(true)
	check(state.restore(old).is_empty() and not state.narrative.flags.get(Q.QINGHE_MET,false),"old walk alone proves no return meeting")
	var hurt := {"resources":{"hp":1},"maxima":{"hp":100}}
	for i in 2:
		check(NpcDialogueActions.command(state,library,"visit",path,"",hurt).is_empty(),"injured clinic visit")
		check(state.narrative.npcs[NPC].greeting.active.ends_with(".return_injured") and state.narrative.npcs[NPC].greeting.seen==i+1,"resume injured greeting")
		check(NpcDialogueActions.command(state,library,"advance",path).is_empty(),"injured greeting line")
	check(NpcDialogueActions.command(state,library,"select",path,"chat").is_empty() and state.narrative.npcs[NPC].get("variants",{}).get(RETURN)=="after_injured_revisit","delay preserves injury and drops surprise")
	seed.quests[D.ID].done.append("residence")
	seed.narrative.flags["base.story.suqinghe.return_visit"] = true
	check(state.restore(after_letter).is_empty(),"returning invitation")
	var controller = map.mountain_side_controller
	controller.current_id = Q.QINGHE
	map.inventory_save_path = directory+"missing/meeting.json"
	controller.begin("invite")
	var opening: Dictionary = map.event_state._active_snapshot
	check(not Q.accepted(state,Q.QINGHE) and "扶着药箱" in opening.lines[0],"failed write preserves letter and leaves the invitation unopened")
	map.inventory_save_path = path
	controller.advance()
	check(Q.current_event(state,Q.QINGHE).lines==opening.lines and Q.accepted(state,Q.QINGHE),"saved retry confirms same invitation")
	controller.finish()
	for i in 3: check(Q.command(state,path,Q.QINGHE,"advance").is_empty(),"reach choice")
	check(Q.command(state,path,Q.QINGHE,"defer").is_empty(),"defer after meeting")
	# A deferred invitation from an earlier version keeps its choice. If the
	# letters were written in the meantime, the clinic reunion comes first.
	var prior := Q.story(state,Q.QINGHE).duplicate(true)
	seed.quests[Q.QINGHE] = prior
	seed.narrative.flags[Q.QINGHE_MET] = true
	check(state.restore(seed).is_empty(),"preserve a pre-letter invitation from an older save")
	check(NpcDialogueActions.command(state,library,"visit",path).is_empty(),"visit after invitation")
	for i in 2: check(NpcDialogueActions.command(state,library,"advance",path).is_empty(),"finish clinic welcome")
	check(NpcDialogueActions.command(state,library,"select",path,"chat").is_empty(),"late reunion")
	check(state.narrative.npcs[NPC].get("variants",{}).get(RETURN)=="after_meeting" and RETURN not in state.narrative.npcs[NPC].done,"keep medical news unread until told")
	seed.quests[D.ID].done.append("letters")
	seed.quests[D.ID].visited_peaks = D.data.exploration.peaks.map(func(p): return p.id)
	check(state.restore(seed).is_empty() and Q.interaction(state,RiverQuest.TOWN,seed.map_location.point_id,true).is_empty(),"postponed walk does not preempt the letter")
	check(not Q.command(state,path,Q.QINGHE,"begin","invite").is_empty() and Q.story(state,Q.QINGHE)==prior,"cannot resume prematurely or lose the saved choice")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "user://character-outings-20261129/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,RiverQuest.TOWN,2)
	await switch_to("qingshizhen",2)
	check(map.startup_error.is_empty(),"real town starts")
	if not map.startup_error.is_empty(): quit(1); return
	check(Q.configuration_error().is_empty() and D.configuration_error().is_empty(),"content configs valid")
	check(not Q.available(state,Q.YUNSHU) and not Q.available(state,Q.QINGHE),"both prerequisites respected")
	var legacy := state.snapshot()
	for id: String in Q.CHARACTERS: legacy.quests.erase(id)
	check(state.restore(legacy).is_empty(),"old save loads missing character quests")
	for id: String in Q.CHARACTERS: check(Q.story(state,id)==Q.initial(),"no invented outing progress")
	var fixture := state.snapshot()
	for goal: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[HerbQuest.ID].accepted_location = RiverQuest.TOWN
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	check(state.restore(fixture).is_empty(),"main two completed fixture")
	var coins := state.spirit_stones
	var calendar := state.calendar.duplicate(true)
	arrive(1)
	check(Q.story(state,Q.YUNSHU).active=="invite" and Q.story(state,Q.YUNSHU).variant=="unmet","first acquaintance invitation")
	image_is(Q.YUNSHU,"map-event-z10-1")
	until_choice(Q.YUNSHU)
	check(state.narrative.flags.get(D.NAME_FLAG,false) and state.narrative.flags.get("base.story.xieyunshu.rescue_discussed",false),"names and rescue knowledge saved after spoken lines")
	check(entry(Q.YUNSHU).category=="character" and entry(Q.YUNSHU).people.size()==1,"character category and only Yunshu listed")
	var before := state.snapshot()
	check(not Q.command(state,directory+"missing/fail.json",Q.YUNSHU,"agree").is_empty() and state.snapshot()==before,"failed acceptance does not leave counter or advance")
	await settle()
	await shot("yunshu-invitation-choice")
	await click(map.mountain_side_controller.choices.get_child(1))
	check(Q.story(state,Q.YUNSHU).deferred and not Q.xie_away(state),"later choice saves and keeps counter staffed")
	finish_deferral()
	check(not map.event_state.is_active() and not map.travel.paused,"deferral releases map")
	check(Q.interaction(state,map.definition.id,map.travel.current_node_id).is_empty(),"deferred invitation does not auto-repeat")
	check_deferred_save(Q.YUNSHU)
	check(MapLoadoutStore.save(state,path).is_empty(),"save deferred cursor")
	var loaded := MapLoadoutStore.candidate(state)
	check(loaded.error.is_empty() and Q.story(loaded.state,Q.YUNSHU).deferred,"deferred cursor roundtrip")
	check(map._try_start_event(map.travel.current_node_id,"click",true),"click opens revisit menu")
	await settle()
	check(map.mountain_side_controller.revisit_options and Q.story(state,Q.YUNSHU).deferred,"still deferred")
	check(map.mountain_side_controller.choices.get_child(0).text=="进铺办事" and map.mountain_side_controller.choices.get_child(1).text=="继续邀约","correct options")
	await click(map.mountain_side_controller.choices.get_child(0))
	await settle()
	check(map.event_state.phase=="shop" and Q.story(state,Q.YUNSHU).deferred,"ordinary shop preserves invitation")
	map._close_shop()
	check(map._try_start_event(map.travel.current_node_id,"click",true),"reopen options after shop")
	await settle()
	await click(map.mountain_side_controller.choices.get_child(1))
	await settle()
	check(not map.mountain_side_controller.revisit_options and Q.choosing(state,Q.YUNSHU) and Q.story(state,Q.YUNSHU).line==19 and not Q.outing_away(state,Q.YUNSHU),"revisit restores original choice")
	await click(map.mountain_side_controller.choices.get_child(0))
	check(Q.outing_away(state,Q.YUNSHU),"mouse accepts Yunshu invitation")
	check(Q.xie_away(state),"confirm begins temporary absence")
	if not Q.xie_away(state):quit(1);return
	finish_outing_scene(Q.YUNSHU,"invite")
	check(QuestTracking.targets(entry(Q.YUNSHU))[0].point_id.ends_with("n11"),"Yunshu target is ancient tree")
	check(Q.story(state,Q.YUNSHU).active.is_empty() and state.map_location.point_id.ends_with("n01"),"no automatic walking")
	check(not Q.scene_ready(state,Q.NAME,"help"),"second Yunshu outing cannot start during tree trip")
	check(map._try_start_event(map.travel.current_node_id,"click",true),"counter remains available")
	check(map.event_state.phase=="shop" and map.shop_dialog.conversation_tab.visible and map.shop_dialog.conversation_tab.disabled,"Gu covers trade and chat slot is disabled")
	check(map.shop_dialog!=null and map.shop_dialog.buy_tab.visible and map.shop_dialog.sell_button.visible and map.shop_dialog.craft_tab.visible,"three business tabs")
	check(map.shop_dialog!=null and map.shop_dialog.conversation_view==null and map.shop_dialog.conversation_tab.mouse_default_cursor_shape==Control.CURSOR_ARROW,"absent Yunshu cannot chat")
	map._close_shop()
	arrive(11)
	image_is(Q.YUNSHU,"map-event-z10-2")
	await shot("yunshu-tree")
	finish_outing_scene(Q.YUNSHU,"tree")
	check(Q.story(state,Q.YUNSHU).active=="wish","tree continues directly into wishing without reentry")
	image_is(Q.YUNSHU,"map-event-z10-3")
	check(Q.current_event(state,Q.YUNSHU).lines[0].contains("小木匣"),"wish art starts with paper preparation")
	map._advance_dialogue()
	var resumed := MapLoadoutStore.candidate(state)
	check(resumed.error.is_empty() and Q.story(resumed.state,Q.YUNSHU).line==1,"mid-scene save restores exact cursor")
	await shot("yunshu-wish")
	finish_outing_scene(Q.YUNSHU,"wish")
	arrive(1)
	image_is(Q.YUNSHU,"map-event-z10-4")
	check("绳结松没松" in str(Q.current_event(state,Q.YUNSHU).lines),"the wish stays private when Yunshu returns")
	await shot("yunshu-return")
	finish_outing_scene(Q.YUNSHU,"return")
	check(Q.completed(state,Q.YUNSHU) and not Q.xie_away(state),"Yunshu returns to counter")
	check(not Q.scene_ready(state,Q.YUNSHU,"invite"),"completed invitation never repeats")
	# Main four remains independent. Preserve old scene IDs for in-progress saves.
	fixture = state.snapshot()
	fixture.growth.realm = 1
	fixture.growth.layer = 1
	fixture.quests[HomecomingQuest.ID].accepted_location = HomecomingQuest.data.shop.map_id
	fixture.quests[HomecomingQuest.ID].letter_received = true
	fixture.quests[HomecomingQuest.ID].home_reunited = true
	fixture.quests[HomecomingQuest.ID].guidance_completed = true
	fixture.narrative.flags[HomecomingQuest.FIRST_QI_FLAG] = true
	fixture.narrative.flags[HomecomingQuest.PREPARATION_FLAG] = true
	fixture.narrative.flags[HomecomingQuest.COMPLETED_FLAG] = true
	fixture.quests[D.ID].accepted_location = D.data.accepted_location
	fixture.quests[D.ID].done = ["mother","pharmacy","clinic"]
	check(state.restore(fixture).is_empty(),"main four farewell fixture")
	check(D.arrival(state,map.definition.id,"base.map.quyu.qingshizhen.point.n01")=="outpost_after_outing","main four acknowledges prior rescue conversation")
	check(not D.event("outpost_after_outing").lines.has("原来在河湾帮他的是你呀。多亏你替他找药，又请清禾姐去接人。谢谢你呀。"),"no repeated first recognition")
	fixture.quests[D.ID].done.erase("clinic") # Legacy early token save remains resumable.
	fixture.quests[D.ID].done.append("outpost")
	fixture.quests[D.ID].token_received = true
	check(state.restore(fixture).is_empty(),"token before clinic fixture")
	arrive(32)
	check(D.story(state).active=="clinic_outing","new clinic version used")
	while not D.story(state).active.is_empty(): map._advance_dialogue()
	check(Q.story(state,Q.QINGHE).active.is_empty() and "clinic" in D.story(state).done,"clinic farewell finishes without outing")
	var before_settling := state.snapshot()
	var settled := before_settling.duplicate(true)
	settled.quests[D.ID].done.append_array(["mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed","registration","residence"])
	check(state.restore(settled).is_empty() and not Q.available(state,Q.QINGHE),"reserve first encounter for the clinic reunion")
	settled.narrative.flags["base.story.suqinghe.return_visit"] = true
	settled.narrative.flags[Q.QINGHE_MET] = true
	check(state.restore(settled).is_empty(),"second clinic stop after settling")
	var clinic: String = D.data.locations.clinic.point_id
	arrive(32)
	check(not map.event_state.is_active() and clinic not in Q.marker_points(state,RiverQuest.TOWN),"no automatic walk or marker before writing")
	check(Q.interaction(state,RiverQuest.TOWN,clinic,true).is_empty() and not Q.command(state,path,Q.QINGHE,"begin","invite").is_empty(),"earlier meetings cannot unlock the walk")
	settled.quests[D.ID].done.append("letters")
	settled.quests[D.ID].visited_peaks = D.data.exploration.peaks.map(func(p): return p.id)
	check(state.restore(settled).is_empty(),"letters sent")
	arrive(32)
	check(not map.event_state.is_active() and Q.clinic_letter_pending(state) and clinic not in Q.marker_points(state,RiverQuest.TOWN),"arrival cannot preempt the letter")
	check(map._try_start_event(clinic,"click",true) and map.event_state.phase=="clinic","clinic opens before invitation")
	var conversation: MapClinicDialog = map.clinic_dialog
	check(conversation._view.rows[-1].segment_id==Q.CLINIC_LETTER,"first speech is Qinghe's response")
	conversation.request_continue()
	map._close_clinic()
	check(MapLoadoutStore.load_into(state,path).is_empty() and not Q.scene_ready(state,Q.QINGHE,"invite"),"an interrupted reunion never counts as read")
	check(map._try_start_event(clinic,"click",true) and map.event_state.phase=="clinic" and conversation._view.rows[-1].segment_id==Q.CLINIC_LETTER,"reopen to continue the letter")
	for i in 20:
		if not conversation._view.can_continue: break
		conversation.request_continue()
	check(Q.scene_ready(state,Q.QINGHE,"invite") and not Q.accepted(state,Q.QINGHE) and map.event_state.phase=="clinic","last line does not launch a task")
	map._close_clinic()
	settled = state.snapshot()
	arrive(32)
	check(Q.story(state,Q.QINGHE).active=="invite","outing opens on return after the letter")
	image_is(Q.QINGHE,"map-event-z9-1")
	until_choice(Q.QINGHE)
	await settle()
	await shot("qinghe-invitation-choice")
	await click(map.mountain_side_controller.choices.get_child(1))
	finish_deferral()
	check_deferred_save(Q.QINGHE)
	check(D.farewells_done(D.story(state)) and not Q.outing_away(state,Q.QINGHE),"declining never blocks mountain road")
	check(map._try_start_event(map.travel.current_node_id,"click",true),"click opens revisit menu")
	await settle()
	check(map.mountain_side_controller.revisit_options and Q.story(state,Q.QINGHE).deferred,"still deferred")
	check(map.mountain_side_controller.choices.get_child(0).text=="诊治与闲聊" and map.mountain_side_controller.choices.get_child(1).text=="继续邀约","correct options")
	await click(map.mountain_side_controller.choices.get_child(0))
	await settle()
	check(map.event_state.phase=="clinic" and Q.story(state,Q.QINGHE).deferred,"ordinary clinic preserves invitation")
	map._close_clinic()
	check(map._try_start_event(map.travel.current_node_id,"click",true),"reopen options after clinic")
	await settle()
	await click(map.mountain_side_controller.choices.get_child(1))
	await settle()
	check(not map.mountain_side_controller.revisit_options and Q.choosing(state,Q.QINGHE) and Q.story(state,Q.QINGHE).line==3 and not Q.outing_away(state,Q.QINGHE),"revisit restores original choice")
	await click(map.mountain_side_controller.choices.get_child(0))
	check(Q.outing_away(state,Q.QINGHE),"mouse accepts Qinghe invitation")
	if not Q.outing_away(state,Q.QINGHE): map.deactivate_location(); map.free(); quit(1); return
	finish_outing_scene(Q.QINGHE,"invite")
	check(Q.outing_away(state,Q.QINGHE) and not HerbQuest.clinic_available(state),"clinic errands paused while away")
	var lib := NpcDialogueLibrary.new()
	check(lib.load_file("res://data/dialogues/suqinghe.json").is_empty(),"clinic chat library")
	check(not NpcDialogueActions.command(state,lib,"visit",path).is_empty(),"no duplicate Qinghe chatting in clinic")
	check(map._try_start_event(map.travel.current_node_id,"click",true) and map.mountain_side_controller.clinic_notice,"early clinic visit shows away note instead of treatment")
	map._advance_dialogue()
	arrive(11)
	image_is(Q.QINGHE,"map-event-z9-2")
	await shot("qinghe-tree")
	finish_outing_scene(Q.QINGHE,"tree")
	check(QuestTracking.targets(entry(Q.QINGHE))[0].point_id.ends_with("n39"),"Qinghe target is clinic-side riverbank")
	arrive(39)
	image_is(Q.QINGHE,"map-event-z9-3a")
	await shot("qinghe-water")
	finish_outing_scene(Q.QINGHE,"river")
	check(Q.story(state,Q.QINGHE).active=="skipping","water continues directly to skipping")
	image_is(Q.QINGHE,"map-event-z9-3b")
	check(Q.current_event(state,Q.QINGHE).lines[0].contains("拾起一片扁石子"),"skipping art starts with picking up stone")
	await shot("qinghe-skipping")
	finish_outing_scene(Q.QINGHE,"skipping")
	check(QuestTracking.targets(entry(Q.QINGHE))[0].point_id.ends_with("n32"),"Qinghe return target is clinic")
	arrive(32)
	image_is(Q.QINGHE,"map-event-z9-4")
	await shot("qinghe-return")
	before = state.snapshot()
	check(not Q.command(state,directory+"missing/fail.json",Q.QINGHE,"advance").is_empty() and state.snapshot()==before,"failed dialogue save preserves cursor and absence")
	finish_outing_scene(Q.QINGHE,"return")
	check(Q.completed(state,Q.QINGHE) and not Q.outing_away(state,Q.QINGHE),"Qinghe restored after complete return")
	check(state.spirit_stones==coins and state.calendar==calendar,"no invented currency reward or half-day cost")
	for id: String in [Q.QINGHE,Q.YUNSHU]:
		check(entry(id).category=="character" and entry(id).stage_id=="completed" and entry(id).rewards[0].quantity==(20 if id==Q.QINGHE else 10),"completed character task with experience")
	# The header is locked while the last dialogue picture fades out.
	if map.dialogue.picture.visible: await map.dialogue.picture.dismissed
	await process_frame
	map.set_task_open(true)
	if not map.is_task_open():
		check(false,"panel unavailable after outings: active=%s, controls=%s, unlocked=%s, phase=%s, modal=%s" % [map._region_view_active(),map.can_use_region_header_action(),state.map_shortcut_available("map_tasks"),map.event_state.phase,map._has_visible_modal_dialog()])
		quit(1)
		return
	await settle()
	await click(map.task_screen.sidebar.buttons.character)
	check(map.task_screen.task_list.ordered_entries().size()==2 and map.task_screen.task_list.category_id=="character","character sidebar filters both tasks")
	map.task_screen.task_list.select_task(Q.QINGHE)
	await shot("character-panel-qinghe")
	map.task_screen.task_list.select_task(Q.YUNSHU)
	await shot("character-panel-yunshu")
	map.set_task_open(false)
	# Delayed acceptance and reverse exclusion. These never touch real user saves.
	fixture = before_settling
	fixture.quests[Q.QINGHE] = Q.initial()
	fixture.quests[Q.YUNSHU] = Q.initial()
	fixture.quests[D.ID].done.append_array(["mountain_gate","gate"])
	check(state.restore(fixture).is_empty(),"delayed acceptance after mountain arrival")
	state.set_map_location(map.definition.id,"base.map.quyu.qingshizhen.point.n32")
	check(not Q.command(state,path,Q.QINGHE,"begin","invite").is_empty(),"visiting the gate does not unlock an outing")
	check(state.restore(settled).is_empty(),"restore later visit")
	check(Q.command(state,path,Q.QINGHE,"begin","invite").is_empty() and Q.story(state,Q.QINGHE).variant=="returned","return visit opening variant frozen")
	var frozen := MapLoadoutStore.candidate(state)
	check(frozen.error.is_empty() and Q.story(frozen.state,Q.QINGHE).variant=="returned","frozen variant roundtrip")
	check(Q.current_event(state,Q.QINGHE).lines[1]=="这次回来，还急着走吗？","late return uses correct opening")
	check(state.restore(fixture).is_empty(),"reset isolated branch")
	state.set_map_location(map.definition.id,"base.map.quyu.qingshizhen.point.n01")
	check(Q.command(state,path,Q.YUNSHU,"begin","invite").is_empty() and Q.story(state,Q.YUNSHU).variant=="late","late Yunshu does not introduce herself again")
	var registered := fixture.duplicate(true)
	registered.quests[D.ID].done.append_array(["reunion","root_test","trial_intro","trial_battle","trial_passed","registration"])
	registered.map_location = D.data.locations.registration.duplicate()
	var returned := "base.story.qinglan.first_town_return"
	check(state.restore(registered).is_empty() and not state.narrative.flags.get(returned,false),"registration inside sect does not count as a town visit")
	registered.map_location = D.data.locations.outpost.duplicate()
	check(state.restore(registered).is_empty() and state.narrative.flags.get(returned,false),"registered town save records first return")
	check(Q.command(state,path,Q.YUNSHU,"begin","invite").is_empty() and Q.story(state,Q.YUNSHU).variant=="joined","membership takes priority over an earlier outpost visit")
	for i in 2: check(Q.command(state,path,Q.YUNSHU,"advance").is_empty(),"advance to introduction")
	var knows := "base.story.xieyunshu.knows_joined"
	check(not state.narrative.flags.get(knows,false),"membership not yet acknowledged")
	check(not Q.command(state,directory+"missing/intro.json",Q.YUNSHU,"advance").is_empty() and not state.narrative.flags.get(knows,false),"failed save preserves introduction")
	check(Q.command(state,path,Q.YUNSHU,"advance").is_empty() and state.narrative.flags.get(knows,false),"acknowledge membership after line three")
	check_companion_conflicts(fixture)
	check_clinic_reunion(registered,lib,settled)
	var blocked := fixture.duplicate(true)
	blocked.quests[Q.NAME].accepted_location = Q.data.quests[Q.NAME].accepted_location
	blocked.quests[Q.NAME].done = ["intro","help"]
	check(state.restore(blocked).is_empty() and not Q.scene_ready(state,Q.YUNSHU,"invite"),"borrowed-name companion blocks tree invitation")
	var old_main := fixture.duplicate(true)
	old_main.quests[D.ID].done = ["mother","pharmacy","outpost"]
	old_main.quests[D.ID].active = "clinic"
	old_main.quests[D.ID].line = D.data.scenes.clinic.lines.size()-1
	old_main.quests[D.ID].location = D.data.locations.clinic.duplicate(true)
	check(state.restore(old_main).is_empty() and D.story(state).active=="clinic" and D.story(state).line==D.data.scenes.clinic.lines.size()-1,"old clinic tail remains readable without migration loss")
	var postponed := fixture.duplicate(true)
	postponed.quests[D.ID].done = ["mother","pharmacy","clinic"]
	postponed.quests[D.ID].token_received = false
	postponed.quests[Q.YUNSHU].accepted_location = Q.data.quests[Q.YUNSHU].accepted_location
	postponed.quests[Q.YUNSHU].active = "invite"
	postponed.quests[Q.YUNSHU].line = Q.data.quests[Q.YUNSHU].scenes.invite.choice_line
	postponed.quests[Q.YUNSHU].location = Q.data.quests[Q.YUNSHU].scenes.invite.location.duplicate(true)
	postponed.quests[Q.YUNSHU].deferred = true
	check(state.restore(postponed).is_empty(),"deferred Yunshu and unfinished main outpost fixture")
	arrive(1)
	check(D.story(state).active=="outpost_after_outing" and Q.story(state,Q.YUNSHU).deferred,"deferred invitation never steals main four outpost conversation")
	check(not D.event("outpost_after_outing").lines[3].contains("???"),"main four continuation remains valid Chinese text")
	var result := {"checks":checks,"failures":failures,"directory":directory,"render":render}
	FileAccess.open(directory+"validation.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("CHARACTER_OUTINGS "+JSON.stringify(result))
	map.deactivate_location(); map.free()
	quit(1 if failures else 0)
