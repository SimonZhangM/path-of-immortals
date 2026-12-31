extends "res://tests/save_actions_tests.gd"

var map: Control
var state: MapLoadoutState
var save_path := ""

func shot(label: String) -> void:
	if DisplayServer.get_name()!="headless": await capture(label)

func arrive(point_id: String) -> void:
	map.travel.current_node_id = point_id
	map.travel.map_position = map.travel.node_positions[point_id]
	map.travel.stop_at_current_node()
	map.player.position = map.travel.map_position
	map._on_node_arrived(point_id)

func finish_scene(expected: String) -> void:
	check(QuestStory.story(state).active==expected,"active story "+expected)
	var guard := 0
	while QuestStory.story(state).active==expected and not QuestStory.story(state).reward_pending and guard<30:
		map._advance_dialogue()
		guard += 1
	check(guard<30,"story terminates "+expected)

func switch_map(scene: String, point: String) -> void:
	Meta.stop()
	map.deactivate_location()
	map.free()
	map = load(scene).instantiate()
	map.inventory_save_path = save_path
	map.arrival_point_id = point
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	state = map.loadout
	await settle()
	check(map.startup_error.is_empty(),"map starts "+scene+": "+map.startup_error)

func check_reviewed_layout() -> void:
	var overflow: Array[String] = []
	var identity := state.narrative.duplicate(true)
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await settle()
		for gender in ["female","male"]:
			identity.identity.gender = gender
			for model in [QuestStory,RiverQuest]:
				for id: String in model.data.scenes:
					var event: Dictionary = model.event(id)
					map.dialogue.present(event,"",event.line_speakers[0],"dialogue")
					var label: RichTextLabel = map.dialogue.text_label
					for i in event.lines.size():
						var line := DialogueJournal.render_event_line(event,i,identity)
						map.dialogue.set_line_text(line,false)
						if label.get_content_height()>label.size.y+1: overflow.append("%s/%s/%s/%d"%[resolution,gender,id,i+1])
	check(overflow.is_empty(),"authored map dialogue fits at both resolutions for both identities: "+str(overflow))
	map.dialogue.dismiss()

func collect(event: Dictionary) -> void:
	check(map.event_state.try_start(event.point_id,event.point_id,true,"click"),"open actual gathering point")
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	check(MapGatheringRewards.prepare(state,event,"base.gathering.deep",save_path,rng).is_empty(),"commit gathering offer")
	map._ensure_event_views()
	map._show_gathering_result()
	check(map.gathering_result.backing.texture.atlas.resource_path.ends_with("UI-jiaohu-size-s.webp"),"gathering reward uses common received-item frame")
	map._accept_gathering()

