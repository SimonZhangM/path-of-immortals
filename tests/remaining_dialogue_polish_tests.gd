extends "res://tests/female_player_tone_tests.gd"
## Read old journal positions and actual scene controllers after copy-only changes.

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
	# female_player_tone_tests owns the NPC and task controller checks.
	narration_history()
	print("REMAINING DIALOGUE POLISH: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
