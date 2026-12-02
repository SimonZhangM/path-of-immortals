extends "res://tests/breakthrough_audio_tests.gd"

func run() -> void:
	if not await prepare_audio_fixture("res://artifacts/homecoming-ready-preparation-20261129"): quit(1); return
	map.set_breakthrough_open(false)
	root.get_node("GameSettings").apply_values({"dialogue_speed":"instant","dialogue_auto":false})
	var source:=state.snapshot()
	source.narrative.flags.erase(HomecomingQuest.PREPARATION_FLAG)
	check(HomecomingQuest.configuration_error().is_empty(),"both preparation scenes validate")
	check(HomecomingQuest.data.objectives.practice[1].text=="在母亲家尝试突破（打开【突破】面板），达到炼气一层","shared objective names breakthrough panel")
	for full: bool in [false,true]:
		var fixture:=source.duplicate(true)
		fixture.growth.progress=CultivationGrowth.target(fixture.growth)-(0 if full else 1)
		check(state.restore(fixture).is_empty(),"restore boundary fixture")
		var scene: String=HomecomingQuest.arrival(state,HomecomingQuest.data.home.map_id,HomecomingQuest.data.home.point_id)
		check(scene==("preparation_ready" if full else "preparation"),"select appropriate preparation ending")
		var growth_before: Dictionary=state.growth.duplicate(true)
		var owned_before:=state.carried_owned().duplicate(true)
		check(HomecomingQuest.command(state,path,"begin",scene).is_empty(),"begin preparation branch")
		var event:=HomecomingQuest.event(scene,state)
		check(event.lines.size()==(10 if full else 5),"correct branch length")
		check(event.lines.slice(0,3)==HomecomingQuest.data.scenes.preparation.lines.slice(0,3),"shared cultivation and safety advice preserved")
		for index in event.lines.size():
			check(HomecomingQuest.story(state).line==index,"cursor reaches each branch line")
			map.homecoming_story_controller.present()
			check(map.event_state.line_index==index and map.event_state.active_event().lines[index]==event.lines[index],"actual dialogue presents branch line")
			if full and index==4:
				check(event.line_speakers[index]=="base.map_player.chen_yu","sensing action uses protagonist-view narration")
			if full and index>=5:
				var reloaded: MapLoadoutState=MapLoadoutStore.candidate(state).state
				check(MapLoadoutStore.load_into(reloaded,path).is_empty() and HomecomingQuest.story(reloaded).line==index and HomecomingQuest.story(reloaded).active==scene,"new branch cursor reloads past old five-line limit")
			if index==event.lines.size()-1:
				var before:=state.snapshot()
				check(not HomecomingQuest.command(state,directory+"missing/fail.json","advance").is_empty() and state.snapshot()==before,"failed save preserves final line and flags")
			check(HomecomingQuest.command(state,path,"advance").is_empty(),"advance preparation")
		check(HomecomingQuest.story(state).active.is_empty() and state.narrative.flags.get(HomecomingQuest.PREPARATION_FLAG,false),"branch ends only after final line")
		check(state.growth==growth_before and state.carried_owned()==owned_before and not map.is_breakthrough_open(),"dialogue does not start breakthrough or change growth/items")
		check(not HomecomingQuest.preparation_available(state),"completed preparation does not repeat")
	# Old saves on either discarded ending line receive the newly approved ending.
	for old_line: int in [2,3,4]:
		var legacy:=source.duplicate(true)
		legacy.quests[HomecomingQuest.ID].merge({"active":"preparation","line":old_line,"location":HomecomingQuest.data.home.duplicate(true)},true)
		check(state.restore(legacy).is_empty(),"old fixed-length preparation cursor accepted")
		check(HomecomingQuest.command(state,path,"advance").is_empty() and HomecomingQuest.story(state).active=="preparation_ready" and HomecomingQuest.story(state).line==3,"legacy full cultivation switches to sensing line without early finish")
	var chained:=source.duplicate(true)
	chained.quests[HomecomingQuest.ID].merge({"active":"guidance","line":HomecomingQuest.data.scenes.guidance.lines.size()-1,"location":HomecomingQuest.data.home.duplicate(true),"guidance_completed":false},true)
	check(state.restore(chained).is_empty(),"guidance ending fixture")
	check(HomecomingQuest.command(state,path,"advance").is_empty() and HomecomingQuest.story(state).active=="preparation_ready" and HomecomingQuest.story(state).line==0,"guidance chains directly into full-cultivation preparation")
	var invalid:=HomecomingQuest.story(state).duplicate(true)
	invalid.line=10
	check(not HomecomingQuest.valid(invalid),"reject out-of-range new branch cursor")
	map.deactivate_location()
	map.free()
	state=null
	await settle()
	print("HOMECOMING READY PREPARATION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
