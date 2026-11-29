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
	var protected_paths := [Slots.auto_path, Slots.quick_path(), Slots.working_path(), "user://manual_save_03.json", "user://save_slots.json", Session.index_path]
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
	check(state.storage_capacity_limit() == 100 and state.bag_capacity == 100, "formal bag uses capacity 100 rather than test override")
	check(snapshot.growth.roots == ["wood", "water"] and snapshot.growth.progress == 0 and snapshot.growth.experience == 0 and snapshot.spirit_stones == 0, "only selected roots; cultivation, experience and stones start at zero")
	check(state.knowledge.learned.is_empty() and state.knowledge.practice.is_empty() and not state.is_test_save, "no learned skills or test-save flag")
	check(snapshot.narrative.identity == {"full_name": "欧阳清", "surname": "", "given_name": "", "gender": "female"}, "handwritten compound name and female identity are preserved")
	check(snapshot.map_location == QuestStory.data.home and QuestStory.story(state).wake_pending, "formal character is prepared at home before morning monologue")
	var candidate := MapLoadoutStore.candidate(state)
	check(candidate.error.is_empty() and clean_inventory(candidate.state.snapshot()) and candidate.state.storage_capacity_limit() == 100, "snapshot restore never regrants test inventory or capacity")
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
	# Do not await: observe the live loader while the actual button command runs.
	page._request_preparation()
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
	var map = live_map()
	check(map != null and current_scene == map and not root.has_node("GameLoadingOverlay"), "loading automatically reveals the actual game map")
	check(saw_loading and captured_loading, "formal creation uses illustrated loading screen")
	check(loading_safe, "no morning dialogue is consumed under the loading cover")
	check(monotonic_progress and saw_completion and completion_safe, "progress is monotonic and reaches 100% only after map readiness and save adoption")
	if map == null or current_scene != map: finish(); return
	check(map.startup_error.is_empty() and map.travel.current_node_id == QuestStory.data.home.point_id, "new character enters Qing Shi town home N03")
	check(clean_inventory(map.loadout.snapshot()) and map.player_status.age == 15 and map.player_status.display_name == "欧阳清", "live map retains clean inventory, age 15 and handwritten identity")
	var initial_path := Session.resume_path(Slots.auto_path)
	var initial := Files.read(initial_path)
	check(initial_path not in old_paths and initial.get("save_info", {}).get("new_character_start", false) and initial.get("narrative", {}).get("identity", {}).get("gender") == "female", "continue selects the new initial manual snapshot instead of older checkpoints")
	check(initial.get("new_game_version") == 1 and clean_inventory(initial), "initial manual snapshot persists formal creation marker and clean inventory")
	var initial_hash := FileAccess.get_sha256(initial_path)
	await settle()
	check(map.quest_story_controller.waiting_idle and not map.dialogue.visible, "first idle animation precedes the morning dialogue")
	deadline = Time.get_ticks_msec() + 12000
	while not map.dialogue.visible and Time.get_ticks_msec() < deadline: await process_frame
	check(map.dialogue.visible and QuestStory.story(map.loadout).active == "wake", "one idle loop triggers the two-line wake scene")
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
