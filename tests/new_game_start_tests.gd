extends SceneTree
## Focused formal-creation smoke test. Run only with an isolated APPDATA and
## LOCALAPPDATA, plus -- --new-game-test-isolated. Never reads a real user save.
const Factory = preload("res://scripts/entry/new_game_state.gd")
const Files = preload("res://scripts/entry/save_file.gd")
const Catalog = preload("res://scripts/entry/save_catalog.gd")
const Ops = preload("res://scripts/entry/save_operations.gd")
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const Meta = preload("res://scripts/entry/save_metadata.gd")
const Portraits = preload("res://scripts/presentation/player_portrait_frames.gd")
const PORTRAIT_OUTPUT := "res://artifacts/player-gender-portraits-20261130/"
const OUTPUT := "res://artifacts/new-game-start-20261127/"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func settle() -> void:
	for frame in 3: await process_frame

func capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OUTPUT + filename + ".png") == OK, "capture " + filename)

func finish() -> void:
	print("NEW_GAME_START: %d checks; %d failures; %s" % [checks, failures, OUTPUT])
	quit(1 if failures else 0)

func clean_inventory(raw: Dictionary) -> bool:
	var expected := ["base.map_item.bag_board", "base.map_item.qingshi_short_sword", "base.map_item.coarse_cloth_armor"]
	var values: Array = raw.get("owned_units", {}).values()
	if values.size() != expected.size(): return false
	for id: String in expected:
		if values.count(id) != 1: return false
	return true

func live_map() -> Node:
	for child in root.get_children():
		if child.has_method("initialize_staged"): return child
	return null