func run() -> void:
	create_timer(100).timeout.connect(func(): quit(2))
	directory = "res://artifacts/quest-story/run-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"last.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	seed_quest_save(Slots.working_path(),QuestStory.data.home.map_id,3)
	map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = Slots.working_path()
	map.defer_location_save = true
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	check(map.startup_error.is_empty(),"isolated initial map starts: "+map.startup_error)
	state = map.loadout
	save_path = map.inventory_save_path
	var original := state.snapshot()
	check(QuestStory.prepare_start(state).is_empty(),"opening initializer")
	for key in ["owned_units","placements","growth","learning","spirit_stones"]:
		check(state.snapshot()[key]==original[key],"opening preserves "+key)
	check(state.calendar==WorldCalendar.normalized(original.calendar),"opening preserves date and birthday through normalization")
	check(state.narrative.identity==original.narrative.identity,"opening preserves identity")
	check(MapLoadoutStore.save(state,save_path).is_empty(),"save prepared opening")
	map._restore_saved_location()
	map.activate_location()
	await process_frame
	await process_frame
	check(map.quest_story_controller.waiting_idle and map.event_state.phase=="quest_idle" and not map.dialogue.visible,"opening has a short visible idle beat before showing text")
	check(map.travel.current_node_id==QuestStory.data.home.point_id,"opening at home n03")
	map.set_task_open(true)
	check(not map.is_task_open(),"idle opening prevents page shortcuts")
	map._advance_dialogue()
	check(map.quest_story_controller.waiting_idle and not map.dialogue.visible,"input cannot skip opening idle")
	var opening_deadline := Time.get_ticks_msec()+3000
	while not map.dialogue.visible and Time.get_ticks_msec()<opening_deadline: await process_frame
	await settle()
	check(map.dialogue.portrait.texture is AtlasTexture and map.dialogue.portrait.texture.atlas.resource_path.ends_with("UI-player-female1-1.webp"),"opening uses female mortal portrait")
	check(not map.quest_story_controller.waiting_idle and map.dialogue.visible,"short opening beat starts dialogue independently of the idle loop")
	check(map.dialogue.text_label.get_parsed_text()==QuestStory.data.scenes.wake.lines[0],"exact authored parenthetical opening")
	check(map.dialogue.portrait_rim.visible and map.dialogue.portrait_rim.texture.resource_path=="res://assets/UI-portrait-putongren.webp" and map.dialogue.speaker_name.text==DialogueJournal.full_name(state.narrative),"player identity and ordinary story frame used")
	await shot("wake-1920x1080")
	map._advance_dialogue()
	check(QuestStory.story(state).line==1 and map.dialogue.text_label.get_parsed_text()=="这会儿，叶伯该开铺了。","wake has exact second line without quotation marks")
	var midline := state.snapshot()
	await switch_map("res://scenes/maps/qingshizhen.tscn",QuestStory.data.home.point_id)
	check(QuestStory.story(state).line==1 and not map.quest_story_controller.waiting_idle,"reload resumes opening line without repeating idle")
	finish_scene("wake")
	check(not map.event_state.is_active() and state.quests[QuestState.ID].counts.talk==0,"opening releases control with first objective active")
	check(map._try_start_event(QuestStory.data.home.point_id,"click",true) and map.event_state.phase=="rest","home rest and warehouse interaction preserved")
	map._close_rest()
	var sign = map.content.get_node("Points/N14")
	check(sign.get_node("QuestSign").visible and not sign.get_node("Sign").visible,"morning shop shows exclamation sign")
	arrive(QuestStory.data.shop.point_id)
	check(QuestStory.story(state).active=="morning" and map.event_state.phase=="dialogue","arrival opens morning without shop-topic UI")
	check(map.dialogue.speaker_name.text==DialogueJournal.full_name(state.narrative),"opening observation belongs to protagonist")
	root.size = Vector2i(2560,1440)
	await shot("morning-2560x1440")
	map._advance_dialogue()
	check(map.dialogue.speaker_name.text==DialogueJournal.full_name(state.narrative),"player greets elder")
	map._advance_dialogue()
	check(map.dialogue.speaker_name.text=="叶松年" and map.dialogue.portrait.texture.atlas.resource_path.ends_with("ui-portrait-npc-yesongnian.webp"),"elder uses own portrait and name")
	var before := state.snapshot()
	check(not QuestStory.command(state,directory+"missing/save.json","advance").is_empty() and state.snapshot()==before,"failed dialogue save leaves cursor and facts unchanged")
	for step in 6: map._advance_dialogue()
	var box: MapDialogue = map.dialogue
	var plate := box.speaker_name
	var original_name := plate.text
	var width := plate.size.x
	var sizes := {}
	for letters in [24,8,3,8,24]:
		plate.text = "云".repeat(letters)
		box._layout()
		var font_size := plate.get_theme_font_size("font_size")
		check(is_equal_approx(plate.size.x,width) and plate.clip_text and sizes.get(letters,font_size)==font_size,"legacy name stays in its plate independent of previous speaker")
		sizes[letters] = font_size
	plate.text = original_name
	box._layout()
	var speech := box.text_label.get_parsed_text()
	var hash_before := FileAccess.get_sha256(save_path)
	before = state.snapshot()
	map.inventory_save_path = directory+"missing/save.json"
	var service := root.get_node("GameSettings")
	service.apply_values({"dialogue_auto":true})
	box._process(2.1)
	await settle()
	check(QuestStory.story(state).line==8 and box.text_label.get_parsed_text()==speech and box.error_label.visible and box.error_label.text.contains("保存"),"three-line morning speech retained alongside failure")
	check(box.error_label.position.y>=box.text_label.get_rect().end.y and box.error_label.get_rect().end.y<=box.size.y,"failure fits below speech")
	map.inventory_save_path = save_path
	box._process(4.2)
	check(box.error_label.visible and state.snapshot()==before and FileAccess.get_sha256(save_path)==hash_before,"failed automatic advance stays paused after path recovery")
	box.request_advance()
	check(QuestStory.story(state).line==9 and not box.error_label.visible,"manual retry advances once and clears notice")
	box._process(2.1)
	check(QuestStory.story(state).active.is_empty() and not box.error_label.visible,"automatic advance finishes morning only after retry")
	service.apply_values({"dialogue_auto":false})
	check(state.quests[QuestState.ID].counts.talk==1 and sign.get_node("Sign").visible and not sign.get_node("QuestSign").visible,"morning completion restores shop road sign")
	check(map._try_start_event(QuestStory.data.shop.point_id,"click",true) and map.event_state.phase=="shop","ordinary shop remains available")
	var library := NpcDialogueLibrary.new()
	check(library.load_file("res://data/dialogues/yesongnian.json").is_empty(),"NPC library remains valid")
	check(DialogueJournal.retired(state.narrative,library.segments[QuestState.definition.accept_segment]),"old quest topic retired without removing its ID")
	map._close_shop()
	await settle()
	await switch_map("res://scenes/maps/xiyuanyaopo.tscn","base.map.quyu.xiyuanyaopo.point.n01")
	check(state.quests[QuestState.ID].counts.visit==1,"slope arrival recorded")
	finish_scene("slope")
	arrive("base.map.quyu.xiyuanyaopo.point.n19")
	finish_scene("waterfall")
	arrive("base.map.quyu.xiyuanyaopo.point.n19")
	check(not map.event_state.is_active(),"waterfall observation occurs only once and opens no cave")
	arrive("base.map.quyu.xiyuanyaopo.point.n13")
	finish_scene("see_xilutai")
	var moss: Dictionary = map.event_registry.events[map.event_registry.by_point[map.travel.current_node_id]]
	collect(moss)
	check(state.quests[QuestState.ID].counts.xilutai==3 and state.quests[QuestState.ID].counts.kuaiye==0,"moss first is independent of other herb")
	check(Files.read(Slots.quick_path()).quests[QuestState.ID].story.active=="xilutai_only","post-gather story cursor survives the latest quick checkpoint")
	finish_scene("xilutai_only")
	arrive("base.map.quyu.xiyuanyaopo.point.n07")
	finish_scene("see_kuaiye")
	var herb: Dictionary = map.event_registry.events[map.event_registry.by_point[map.travel.current_node_id]]
	collect(herb)
	finish_scene("both")
	before = state.snapshot()
	check(MapGatheringRewards.claim(state,herb,save_path).is_empty() and state.snapshot()==before,"repeat collection receipt does not queue/pay twice")
	check(QuestState.stage(state.quests)=="returning","both herbs update stage and introduction")
	await switch_map("res://scenes/maps/qingshizhen.tscn","base.map.quyu.qingshizhen.point.n11")
	sign = map.content.get_node("Points/N14")
	check(sign.get_node("QuestSign").visible and not sign.get_node("Sign").visible,"ready return restores exclamation sign")
	check(QuestTracking.commit(state,{"ids":[QuestState.ID],"shown":true},save_path).is_empty(),"track active quest")
	arrive(QuestStory.data.shop.point_id)
	var money := state.spirit_stones
	var count: int = state.snapshot().owned_units.size()
	finish_scene("returning")
	check(state.spirit_stones==money and state.snapshot().owned_units.size()==count and state.quests[QuestState.ID].counts.deliver==0,"all return lines finish before reward/consumption")
	var payment := int(QuestState.definition.rewards[0].quantity)
	check(map.reward_dialog.visible and map.reward_dialog.card.entry.quantity==payment,"receipt shows authored payment")
	await shot("reward-2560x1440")
	await switch_map("res://scenes/maps/qingshizhen.tscn",QuestStory.data.shop.point_id)
	check(QuestStory.story(state).reward_pending and map.reward_dialog.visible,"reload resumes pending reward without replay or payment")
	var ready := state.snapshot()
	var missing := ready.duplicate(true)
	for entry: Dictionary in state.storage.entries():
		if entry.item_id=="base.material.kuaiye":
			for unit: Dictionary in entry.units: missing.owned_units.erase(unit.id)
	check(state.restore(missing).is_empty(),"missing-herb fixture")
	before = state.snapshot()
	check(not QuestStory.command(state,save_path,"accept").is_empty() and state.snapshot()==before,"receipt rechecks actual inventory atomically")
	map.quest_story_controller.present()
	check(map.reward_dialog.accept_button.get_node("AcceptCaption").text=="返回补药","short-stock receipt offers a usable return")
	map._accept_reward()
	check(not map.event_state.is_active() and not map.reward_dialog.visible and state.spirit_stones==money and state.snapshot().owned_units==before.owned_units,"return from a short-stock receipt frees the map without payment")
	check(state.restore(ready).is_empty(),"restore ready receipt")
	map.quest_story_controller.present()
	before = state.snapshot()
	var xp_before := int(state.growth.experience)
	check(map.reward_dialog.change_cards.size()==1 and map.reward_dialog.change_cards[0].entry.quantity==20,"experience shares the completion receipt")
	check(not QuestStory.command(state,directory+"missing/save.json","accept").is_empty() and state.snapshot()==before,"failed receipt save grants/consumes nothing")
	if DisplayServer.get_name()=="headless": await click(map.reward_dialog.accept_button)
	else: map.reward_dialog.accept_button.pressed.emit()
	check(state.growth.experience==xp_before+20,"experience commits with the original reward")
	check(state.spirit_stones==money+payment and state.snapshot().owned_units.size()==count-6 and state.quests[QuestState.ID].counts.deliver==1,"receive exact payment and consume three of each herb")
	check(state.quest_tracking.ids.is_empty() and not map.reward_dialog.visible,"completion removes tracking and closes modal")
	sign = map.content.get_node("Points/N14")
	check(sign.get_node("Sign").visible and not sign.get_node("QuestSign").visible,"completed quest leaves normal shop sign")
	before = state.snapshot()
	check(QuestStory.command(state,save_path,"accept").is_empty() and state.snapshot()==before,"repeated receipt cannot pay twice")
	check(Files.read(Slots.quick_path()).quests[QuestState.ID].counts.deliver==1,"completion quick-save includes reward and quest together")
	# Opposite collection order, legacy save migration and malformed cursor.
	var sample: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(QuestStory.prepare_start(sample).is_empty(),"independent alternate-order fixture")
	sample.quests[QuestState.ID].story.wake_pending = false
	QuestState.record(sample,"talk")
	QuestState.record(sample,"visit")
	sample.set_map_location(QuestStory.data.slope_map,QuestStory.data.slope_map+".point.n01")
	QuestState.gathered(sample,{"quest_id":QuestState.ID,"item_id":"base.material.kuaiye","quantity":3})
	check(QuestStory.story(sample).pending==["kuaiye_only"],"bitter herb first chooses correct conditional line")
	var legacy := midline.duplicate(true)
	legacy.quests[QuestState.ID].erase("story")
	check(sample.restore(legacy).is_empty() and not QuestStory.story(sample).wake_pending,"old saves do not unexpectedly replay wake")
	var invalid := ready.duplicate(true)
	invalid.quests[QuestState.ID].story.line = 999
	before = sample.snapshot()
	check(not sample.restore(invalid).is_empty() and sample.snapshot()==before,"invalid persisted dialogue cursor rejected")
	if DisplayServer.get_name()!="headless": await check_reviewed_layout()
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("QUEST_STORY: %d checks; %d failures" % [checks,failures])
	print("OUTPUT: "+directory)
	quit(1 if failures else 0)
