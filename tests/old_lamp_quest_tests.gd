extends "res://tests/mountain_side_quests_tests.gd"

const Lamp = preload("res://scripts/quests/old_lamp_quest.gd")

func check_art(segment: int, label: String) -> void:
	var picture: MapEventPicture = map.dialogue.picture
	check(picture.requested_visible and picture.illustration.texture != null and
		picture.illustration.texture.resource_path=="res://assets/map-event-q1-%d.png"%segment,label)
	if render:
		await create_timer(picture.fade_in_seconds+0.15).timeout
		await shot(label)

func finish_lamp(scene: String) -> void:
	check(Lamp.story(state).active==scene,"expected "+scene+", got "+str(Lamp.story(state)))
	for _i in 15:
		if Lamp.story(state).active!=scene or Lamp.story(state).reward_pending: return
		map._advance_dialogue()
	check(false,"stalled at "+scene)

func win() -> void:
	var event: Dictionary = map.event_state.active_event()
	check(event.get("type")=="encounter","encounter expected")
	if not event.has("enemy_id"): return
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = path
	game.player_snapshot = map.player_status.battle_snapshot()
	game.enemy_id = event.enemy_id
	root.add_child(game)
	game.set_process(false)
	check(game.startup_error.is_empty(),"battle ready "+game.startup_error)
	var flow = load("res://scripts/map/map_battle_return.gd").new()
	flow.manager = game
	flow.player_status = map.player_status
	flow.events = map.event_state
	flow.event_id = event.id
	flow.save_path = path
	game.add_child(flow)
	game.start_battle()
	game.simulation._finish("victory",0)
	flow._record_result()
	check(flow.reward_error.is_empty() and flow._recorded,"commit victory: "+flow.reward_error)
	var settled := game._durable_snapshot.duplicate(true)
	check(flow._award_victory().is_empty() and settled==game._durable_snapshot,"battle receipt")
	check(map.resume_after_battle(settled)=="","restore post-battle")
	game.free()
	await settle()

func check_exit(number: int) -> void:
	arrive(number)
	check(not map.is_exit_open() and map.old_lamp_controller.remark and map.dialogue.visible,"turn back at N%d"%number)
	map._advance_dialogue()
	check(not map.event_state.is_active() and not map.travel.paused,"resume exploration")
	check(map._try_start_event(map.travel.current_node_id,"click",true) and map.old_lamp_controller.remark,"exit click")
	map._advance_dialogue()

func targets(point: String) -> bool:
	var rows := QuestTracking.targets(side_entry(Lamp.ID))
	if rows.size()!=1 or rows[0].point_id!=point or state.quest_tracking.ids!=[Lamp.ID]: return false
	if rows[0].map_id!=map.definition.id: return true
	return map.quest_tracker_controller.markers.get_children().any(func(marker): return marker.get_meta("point_id")==point)

func check_exploring(label: String) -> void:
	var tracking = map.quest_tracker_controller
	var sign = map.content.get_node_or_null("Points/N17/QuestSign")
	check(not tracking.tracker.visible and not tracking.can_toggle() and tracking.markers.get_child_count()==0,"guide hidden: "+label)
	check((sign==null or not sign.visible) and QuestTracking.targets(side_entry(Lamp.ID)).is_empty(),"no early destination: "+label)

func waterfall_visits() -> void:
	var falls: Dictionary = Lamp.data.places.falls
	arrive(19)
	check(not map.exits_by_point.has(falls.point_id) and map.travel.node_positions.has(falls.point_id),"N19 is a regular point before the letter")
	check(not map.is_exit_open() and not map.content.get_node("Points/N19/Sign").visible,"no early exit")
	check(state.quests[QuestState.ID].counts.talk==0 and QuestStory.story(state).active=="waterfall","independent before herb request")
	for _line in QuestStory.data.scenes.waterfall.lines: map._advance_dialogue()
	arrive(19)
	check(not map.event_state.is_active() and not QuestStory.unfinished(state,"waterfall"),"one observation")
	check(not map._try_open_exit(falls.point_id) and not map.is_exit_open(),"no transfer after observation")
	var done := state.snapshot()
	var delivered := done.duplicate(true)
	var main: Dictionary = delivered.quests[QuestState.ID]
	for row: Dictionary in QuestState.definition.objectives: main.counts[row.id] = row.required
	main.story = QuestStory.migrated({"counts":main.counts})
	check(state.restore(delivered)=="","delivered without seeing waterfall")
	arrive(19)
	map._advance_dialogue()
	check(MapLoadoutStore.load_into(state,path)=="" and QuestStory.story(state).line==1 and QuestStory.arrival(state,falls.map_id,falls.point_id)=="waterfall","post-delivery observation saves mid-line")
	for _line in QuestStory.data.scenes.waterfall.lines.size()-1: map._advance_dialogue()
	check(not QuestStory.unfinished(state,"waterfall") and state.quests[QuestState.ID].counts.deliver==1,"observation leaves main complete")
	check(state.restore(done)=="" and MapLoadoutStore.save(state,path)=="","restore visitor")

