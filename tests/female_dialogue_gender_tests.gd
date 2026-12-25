extends SceneTree
## Gendered player addresses resolve before presentation without mutating journals.

const YE := "base.npc.yesongnian"
const YE_PREFIX := "base.dialogue.yesongnian."
const XIE := "base.npc.xieyunshu"
const JOINED := "base.dialogue.xieyunshu.greeting.joined"
const HERBALIST := "base.map_event.qingshizhen.herbalist"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: " + label)

func identity(gender: String) -> Dictionary:
	var narrative := DialogueJournal.initial()
	narrative.identity.surname = "林"
	narrative.identity.given_name = "清和"
	if not gender.is_empty(): narrative.identity.gender = gender
	return narrative

func finish(narrative: Dictionary, library: NpcDialogueLibrary) -> void:
	var remaining := 100
	while DialogueJournal.view(narrative, library, {}).can_continue and remaining > 0:
		DialogueJournal.advance(narrative, library, 0)
		remaining -= 1
	check(remaining > 0, "reading terminates")

func texts(view: Dictionary) -> String:
	var parts: PackedStringArray = []
	for row: Dictionary in view.rows: parts.append(row.text)
	return "\n".join(parts)

func opening(library: NpcDialogueLibrary, gender: String) -> Dictionary:
	var narrative := identity(gender)
	check(DialogueJournal.visit(narrative, library, 0).is_empty(), "start actual NPC welcome")
	finish(narrative, library)
	return narrative

func model_checks(ye: NpcDialogueLibrary, xie: NpcDialogueLibrary) -> void:
	for gender: String in ["male", "female", ""]:
		var female := gender == "female"
		var young := "这丫头" if female else "小子"
		var junior := "师妹" if female else "师弟"
		var narrative := opening(ye, gender)
		var original := narrative.duplicate(true)
		var welcome := texts(DialogueJournal.view(narrative, ye, {}))
		check(welcome.contains("你" + young + "今日来，是想跟我说说话吧？"), "actual welcome uses saved gender: " + gender)
		check(not welcome.contains("{player."), "current welcome has no unresolved player token")
		check(narrative == original, "rendering welcome preserves journal and identity")
		var restored := DialogueJournal.normalized(JSON.parse_string(JSON.stringify(narrative)))
		check(DialogueJournal.valid_record(restored) and ye.journal_error(restored.npcs[YE]).is_empty(), "roundtrip NPC journal remains valid")
		check(texts(DialogueJournal.view(restored, ye, {})) == welcome, "read welcome reconstructs correctly after save roundtrip")
		for stage in 3:
			check(DialogueJournal.select(narrative, ye, "shop", 0, {}).is_empty(), "read actual pharmacy topic")
			finish(narrative, ye)
		var shop_text := texts(DialogueJournal.view(narrative, ye, {}))
		check(shop_text.contains("你" + young + "可别为了几株药"), "ordinary topic renders player address")
		DialogueJournal.select(narrative, ye, "medicine", 0, {})
		DialogueJournal.select(narrative, ye, "shop", 0, {})
		original = narrative.duplicate(true)
		check(texts(DialogueJournal.view(narrative, ye, {})) == shop_text, "returning to topic preserves read wording")
		check(narrative == original, "history view never changes progress")
		var authored_hits := 0
		for segment: Dictionary in ye.segments.values():
			for line: Dictionary in segment.lines:
				if "{player.young_address}" not in line.text: continue
				authored_hits += 1
				var rendered := DialogueJournal.render_text(line.text, narrative)
				check(rendered.contains("你" + young) and not rendered.contains("{player."), "all authored Ye addresses resolve, including late revisits")
		check(authored_hits == 4, "four approved elder address sites covered")
		var unchanged := "他是沈师兄的弟弟，那小子是老钱的儿子。姑娘、师弟、兄弟都在说自己的故事。"
		check(DialogueJournal.render_text(unchanged, narrative) == unchanged, "NPC relationships and literal third-person wording are untouched")
		check(DialogueJournal.render_text("辰宇，你{player.young_address}！{player.surname}{player.junior_title}。", narrative) == "清和，你" + young + "！林" + junior + "。", "name and gender address resolve in one complete line")
		var greeting_narrative := opening(xie, gender)
		greeting_narrative.flags["base.story.qinglan.joined"] = true
		DialogueGreetings.arrive(greeting_narrative, xie, {})
		check(greeting_narrative.npcs[XIE].greeting.active == JOINED, "real joined greeting selected from story flags")
		finish(greeting_narrative, xie)
		var current := texts(DialogueJournal.view(greeting_narrative, xie, {}))
		check(current.contains("林" + junior + "，欢迎入宗！😄") and not current.contains("{player."), "current Xie greeting has resolved title")
		check(DialogueJournal.select(greeting_narrative, xie, "chat", 0, {}).is_empty(), "joined greeting opens archived chat")
		var history := texts(DialogueJournal.view(greeting_narrative, xie, {}))
		check(history.contains("林" + junior + "，欢迎入宗！😄") and not history.contains("{player."), "greeting history uses same saved-gender wording")
		original = greeting_narrative.duplicate(true)
		check(texts(DialogueJournal.view(greeting_narrative, xie, {})) == history and greeting_narrative == original, "greeting history is stable and read-only")
		check(DialogueJournal.valid_record(greeting_narrative) and xie.journal_error(greeting_narrative.npcs[XIE]).is_empty(), "greeting archive remains valid")
	# A pre-existing gameplay variant must survive the text renderer untouched.
	var narrative := opening(ye, "female")
	narrative.flags["base.story.qingshihewan.cultivator_rescued"] = true
	DialogueJournal.select(narrative, ye, "medicine", 0, {})
	finish(narrative, ye)
	DialogueJournal.select(narrative, ye, "medicine", 0, {})
	check(narrative.npcs[YE].variants[YE_PREFIX + "medicine.02"] == "after_rescue", "fixture chooses existing after-rescue variant")
	var before := narrative.duplicate(true)
	DialogueJournal.view(narrative, ye, {})
	check(narrative == before, "partial saved variant and cursors are not reset for female player")
	var reloaded := DialogueJournal.normalized(JSON.parse_string(JSON.stringify(narrative)))
	check(reloaded.npcs == narrative.npcs, "read counts, order, cursors and variant survive roundtrip")
	finish(reloaded, ye)
	check(reloaded.npcs[YE].variants[YE_PREFIX + "medicine.02"] == "after_rescue", "resumed female dialogue retains its gameplay branch")

