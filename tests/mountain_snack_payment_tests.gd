extends "res://tests/mountain_side_quests_tests.gd"

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	directory = "res://artifacts/mountain-snack-payment-20261125/run-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name() != "headless"
	seed_quest_save(path,RiverQuest.TOWN,9)
	await switch_to("qingshizhen",9)
	check(Q.configuration_error().is_empty(), "all scene and branch configuration valid")
	var base := state.snapshot()
	var scene: Dictionary = Q.data.quests[Q.NAME].scenes.snacks
	for coins: int in [0,1,5]:
		var fixture := base.duplicate(true)
		fixture.map_location = scene.location.duplicate(true)
		fixture.spirit_stones = coins
		var saved := Q.initial()
		saved.accepted_location = Q.data.quests[Q.NAME].accepted_location
		saved.done = ["intro","help","confront"]
		saved.transfers = ["confront"]
		saved.active = "snacks"
		saved.line = scene.transfer.line
		saved.location = scene.location.duplicate(true)
		saved.reward_pending = true
		saved.erase("sponsored_transfers")
		fixture.quests[Q.NAME] = saved
		check(state.restore(fixture).is_empty(), "legacy pending payment loads: %d" % coins)
		map.mountain_side_controller.current_id = Q.NAME
		map.mountain_side_controller.present()
		await settle()
		var caption: Label = map.reward_dialog.accept_button.get_node("AcceptCaption")
		check(caption.text == ("……" if coins == 0 else "确认"), "balance controls caption")
		check(map.reward_dialog.canvas.get_children().filter(func(child): return child is BaseButton and child.visible).size()==1, "no later option")
		check(not map.reward_dialog.close_button.visible and not map.reward_dialog.accept_button.disabled, "only enabled decision button")
		if coins == 0:
			await shot("zero-wallet-prompt")
			var before := state.snapshot()
			map.inventory_save_path = directory + "missing/save.json"
			await click(map.reward_dialog.accept_button)
			check(state.snapshot() == before and map.reward_dialog.visible, "failed save preserves pending payment and wallet")
			check(not map.reward_dialog.accept_button.disabled and caption.text == "……", "failed save can retry ellipsis")
			map.inventory_save_path = path
		await click(map.reward_dialog.accept_button)
		check(not map.reward_dialog.visible and not Q.story(state,Q.NAME).reward_pending, "real button continues dialogue")
		check(state.spirit_stones == maxi(coins-1,0), "only funded branch deducts one")
		check(("snacks" in Q.story(state,Q.NAME).sponsored_transfers) == (coins == 0), "payer branch persisted")
		var accepted := state.snapshot()
		check(Q.command(state,path,Q.NAME,"accept").is_empty() and state.snapshot() == accepted, "repeat accept never charges again")
		check(MapLoadoutStore.load_into(state,path).is_empty(), "actual file reload")
		map.mountain_side_controller.present()
		var event := Q.current_event(state,Q.NAME)
		check(event.lines == (scene.shortfall_lines if coins == 0 else scene.lines), "reload keeps selected dialogue")
		for index in [7,11]:
			check(DialogueJournal.render_event_line(event,index,{"identity":{"surname":"欧阳","given_name":"岚","gender":"female"}})==scene.female_lines[str(index)], "female lines for either payer")
			check(DialogueJournal.render_event_line(event,index,{"identity":{"surname":"欧阳","given_name":"岚","gender":"male"}})==scene.lines[index], "male lines for either payer")
		if coins == 0:
			check(event.lines.has("云舒……我身上没有灵石了。") and event.lines.has("啊？一块都没有？"), "poverty and surprise dialogue included")
			check(event.lines.has("不过说好了，下次你可要补上！"), "next treat promise included")
			check("付过钱" not in str(event.lines), "sponsored branch never claims player paid")
			map._advance_dialogue()
			map._advance_dialogue()
			await shot("xie-surprised")
		finish_side(Q.NAME)
		check(Q.completed(state,Q.NAME) and not Q.xie_away(state), "either branch completes and Xie returns")
		check(state.spirit_stones == maxi(coins-1,0), "completion adds no debt or delayed deduction")
		var stories := preload("res://scripts/quests/growth_chronicles.gd").entries(state.quests,state.narrative,state.granted_rewards)
		check(stories.any(func(row): return row.id=="base.chronicle.borrowed_name" and "分吃了一包桂花酥" in row.summary), "both payments share the same chronicle")
		var complete := state.snapshot()
		check(Q.command(state,path,Q.NAME,"accept").is_empty() and state.snapshot() == complete, "completed payment remains idempotent")
		check(MapLoadoutStore.load_into(state,path).is_empty() and Q.completed(state,Q.NAME), "completed branch survives reload")
		var invalid := state.snapshot()
		invalid.quests[Q.NAME].sponsored_transfers = ["intro"]
		check(not state.restore(invalid).is_empty(), "reject sponsorship for scene without payment")
	map.set_task_open(true)
	map.task_screen.task_list.select_task(Q.NAME)
	map.task_screen._refresh_task_detail()
	await shot("related-people")
	print("SNACK PAYMENT: %d checks; %d failures" % [checks,failures])
	Meta.stop()
	map.deactivate_location()
	map.free()
	await settle()
	quit(1 if failures else 0)