func check_letter_memory() -> void:
	var falls: Dictionary = Lamp.data.places.falls
	var legacy := state.snapshot()
	legacy.quests[QuestState.ID].story.done.erase("waterfall")
	for visited in [true,false]:
		if not visited: legacy.map_visited.erase(falls.map_id)
		var sample := MapLoadoutStore.candidate_from_snapshot(state,legacy)
		check(sample.error=="" and Lamp.command(sample.state,directory+"memory.json","advance")=="","read test letter")
		check(Lamp.story(sample.state).active==("known" if visited else "unknown"),"letter follows N19 visit history")
		check(QuestStory.arrival(sample.state,falls.map_id,falls.point_id)=="","accepted letter suppresses early observation")

func _visited(file: String, point: Dictionary) -> bool:
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	return point.point_id in saved.get("map_visited", {}).get(point.map_id, [])

func check_letter_commit() -> void:
	var falls: Dictionary = Lamp.data.places.falls
	check(Lamp.story(state).active == "yard" and Lamp.story(state).line == Lamp.data.scenes.yard.lines.size() - 1, "yard reaches the last line")
	var raw := state.snapshot()
	raw.map_visited.erase(falls.map_id)
	raw.quests[QuestState.ID].story.done.erase("waterfall")
	check(state.restore(raw) == "", "unvisited falls before letter")
	state.changed.connect(func(): state.visit_map_point(falls.map_id, falls.point_id), CONNECT_ONE_SHOT)
	map._advance_dialogue()
	check(map.old_lamp_controller.reading() and state.revision != map._saved_loadout_revision, "letter does not absorb listener revision")
	for filename in [path, Slots.quick_path()]:
		var replay: MapLoadoutState = MapLoadoutStore.candidate(state).state
		check(not _visited(filename, falls) and MapLoadoutStore.load_into(replay, filename) == "", "letter commit precedes discovery")
		check(Lamp.command(replay, directory+"replay.json", "advance") == "" and Lamp.story(replay).active == "unknown", "work and quick resume same memory")
	map.old_lamp_controller.begin("letter")
	check(state.revision != map._saved_loadout_revision and map._save_loadout() == "" and _visited(path, falls), "reopening letter cannot skip discovery save")

func check_early_exit() -> void:
	var seed := state.snapshot()
	var pl: Dictionary = Lamp.data.places
	for pair in [["search",""],["search","known"],["blocked",""],["breaking","break"],["open",""],["inside",""],["found","brother"],["deep",""],["fight",""],["lamp",""],["return",""]]:
		var sample := seed.duplicate(true)
		var progress: Dictionary = sample.quests[Lamp.ID]
		progress.stage = pair[0]
		progress.active = pair[1]
		progress.was_blocked = pair[0] == "blocked"
		progress.line = 0 if pair[1] == "" else 1
		check(state.restore(JSON.parse_string(JSON.stringify(sample))) == "", "legacy stage " + pair[0])
		var early: bool = pair[0] in ["search", "blocked", "breaking"]
		var before := state.snapshot()
		var opened: bool = map._try_open_exit(pl.entry.point_id)
		check(opened == early and map._exit_lock_hint(map.exits_by_point[pl.entry.point_id]).is_empty() == early, "only misplaced player can go back " + pair[0])
		if opened:
			check(map._active_exit.target_point == pl.falls.point_id and not map.exit_dialog.confirm_button.disabled and Lamp.nest_locked(state), "return N19 only, no boss")
			map._cancel_exit()
		check(not map._try_open_exit(pl.other.point_id) and state.snapshot() == before, "no shortcut or cursor loss")
	check(state.restore(seed) == "", "restore normal inside")

