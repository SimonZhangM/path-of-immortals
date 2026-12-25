extends "res://tests/river_quest_tests.gd"

# These are saved, zero-based cursors. Missing alternatives must fail the check
# even if the ordinary line still renders and fits the panel.
const FEMALE_LINES := {
	"reunion": {13: "娘，你怎么又替人做这么多鱼干？歇会儿呀。", 20: "好啦，我不碰就是了。"},
	"guidance": {2: "娘，那以前怎么没听你提起过？"},
}

func run() -> void:
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.content_scale_size = Vector2i.ZERO
	directory = "user://homecoming-copy/"
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	for gender: String in ["male","female"]:
		path = directory+gender+".json"
		seed_quest_save(path, HomecomingQuest.data.home.map_id, 5, gender)
		await switch_to("baishacun",5)
		check(state.narrative.identity.gender == gender,"load saved character gender")
		for resolution: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
			root.size = resolution
			await settle()
			check(map.dialogue.size == Vector2(resolution),"dialogue viewport at "+str(resolution))
			for scene: String in ["reunion","guidance","preparation","preparation_ready","rejoice"]:
				var saved := HomecomingQuest.story(state)
				saved.active = scene
				if scene=="guidance": saved.motive = "travel"
				saved.location = HomecomingQuest.data.home.duplicate()
				var event := HomecomingQuest.event(scene,state)
				# Both dialogue openings and gender variants need checking. Use the
				# longest rendered line in each scene for wrapping at both resolutions.
				var longest := 0
				for line in event.lines.size():
					if event.lines[line].length() > event.lines[longest].length(): longest = line
				for index in event.lines.size():
					if index != 0 and index != longest and not FEMALE_LINES.get(scene,{}).has(index): continue
					saved.line = index
					map.homecoming_story_controller.present()
					var label: RichTextLabel = map.dialogue.text_label
					var wording: String = event.lines[index]
					if gender == "female":
						wording = FEMALE_LINES.get(scene,{}).get(index,wording)
					check(label.get_parsed_text() == DialogueJournal.render_text(wording,state.narrative), "%s %s line %d" % [gender,scene,index+1])
					check(label.get_content_height() <= label.size.y,"wrapped %s line %d at %s" % [scene,index+1,resolution])
		map.deactivate_location()
		map.free()
		map = null
		state = null
	print("HOMECOMING DIALOGUE PRESENTATION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
