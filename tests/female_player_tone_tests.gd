extends "res://tests/female_dialogue_gender_tests.gd"
## Approved per-line variants retain cursors and select before current/history display.

const NPC_CASES := [
	["mother", "cultivation", 2, "娘，那以前怎么没听你提起过？"],
	["mother", "sewing", 5, "娘，能穿就好，不用为这点破口费太多工夫。"],
	["yesongnian", "medicine.01", 8, "叶伯，您叮嘱过的，我一直记着呢。"],
	["suqinghe", "medical.04", 5, "清禾姐，放心吧。进山这么多回，你的叮嘱我都记着呢。"],
	["xieyunshu", "visit.04", 3, "我没见过原物，一时没认出来。这里是绳穿过去的孔？"],
	["mother", "cultivation", 9, "嗯。有你陪着，我心里也踏实些。"],
	["suqinghe", "visit.05", 2, "清禾姐，你是从什么时候开始想学医的？"],
	["yesongnian", "revisit.02", 5, "难怪舍不得，它陪您这么多年了。"],
	["xieyunshu", "shop.02", 10, "我还等着你告诉我，哪件更好呢。"],
	["hantieshan", "chat.01", 12, "听您这么说，我就放心了，还怕您忙起来不肯歇呢。"],
	["luhuaizhen", "visit.03", 2, "她记下的这些，您炼丹时也用得上吗？"]
]

func npc_tone_checks() -> void:
	for item: Array in NPC_CASES:
		var library := NpcDialogueLibrary.new()
		check(library.load_file("res://data/dialogues/%s.json" % item[0]).is_empty(), "NPC definition validates")
		var sid := "base.dialogue.%s.%s" % [item[0], item[1]]
		var segment: Dictionary = library.segments[sid]
		var line: Dictionary = segment.lines[item[2]]
		check(line.speaker=="player" and line.text_female==item[3], "approved female line is bound to player and exact location")
		for gender: String in ["female", "male", ""]:
			var narrative := opening(library, gender)
			var npc: Dictionary = narrative.npcs[library.definition.id]
			npc.selected = segment.topic
			for i in int(item[2])+1: DialogueJournal._reveal(narrative, library, sid, 0)
			var before := narrative.duplicate(true)
			var expected: String = item[3] if gender=="female" else line.text
			var view := DialogueJournal.view(narrative, library, {})
			check(texts(view).contains(expected), "partial current NPC line uses character gender")
			check(narrative==before, "display preserves exact cursor and story state")
			var restored := DialogueJournal.normalized(JSON.parse_string(JSON.stringify(narrative)))
			check(library.journal_error(restored.npcs[library.definition.id]).is_empty(), "old-style journal without new variant flags loads")
			check(texts(DialogueJournal.view(restored,library,{})).contains(expected), "mid-line reload preserves female/current or male/base wording")
			finish(restored, library)
			check(sid in restored.npcs[library.definition.id].done, "same line count finishes normally")
			check(texts(DialogueJournal.view(restored,library,{})).contains(expected), "completed history uses same wording")
		var broken := library.definition.duplicate(true)
		broken.segments[sid].lines[item[2]].text_female = 5
		check(not NpcDialogueLibrary.new().configure(broken).is_empty(), "malformed female text is rejected at load")
	# Substitution also applies to female text, including saved NPC addresses.
	var female := identity("female")
	check(DialogueJournal.render_text("男",female,"{player.surname}{player.junior_title}")=="林师妹", "female selection precedes existing name/address substitution")
	for bad: Variant in [{"9":"越界"},{"-1":"负数"},{"01":"别名"},{"0":2},{"0":" "},[]]:
		check(not DialogueJournal.female_lines_error({"lines":["原句"],"female_lines":bad}).is_empty(), "bad sparse map is rejected")
	check(HomecomingQuest.configuration_error().is_empty(), "homecoming variant config valid")
	check(RiverQuest.configuration_error().is_empty(), "river variant config valid")
	check(QinglanDepartureQuest.configuration_error().is_empty(), "both farewell variant configs valid")