func check_pick_pending() -> void:
	var pl: Dictionary = Lamp.data.places
	var new_point := {"map_id":pl.entry.map_id, "point_id":pl.entry.map_id+".point.n01"}
	check(state.visit_map_point(new_point.map_id, new_point.point_id), "discovery before reopening")
	map.old_lamp_controller.begin("rocks")
	check(state.revision != map._saved_loadout_revision and map._save_loadout() == "" and _visited(path, new_point), "reward window does not mark discovery saved")
	var expected := state.snapshot()
	var stamp := FileAccess.get_sha256(path)
	var gift: Dictionary = Lamp.data.pick
	check(not map.can_pause_story(), "normal claim remains mandatory")
	for invalid in [{"item_id":"base.material.zhixuecao","quantity":gift.quantity},{"item_id":gift.item_id,"quantity":2}]:
		var bad := expected.duplicate(true)
		bad.granted_rewards = bad.get("granted_rewards", {})
		bad.granted_rewards[gift.id] = invalid
		check(state.restore(bad) == "", "invalid pick receipt loads")
		var before := state.snapshot()
		map._accept_reward()
		check("记录不符" in map.reward_dialog.error_label.text and map.reward_dialog.visible and state.snapshot() == before and FileAccess.get_sha256(path) == stamp, "wrong pick receipt keeps claim pending")
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = true
		map._input(escape)
		check(map.is_system_menu_open() and not map.reward_dialog.can_process(), "conflict can pause for backup")
		if map.is_system_menu_open():
			map.system_menu_controller._act("saves")
			check(map.is_save_browser_open(), "can choose another save")
			map.save_browser_controller.close()
			map.system_menu_controller.close()
		check(map.reward_dialog.can_process() and map.reward_dialog.visible and state.snapshot() == before and FileAccess.get_sha256(path) == stamp, "back from saves restores pending claim")
	check(state.restore(expected) == "", "restore claim")
	map.inventory_save_path = directory+"missing/failed.json"
	map._accept_reward()
	check(state.snapshot() == expected and map.reward_dialog.visible and FileAccess.get_sha256(path) == stamp, "failed pick write leaves claim pending")
	map.inventory_save_path = path

func check_capped_notice() -> void:
	var sounds: Array[StringName] = []
	root.get_node("UiButtonAudio").cue_played.connect(func(kind):
		if kind == &"quest_reward": sounds.append(kind))
	var ending := state.snapshot()
	var quick_stamp := FileAccess.get_sha256(Slots.quick_path())
	root.get_node("GameSettings").apply_values({"quick_save":false})
	for room in [1, 0]:
		var sample := ending.duplicate(true)
		sample.growth.experience = CultivationGrowth.MAX_EXPERIENCE - room
		check(state.restore(sample) == "", "capped burial")
		map.old_lamp_controller.present()
		if room == 1:
			var stamp := FileAccess.get_sha256(path)
			var prior := state.snapshot()
			var previous: Label = map.status_header._save_notice
			map.inventory_save_path = directory+"missing/failed.json"
			map._advance_dialogue()
			check(state.snapshot() == prior and stamp == FileAccess.get_sha256(path) and map.status_header._save_notice == previous, "failed burial has no reward notice")
			map.inventory_save_path = path
		map._advance_dialogue()
		check(map.reward_dialog.visible and map.reward_dialog.card.entry.quantity==room and state.growth.experience==sample.growth.experience,"show capped amount before confirming")
		check(map.reward_dialog.card.quantity_label.visible==(room>0) and map.reward_dialog.card.name_label.text==("历练" if room else "历练已达上限"),"no false increase at cap")
		sounds.clear()
		map._accept_reward()
		check(sounds.size()==room, "only a nonzero experience grant sounds")
		check(MapLoadoutStore.load_into(state, path) == "" and Lamp.story(state).stage == "completed" and state.growth.experience == CultivationGrowth.MAX_EXPERIENCE, "cap does not block ending")
	check(quick_stamp == FileAccess.get_sha256(Slots.quick_path()), "disabled quick save leaves previous slot intact")
	root.get_node("GameSettings").apply_values({"quick_save":true})
	check(state.restore(ending) == "", "restore full award")
	map.old_lamp_controller.present()

