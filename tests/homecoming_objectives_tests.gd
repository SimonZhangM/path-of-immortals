extends "res://tests/save_actions_tests.gd"

func run() -> void:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"content loads")
	var made := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(made.error.is_empty(),"isolated state created")
	var state: MapLoadoutState = made.state
	state.growth=CultivationGrowth.initial(0)
	var saved := HomecomingQuest.story(state)
	saved.accepted_location=HomecomingQuest.data.shop.map_id
	state.narrative.npcs[HomecomingQuest.MOTHER]={"done":[]}
	var ids := ["letter","home","mirror","past","guidance","cultivation_full","practice"]
	for step in 6:
		match step:
			1: saved.letter_received=true
			2: saved.home_reunited=true
			3: state.narrative.npcs[HomecomingQuest.MOTHER].done.append("base.dialogue.mother.mirror")
			4: state.narrative.npcs[HomecomingQuest.MOTHER].done.append("base.dialogue.mother.past")
			5: saved.guidance_completed=true
		var entry := HomecomingQuest.display_entry(state,{})
		var count := step+1
		check(entry.stage_id==HomecomingQuest.OBJECTIVE_STAGES[step],"correct stage %d" % step)
		check(entry.objectives.map(func(row): return row.id)==ids.slice(0,count),"revealed history in order, no duplicates or future leak %d" % step)
		check(entry.objectives.slice(0,step).all(func(row): return row.completed and row.targets.is_empty()),"past goals completed and not navigated %d" % step)
		check(not entry.objectives[step].completed and entry.has_locked_next,"current goal pending, future stays locked %d" % step)
	var before := state.snapshot()
	var entry := HomecomingQuest.display_entry(state,{})
	check(QuestTracking.objectives(entry).map(func(row): return row.id)==["cultivation_full"],"tracker only shows cultivation before qualification")
	check(state.snapshot()==before,"display is read-only")
	state.narrative.flags[HomecomingQuest.PRACTICE_STARTED_FLAG]=true
	entry=HomecomingQuest.display_entry(state,{})
	check(entry.objectives.size()==6 and not entry.objectives[5].completed,"old attempt history cannot reveal breakthrough early")
	check(entry.objectives[5].targets[0].point_id==HomecomingQuest.data.home.point_id,"old guidance save points home for supplementary teaching")
	state.narrative.flags[HomecomingQuest.PREPARATION_FLAG]=true
	state.growth.progress=CultivationGrowth.target(state.growth)-1
	entry=HomecomingQuest.display_entry(state,{})
	check(entry.objectives.size()==6 and not entry.objectives[5].completed and entry.objectives[5].targets[0].map_id=="base.map.quyu.qingshihewan","one unit short keeps breakthrough hidden and points to river cultivation")
	state.growth.progress+=1
	entry=HomecomingQuest.display_entry(state,{})
	check(entry.objectives.map(func(row): return row.id)==ids and entry.objectives[5].completed and not entry.objectives[6].completed,"full cultivation reveals the pending breakthrough after the completed prerequisite")
	check(entry.objectives[5].targets.is_empty() and entry.objectives[6].targets[0].point_id==HomecomingQuest.data.home.point_id and entry.objectives[6].targets[0].point_marker,"100 percent switches tracking to mother's home")
	check(QuestTracking.objectives(entry).map(func(row): return row.id)==["practice"],"tracker drops historical objectives")
	state.growth.realm=1
	state.growth.progress=0
	entry=HomecomingQuest.display_entry(state,{})
	check(entry.objectives.map(func(row): return row.id)==ids and entry.objectives.all(func(row): return row.completed),"actual qi retains both completed goals after progress resets")
	check(entry.has_locked_next and not HomecomingQuest.rejoice_available(state),"realm alone does not unlock the report")
	state.narrative.flags[HomecomingQuest.FIRST_QI_FLAG]=true
	state.growth.layer=1
	check(HomecomingQuest.rejoice_available(state) and "炼气一层" in HomecomingQuest.event("rejoice",state).lines[3],"verified first qi preserves the normal report")
	state.growth.layer=3
	entry=HomecomingQuest.display_entry(state,{"introductions":{"rejoice":"一层","late_report":"长进"}})
	check(entry.stage_id=="rejoice" and entry.introductions.rejoice=="长进" and "一层" not in str(HomecomingQuest.event("rejoice",state).lines),"late report reflects current progress")
	state.growth.roots=[]
	var test := QinglanDepartureQuest.event("root_test_other",state)
	check("没显出" in test.lines[5] and "都能学" in test.lines[8] and "你有灵根" not in HomecomingQuest.event("guidance",state).lines[1],"no affinity still permits study")
	for bad in [{"1":""},{"-1":"错"},{"01":"错"},{"2":"错"},[]]:
		check(not HomecomingQuest.prologue_lines_error({"lines":["一","二"],"no_root_lines":bad}).is_empty(),"reject bad alternate line mapping")
	print("HOMECOMING OBJECTIVES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
