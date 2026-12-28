extends "res://tests/mountain_side_quests_tests.gd"
## Residence, dialogue and task journal use the same saved visit.
const D = preload("res://scripts/quests/qinglan_departure_quest.gd")
const ID := Q.SHEN
const AREA := "base.map.quyu.qinglanzong"
const HOME := AREA+".point.n33"

func visit() -> Dictionary:
	return Q.story(state,ID)

func keypress(code: Key) -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = down
		root.push_input(key,true)

func advance_to(line: int) -> void:
	var scene: String = visit().active
	while visit().active==scene and visit().line<line:
		var before: int = visit().line
		map._advance_dialogue()
		if before==visit().line: break
	check(visit().active==scene and visit().line==line,"reach %s line %d, got %s"%[scene,line,visit().line])

func art(number: int) -> void:
	var picture: MapEventPicture = map.dialogue.picture
	check(picture.requested_visible==(number!=0),"visibility for illustration %d"%number)
	if number!=0:
		check(picture.illustration.texture!=null and picture.illustration.texture.resource_path=="res://assets/map-event-z12-%d.png"%number,"correct illustration %d"%number)

func view(label: String) -> void:
	if render:
		await create_timer(0.7).timeout
		await shot(label)

func open_door() -> void:
	check(map._try_start_event(HOME,"click",true) and map.mountain_side_controller.revisit_options,"manual doorstep menu")
	art(0)
	check(map.mountain_side_controller.choices.get_child(0).has_focus(),"default to residence")
	keypress(KEY_RIGHT)
	keypress(KEY_SPACE)

func prepare_chapter(with_book: bool) -> void:
	state.growth.realm = 1
	var chapter := D.story(state)
	chapter.accepted_location = D.data.accepted_location
	chapter.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed","registration"]
	chapter.token_received = true
	if with_book: check(state.add_reward(RiverQuest.data.scenes.gift_book.reward).is_empty(),"receive guide")
	var issue := D.command(state,path,"begin","residence")
	check(issue.is_empty(),"enter residence "+issue)
	if not issue.is_empty(): return
	D.story(state).line = D.event("residence",state).lines.size()-1
	check(D.command(state,path,"advance").is_empty() and D.story(state).get("book_invited",false)==with_book,"only actual promise recorded")
	for peak: Dictionary in D.data.exploration.peaks: D.story(state).visited_peaks.append(peak.id)
	check(D.command(state,path,"begin","letters").is_empty(),"start letters")
	D.story(state).letter_topic = "desk"
	D.story(state).line = D.event("letters",state).lines.size()-1
	check(not Q.available(state,ID),"locked before closing letters")
	var evening := WorldCalendar.current_day(state.calendar)
	check(D.command(state,path,"advance").is_empty() and D.story(state).get("letters_day")==evening,"date the letters before going to sleep")
	check(WorldCalendar.current_day(state.calendar)==evening+1,"the story itself moves the calendar forward")
	check(D.command(state,path,"advance").is_empty() and WorldCalendar.current_day(state.calendar)==evening+1,"repeat advance cannot spend another day")
	check(Q.available(state,ID) and HOME in Q.marker_points(state,AREA) and Q.interaction(state,AREA,HOME).is_empty(),"next day manual prompt")
	check(MapLoadoutStore.save(state,path).is_empty(),"save visit fixture")