func task_tone_checks() -> void:
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	for frame in 5: await process_frame
	check(map.startup_error.is_empty(), "actual town and story controllers start")
	if not map.startup_error.is_empty():
		map.queue_free()
		return
	for controller in [map.quest_story_controller,map.homecoming_story_controller,map.river_story_controller,map.qinglan_departure_controller]: controller.set_process(false)
	var state: MapLoadoutState = map.loadout
	var baseline := state.snapshot()
	var directory := "res://artifacts/female-player-tone-20261201/"
	DirAccess.make_dir_recursive_absolute(directory)
	var cases := [
		[RiverQuest,"medicine",4,"我没事，别担心。先让我看看你的伤。",map.river_story_controller],
		[HomecomingQuest,"guidance",2,"娘，那以前怎么没听你提起过？",map.homecoming_story_controller],
		[HomecomingQuest,"guidance",9,"嗯。有你陪着，我心里也踏实些。",map.homecoming_story_controller],
		[QinglanDepartureQuest,"clinic",9,"我还会回来的。得了空，就来看你。",map.qinglan_departure_controller],
		[QinglanDepartureQuest,"clinic_outing",9,"我还会回来的。得了空，就来看你。",map.qinglan_departure_controller]
	]
	for item: Array in cases:
		var model: GDScript = item[0]
		var scene: String = item[1]
		var index: int = item[2]
		check(model.data.scenes[scene].line_speakers[index]=="base.map_player.chen_yu", "task variant belongs to player")
		check(model.data.scenes[scene].female_lines[str(index)]==item[3], "exact approved task text, including repeated farewell")
		for gender: String in ["female","male",""]:
			check(state.restore(baseline).is_empty(), "restore isolated baseline")
			state.narrative = identity(gender)
			var saved: Dictionary = model.initial()
			saved.active = scene
			saved.line = index
			if model==RiverQuest:
				saved.done = ["traces","injured","entrance","root","mirror","beasts_gone"]
				saved.accepted_location = RiverQuest.RIVER
				saved.location = {"map_id":RiverQuest.RIVER,"point_id":RiverQuest.data.scenes.medicine.point_id}
			elif model==HomecomingQuest:
				# The real save validator requires the completed river main story.
				state.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","courtyard_check","mirror","beasts_gone","medicine","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
				saved.letter_received = true
				saved.home_reunited = true
				saved.accepted_location = HomecomingQuest.data.shop.map_id
				saved.location = HomecomingQuest.data.home.duplicate(true)
			else:
				saved.done = ["mother"]
				saved.accepted_location = QinglanDepartureQuest.data.accepted_location
				saved.location = QinglanDepartureQuest.data.locations.clinic.duplicate(true)
			state.quests[model.ID] = saved
			state.map_location = saved.location.duplicate(true)
			check(model.valid(saved), "saved task checkpoint remains valid")
			check(QuestState.valid(state.quests), "cross-quest checkpoint prerequisites valid")
			var expected: String = item[3] if gender=="female" else model.data.scenes[scene].lines[index]
			var before := state.quests.duplicate(true)
			item[4].present()
			check(map.dialogue.text_label.get_parsed_text()==expected, "actual controller selects whole player line: "+scene+gender)
			check(state.quests==before, "presentation leaves quest cursor and flags untouched")
			var path := directory+scene+"-"+gender+".json"
			var error := MapLoadoutStore.save(state,path)
			check(error.is_empty(), "checkpoint saves: "+error)
			if error.is_empty():
				error = MapLoadoutStore.load_into(state,path)
				check(error.is_empty(), "checkpoint reloads: "+scene+gender+" "+error)
				check(model.story(state).active==scene and int(model.story(state).line)==index, "disk reload retains original scene and cursor")
				item[4].present()
				check(map.dialogue.text_label.get_parsed_text()==expected, "disk-resumed actual dialogue retains chosen wording")
			# Continue display at the next existing line without creating a new branch.
			model.story(state).line = index+1
			item[4].present()
			check(map.dialogue.text_label.get_parsed_text()==model.data.scenes[scene].lines[index+1], "next NPC/narration line unchanged")
			map.dialogue.hide()
	map.deactivate_location()
	map.queue_free()
	for frame in 5: await process_frame

func narration_history() -> void:
	for item: Array in [["mother","mirror",8],["hantieshan","visit.02",2],["qianwanshun","chat.return_complete",10]]:
		var library := NpcDialogueLibrary.new()
		check(library.load_file("res://data/dialogues/%s.json" % item[0]).is_empty(),"narration library loads")
		var sid := "base.dialogue.%s.%s" % [item[0],item[1]]
		for gender: String in ["female","male",""]:
			var narrative := opening(library,gender)
			narrative.npcs[library.definition.id].selected = library.segments[sid].topic
			for i in int(item[2])+1: DialogueJournal._reveal(narrative,library,sid,0)
			var before := narrative.duplicate(true)
			var view := DialogueJournal.view(narrative,library,{})
			var expected: String = DialogueJournal.render_text(library.segments[sid].lines[item[2]].text,narrative)
			var actions: Array = view.rows.filter(func(row): return row.text==expected)
			check(actions.size()==1 and actions[0].speaker=="player","action is a player observation in current journal")
			check(narrative==before,"speaker presentation does not change saved cursor")
			var restored := DialogueJournal.normalized(JSON.parse_string(JSON.stringify(narrative)))
			check(library.journal_error(restored.npcs[library.definition.id]).is_empty(),"old-style partial journal still validates")
			finish(restored,library)
			var history := DialogueJournal.view(restored,library,{})
			check(history.rows.any(func(row): return row.text==expected and row.speaker=="player"),"completed action history uses the same perspective")

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	for name: String in ["mother","suqinghe","yesongnian","xieyunshu","hantieshan","qianwanshun","luhuaizhen","tongwantang"]:
		check(NpcDialogueLibrary.new().load_file("res://data/dialogues/%s.json" % name).is_empty(),"changed NPC catalogue validates: "+name)
	for model: GDScript in [QuestStory,HerbQuest,RiverQuest,HomecomingQuest,QinglanDepartureQuest,MerchantRoadQuest,FishingNetQuest,OldBenchQuest,RiverBountyQuest,MountainSideQuests]:
		check(model.configuration_error().is_empty(),"changed quest configuration validates: "+model.resource_path)
	narration_history()
	npc_tone_checks()
	await task_tone_checks()
	print("FEMALE_PLAYER_TONE: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
