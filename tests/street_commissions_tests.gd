extends "res://tests/river_bounty_tests.gd"
## Both commissions share N37, working and quick saves, and the mayor dialogue.
const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")
const FANG = "base.material.shanlang_fang"
const TUSK = "base.material.cslz_tusk"
var bad: String
var base: Dictionary
var controller: Node

func prepare_street() -> bool:
	create_timer(130).timeout.connect(func(): quit(2))
	directory = "res://artifacts/street-commissions/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"index.json"
	Session.clear_selection()
	path = Slots.working_path()
	var out := FileAccess.open(directory+"blocked",FileAccess.WRITE)
	out.store_string("blocked")
	out.close()
	bad = directory+"blocked/child.json"
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,RiverQuest.TOWN,17)
	await switch_to("qingshizhen",17)
	if not map.startup_error.is_empty(): return false
	controller = map.river_bounty_controller
	base = state.snapshot()
	base.growth.realm = 1
	for goal: Dictionary in QuestState.definition.objectives: base.quests[QuestState.ID].counts[goal.id] = goal.required
	base.quests[QuestState.ID].story = QuestStory.migrated({"counts": base.quests[QuestState.ID].counts})
	base.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	base.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	base.quests[MerchantRoadQuest.ID] = {"accepted_at":1,"updated_at":1,"accepted_location":RiverQuest.TOWN,"stage":"completed","active":"","line":0,"location":{},"reward_pending":false,"town_talk_done":true}
	for u: String in base.owned_units.keys():
		if base.owned_units[u] in [FANG,TUSK]: base.owned_units.erase(u)
	base.map_location = Patrol.board().duplicate(true)
	check(state.restore(base)=="","base fixture")
	check(MapLoadoutStore.save(state,path)=="","setup")
	check(Bounty.available(state) and Patrol.available(state),"both available")
	return failures==0