func run() -> void:
	if "--new-game-test-isolated" not in OS.get_cmdline_user_args():
		push_error("Set isolated APPDATA/LOCALAPPDATA and pass --new-game-test-isolated before running this test.")
		quit(2)
		return
	create_timer(60).timeout.connect(func(): push_error("New-game startup test timed out."); quit(2))
	# The real fourth-page command uses the default user:// catalog. Refuse to
	# replace any existing files even when the isolation flag was supplied.
	var protected_paths := [Slots.auto_path, Slots.quick_path(), Slots.working_path(), "user://manual_save_03.json", "user://manual_save_04.json.bak", "user://save_slots.json", Session.index_path]
	for path: String in protected_paths:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			push_error("Test requires a fresh isolated user directory; existing file: " + path)
			quit(2)
			return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false,
		"dialogue_speed": "instant", "dialogue_auto": false, "auto_save": false, "quick_save": false})
	root.get_node("GameSettings").set_application_focus(true)
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0, true)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	Session.clear_selection()
	var registry := ContentRegistry.new()
	var content_ok := registry.load_base_content()
	check(content_ok, "load formal starter content: " + "; ".join(registry.errors))
	if not content_ok: finish(); return
	var details := {"full_name": "欧阳清", "surname": "", "given_name": "", "gender": "female",
		"root_selection": {"elements": ["wood", "water"]}}
	var made := Factory.create(details, registry)
	check(made.error.is_empty() and made.state != null, "create formal character: " + made.error)
	if made.state == null: finish(); return
	var state: MapLoadoutState = made.state
	var snapshot := state.snapshot()
	check(clean_inventory(snapshot), "only one bag, one short sword and one cloth armor")
	check(snapshot.board_id == "base.board.bag" and snapshot.placements.size() == 2, "ordinary bag has two pre-equipped items")
	var equipment: Array = []
	for placement: Dictionary in snapshot.placements: equipment.append(placement.item_id)
	check("base.map_item.qingshi_short_sword" in equipment and "base.map_item.coarse_cloth_armor" in equipment, "sword and armor are both equipped")
	check(state.cultivation_rank_id == "base.cultivation.mortal" and int(snapshot.growth.realm) == 0, "starts as mortal")
	check(snapshot.growth.resources == {"hp": 5500, "stamina": 5500, "spirit": 0}, "starter resources are full 55/55/0")
	check(state.storage_capacity_limit() == 40 and state.bag_capacity == 40, "formal bag starts at capacity 40")
	check(snapshot.growth.roots == ["wood", "water"] and snapshot.growth.progress == 0 and snapshot.growth.experience == 0 and snapshot.spirit_stones == 0, "only selected roots; cultivation, experience and stones start at zero")
	check(state.knowledge.learned.is_empty() and state.knowledge.practice.is_empty() and not state.is_test_save, "no learned skills or test-save flag")
	check(snapshot.narrative.identity == {"full_name": "欧阳清", "surname": "欧", "given_name": "阳清", "gender": "female"}, "manual name defaults to first character as surname")
	check(snapshot.map_location == QuestStory.data.home and QuestStory.story(state).wake_pending, "formal character is prepared at home before morning monologue")
	var candidate := MapLoadoutStore.candidate(state)
	check(candidate.error.is_empty() and clean_inventory(candidate.state.snapshot()) and candidate.state.storage_capacity_limit() == 40, "snapshot restore never regrants test inventory or capacity")
	check(candidate.state.narrative.identity == snapshot.narrative.identity, "identity survives candidate restore")
	var invalid := details.duplicate(true)
	invalid.full_name = "　 "
	var rejected := Factory.create(invalid, registry)
	check(not rejected.error.is_empty() and rejected.state == null, "bad name is rejected")
	check(not FileAccess.file_exists("user://save_slots.json") and not FileAccess.file_exists("user://manual_save_03.json"), "factory validation writes no save or catalog")
	# Existing characters are intentionally different and older. Their shared
	# checkpoints and manual slot must survive creating and entering this one.
	var old := snapshot.duplicate(true)
	old.narrative.identity = {"surname": "陈", "given_name": "旧"}
	old.spirit_stones = 1234
	old.save_info = {"save_kind": "auto", "saved_at_unix_ms": 1000, "playtime_ms": 0, "playtime_complete": true}
	var old_paths: Array[String] = [Slots.auto_path, Slots.quick_path(), "user://manual_save_03.json"]
	for path: String in old_paths:
		old.save_info.save_kind = "quick" if path == Slots.quick_path() else ("auto" if path == Slots.auto_path else "manual")
		check(Files.write(path, old) == OK, "write isolated old snapshot " + path)
	var catalog := Catalog.new()
	check(catalog.register(old_paths[2]) == OK, "register isolated old manual slot")
	var backup_slot := "user://manual_save_04.json"
	check(Files.write(backup_slot + ".bak", old) == OK and catalog.register(backup_slot) == OK, "register a manual slot with only its backup")
	old_paths.append(backup_slot + ".bak")
	check(catalog.next_manual_slot().path == "user://manual_save_05.json" and not Ops.store_manual(catalog, state, "", backup_slot, true).is_empty(), "initial save skips and refuses a backup-only manual slot")
	var hashes := {}
	for path: String in old_paths: hashes[path] = FileAccess.get_sha256(path)
	var page = load("res://scenes/entry/character_preparation.tscn").instantiate()
	root.add_child(page)
	current_scene = page
	await settle()
	page.creation_draft.set_manual_name("欧阳清")
	page.creation_draft.gender = "female"
	page.show_page(4)
	var roots: Array[String] = ["wood", "water"]
	page._finish_root_selection(roots)
	check(not page.root_panel.enter_button.disabled and not page.loading_preview_only, "fourth-page enter command is ready for formal creation")
	var blocked_index := Session.index_path + ".tmp"
	check(DirAccess.make_dir_absolute(blocked_index) == OK, "block only the resume bookmark write")
	page.root_panel.enter_button.pressed.emit()
	while page.creation_busy: await process_frame
	check(page.creation_error_dialog.visible and page.created_save_path == "user://manual_save_05.json" and not Session.resume_requested, "page four keeps the saved character and displays the bookmark failure")
	var initial_attempt_hash := FileAccess.get_sha256(page.created_save_path)
	var slots_after_failure := FileAccess.get_sha256(catalog.index_path)
	check(Session.resume_path(Slots.auto_path) != page.created_save_path and not FileAccess.file_exists(Slots.working_path()), "failed bookmark does not enter the new session")
	check(DirAccess.remove_absolute(blocked_index) == OK, "unblock the same bookmark")
	page.creation_error_dialog.confirm_button.pressed.emit()
	await settle()
	# Do not await: observe the live loader while the actual button command runs.
	page.root_panel.enter_button.pressed.emit()
	var saw_loading := false
	var captured_loading := false
	var loading_safe := true
	var completion_safe := true
	var saw_completion := false
	var monotonic_progress := true
	var last_progress := 0.0
	var deadline := Time.get_ticks_msec() + 45000
	while Time.get_ticks_msec() < deadline:
		var overlay = root.get_node_or_null("GameLoadingOverlay")
		var loading_map = live_map()
		if overlay != null:
			saw_loading = saw_loading or overlay.illustrated and overlay.loading_view != null
			monotonic_progress = monotonic_progress and float(overlay.progress) >= last_progress
			last_progress = float(overlay.progress)
			if loading_map != null and loading_map.loadout != null:
				loading_safe = loading_safe and QuestStory.story(loading_map.loadout).active.is_empty() and QuestStory.story(loading_map.loadout).wake_pending
				if loading_map.dialogue != null: loading_safe = loading_safe and not loading_map.dialogue.visible
			if float(overlay.progress) >= 1.0:
				saw_completion = true
				completion_safe = completion_safe and loading_map != null
				if loading_map != null:
					completion_safe = completion_safe and loading_map._location_active and loading_map.startup_error.is_empty() and loading_map.location_save_error.is_empty() and Slots.is_working(loading_map.inventory_save_path)
			if not captured_loading and overlay.loading_view != null:
				captured_loading = true
				await capture("loading-1920x1080")
		if loading_map != null and current_scene == loading_map and overlay == null: break
		await process_frame
	var revealed_at := Time.get_ticks_msec()
	var map = live_map()
	check(map != null and current_scene == map and not root.has_node("GameLoadingOverlay"), "loading automatically reveals the actual game map")
	check(saw_loading and captured_loading, "formal creation uses illustrated loading screen")
	check(loading_safe, "no morning dialogue is consumed under the loading cover")
	check(monotonic_progress and saw_completion and completion_safe, "progress is monotonic and reaches 100% only after map readiness and save adoption")
	if map == null or current_scene != map: finish(); return
	check(map.startup_error.is_empty() and map.travel.current_node_id == QuestStory.data.home.point_id, "new character enters Qing Shi town home N03")
	check(clean_inventory(map.loadout.snapshot()) and map.player_status.age == 15 and map.player_status.display_name == "欧阳清", "live map retains clean inventory, age 15 and handwritten identity")
	check(map.player_status.gender == "female" and map.status_header.portrait.texture.atlas.resource_path == "res://assets/UI-player-female1-1.webp", "female creation shows the female mortal portrait on the actual first map")
	var initial_path := Session.resume_path(Slots.auto_path)
	check(initial_path == "user://manual_save_05.json" and FileAccess.get_sha256(initial_path) == initial_attempt_hash and FileAccess.get_sha256(catalog.index_path) == slots_after_failure and not FileAccess.file_exists("user://manual_save_06.json"), "same-page retry uses the original registered slot and exact bytes")
	var initial := Files.read(initial_path)
	check(map.calendar_readout.caption.text.ends_with("正月初一") and map.loadout.calendar.elapsed_days == 0 and WorldCalendar.normalized(initial.calendar) == map.loadout.calendar, "formal first map and initial save start on day one")
	check(initial_path not in old_paths and initial.get("save_info", {}).get("new_character_start", false) and initial.get("narrative", {}).get("identity", {}).get("gender") == "female", "continue selects the new initial manual snapshot instead of older checkpoints")
	check(initial.get("new_game_version") == 1 and clean_inventory(initial), "initial manual snapshot persists formal creation marker and clean inventory")
	var initial_hash := FileAccess.get_sha256(initial_path)
	await settle()
	check(map.quest_story_controller.waiting_idle and not map.dialogue.visible, "short visible idle beat precedes the morning dialogue")
	check(map.player.sprite_frames.get_frame_count("idle") == 105 and is_equal_approx(map.player.sprite_frames.get_animation_speed("idle"), 30.0), "female level1 video idle uses 105 frames / 30 FPS")
	deadline = Time.get_ticks_msec() + 3000
	while not map.dialogue.visible and Time.get_ticks_msec() < deadline: await process_frame
	var opening_delay_ms := Time.get_ticks_msec() - revealed_at
	print("OPENING_DELAY_MS: %d" % opening_delay_ms)
	check(map.dialogue.visible and QuestStory.story(map.loadout).active == "wake", "opening beat triggers the two-line wake scene without waiting for the avatar loop")
	check(opening_delay_ms >= 1100 and opening_delay_ms < 2300, "morning dialogue opens near 1.3 seconds after reveal: %d ms" % opening_delay_ms)
	check(map.dialogue.portrait.texture == Portraits.portrait_for("base.cultivation.mortal", "female"), "actual morning dialogue uses the female portrait")
	await create_timer(0.6).timeout
	check(map.dialogue.picture.visible and map.dialogue.picture.illustration.texture != null, "morning scene illustration is visible with the dialogue")
	await capture("morning-1920x1080")
	map._advance_dialogue()
	check(not map.loadout.quest_tracking.shown, "first wake line does not open tracker")
	map._advance_dialogue()
	check("wake" in QuestStory.story(map.loadout).done and QuestStory.story(map.loadout).active.is_empty(), "two lines finish the morning scene")
	check(map.loadout.quest_tracking.ids == [QuestStory.ID] and map.loadout.quest_tracking.shown and map.quest_tracker_controller.tracker.visible, "morning completion opens main quest tracking")
	var tracked := QuestTracking.ordered(map.loadout.quest_tracking, QuestTracking.entries(map.loadout))
	var pharmacy_target := false
	if not tracked.is_empty():
		for target: Dictionary in QuestTracking.targets(tracked[0]):
			pharmacy_target = pharmacy_target or (target.get("map_id") == QuestStory.data.shop.map_id and target.get("point_id") == QuestStory.data.shop.point_id)
	check(pharmacy_target, "tracked next destination is the pharmacy: " + str(tracked))
	check("wake" in Files.read(Slots.working_path()).quests[QuestStory.ID].story.done, "morning completion persists in the working session")
	for path: String in old_paths:
		check(FileAccess.get_sha256(path) == hashes[path], "existing checkpoint/manual remains unchanged: " + path)
	check(FileAccess.get_sha256(initial_path) == initial_hash, "gameplay does not rewrite the new initial manual snapshot")
	await verify_gender_portraits(map, initial)
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	current_scene = null
	await settle()
	# Another creation reserves another empty slot without another rendering run.
	# Match the real page: each character gets a fresh registry. create_state()
	# adds map inventory definitions; reusing the first registry registers them twice.
	var second_details := details.duplicate(true)
	second_details.full_name = "欧阳新"
	var second_registry := ContentRegistry.new()
	check(second_registry.load_base_content(), "load fresh registry for a second character")
	var second := Factory.create(second_details, second_registry)
	var second_path: String = catalog.next_manual_slot().path
	var second_error: String = second.error
	if second_error.is_empty(): second_error = Ops.store_manual(catalog, second.state, "", second_path, true)
	var second_saved := Files.read(second_path)
	check(second_error.is_empty() and second_path != initial_path and clean_inventory(second_saved) and second_saved.get("narrative", {}).get("identity", {}).get("full_name") == "欧阳新", "repeat creation persists the second character in a different empty manual slot: " + second_error + " " + second_path)
	check(FileAccess.get_sha256(initial_path) == initial_hash and not Ops.store_manual(catalog, state, "", initial_path, true).is_empty(), "new-character command refuses to overwrite an occupied slot")
	# A missing catalog parent provides a deterministic failure without ACL edits.
	var failure_directory := OUTPUT + "failed-store-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(failure_directory)
	var bad_catalog := Catalog.new()
	bad_catalog.legacy_path = failure_directory + "auto.json"
	bad_catalog.manual_directory = failure_directory
	bad_catalog.index_path = failure_directory + "missing-parent/slots.json"
	var failed_path: String = bad_catalog.next_manual_slot().path
	var before_failure := state.snapshot()
	check(not Ops.store_manual(bad_catalog, state, "", failed_path, true).is_empty(), "catalog registration failure reports an error")
	check(not FileAccess.file_exists(failed_path) and state.snapshot() == before_failure, "failed registration removes new file and preserves the candidate")
	for path: String in old_paths:
		check(FileAccess.get_sha256(path) == hashes[path], "failure handling preserves old save: " + path)
	finish()

