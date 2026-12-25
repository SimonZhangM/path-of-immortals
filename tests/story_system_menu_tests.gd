extends "res://tests/save_actions_tests.gd"

const Factory = preload("res://scripts/entry/new_game_state.gd")
var map: Control

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await settle()

func run() -> void:
	create_timer(50).timeout.connect(func(): push_error("Story menu timed out"); quit(2))
	directory = "res://artifacts/story-system-menu-20261130/run-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "session.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	var settings := root.get_node("GameSettings")
	settings.apply_values({"background_pause": false, "background_mute": false, "dialogue_speed": "slow", "dialogue_auto": true, "auto_save": false, "quick_save": false})
	settings.set_application_focus(true)
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920, 1080)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "starter registry")
	var made := Factory.create({"full_name": "菜单验", "surname": "", "given_name": "", "gender": "female", "root_selection": {"elements": ["wood", "water"]}}, registry)
	check(made.error.is_empty(), "new character fixture")
	var start_path := Slots.working_path()
	check(MapLoadoutStore.save(made.state, start_path).is_empty(), "isolated starting save")
	map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = start_path
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	check(map.startup_error.is_empty(), "actual map startup")
	var deadline := Time.get_ticks_msec() + 8000
	while not map.is_story_dialogue_open() and Time.get_ticks_msec() < deadline: await process_frame
	check(map.is_story_dialogue_open() and QuestStory.story(map.loadout).active == "wake", "actual opening dialogue")
	if not map.is_story_dialogue_open(): quit(1); return
	await create_timer(0.2).timeout
	await key(KEY_ESCAPE)
	check(map.is_system_menu_open(), "Escape opens over a revealing story")
	if not map.is_system_menu_open(): quit(1); return
	var story_before: Dictionary = QuestStory.story(map.loadout).duplicate(true)
	var reveal_before: float = map.dialogue.playback.revealed
	var picture_alpha: float = map.dialogue.picture.modulate.a
	var position_before: Vector2 = map.travel.map_position
	var text_before: String = map.dialogue.text_label.text
	check(map.dialogue.process_mode == Node.PROCESS_MODE_DISABLED, "dialogue subtree suspended")
	await create_timer(0.7).timeout
	await key(KEY_SPACE)
	map._advance_dialogue()
	# The portrait lies outside the system menu's buttons, on its modal backdrop.
	await click(map.dialogue.portrait)
	check(QuestStory.story(map.loadout) == story_before and map.dialogue.text_label.text == text_before, "menu blocks keyboard, backdrop click and late advance callback")
	check(map.dialogue.playback.revealed == reveal_before and is_equal_approx(map.dialogue.picture.modulate.a, picture_alpha), "typewriter and picture fade freeze")
	check(map.travel.map_position == position_before, "map position stays fixed")
	await capture("story-menu-1920")
	var menu = map.system_menu_controller.menu
	await click(menu.buttons.settings)
	check(is_instance_valid(map.system_menu_controller.settings) and not menu.visible, "settings opens above story menu")
	await create_timer(0.2).timeout
	check(map.dialogue.playback.revealed == reveal_before, "settings retains dialogue pause")
	await key(KEY_ESCAPE)
	check(not is_instance_valid(map.system_menu_controller.settings) and menu.visible, "settings returns to menu")
	var light = map.dialogue._cloud_light
	var age: float = light.age
	check(light.is_visible_in_tree(), "opening line has a decorative cloud")
	for enabled in [false, true, false]:
		map.system_menu_controller._act("settings")
		var page = map.system_menu_controller.settings
		page.draft.ui_particles = enabled
		page.apply()
		await settle()
		check(menu.visible and settings.value("ui_particles")==enabled, "effect setting applied from story menu")
		check(light.is_visible_in_tree() == enabled and light.age == age, "toggle cloud without replaying the current line")
		check(map.dialogue.background.material == map.dialogue._body_mask, "keep the dialogue mask")
	var catalog := Catalog.new()
	catalog.legacy_path = start_path
	catalog.index_path = directory + "slots.json"
	catalog.manual_directory = directory
	var saves = load("res://scripts/map/map_save_browser_controller.gd").new()
	saves.map = map
	saves.catalog_override = catalog
	map.add_child(saves)
	map.save_browser_controller = saves
	await click(menu.buttons.saves)
	check(map.is_save_browser_open() and not menu.visible, "save browser opens during story")
	var manual_path := directory + "manual_save_03.json"
	saves.store(manual_path)
	var manual := Files.read(manual_path)
	var saved_state: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	var saved_error := saved_state.restore(manual)
	check(saved_error.is_empty() and QuestStory.story(saved_state) == story_before, "manual snapshot preserves exact active dialogue and cursor: " + saved_error)
	check(map.dialogue.playback.revealed == reveal_before, "save browser does not finish revealing text")
	await key(KEY_ESCAPE)
	check(not map.is_save_browser_open() and menu.visible, "save close returns to menu without resuming story")
	await click(menu.buttons.resume)
	check(not map.is_system_menu_open() and map.dialogue.can_process(), "resume restores dialogue processing")
	await create_timer(0.2).timeout
	check(map.dialogue.playback.revealed > reveal_before and QuestStory.story(map.loadout) == story_before, "same line continues revealing after resume")
	check(not light.visible and light.age == age, "disabled cloud stays stopped after resume")
	settings.apply_values({"ui_particles": true})
	check(light.visible, "same line can restore its decoration")
	# The gear must really receive GUI input through the full-screen story view.
	root.size = Vector2i(2560, 1440)
	await settle()
	settings.apply_values({"dialogue_speed": "instant", "dialogue_auto": true})
	map.dialogue.playback.finish_reveal()
	await click(map.status_header.settings_button)
	check(map.is_system_menu_open(), "gear click opens menu above story at 2K")
	var dwell_before: float = map.dialogue.playback.dwell
	await create_timer(2.3).timeout
	check(QuestStory.story(map.loadout) == story_before and map.dialogue.playback.dwell == dwell_before, "automatic dialogue does not advance behind menu")
	await capture("story-menu-2560")
	await key(KEY_ESCAPE)
	check(not map.is_system_menu_open() and QuestStory.story(map.loadout) == story_before, "Escape returns to the current line")
	deadline = Time.get_ticks_msec() + 2600
	while QuestStory.story(map.loadout) == story_before and Time.get_ticks_msec() < deadline: await process_frame
	check(QuestStory.story(map.loadout).line == story_before.line + 1, "automatic playback resumes normally")
	settings.apply_values({"dialogue_auto": false})
	await key(KEY_SPACE)
	check(not map.event_state.is_active(), "normal story completion still works")
	# Street choices reserve Escape for deferral. Open the overlay through the gear.
	var fixture: Dictionary = map.loadout.snapshot()
	for goal: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts": fixture.quests[QuestState.ID].counts})
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quests[RiverQuest.ID].done = ["traces", "injured", "entrance", "root", "mirror", "beasts_gone", "medicine", "return_jade", "invite_doctor", "pickup", "clinic_arrival", "gift_book", "closing"]
	fixture.quests[MerchantRoadQuest.ID] = {"accepted_at": 1, "updated_at": 1, "accepted_location": RiverQuest.TOWN, "stage": "completed", "active": "", "line": 0, "location": {}, "reward_pending": false, "town_talk_done": true}
	fixture.map_location = RiverBountyQuest.board().duplicate(true)
	var fixture_error: String = map.loadout.restore(fixture)
	check(fixture_error.is_empty(), "commission prerequisite fixture: " + fixture_error)
	if not fixture_error.is_empty(): quit(1); return
	map.travel.current_node_id = fixture.map_location.point_id
	map.travel.map_position = map.travel.node_positions[fixture.map_location.point_id]
	settings.apply_values({"quick_save":true})
	map.river_bounty_controller.begin("notice")
	for i in 30:
		if RiverBountyQuest.story(map.loadout).choice_pending: break
		map._advance_dialogue()
	check(RiverBountyQuest.story(map.loadout).choice_pending, "commission awaits player choice")
	if not RiverBountyQuest.story(map.loadout).choice_pending: quit(1); return
	await settle()
	var before_choice: Dictionary = RiverBountyQuest.story(map.loadout).duplicate(true)
	var offer: HBoxContainer = map.river_bounty_controller.choices
	check(offer.get_child(0).has_focus() and offer.get_child(0).text=="接下悬赏","first answer focused by default")
	await key(KEY_RIGHT)
	check(offer.get_child(1).has_focus() and RiverBountyQuest.story(map.loadout)==before_choice,"right selects later without committing")
	for index in [1,0]:
		if index == 0: await key(KEY_LEFT)
		var snapshot: Dictionary = map.loadout.snapshot()
		var work := FileAccess.get_sha256(start_path)
		var quick := FileAccess.get_sha256(Slots.quick_path())
		check(work != "" and quick != "" and map.inventory_save_path == start_path, "working and quick records exist")
		map.status_header.settings_button.pressed.emit()
		await settle()
		check(map.is_system_menu_open() and not offer.can_process(), "gear suspends the independent choice row")
		await key(KEY_SPACE)
		map.system_menu_controller.menu.buttons.settings.pressed.emit()
		await settle()
		check(is_instance_valid(map.system_menu_controller.settings), "settings above commission")
		await key(KEY_ENTER if index == 1 else KEY_SPACE)
		offer.get_child(index).pressed.emit()
		check(offer.visible and map.loadout.snapshot() == snapshot, "settings blocks native and delayed confirmations")
		check(FileAccess.get_sha256(start_path) == work and FileAccess.get_sha256(Slots.quick_path()) == quick, "no hidden working or quick save")
		await key(KEY_ESCAPE)
		check(map.is_system_menu_open() and not offer.can_process(), "leaving settings keeps the row suspended")
		await key(KEY_ESCAPE)
		check(offer.can_process() and offer.get_child(index).has_focus() and RiverBountyQuest.story(map.loadout)==before_choice, "restore the original focused choice")
	check(offer.get_child(0).has_focus(),"left selects accept")
	await key(KEY_RIGHT)
	await key(KEY_SPACE)
	check(RiverBountyQuest.story(map.loadout).active == "decline", "choice remains functional afterward")
	# Cold-map restore of the manual snapshot resumes the paused story line.
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	current_scene = null
	await settle()
	map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = manual_path
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	await settle()
	check(map.startup_error.is_empty() and map.is_story_dialogue_open(), "stored dialogue reloads into actual map")
	check(QuestStory.story(map.loadout) == story_before and map.dialogue.text_label.text == text_before, "cold reload resumes saved line and text")
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	current_scene = null
	await settle()
	print("STORY_SYSTEM_MENU: %d checks; %d failures; %s" % [checks, failures, directory])
	quit(1 if failures else 0)
