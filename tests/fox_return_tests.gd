extends "res://tests/character_outings_tests.gd"
## A real town map, with saves isolated from the player's slots.
const ID := Q.FOX
const TOWN := RiverQuest.TOWN
const BOARD := TOWN+".point.n18"
const COOP := TOWN+".point.n38"
const HOME := TOWN+".point.n03"
const Roster = preload("res://scripts/core/companion_roster.gd")
const COMPANIONS := "base.map_shortcut.companions"

func story() -> Dictionary:
	return Q.story(state,ID)

func check_fox_picture(suffix := "") -> void:
	var picture: MapEventPicture = map.dialogue.picture
	var where := "%s/%s:%d" % [story().active, story().get("payment_step",""), story().line]
	if suffix.is_empty():
		check(not picture.requested_visible,"no scene art at "+where)
		return
	var image: Texture2D = picture.illustration.texture
	check(picture.requested_visible and image!=null and image.resource_path=="res://assets/map-event-z16-"+suffix+".png","scene art at "+where)

func keypress(code: Key) -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = down
		root.push_input(key,true)

func prepare() -> void:
	var fixture := state.snapshot()
	for goal: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","fox_notice","fox_rescue","beasts_gone","fox_release","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	fixture.narrative.flags[RiverQuest.FOX_BANDAGED_FLAG] = true
	var mortal := fixture.duplicate(true)
	mortal.growth.progress = CultivationGrowth.target(mortal.growth)
	check(state.restore(mortal).is_empty(),"returned from the shrine, ready for first breakthrough")
	check(not Q.available(state,ID) and BOARD not in Q.marker_points(state,TOWN) and not map.exploration.revealed.has(BOARD),"full cultivation as a mortal is too early")
	check(Q.interaction(state,TOWN,BOARD,true).is_empty(),"a mortal cannot read the notice")
	var home: Dictionary = HomecomingQuest.data.home
	fixture.map_location = home.duplicate()
	fixture.growth.realm = 1
	fixture.growth.layer = 1
	check(state.restore(fixture).is_empty(),"reached qi at mother's house")
	check(BOARD not in Q.marker_points(state,home.map_id) and entry(ID).is_empty(),"no remote task or automatic acceptance")
	check(Q.FoxReturn.unlocked({"realm":2}),"later realms retain access")
	state.spirit_stones = 2
	check(MapLoadoutStore.save(state,path).is_empty(),"save returned character")

func panel(label: String) -> void:
	await settle()
	if map.guides!=null: map.guides.memory.remember("task")
	map.set_task_open(true)
	check(map.is_task_open(),"open task panel")
	if not map.is_task_open(): return
	map.task_screen.sidebar.select_category("main")
	map.task_screen.task_list.select_task(ID)
	check(map.task_screen.task_list.selected_task_id==ID,"select main task")
	await capture_fox(label)
	map.set_task_open(false)

func capture_fox(label: String) -> void:
	if not render: return
	await settle()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tmp/fox-return-"+label+".png")

func check_companion_page() -> void:
	await settle()
	var button: Button = map.shortcut_bar.buttons[COMPANIONS]
	check(button.is_visible_in_tree() and button.unread and button.art != null,"new companion shortcut")
	await capture_fox("entry")
	await click(button)
	check(map.is_companion_open() and not map.shortcut_bar.visible and not button.unread,"first open reads the companion notice")
	if not map.is_companion_open(): return
	var page: Control = map.companion_screen
	check(page.member_id=="base.character.ali" and page.profile.name=="小狐狸" and page.progress.ratio==0,"initial fox, no cultivation")
	check(map.status_header.is_visible_in_tree() and not map.status_header.map_title.visible and not map.can_use_region_header_action(),"shared header and blocked map")
	var motion := InputEventMouseMotion.new()
	motion.position = page.stage.get_global_transform() * Vector2(1365,282)
	root.push_input(motion,true)
	await settle()
	check(page.tip.visible and page.clock > 0,"talent hover and animation")
	motion.position = Vector2(620,420)
	root.push_input(motion,true)
	if render: await create_timer(1.8).timeout
	await capture_fox("companion")
	root.get_node("GameSettings").apply_values({"ui_particles":false})
	check(not page.is_processing() and not page.ambient.visible and not page.selection.animated and page.selection.visible,"static highlight when UI effects are off")
	root.get_node("GameSettings").apply_values({"ui_particles":true})
	check(page.is_processing() and page.selection.animated,"resume companion effects")
	await click(page.return_button)
	check(not map.is_companion_open() and not page.is_processing() and map.can_use_region_header_action(),"return to travel")