func scene_checks(ye: NpcDialogueLibrary) -> void:
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "dialogue_speed": "instant", "dialogue_auto": false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0, true)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	for frame in 5: await process_frame
	check(map.startup_error.is_empty(), "actual town scene starts: " + map.startup_error)
	if not map.startup_error.is_empty():
		map.queue_free()
		return
	map.quest_story_controller.set_process(false)
	map._ensure_event_views()
	for gender: String in ["female", "male", ""]:
		map.loadout.narrative = opening(ye, gender)
		var before: Dictionary = map.loadout.narrative.duplicate(true)
		var event: Dictionary = map.event_registry.events[HERBALIST]
		map.shop_dialog.present(event, map.shops[HERBALIST], map.loadout, map.player_status)
		var shown := texts(map.shop_dialog.conversation_view._view)
		check(shown.contains("你这丫头" if gender == "female" else "你小子") and not shown.contains("{player."), "actual pharmacy popup shows resolved full line: " + gender)
		check(map.loadout.narrative == before, "presenting pharmacy never rewrites saved dialogue")
		map.shop_dialog.hide()
		var story: Dictionary = QuestStory.story(map.loadout)
		story.active = "morning"
		story.line = 0
		story.location = QuestStory.data.shop.duplicate(true)
		story.reward_pending = false
		map.quest_story_controller.present()
		check(map.dialogue.text_label.get_parsed_text() == QuestStory.event("morning").lines[0], "main-one independent story still renders intact: " + gender)
		map.dialogue.hide()
	map.deactivate_location()
	map.queue_free()
	for frame in 5: await process_frame

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	var ye := NpcDialogueLibrary.new()
	var xie := NpcDialogueLibrary.new()
	check(ye.load_file("res://data/dialogues/yesongnian.json").is_empty(), "actual Ye library valid")
	check(xie.load_file("res://data/dialogues/xieyunshu.json").is_empty(), "actual Xie library valid")
	if not ye.segments.is_empty() and not xie.segments.is_empty():
		model_checks(ye, xie)
		await scene_checks(ye)
	print("FEMALE_DIALOGUE_GENDER: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