func east_passage() -> void:
	var east: String = Lamp.data.places.other.point_id
	var coast := "base.map.quyu.tingchaoyuan.point.n05"
	var original := Lamp.story(state).duplicate(true)
	var reverse := {"point_id":coast,"target_point":east}
	check(not map._exit_lock_hint(reverse).is_empty(),"no reverse shortcut without the fox")
	var joined := state.snapshot()
	check(int(joined.growth.realm)>=1 and QinglanDepartureQuest.story(state).done.is_empty(),"east passage can be explored before joining the sect")
	joined.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	joined.quests[RiverQuest.ID].done = ["fox_notice","fox_rescue","fox_release"]
	joined.narrative.flags[RiverQuest.FOX_BANDAGED_FLAG] = true
	joined.quests[Q.FOX].accepted_location = Q.data.quests[Q.FOX].accepted_location
	joined.quests[Q.FOX].done = Q.FoxReturn.STEPS.duplicate()
	Q.FoxReturn.Roster.recruit(joined.narrative,Q.data.quests[Q.FOX].companion_id)
	check(state.restore(joined).is_empty(),"load permanent companion")
	if failures: return
	state.narrative.flags.erase(Lamp.EAST_TRIED)
	arrive(9)
	finish_lamp("east_first")
	check(Lamp.story(state).active=="east_guide" and not map.is_exit_open(),"first visit with fox does not assume an earlier attempt")
	map.old_lamp_controller.finish()
	check(state.restore(joined).is_empty(),"restore a previous solo visit")
	arrive(9)
	finish_lamp("east_again")
	map._advance_dialogue()
	await switch_to("pangenyouku",9)
	check(Lamp.story(state).active=="east_guide" and Lamp.story(state).line==1 and not map.is_exit_open(),"resume guidance at saved line")
	for i in Lamp.data.scenes.east_guide.lines.size()-2: map._advance_dialogue()
	var last := state.snapshot()
	check(not Lamp.command(state,directory+"missing/east.json","advance").is_empty() and state.snapshot()==last and not map.is_exit_open(),"failed save cannot unlock passage")
	map._advance_dialogue()
	check(map.is_exit_open() and not map.exit_dialog.confirm_button.disabled and map._active_exit.target_point==coast,"confirmation follows the final line")
	check(Lamp.story(state)==original,"do not change quest completion date or reward")
	map._cancel_exit()
	check(MapLoadoutStore.load_into(state,path).is_empty() and state.narrative.flags.get(Lamp.EAST_FOUND,false),"path remembered after cancellation")
	arrive(9)
	check(not map.event_state.is_active() and map.is_exit_open(),"ordinary transfer on repeat")
	if failures: return
	await map._complete_exit()
	await settle()
	map = current_scene
	state = map.loadout
	check(map.travel.current_node_id==coast and not map.is_exit_open(),"actual transfer lands at N05 without bouncing back")
	check(map._try_open_exit(coast) and not map.exit_dialog.confirm_button.disabled and map._active_exit.target_point==east,"return route enabled")
	map._cancel_exit()