func finish_coop() -> void:
	for i in 20:
		if not map.event_state.is_active(): break
		check_fox_picture("4" if story().get("payment_step","")=="first.basket" and story().line>=5 else "")
		map._advance_dialogue()
	check(not map.event_state.is_active() and not map.travel.paused,"coop gives control back")

func failed_save(action: String) -> void:
	var before := state.snapshot()
	check(not Q.command(state,directory+"missing/file.json",ID,action).is_empty() and state.snapshot()==before,"failed "+action+" leaves progress and funds untouched")

func branches(snapshot: Dictionary) -> void:
	var actor: MapLoadoutState = MapLoadoutStore.candidate(state).state
	var file := directory+"variant.json"
	for money in [0,1,2]:
		check(actor.restore(snapshot).is_empty(),"restore settlement choice")
		actor.spirit_stones = money
		check(Q.command(actor,file,ID,"agree").is_empty(),"pay with %d"%money)
		var branch: String = ["first.empty","first.one","first.paid"][money]
		check(Q.story(actor,ID).payment_step==branch and actor.spirit_stones==money%2,"balance and reply "+branch)
		for i in 14:
			if Q.story(actor,ID).active.is_empty() or Q.story(actor,ID).deferred: break
			check(Q.current_event(actor,ID).has("illustration")==(Q.story(actor,ID).payment_step=="first.basket"),"art only on basket branch")
			if not Q.command(actor,file,ID,"advance").is_empty(): break
		if money==2:
			check(Q.scene_ready(actor,ID,"home") and not Q.story(actor,ID).deferred,"pay on first visit skips basket")
			continue
		check(Q.story(actor,ID).deferred and Q.story(actor,ID).payment_step=="first.basket","insufficient funds reach basket")
		if money==1: WorldCalendar.advance(actor.calendar,3,"test")
		check(Q.command(actor,file,ID,"begin","settle").is_empty(),"first revisit")
		var expected := "revisit.same_day" if money==0 else "revisit.later_day"
		check(Q.story(actor,ID).payment_step==expected,"first revisit version "+expected)
		for i in 4: Q.command(actor,file,ID,"advance")
		check(Q.choosing(actor,ID) and Q.command(actor,file,ID,"agree").is_empty() and actor.spirit_stones==money,"revisit shortfall never debits")
		check(Q.story(actor,ID).payment_step==branch.replace("first.","revisit."),"short revisit response")

