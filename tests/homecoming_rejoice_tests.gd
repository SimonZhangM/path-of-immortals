extends "res://tests/breakthrough_audio_tests.gd"

const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")

func reload_home() -> void:
	map.deactivate_location()
	map.free()
	map=load("res://scenes/maps/baishacun.tscn").instantiate()
	map.inventory_save_path=path
	map.arrival_point_id=HomecomingQuest.data.home.point_id
	map.defer_map_music=true
	map.defer_optional_views=true
	root.add_child(map)
	current_scene=map
	state=map.loadout
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(),"home reload succeeds")

func run() -> void:
	if not await prepare_audio_fixture("res://artifacts/homecoming-rejoice-20261106"): quit(1); return
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	root.get_node("GameSettings").apply_values({"dialogue_speed":"instant","dialogue_auto":false})
	state.narrative.flags[HomecomingQuest.PREPARATION_FLAG]=true
	baseline=state.snapshot()
	map.travel.current_node_id=HomecomingQuest.data.home.point_id
	map.travel.map_position=map.travel.node_positions[map.travel.current_node_id]
	map.travel.stop_at_current_node()
	map.player.position=map.travel.map_position
	check(HomecomingQuest.configuration_error().is_empty(),"new dialogue configuration")
	check(not HomecomingQuest.rejoice_available(state),"mortal cannot celebrate")
	var flow: RefCounted=map.breakthrough_session
	current_scene=map
	path=Slots.working_path()
	map.inventory_save_path=path
	flow.runtime.save_path=path
	root.get_node("GameSettings").apply_values({"quick_save":true})
	check(flow.start(),"start real breakthrough")
	Meta.start(path)
	var clock := root.get_node("SavePlaytime")
	clock._process(0.0)
	check(Files.write(Slots.quick_path(),state.snapshot())==OK,"seed previous 01")
	var old_quick := FileAccess.get_sha256(Slots.quick_path())
	check(DirAccess.make_dir_absolute(Slots.quick_path()+".tmp")==OK,"block 01 only")
	state.growth.breakthrough_attempt.progress=19900
	flow.advance(9)
	check(flow.phase=="succeeded" and state.growth.realm==1 and state.narrative.flags.get(HomecomingQuest.FIRST_QI_FLAG,false),"real payment reaches qi")
	var frozen := Checkpoints.pending_quick.duplicate(true)
	check(frozen.get("save_info",{}).get("checkpoint_reason")=="breakthrough_complete" and JSON.parse_string(JSON.stringify(frozen.growth))==Files.read(path).growth,"working file and queued 01 both contain the successful settlement")
	check(FileAccess.get_sha256(Slots.quick_path())==old_quick and Checkpoints.retry_seconds==5.0,"01 stays intact while the successful action is queued")
	check(HomecomingQuest.story(state).active.is_empty() and not HomecomingQuest.completed(state),"success alone does not play or complete story")
	map.homecoming_story_controller._process(0)
	check(HomecomingQuest.story(state).active.is_empty(),"startup recovery cannot interrupt breakthrough overlay")
	await click(map.breakthrough_screen.start_button)
	var picture: MapEventPicture=map.breakthrough_screen.completion_illustration
	check(picture!=null and picture.visible and HomecomingQuest.story(state).active.is_empty(),"completed button shows illustration before results")
	picture._group_tween.pause()
	picture._group_tween.custom_step(1.001)
	picture.dismiss()
	picture._group_tween.pause()
	picture._group_tween.custom_step(1.001)
	check(map.breakthrough_screen.result_view.visible and not map.dialogue.visible,"success result precedes dialogue")
	await click(map.breakthrough_screen.result_view.review_button)
	check(HomecomingQuest.story(state).active.is_empty(),"review does not begin story")
	flow.activate_primary()
	var successful := state.snapshot()
	flow.runtime.save_path=directory+"missing/result.json"
	await click(map.breakthrough_screen.result_view.confirm_button)
	check(map.is_breakthrough_open() and state.snapshot()==successful and HomecomingQuest.story(state).active.is_empty(),"failed result confirmation does not launch story")
	flow.runtime.save_path=path
	await click(map.breakthrough_screen.result_view.confirm_button)
	check(map._breakthrough_result_tween!=null and HomecomingQuest.story(state).active.is_empty(),"return transition precedes mother dialogue")
	map._breakthrough_result_tween.pause()
	map._breakthrough_result_tween.custom_step(1.001)
	check(map.is_changing_realm() and not map.dialogue.visible,"map appearance precedes the first line")
	if map.is_changing_realm(): map.growth_feedback.timeline.custom_step(6.0)
	check(not map.is_breakthrough_open() and map.dialogue.visible,"confirmation automatically opens dialogue")
	check(HomecomingQuest.story(state).active=="rejoice" and HomecomingQuest.story(state).line==0,"starts at first line without clicking home")
	check(Checkpoints.pending_quick.save_info.checkpoint_reason=="homecoming_story" and Checkpoints.pending_quick.quests[HomecomingQuest.ID].active=="rejoice","starting rejoice queues the newer committed story snapshot")
	check(DirAccess.remove_absolute(Slots.quick_path()+".tmp")==OK,"unblock 01 during rejoice")
	clock._process(5.0)
	check(FileAccess.get_sha256(Slots.quick_path())==old_quick and not Checkpoints.pending_quick.is_empty(),"unsafe dialogue cannot dispatch a timed retry")
	check(map.travel.paused and map.event_state.is_active(),"story owns map input")
	var entry := HomecomingQuest.display_entry(state,{})
	check(entry.stage_id=="rejoice" and not entry.has_locked_next and not entry.objectives.back().completed,"final conversation remains required")
	var resources := state.growth.duplicate(true)
	var owned := state.carried_owned().duplicate(true)
	for i in 3: map._advance_dialogue()
	check(HomecomingQuest.story(state).line==3,"advance to mother's happy confirmation")
	var updated_quick := Files.read(Slots.quick_path())
	check(updated_quick.save_info.checkpoint_reason=="homecoming_story" and updated_quick.quests[HomecomingQuest.ID].line==3 and Checkpoints.pending_quick.is_empty(),"next successful story write replaces the pending 01 with its own committed line")
	if DisplayServer.get_name()!="headless": await capture("mother-rejoice-1080p")
	await reload_home()
	check(HomecomingQuest.story(state).active=="rejoice" and HomecomingQuest.story(state).line==3 and map.dialogue.visible,"disk reload resumes exact dialogue line")
	while HomecomingQuest.story(state).line<HomecomingQuest.data.scenes.rejoice.lines.size()-1:
		map._advance_dialogue()
	var before := state.snapshot()
	check(not HomecomingQuest.command(state,directory+"missing/final.json","advance").is_empty() and state.snapshot()==before,"failed final save does not complete task")
	map._advance_dialogue()
	check(HomecomingQuest.story(state).reward_pending and not HomecomingQuest.completed(state) and state.growth==resources,"pending reward does not start the farewell")
	await reload_home()
	check(map.reward_dialog.visible and map.reward_dialog.card.entry.quantity==50,"restore pending experience")
	var stale: MapLoadoutState = MapLoadoutStore.candidate(state).state
	stale.narrative.flags[HomecomingQuest.COMPLETED_FLAG] = true
	HomecomingQuest.restore_practice(stale)
	check(HomecomingQuest.valid(HomecomingQuest.story(stale)) and not HomecomingQuest.story(stale).reward_pending and stale.growth==resources,"a stale report cannot leave a second reward pending")
	map._accept_reward()
	resources.experience += 50
	await create_timer(0.25).timeout
	check(HomecomingQuest.completed(state) and HomecomingQuest.story(state).active.is_empty(),"last line completes task once")
	check(map.travel.paused and QinglanDepartureQuest.story(state).active=="mother","the meal flows straight into the Qinglan conversation")
	check(map.dialogue.visible and map.qinglan_departure_controller.owns_dialogue(),"the dialogue never drops to the map")
	entry=HomecomingQuest.display_entry(state,{})
	check(entry.stage_id=="completed" and entry.objectives.all(func(row): return row.completed),"all prior goals retained in completed task")
	check(HomecomingQuest.ID not in state.quest_tracking.ids,"completed quest no longer tracked")
	check(state.growth==resources and state.carried_owned()==owned,"only fifty experience on reporting the breakthrough")
	await reload_home()
	check(map.dialogue.visible and QinglanDepartureQuest.story(state).active=="mother" and HomecomingQuest.arrival(state,HomecomingQuest.data.home.map_id,HomecomingQuest.data.home.point_id).is_empty(),"completed reload and revisit never repeat")
	# Legacy actual success without a dialogue receipt catches up at home once.
	check(state.restore(successful).is_empty(),"restore earlier real-success snapshot")
	check(MapLoadoutStore.save(state,path).is_empty(),"save old unreported success")
	await reload_home()
	check(HomecomingQuest.story(state).active=="rejoice" and HomecomingQuest.story(state).line==0,"old genuine success catches up automatically")
	# A failed attempt and a prototype high realm do not meet the story condition.
	check(state.restore(baseline).is_empty(),"restore mortal baseline")
	state.growth.breakthrough_attempt={"version":2,"id":"base.breakthrough.first_qi","phase":"paused","progress":0,"elapsed_usec":299000000}
	check(MapLoadoutStore.save(state,path).is_empty(),"save expiring attempt")
	await reload_home()
	map.set_breakthrough_open(true)
	flow=map.breakthrough_session
	flow.set_paused(false)
	old_quick=FileAccess.get_sha256(Slots.quick_path())
	check(DirAccess.make_dir_absolute(Slots.quick_path()+".tmp")==OK,"block only 01 at timeout")
	flow.advance(1)
	check(flow.phase=="failed","actual deadline failure")
	frozen=Checkpoints.pending_quick.duplicate(true)
	check(frozen.get("save_info",{}).get("checkpoint_reason")=="breakthrough_complete" and JSON.parse_string(JSON.stringify(frozen.growth))==Files.read(path).growth and frozen.growth.breakthrough_attempt.phase=="failed","timeout also persists its earned result before queuing 01")
	flow.activate_primary()
	await click(map.breakthrough_screen.result_view.confirm_button)
	check(not map.is_breakthrough_open() and HomecomingQuest.story(state).active.is_empty() and not HomecomingQuest.completed(state),"failed result returns freely without success dialogue")
	check(DirAccess.remove_absolute(Slots.quick_path()+".tmp")==OK and map.can_save_timed_checkpoint(),"confirmed failure returns to safe map with 01 writable")
	clock._process(4.0)
	check(FileAccess.get_sha256(Slots.quick_path())==old_quick and Checkpoints.retry_seconds==1.0,"retry waits four foreground seconds without writing")
	clock._process(1.0)
	check(Files.read(Slots.quick_path())==JSON.parse_string(JSON.stringify(frozen)) and Checkpoints.pending_quick.is_empty(),"fifth second writes exact frozen terminal 01 despite confirmation having cleared the working attempt")
	state.growth=CultivationGrowth.initial(1)
	check(not HomecomingQuest.rejoice_available(state),"high realm without actual first-qi flag does not fake story")
	# The completed shortcut cannot reopen. Earn success with the panel already open.
	for example in [[KEY_T, false], [KEY_ESCAPE, false], [KEY_T, true], [KEY_ESCAPE, true]]:
		var key: Key = example[0]
		var gender := "female" if key==KEY_ESCAPE else "male"
		baseline.narrative.identity={"full_name":"林溪","surname":"林","given_name":"溪","gender":gender}
		check(state.restore(baseline).is_empty() and MapLoadoutStore.save(state,path).is_empty(),"restore eligible mortal for skip path")
		await reload_home()
		map.set_breakthrough_open(true)
		flow=map.breakthrough_session
		check(map.is_breakthrough_open() and flow.start(),"open before real promotion")
		state.growth.breakthrough_attempt.progress=19900
		flow.advance(9)
		if example[1]:
			await click(map.breakthrough_screen.start_button)
			picture=map.breakthrough_screen.completion_illustration
			picture._group_tween.pause()
			picture._group_tween.custom_step(1.001)
			picture.dismiss()
			picture._group_tween.pause()
			picture._group_tween.custom_step(1.001)
			check(map.breakthrough_screen.result_view.visible,"shortcut starts on the visible result page")
		var input := InputEventKey.new()
		input.keycode=key
		input.physical_keycode=key
		input.pressed=true
		root.push_input(input,true)
		await settle()
		check(map.is_changing_realm() and not map.dialogue.visible,"shortcut still shows the appearance change before dialogue")
		if map.is_changing_realm():
			var old: MapPlayer=map.growth_feedback.old_player
			check(old != null and old.presentation_level==1 and old.presentation_gender==gender,"old appearance matches the saved character")
			check(map.player.presentation_level==2 and map.player.presentation_gender==gender,"new appearance matches the saved character")
			map.growth_feedback.timeline.custom_step(6.0)
		check(not map.is_breakthrough_open() and map.dialogue.visible and HomecomingQuest.story(state).active=="rejoice","skip starts rejoice from already-open successful panel or results")
		check(Files.read(path).growth.breakthrough_attempt.phase=="succeeded" and not state.map_shortcut_available("map_breakthrough"),"skip retains successful receipt with completed shortcut hidden")
	print("HOMECOMING REJOICE: %d checks, %d failures; %s"%[checks,failures,directory])
	map.deactivate_location()
	map.free()
	quit(1 if failures else 0)