func verify_gender_portraits(map: Node, saved: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(PORTRAIT_OUTPUT)
	var status: MapPlayerStatus = map.player_status
	var original_growth := status.growth.duplicate(true)
	var original_identity: Dictionary = map.loadout.narrative.duplicate(true)
	var event := QuestStory.event("wake")
	var header_center: Vector2 = map.status_header.portrait.get_rect().get_center()
	var prefetched := MapStatusHeader.startup_textures("")
	check(Portraits.all_portrait_paths().size() == 12, "both genders have all six portrait paths")
	check(Portraits.portrait_for("unknown", "female").atlas.resource_path == "res://assets/UI-player-female1-1.webp", "unknown rank retains female mortal fallback")
	check(Portraits.portrait_for("base.cultivation.mortal").atlas.resource_path == "res://assets/UI-player-male1-1.webp", "unbound legacy API retains male fallback")
	# Read the real creation snapshot back into a fresh state; identity is authoritative.
	var restored := MapLoadoutStore.candidate(map.loadout)
	check(restored.error.is_empty() and restored.state.restore(saved).is_empty(), "restore initial female snapshot into fresh state")
	status.apply_identity(restored.state.narrative)
	check(status.gender == "female", "restored female identity projects into map status")
	for realm in 6:
		var growth := original_growth.duplicate(true)
		growth.realm = realm
		growth.layer = 1
		status.apply_growth(growth)
		for gender: String in ["male", "female"]:
			var narrative := original_identity.duplicate(true)
			narrative.identity.gender = gender
			status.apply_identity(narrative)
			var path := "res://assets/UI-player-%s1-%d.webp" % [gender, realm + 1]
			var expected := Portraits.portrait_for(status.cultivation_rank_id, gender)
			check(expected.atlas.resource_path == path and path in prefetched, "six-realm asset and startup preload: " + path)
			check(expected.region == Rect2(0, 0, 502, 502) and expected.atlas.get_image().has_mipmaps(), "complete square with mipmaps: " + path)
			check(map.status_header.portrait.texture == expected, "header refreshes on both rank and same-rank gender change: " + path)
			check(map.status_header.portrait.get_rect().get_center().is_equal_approx(header_center), "header crop center stays fixed")
			map.dialogue.present(event, "新的旅程，就从这里开始。", "base.map_player.chen_yu")
			check(map.dialogue.portrait.texture == expected and map.dialogue.portrait.material != null and map.dialogue.portrait_rim.texture == MapDialogue.STORY_PORTRAIT_FRAME, "story uses same female/male portrait and ordinary rim")
			var bubble := DialogueBubble.new()
			bubble.configure("player", ["新的旅程，就从这里开始。"], NpcDialogueLibrary.new(), status, status.display_name)
			check(bubble.portrait.texture == expected and bubble.portrait.material != null, "chat bubble shares portrait and round mask")
			bubble.free()
			var snapshot := status.battle_snapshot()
			var member := PartyMemberState.new(snapshot.character, map.loadout.registry)
			var card := PartyMemberCard.new()
			card.configure(0, member, {"player_level_frame": true})
			check(member.definition.gender == gender and card.portrait.texture == expected and card.portrait.material != null, "battle snapshot and card preserve gender: " + path)
			var records := BattleLog.new()
			records.bind([[member]])
			var panel = load("res://scripts/ui/battle_record_panel.gd").new()
			var icon: Control = panel._portrait(records.actors[member.id])
			check(icon.get_child(1).texture.atlas == expected.atlas, "battle record miniature preserves gender")
			icon.free()
			panel.free()
			card.free()
			if gender == "female" and realm in [1, 5]:
				await create_timer(0.6).timeout
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png(PORTRAIT_OUTPUT + "female-realm-%d.png" % realm) == OK, "capture female realm " + str(realm))
	# A legacy identity is projected after a female character at the same rank.
	var legacy := original_identity.duplicate(true)
	legacy.identity.erase("gender")
	status.apply_identity(legacy)
	check(status.gender == "male" and map.status_header.portrait.texture == Portraits.portrait_for(status.cultivation_rank_id), "legacy genderless save resets a previous female display to male")
	status.apply_identity(original_identity)
	status.apply_growth(original_growth)
	map.dialogue.hide()
	# Exercise the actual battle scene with the map snapshot, without running combat.
	map.hide()
	var battle: Node = load("res://scenes/main/main.tscn").instantiate()
	var manager: GameManager = battle.get_node("GameManager")
	manager.player_snapshot = status.battle_snapshot()
	manager.use_saved_loadout = true
	manager.loadout_save_path = map.inventory_save_path
	manager.enemy_id = "base.enemy.huiji_shanlang"
	battle.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(battle)
	await settle()
	check(manager.startup_error.is_empty(), "actual female battle scene starts: " + manager.startup_error)
	if manager.startup_error.is_empty():
		var ui = battle.get_node("MainUI")
		check(manager.party[0].definition.gender == "female" and ui.ally_panel.cards[0].portrait.texture == Portraits.portrait_for("base.cultivation.mortal", "female"), "actual battle startup uses female avatar")
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(PORTRAIT_OUTPUT + "female-battle.png") == OK, "capture actual female battle")
	battle.queue_free()
	await settle()
	map.show()