func finish_test() -> void:
	map.deactivate_location()
	map.free()
	controller = null
	state = null
	await settle()
	print("Street commissions: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func line() -> String: return map.dialogue.text_label.get_parsed_text()

func finish_dialogue(q: GDScript) -> void:
	for i in 16:
		var s: Dictionary = q.story(state)
		if s.active=="" or s.choice_pending or s.reward_pending: return
		map._advance_dialogue()
	check(false,"stuck")

func add_victories(n: int) -> void:
	for i in n: Patrol.record_victory(state,Patrol.data.eligible_events[i].event_id)

func patrol_row() -> Dictionary:
	for e: Dictionary in QuestTracking.entries(state):
		if e.id==Patrol.ID: return e
	return {}

func open_here() -> bool: return map._try_start_event(Patrol.board().point_id,"click",true)

func blocked() -> Array:
	map.inventory_save_path = bad
	return [state.snapshot(),FileAccess.get_sha256(path)]

func recover(old: Array) -> void:
	check(old[0]==state.snapshot() and old[1]!="" and old[1]==FileAccess.get_sha256(path),"memory and disk unchanged")
	map.inventory_save_path = path

func reload_street() -> void:
	await switch_to("qingshizhen",37)
	controller = map.river_bounty_controller
	check(map.travel.current_node_id==Patrol.board().point_id,"reloaded at street")

func check_silent() -> void:
	check(not map.travel.paused and not map.event_state.is_active() and not controller.notice_choices.visible,"deferred notices stay quiet")
	check(controller.signs.entries[Patrol.board().point_id].overlay.visible,"yellow street marker")

func escape_key() -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = KEY_ESCAPE
	check(controller.handle_choice_input(e),"escape consumed")

func restore_fixture(s: Dictionary) -> void:
	if map.event_state.is_active(): controller.finish()
	check(state.restore(s)=="","fixture")
	check(MapLoadoutStore.save(state,path)=="","save fixture")

func menu() -> void:
	check(open_here() and controller.notice_choices.visible and controller.notice_choices.get_child_count()==3,"manual re-open")
	await settle()

func check_deferred(b: bool,p: bool) -> void:
	check(Bounty.story(state).notice_deferred==b and Patrol.story(state).notice_deferred==p,"deferred notices "+str([b,p]))

func check_quick_save() -> void:
	var clone := MapLoadoutStore.candidate(state)
	check(clone.error=="" and MapLoadoutStore.load_into(clone.state,Slots.quick_path())=="","read visible quick slot")
	var loc := Patrol.board()
	check(Bounty.story(clone.state).notice_deferred and Patrol.story(clone.state).notice_deferred,"quick snapshot deferred")
	for q: GDScript in [Bounty,Patrol]:
		check(q.arrival(clone.state,loc.map_id,loc.point_id)=="" and q.interaction(clone.state,loc.map_id,loc.point_id)=="notice","quick mute and click")

func run() -> void:
	if not await prepare_street():
		quit(1)
		return
	arrive(37)
	check(controller.notice_choices.visible,"dual")
	await settle()
	await shot("menu")
	var checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
	check(checkpoints.quick_save_now(state,path)=="","prior save")
	var previous := FileAccess.get_sha256(Slots.quick_path())
	var before := blocked()
	await click(controller.notice_choices.get_child(2))
	check(controller.notice_choices.visible and map.travel.paused and line()!=controller._menu_event().lines[0],"error with choices")
	check_deferred(false,false)
	check(previous!="" and previous==FileAccess.get_sha256(Slots.quick_path()),"failed leave keeps quick save")
	recover(before)
	await click(controller.notice_choices.get_child(2))
	check_deferred(true,true)
	check_quick_save()
	check_silent()
	arrive(17)
	arrive(37)
	check_silent()
	await reload_street()
	check_deferred(true,true)
	check_silent()
	await menu()
	await click(controller.notice_choices.get_child(0))
	check("折角" in line(),"opening")
	map._advance_dialogue()
	check(Bounty.story(state).line==1,"second line")
	await reload_street()
	check(Bounty.story(state).line==1 and "听钱掌柜" in line() and not controller.notice_choices.visible,"active over menu")
	finish_dialogue(Bounty)
	check(controller.choices.visible and controller.choices.get_child(0).text=="接下悬赏","bounty inline choice")
	before = blocked()
	await settle()
	await click(controller.choices.get_child(0))
	check(controller.choices.visible and controller.choice_error.text!="" and not Bounty.accepted(state),"accept blocked")
	recover(before)
	await click(controller.choices.get_child(0))
	check_deferred(false,true)
	check(Bounty.story(state).active=="accepting" and commission_entry().stage_id=="details","briefing")
	for i in 5: map._advance_dialogue()
	before = blocked()
	map._advance_dialogue()
	check(not Bounty.story(state).informed and Bounty.story(state).line==5,"briefing failure")
	recover(before)
	map._advance_dialogue()
	check(Bounty.story(state).informed and commission_entry().stage_id=="gathering","no extra details")
	check_silent()
	await menu()
	await click(controller.notice_choices.get_child(0))
	check(line()==Bounty.data.scenes.reminder.lines[0],"empty reminder")
	finish_dialogue(Bounty)
	await menu()
	await click(controller.notice_choices.get_child(1))
	finish_dialogue(Patrol)
	check(controller.choices.visible and controller.choices.get_child(0).text=="接下巡护","patrol reuses the row with its own caption")
	before = blocked()
	escape_key()
	check(controller.choices.visible and controller.choice_error.text!="","patrol decline blocked")
	recover(before)
	escape_key()
	check(Patrol.story(state).active=="decline","patrol decline")
	finish_dialogue(Patrol)
	check_deferred(false,true)
	arrive(37)
	check_silent()
	restore_fixture(base)
	arrive(37)
	escape_key()
	check_deferred(true,true)
	check_quick_save()
	check(state.advance_days(30,"base.test.economy.month")=="" and state.restore(state.snapshot())=="","next month")
	check_deferred(true,false)
	arrive(37)
	check(Patrol.story(state).active=="notice" and not controller.notice_choices.visible,"month auto patrol only")
	finish_dialogue(Patrol)
	controller.choose(false)
	finish_dialogue(Patrol)
	for i in 2:
		var q: GDScript = [Bounty,Patrol][i]
		var other: GDScript = [Patrol,Bounty][i]
		restore_fixture(base)
		arrive(37)
		controller.select_notice(i)
		finish_dialogue(q)
		before = blocked()
		controller.choose(false)
		check(controller.choices.visible,"cancel blocked")
		check_deferred(false,false)
		recover(before)
		await settle()
		await click(controller.choices.get_child(1))
		check_deferred(i==0,i==1)
		check(q.story(state).active=="decline","decline")
		finish_dialogue(q)
		check(not map.event_state.is_active(),"no immediate loop")
		await menu()
		controller.select_notice(i)
		finish_dialogue(q)
		controller.choose(false)
		finish_dialogue(q)
		await reload_street()
		check(other.story(state).active=="notice" and q.story(state).active=="" and not controller.notice_choices.visible,"only other notice on reload")
		finish_dialogue(other)
		controller.choose(false)
		finish_dialogue(other)
		arrive(37)
		check_silent()
	restore_fixture(base)
	arrive(37)
	controller.select_notice(1)
	finish_dialogue(Patrol)
	controller.choose(true)
	finish_dialogue(Patrol)
	await menu()
	escape_key()
	check_deferred(true,false)
	check(Patrol.accepted(state),"mixed keep work")
	add_victories(3)
	arrive(37)
	check(Patrol.story(state).active=="delivery","claim unaffected")
	finish_dialogue(Patrol)
	check(map.reward_dialog.visible,"patrol popup")
	before = blocked()
	map._accept_reward()
	check(map.reward_dialog.visible and not map.reward_dialog.accept_button.disabled and map.reward_dialog.error_label.text!="","patrol reward retry")
	recover(before)
	var coins: int = state.spirit_stones
	map._accept_reward()
	check(state.spirit_stones==coins+int(Patrol.data.monthly_reward) and not map.event_state.is_active(),"patrol reward")
	restore_fixture(base)
	arrive(37)
	previous = FileAccess.get_sha256(Slots.quick_path())
	root.get_node("GameSettings").apply_values({"quick_save":false})
	escape_key()
	check(previous!="" and previous==FileAccess.get_sha256(Slots.quick_path()),"quick off no overwrite")
	await reload_street()
	check_deferred(true,true)
	check_silent()
	await check_month_transition()
	await check_materials_and_patrol()
	await finish_test()

func check_month_transition() -> void:
	restore_fixture(base)
	var days: int = 30 - WorldCalendar.date_parts(state.calendar).day
	if days > 0: check(state.advance_days(days,"base.test.street.last")=="","last day")
	check(Patrol.leave_board(state,path)=="","leave both")
	var previous := Patrol.month(state)
	state.set_map_location(RiverQuest.TOWN,RiverQuest.TOWN+".point.n17")
	check(state.advance_days(preload("res://scripts/map/map_transfer.gd").TRAVEL_DAYS,"base.map_action.transfer")=="","travel day")
	check(map.commit_arrival()=="" and Patrol.month(state)==previous+1,"transfer commit")
	state.changed.emit()
	arrive(37)
	check(Patrol.story(state).active=="notice" and not controller.notice_choices.visible,"month boundary on travel before reload")
	finish_dialogue(Patrol)
	controller.choose(true)
	finish_dialogue(Patrol)
	check(Patrol.accepted(state) and Patrol.story(state).victories.is_empty() and Bounty.story(state).notice_deferred,"only the patrol becomes available again")

func check_materials_and_patrol() -> void:
	var nav = preload("res://scripts/quests/quest_navigation.gd").new()
	var fixture := base.duplicate(true)
	fixture.quests[Bounty.ID].merge({"accepted_location":Bounty.data.accepted_location,"informed":true},true)
	fixture.quests[Patrol.ID].merge({"cycle": int(WorldCalendar.current_day(fixture.calendar)/30),"accepted_location": Patrol.data.accepted_location},true)
	for fangs in 3:
		for tusks in 2:
			var raw := fixture.duplicate(true)
			for i in fangs: raw.owned_units["test.fang."+str(i)] = FANG
			if tusks: raw.owned_units["test.tusk"] = TUSK
			check(state.restore(raw)=="","inventory fixture")
			var text: String = Bounty.event("reminder",state).lines[0]
			var reminder: Dictionary = Bounty.data.scenes.reminder
			if tusks:
				check(text==[reminder.need_fangs.replace("{missing}","两"),reminder.need_fangs.replace("{missing}","一"),reminder.all_ready][fangs],"missing fangs")
			else:
				check(text==[reminder.lines[0],reminder.both_short,reminder.need_tusk][fangs],"missing tusk")
			var points: Array = nav.markers_for(commission_entry(),RiverQuest.RIVER,{}).map(func(x): return x.point_id.right(3))
			if not Bounty.ready(state):
				var expected: Array = ["n27","n21","n33"] if fangs<2 else []
				if not tusks: expected.append_array(["n12","n30"])
				check(points==expected,"local material sources in order")
	check(state.transfer_warehouse("base.warehouse.qingshizhen.home",TUSK,false,false,1)=="","move tusk into storage")
	check(not Bounty.ready(state) and Bounty.story(state).delivery_revealed,"storage is excluded, destination retained")
	check(nav.markers_for(commission_entry(),RiverQuest.RIVER,{}).map(func(x): return x.point_id.right(3))==["n12","n30"],"two local sources reappear")
	for count in 4:
		check(state.restore(fixture)=="","reset patrol")
		add_victories(count)
		var entry := patrol_row()
		if count<3:
			var msg: String = Patrol.event("reminder",state).lines[0]
			check(msg==Patrol.data.scenes.reminder.no_victories if count==0 else str(count) in msg and str(3-count) in msg, "actual patrol count")
			for event: Dictionary in Patrol.data.eligible_events:
				state.encounter_cooldowns[event.event_id] = WorldCalendar.current_day(state.calendar)+1
			check(patrol_row().objectives[0].targets.size()==1,"retain one unvisited target on cooldown")
		else:
			check(entry.location.name==Patrol.data.accepted_location,"return card shows the street")
			check(Patrol.command(state,path,"begin","delivery")=="","open last confirmation")
			check(Patrol.command(state,path,"advance")=="" and Patrol.story(state).reward_pending,"unclaimed patrol reward")
		var coins := state.spirit_stones
		check(state.advance_days(30,"base.test.street.expire")=="" and state.restore(state.snapshot())=="","next month")
		check(Patrol.command(state,path,"accept")=="" and state.spirit_stones==coins and not Patrol.accepted(state) and Patrol.story(state).victories.is_empty(),"no stale payout")
	# Close a populated task panel before deferred layout and again after one frame.
	for wait_frame in [false,true]:
		map.set_task_open(true)
		map.task_screen.sidebar.select_category("commission")
		map.task_screen.task_list.select_task(Bounty.ID,false)
		map.task_screen._refresh_task_detail()
		if wait_frame: await process_frame
		map.set_task_open(false)
		await settle()
		check(not map.is_task_open(),"quick close remains closed")