func run() -> void:
	create_timer(90).timeout.connect(func(): quit(2))
	directory = "res://artifacts/old-lamp-20261218/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"quick_save":true,"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	render = DisplayServer.get_name()!="headless"
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var places: Dictionary = Lamp.data.places
	seed_quest_save(path,places.falls.map_id,19)
	await switch_to("xiyuanyaopo",19)
	if not map.startup_error.is_empty(): quit(1); return
	waterfall_visits()
	var fixture := state.snapshot()
	fixture.quests.erase(Lamp.ID)
	check(state.restore(fixture)=="" and Lamp.story(state)==Lamp.initial(),"legacy defaults")
	fixture.encounter_cooldowns = {Lamp.data.yard_event:1}
	check(state.restore(fixture)=="" and Lamp.story(state).stage=="yard","old yard victory can resume")
	await switch_to("hepandaotian",28)
	arrive(28)
	await win()
	check(side_entry(Lamp.ID).is_empty(),"no task before reading")
	for step in Lamp.data.scenes.yard.lines.size()-1:
		map._advance_dialogue()
	check_letter_commit()
	await switch_to("hepandaotian",28)
	if not map.old_lamp_controller.reading(): check(false,"letter restored"); quit(1); return
	check_letter_memory()
	map._advance_dialogue()
	check(not Lamp.accepted(state),"cannot skip letter")
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	root.push_input(space,true)
	space.pressed = false
	root.push_input(space,true)
	check(map.old_lamp_controller.document.can_continue() and not Lamp.accepted(state),"space reveals letter without accepting quest")
	await shot("letter")
	var saved_letter := state.snapshot()
	var stamp := FileAccess.get_sha256(path)
	map.inventory_save_path = directory+"missing/failed.json"
	map._advance_dialogue()
	check(map.old_lamp_controller.reading() and state.snapshot() == saved_letter and stamp == FileAccess.get_sha256(path), "failed letter stays open without accepting")
	map.inventory_save_path = path
	space.pressed = true
	root.push_input(space,true)
	space.pressed = false
	root.push_input(space,true)
	finish_lamp("known")
	check(targets(places.falls.point_id) and side_entry(Lamp.ID).category=="encounter","accepted on closing")
	map.set_task_open(true)
	map.task_screen.task_list.select_task(Lamp.ID)
	check(map.task_screen.detail_body.people_slots.get_child_count()==2 and map.task_screen.detail_body.reward_slots.get_child_count()==2,"both names and both rewards")
	await shot("journal")
	map.set_task_open(false)
	await switch_to("xiyuanyaopo",19)
	check(map.content.get_node("Points/N19/Sign").visible,"entrance revealed")
	check(map.exits_by_point.get(places.falls.point_id,{}).get("target_point")==places.entry.point_id,"letter registers N19 to N08")
	var first := state.snapshot()
	finish_lamp("inspect")
	finish_lamp("blocked")
	check(not map.is_exit_open() and QuestTracking.targets(side_entry(Lamp.ID)).is_empty(),"mortal blocked without guidance")
	check(map._try_start_event(places.falls.point_id,"click",true) and map.old_lamp_controller.remark,"manual retry while blocked")
	map._advance_dialogue()
	var blocked := state.snapshot()
	first.growth.realm = 1
	var first_max := CultivationGrowth.maxima(first.growth)
	for key in CultivationGrowth.RESOURCE_KEYS:
		first.growth.resources[key] = CultivationGrowth.cents(first_max[key])
	check(state.restore(first)=="","first visit as qi")
	arrive(19)
	finish_lamp("inspect")
	finish_lamp("idea")
	finish_lamp("break")
	check(map.is_exit_open() and not Lamp.story(state).was_blocked,"direct break with transfer")
	map._cancel_exit()
	blocked.growth.realm = 1
	var blocked_max := CultivationGrowth.maxima(blocked.growth)
	for key in CultivationGrowth.RESOURCE_KEYS:
		blocked.growth.resources[key] = CultivationGrowth.cents(blocked_max[key])
	check(state.restore(blocked)=="" and targets(places.falls.point_id),"return after promotion")
	arrive(19)
	finish_lamp("revisit")
	finish_lamp("break")
	check(map.is_exit_open(),"open after second visit")
	map._cancel_exit()
	check(MapLoadoutStore.load_into(state,path)=="","reload after breaking stone")
	arrive(19)
	check(map.is_exit_open(),"stone stays open")
	map._cancel_exit()
	check(targets(places.falls.point_id),"guide remains at the falls before entering")
	var opened := state.snapshot()
	check(state.restore(fixture)=="" and not map.exits_by_point.has(places.falls.point_id) and not map.content.get_node("Points/N19/Sign").visible,"loading pre-letter progress closes the exit")
	check(state.restore(opened)=="" and map.exits_by_point.has(places.falls.point_id) and map.content.get_node("Points/N19/Sign").visible,"restore open entrance on same map")
	await switch_to("pangenyouku",8)
	check_exploring("entry dialogue")
	finish_lamp("enter")
	check_exploring("initial search")
	check_early_exit()
	check_exit(8)
	check(MapLoadoutStore.load_into(state,path)=="","reload at entrance")
	map.old_lamp_controller.set_process(true)
	await settle()
	check(not map.event_state.is_active(),"no warning on load")
	check_exploring("reload at entrance")
	check_exit(9)
	arrive(34)
	check(not map.event_state.is_active() and not map.content.get_node("Points/N34/Sign").visible,"no early boss")
	arrive(17)
	finish_lamp("rocks")
	await switch_to("pangenyouku",17)
	check_exploring("pick pending")
	check(map.reward_dialog.visible and not state.has_reward(Lamp.data.pick.id),"pick pending on reload")
	check_pick_pending()
	map._accept_reward()
	check(state.has_reward(Lamp.data.pick.id),"pick receipt")
	finish_lamp("brother")
	check_exploring("find nest")
	arrive(34)
	finish_lamp("shadow")
	check(map.event_state.phase=="encounter","boss after shadow")
	map._retreat_encounter()
	check_exploring("retreat")
	arrive(34)
	check(map.event_state.phase=="encounter","retry without replay")
	await win()
	var before := int(state.growth.experience)
	check(not map.dialogue.picture.requested_visible,"only the ring is mentioned at first")
	map._advance_dialogue()
	await check_art(4,"lamp")
	for _line in range(2,Lamp.data.scenes.lamp.lines.size()):
		map._advance_dialogue()
	check(Lamp.story(state).active=="lamp" and Lamp.story(state).line==Lamp.data.scenes.lamp.lines.size()-1,"still speaking last line")
	check_exploring("last line before leaving nest")
	map._advance_dialogue()
	if map.dialogue.picture.visible: await map.dialogue.picture.dismissed
	check(map.quest_tracker_controller.tracker.visible and map.content.get_node("Points/N17/QuestSign").visible,"return guide shown after last line")
	check(targets(places.rocks.point_id) and map.travel.current_node_id==places.nest.point_id and state.growth.experience==before,"manual return, no early reward")
	await shot("return")
	check_exit(9)
	check_exit(8)
	arrive(17)
	check(not map.dialogue.picture.requested_visible,"no cairn image before placing the lamp")
	map._advance_dialogue()
	await check_art(5,"bury")
	map._advance_dialogue()
	await switch_to("pangenyouku",17)
	check(Lamp.story(state).line==2 and state.growth.experience==before,"resume on final words")
	await check_art(5,"ending")
	check(not Lamp.command(state,directory+"missing/failed.json","advance").is_empty() and state.growth.experience==before,"failed write leaves ending pending")
	var capped: MapLoadoutState = MapLoadoutStore.candidate(state).state
	capped.growth.experience = CultivationGrowth.MAX_EXPERIENCE - 1
	var cap_path := directory + "lamp-cap.json"
	check(Lamp.command(capped,cap_path,"advance").is_empty() and Lamp.command(capped,cap_path,"accept").is_empty() and MapLoadoutStore.load_into(capped,cap_path).is_empty() and Lamp.story(capped).stage == "completed" and capped.growth.experience == CultivationGrowth.MAX_EXPERIENCE, "quest completes with only one experience point of headroom")
	check_capped_notice()
	map._advance_dialogue()
	check(map.reward_dialog.visible and map.reward_dialog.card.quantity_label.text=="+50" and Lamp.cave_locked(state) and state.growth.experience==before,"wait for experience confirmation")
	map._accept_reward()
	check(Lamp.story(state).stage=="completed" and state.growth.experience==before+50,"exactly 50 on confirmation")
	if map.dialogue.picture.visible: await map.dialogue.picture.dismissed
	arrive(8)
	check(map.is_exit_open(),"main exit released")
	map._cancel_exit()
	arrive(9)
	finish_lamp("east_alone")
	check(not map.is_exit_open() and not map._try_open_exit(places.other.point_id) and not map.travel.paused,"alone: no exit or direct bypass")
	check(map._try_start_event(places.other.point_id,"click",true) and map.old_lamp_controller.remark,"click repeats just a short remark")
	map._advance_dialogue()
	var later := state.snapshot()
	check(WorldCalendar.advance(later.calendar,20,"test")=="" and state.restore(later)=="","respawn")
	arrive(34)
	await win()
	check(not map.event_state.is_active() and Lamp.story(state).stage=="completed" and state.growth.experience==before+60,"ordinary rematch, no second quest payout")
	await east_passage()
	Meta.stop()
	map.deactivate_location()
	map.free()
	print("Old lamp: %d checks, %d failures, %s"%[checks,failures,directory])
	quit(1 if failures else 0)