func run() -> void:
	create_timer(140).timeout.connect(func(): quit(2))
	directory = "user://shen-visit-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,AREA,33)
	await switch_to("qinglanzong",33)
	if not map.startup_error.is_empty(): quit(1); return
	var fresh := state.snapshot()
	fresh.quests.erase(ID)
	check(state.restore(fresh).is_empty() and visit()==Q.initial(),"old saves start without a visit")
	prepare_chapter(false)
	if failures: quit(1); return
	var no_book := state.snapshot()
	D.story(state).erase("letters_day")
	D.story(state).updated_at = WorldCalendar.current_day(state.calendar)
	check(not Q.available(state,ID) and HOME not in Q.marker_points(state,AREA),"legacy completed saves do not gain a free day on load")
	D.story(state).updated_at -= 1
	check(Q.available(state,ID),"old completed letters use their update date")
	arrive(33)
	check(not map.event_state.is_active(),"pass by without interruption")
	check(map._try_start_event(HOME,"click",true),"open home")
	keypress(KEY_SPACE)
	check(map.event_state.phase=="rest" and map.rest_dialog.warehouse_button.visible and visit()==Q.initial(),"original rest and warehouse still accessible")
	map._cancel_rest()
	open_door()
	if visit().active!="invite": check(false,"invite via keyboard"); quit(1); return
	check(visit().variant=="legacy" and "医馆" in Q.current_event(state,ID).lines[4],"no invented book promise")
	advance_to(8)
	keypress(KEY_RIGHT)
	keypress(KEY_SPACE)
	for i in 2: map._advance_dialogue()
	check(visit().deferred and side_entry(ID).is_empty() and Q.interaction(state,AREA,HOME).is_empty(),"deferral is not acceptance")
	D.story(state).updated_at = WorldCalendar.current_day(state.calendar)
	check(Q.scene_ready(state,ID,"invite"),"later main record changes do not hide a previously heard knock")
	open_door()
	check(visit().variant=="again" and visit().line==8,"short re-invitation")
	map.mountain_side_controller._on_choice_pressed(1)
	for i in 2: map._advance_dialogue()
	check(state.add_reward(RiverQuest.data.scenes.gift_book.reward).is_empty(),"claim between visits")
	open_door()
	check(visit().variant=="later","subsequent invitation is shorter")
	keypress(KEY_SPACE)
	check(not visit().get("uses_notes",true) and "折" in Q.current_event(state,ID).lines[0],"book checked on acceptance")
	map.mountain_side_controller.finish()
	check(state.restore(no_book).is_empty(),"return to no book")
	open_door()
	advance_to(8)
	keypress(KEY_SPACE)
	check(visit().get("uses_notes",false) and "旧笔记" in Q.current_event(state,ID).lines[3],"use Shen's own notes")
	advance_to(53)
	keypress(KEY_RIGHT)
	keypress(KEY_SPACE)
	check(visit().variant=="teach" and "再来一遍" in Q.current_event(state,ID).lines[56],"teach branch")
	var alternate := Q.current_event(state,ID)
	check("咱们快走" in alternate.female_lines[str(alternate.lines.size()-2)] and "早些来" in alternate.lines[-2],"both endings follow longer reply")
	var xp := int(state.growth.experience)
	finish_side(ID)
	check(state.growth.experience==xp+20,"notes and teach reply earn the same experience")
	check("养伤时" in side_entry(ID).summary and not D.has_guide_book(state),"notes journal without granting book")
	check(state.restore(fresh).is_empty(),"new chapter with book")
	prepare_chapter(true)
	if failures: quit(1); return
	var before := state.granted_rewards.duplicate(true)
	xp = int(state.growth.experience)
	open_door()
	check(visit().variant.is_empty() and "上回说" in Q.current_event(state,ID).lines[4],"promise from residence")
	advance_to(8)
	art(1)
	await view("door")
	check(not isolated_command(ID,"agree","",directory+"missing/test.json").is_empty() and visit().active=="invite","failed write leaves choice pending")
	await settle()
	if render: keypress(KEY_SPACE)
	else: await click(map.mountain_side_controller.choices.get_child(0))
	check(visit().active=="lesson" and visit().line==0 and side_entry(ID).category=="character","accept once")
	if failures: quit(1); return
	art(1)
	advance_to(1)
	art(2)
	advance_to(8)
	await view("desk")
	advance_to(24)
	art(2)
	advance_to(25)
	art(3)
	await switch_to("qinglanzong",33)
	check(map.mountain_side_controller.owns_dialogue() and visit().line==25,"reload at sheet turn")
	art(3)
	advance_to(53)
	await view("paper")
	check(Q.choosing(state,ID) and map.mountain_side_controller.choices.get_child(0).has_focus(),"reply waits for input")
	keypress(KEY_SPACE)
	art(0)
	check(visit().variant=="write" and "这回听懂了" in Q.current_event(state,ID).lines[54],"write branch")
	var scene := Q.current_event(state,ID)
	check("咱们快走" in DialogueJournal.render_event_line(scene,scene.lines.size()-2,state.narrative),"female line stays with common ending")
	check(state.growth.experience==xp and side_entry(ID).rewards[0].quantity==20,"lesson previews experience before payout")
	finish_side(ID,false)
	check(visit().reward_pending and map.reward_dialog.visible and map.reward_dialog.card.quantity_label.text=="+20" and state.growth.experience==xp,"lesson receipt before payment")
	map._accept_reward()
	var entry := side_entry(ID)
	check(entry.stage_id=="completed" and entry.rewards.size()==1 and entry.rewards[0].kind=="experience" and entry.rewards[0].quantity==20 and entry.people[0].name=="沈砚舟" and "折了几页" in entry.summary,"completed character journal")
	check(state.growth.experience==xp+20 and not map.reward_dialog.visible,"lesson pays on completion")
	check(QuestTracking.targets(entry).is_empty() and state.granted_rewards==before and state.map_location.point_id==HOME,"no destination, item grants or transfer")
	check(HOME not in Q.marker_points(state,AREA),"no same-day return")
	await create_timer(0.75).timeout
	map.set_task_open(true)
	if not map.is_task_open(): check(false,"task journal opens after dialogue fade"); quit(1); return
	map.task_screen.sidebar.select_category("character")
	map.task_screen.task_list.select_task(ID)
	check(map.task_screen.task_list.selected_task_id==ID,"task panel shows the visit")
	await view("journal")
	map.set_task_open(false)
	check(WorldCalendar.advance(state.calendar,1,"test").is_empty() and HOME in Q.marker_points(state,AREA),"return sign appears the next day")
	map.mountain_side_controller.refresh_signs()
	var marker: Sprite2D = map.mountain_side_controller.signs.entries[HOME].overlay
	check(marker.visible and marker.get_meta("optional",false),"the residence shows a yellow return sign")
	check(Q.interaction(state,AREA,HOME).is_empty() and side_entry(ID).stage_id=="completed","no automatic visit or renewed task")
	check(map._try_start_event(HOME,"click",true) and map.mountain_side_controller.choices.get_child(1).text==Q.data.quests[ID].door.revisit,"distinct optional doorstep prompt")
	keypress(KEY_RIGHT)
	keypress(KEY_SPACE)
	check(visit().active=="revisit" and HOME in Q.marker_points(state,AREA) and side_entry(ID).stage_id=="completed","return sign does not reopen the completed task")
	art(0)
	finish_side(ID)
	check(MapLoadoutStore.load_into(state,path).is_empty() and visit().updated_at==entry.updated_at and Q.interaction(state,AREA,HOME,true).is_empty(),"return once without changing completion date")
	check(state.growth.experience==xp+20,"no second payout on the optional revisit or reload")
	check(HOME not in Q.marker_points(state,AREA) and not marker.visible,"the return sign stays gone after the visit and reload")
	print("Shen visit: %d checks, %d failures. "%[checks,failures],ProjectSettings.globalize_path(directory))
	Meta.stop()
	quit(1 if failures else 0)