func run() -> void:
	create_timer(100).timeout.connect(func(): quit(2))
	directory = "user://fox-return-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false,"ui_particles":true})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,TOWN,2)
	await switch_to("qingshizhen",2)
	if failures: quit(1); return
	prepare()
	if failures: quit(1); return
	await switch_to("qingshizhen",30)
	check(D.story(state).done.is_empty() and not state.narrative.flags.has("base.story.qinglan.first_town_return"),"no sect errand or letter flags on the first qi visit")
	check(Q.available(state,ID) and BOARD in Q.marker_points(state,TOWN) and entry(ID).is_empty(),"qi return unlocks the board before the farewells")
	var notice: Sprite2D = map.mountain_side_controller.signs.entries[BOARD].overlay
	check(is_instance_valid(notice) and notice.is_visible_in_tree() and not notice.get_meta("optional",true),"main exclamation on arrival")
	check(BOARD not in state.map_visited[TOWN] and not map.travel.shortest_path(map.travel.current_node_id,BOARD).is_empty(),"route to unseen board without exploration credit")
	check(COOP not in map.exploration.revealed and Q.interaction(state,TOWN,COOP,true).is_empty(),"no coop reveal before the notice is accepted")
	check(map.travel.request_destination(BOARD),"walk to the board from the town entrance")
	map.travel.advance(40)
	check(map.travel.current_node_id==BOARD and not map.event_state.is_active(),"reaching the board alone does not open the notice")
	check(not Q.accepted(state,ID) and story().active.is_empty() and map._try_start_event(BOARD,"click",true),"manual reading only")
	until_choice(ID)
	var direct: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(Q.command(direct,directory+"direct.json",ID,"agree").is_empty() and Q.command(direct,directory+"direct.json",ID,"advance").is_empty() and Q.accepted(direct,ID),"accept on first reading")
	keypress(KEY_RIGHT)
	keypress(KEY_SPACE)
	finish_deferral()
	check(entry(ID).is_empty() and BOARD in Q.marker_points(state,TOWN) and Q.interaction(state,TOWN,COOP,true).is_empty(),"defer before accepting")
	check(map._try_start_event(BOARD,"click",true) and story().variant=="again" and Q.choosing(state,ID),"short reread")
	keypress(KEY_SPACE)
	map._advance_dialogue()
	check(Q.accepted(state,ID) and BOARD not in Q.marker_points(state,TOWN) and COOP in Q.marker_points(state,TOWN),"move the marker to the coop on acceptance")
	if failures: quit(1); return
	var row := entry(ID)
	var xp := int(state.growth.experience)
	check(row.rewards.size()==1 and row.rewards[0].kind=="experience" and row.rewards[0].quantity==20,"preview 20 experience")
	check(row.people.size()==1 and row.people[0].name=="鸡舍主人" and row.objectives.size()==1 and QuestTracking.targets(row)[0].point_id==COOP,"no spoilers")
	check(load(row.image).get_size()==Vector2(460,307) and load(row.detail_image).get_size()==Vector2(1303,434),"both panel textures")
	await panel("active")
	check(state.quest_tracking.ids==[ID] and state.quest_tracking.shown and row.category=="main","automatically track the coop as the new main objective")
	var coop_sign: Sprite2D = map.mountain_side_controller.signs.entries[COOP].overlay
	check(not coop_sign.get_meta("optional") and coop_sign.is_visible_in_tree(),"main coop sign")
	check(COOP not in state.map_visited[TOWN] and not map.travel.shortest_path(BOARD,COOP).is_empty(),"path to coop from the notice board")
	check(map.travel.request_destination(COOP),"walk straight to the coop")
	map.travel.advance(40)
	check(map.travel.current_node_id==COOP and story().active=="ask","pass the mayor on the way to the coop")
	var street := TOWN+".point.n37"
	var patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")
	check(street in state.map_visited[TOWN] and patrol.arrival(state,TOWN,street).is_empty(),"no monthly patrol on the street")
	if failures: quit(1); return
	finish_outing_scene(ID,"ask")
	check(story().active=="search" and entry(ID).people.size()==1,"immediate search")
	for line in 6:
		check_fox_picture("2" if line>=4 else "")
		map._advance_dialogue()
	check(story().active=="settle" and entry(ID).people[1].name=="小狐狸" and entry(ID).objectives.size()==2,"reveal only the fox")
	check(entry(ID).people[1].portrait=="res://assets/ui-portrait-npc-ali.png","task shows the fox portrait")
	check_fox_picture()
	until_choice(ID)
	check_fox_picture()
	check(entry(ID).objectives[-1].id=="settle" and not story().reward_pending,"show price when owner agrees")
	if failures: quit(1); return
	failed_save("agree")
	branches(state.snapshot())
	await settle()
	await click(map.mountain_side_controller.choices.get_child(1))
	finish_coop()
	check(story().deferred and Q.interaction(state,TOWN,COOP).is_empty() and COOP in Q.marker_points(state,TOWN) and state.spirit_stones==2,"money in hand, keep waiting")
	await panel("waiting")
	check(not map.shortcut_bar.buttons[COMPANIONS].visible,"deferral does not recruit")
	check(entry(ID).summary==Q.data.quests[ID].waiting_summary and Q.interaction(state,TOWN,HOME,true).is_empty(),"home free while waiting")
	if failures: quit(1); return
	check(map._try_start_event(COOP,"click",true),"revisit from same spot")
	map._advance_dialogue()
	check(MapLoadoutStore.load_into(state,path).is_empty() and story().payment_step=="revisit.same_day" and story().line==1,"resume the visit mid-line")
	until_choice(ID)
	for step in ["revisit.defer","revisit.defer_again"]:
		map.mountain_side_controller._on_choice_pressed(1)
		check(story().payment_step==step,"one basket warning "+step)
		finish_coop()
		check(map._try_start_event(COOP,"click",true) and Q.choosing(state,ID),"only repeat payment prompt")
	keypress(KEY_SPACE)
	check(state.spirit_stones==0 and story().payment_step=="revisit.paid","two stones once")
	map._advance_dialogue()
	await switch_to("qingshizhen",38)
	check(story().line==1 and story().payment_step=="revisit.paid" and not Q.choosing(state,ID) and state.spirit_stones==0,"reload after debit")
	check(not Q.command(state,path,ID,"agree").is_empty(),"no duplicate payment")
	finish_coop()
	check(QuestTracking.targets(entry(ID))[0].point_id==HOME and entry(ID).summary==Q.data.quests[ID].home_summary,"walk home personally")
	check(not map.travel.shortest_path(COOP,HOME).is_empty(),"home is reachable after collecting the fox")
	map.set_companion_open(true)
	check(not map.shortcut_bar.buttons[COMPANIONS].visible and not map.is_companion_open(),"payment alone cannot open companions")
	check(map.travel.request_destination(HOME),"take the fox home")
	map.travel.advance(40)
	check(map.event_state.active_id=="base.map_event.ali.roast" and map.travel.paused and map.travel.destination_id==HOME,"pause on the lane en route home")
	check_fox_picture("4a-female")
	map._advance_dialogue()
	await switch_to("qingshizhen",34)
	check(map.event_state.line_index==1 and state.narrative.get("map_dialogue_destination")==HOME,"restore scent and original destination")
	for i in range(1,8):
		check_fox_picture("4a-female" if i<5 else "")
		map._advance_dialogue()
	check(not map.travel.paused and map.travel.destination_id==HOME and state.spirit_stones==0,"resume walking without a second debit")
	map.travel.advance(40)
	check(story().active=="home" and Roster.members(state.narrative).is_empty(),"home before recruitment")
	if failures: quit(1); return
	for i in 20:
		if i==2: await switch_to("qingshizhen",3)
		check_fox_picture("5-female" if i<5 else "5a" if i>=7 and i<13 else "5b" if i in [13,14] else "")
		map._advance_dialogue()
	check(not Q.completed(state,ID) and story().line==20,"last line awaits confirmation")
	failed_save("advance")
	check(not state.map_shortcut_available("map_companions") and not map.shortcut_bar.buttons[COMPANIONS].visible,"failed save keeps companions locked")
	var party: Array = map.player_status.companion_ids.duplicate()
	check(state.growth.experience==xp,"no experience before the farewell is saved")
	var growth := state.growth.duplicate(true)
	growth.experience = xp+20
	map._advance_dialogue()
	check(story().reward_pending and state.growth.experience==xp and Roster.members(state.narrative).is_empty(),"no reward or companion before confirmation")
	check(map.reward_dialog.visible and map.reward_dialog.card.quantity_label.text=="+20" and map.reward_dialog.accept_button.get_node("AcceptCaption").text=="确认","confirm the experience card")
	failed_save("accept")
	await switch_to("qingshizhen",3)
	check(map.reward_dialog.visible and story().reward_pending and state.growth.experience==xp,"restore waiting receipt")
	check(not map.status_header._feedback.slots.has(5),"pending experience has no gain effect")
	await click(map.reward_dialog.accept_button)
	check(map.status_header._feedback.slots.get(5,{}).get("plus",false),"experience effect starts on confirmation")
	check(Q.completed(state,ID) and map.status_header._save_notice.text=="小狐狸已成为同伴。","separate signup notice only")
	await check_companion_page()
	if failures: quit(1); return
	check(state.spirit_stones==0 and state.growth==growth and map.player_status.companion_ids==party,"20 experience only, formation unchanged")
	check(MapLoadoutStore.load_into(state,path).is_empty() and Roster.members(state.narrative)==["base.character.ali"],"permanent roster across reload")
	check(Q.command(state,path,ID,"advance").is_empty() and state.growth.experience==xp+20,"reload cannot pay twice")
	check(COMPANIONS not in state.map_shortcuts.unread and map.shortcut_bar.buttons[COMPANIONS].visible,"companion access and read receipt persist")
	await click(map.shortcut_bar.buttons[COMPANIONS])
	check(map.is_companion_open(),"reopen companion after reload")
	keypress(KEY_ESCAPE)
	check(not map.is_companion_open() and map.can_use_region_header_action(),"escape returns to map")
	map.set_companion_open(true)
	check(map._switch_fullscreen("map_character") and map.is_character_open() and not map.is_companion_open(),"switch to character without stacking")
	map.set_character_open(false)
	var invalid := state.snapshot()
	invalid.narrative.flags.erase(Roster.JOINED["base.character.ali"])
	check(not state.restore(invalid).is_empty(),"reject inconsistent recruitment save")
	var early := state.snapshot()
	early.growth.realm = 0
	early.growth.resources.spirit = 0
	check(not state.restore(early).is_empty() and Q.completed(state,ID),"a mortal cannot import a completed fox quest")
	check(D.story(state).done.is_empty() and Roster.battle_members(state.narrative,[])==[Roster.FOX],"available to follow before sect registration")
	check(ID not in state.quest_tracking.ids,"completed tracking clears")
	check(QuestTracking.targets(entry(ID)).is_empty() and Q.interaction(state,TOWN,COOP,true).is_empty() and BOARD not in Q.marker_points(state,TOWN),"completed, no repeat")
	await panel("completed")
	check(map._try_start_event(HOME,"click",true) and map.event_state.phase=="rest" and map.rest_dialog.warehouse_button.visible,"ordinary home actions restored")
	print("FOX_RETURN ",checks," checks, ",failures," failures")
	map.deactivate_location()
	map.free()
	quit(1 if failures else 0)
