extends SceneTree
## Core regression suite for 3-02: checkpoint playtime/achievement reconciliation,
## normalized pending-quick retry/flush, headless transition guard, view-only dialog
## blocking for timed/quick checkpoints, browser controller confirmation/reentrancy
## guards, and SaveBrowser signal/button hygiene.
const Files = preload("res://scripts/entry/save_file.gd")
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const Catalog = preload("res://scripts/entry/save_catalog.gd")
const Meta = preload("res://scripts/entry/save_metadata.gd")
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
const Browser = preload("res://scripts/entry/save_browser.gd")
const BlackTransition = preload("res://scripts/entry/menu_black_transition.gd")
const NewGameState = preload("res://scripts/entry/new_game_state.gd")

var checks := 0
var failures := 0
var dir_path := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func settle() -> void:
	for i in 4: await process_frame

func _remove_tree(path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(path)
	if not DirAccess.dir_exists_absolute(abs_path): return
	var d := DirAccess.open(abs_path)
	if d == null: return
	d.list_dir_begin()
	var entry := d.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var child := abs_path.path_join(entry)
			if d.current_is_dir(): _remove_tree(child)
			else: DirAccess.remove_absolute(child)
		entry = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(abs_path)

func run() -> void:
	create_timer(60).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.get_node("SavePlaytime").set_process(false)
	var settings := root.get_node("GameSettings")
	settings.apply_values({"background_pause": false, "auto_save": true, "quick_save": true})
	settings.set_application_focus(true)

	dir_path = "user://test_302_%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	Slots.auto_path = dir_path.path_join("inventory_loadout.json")
	Session.index_path = dir_path.path_join("last_game_session.json")
	Session.clear_selection()
	Checkpoints.cancel_pending_quick()
	Meta.stop()

	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "content registry loads")
	var made := NewGameState.create({"full_name": "林青", "gender": "female", "root_selection": {"elements": ["water"]}}, registry)
	check(made.error.is_empty(), "create isolated 3-02 fixture: " + str(made.error))
	if failures > 0:
		_finish()
		return

	var state: MapLoadoutState = made.state
	QuestStory.story(state).wake_pending = false
	state.set_map_location("base.map.quyu.qingshizhen", "base.map.quyu.qingshizhen.point.n01")

	await _test_a1_checkpoint_reconcile_and_normalized_pending(state)
	await _test_a2_headless_black_transition()
	await _test_a3_a4_a5_a6_map_and_browser_guards(state)
	_finish()

func _test_a1_checkpoint_reconcile_and_normalized_pending(state: MapLoadoutState) -> void:
	var working := Slots.working_path()
	var work_raw := state.snapshot()
	work_raw.save_info = {"save_kind": "session", "playtime_ms": 5400000, "playtime_complete": true}
	check(Files.write(working, work_raw) == OK, "write working session with 90m playtime")
	Meta.stop()
	Meta.start(working)
	state.achievements.counters.playtime_ms = 0

	# F2 quick save and cross-map arrival must reconcile live playtime into achievements.
	check(Checkpoints.quick_save_now(state, working).is_empty(), "quick_save_now succeeds")
	check(int(Files.read(Slots.quick_path()).achievements.counters.playtime_ms) >= 5400000, "quick_save_now reconciles live playtime into achievements")
	check(int(state.achievements.counters.playtime_ms) == 0, "snapshot_for_save does not mutate live state achievements unexpectedly")
	check(Checkpoints.commit_arrival(state, working, true).is_empty(), "cross-map checkpoint succeeds")
	check(int(Files.read(Slots.auto_path).achievements.counters.playtime_ms) >= 5400000, "arrival reconciles live playtime into achievements")

	# Failed after_action queues pending_quick with reconciled playtime; negative dt clamped;
	# normalized Windows path matches pending_source and flushes cleanly.
	var quick_tmp := ProjectSettings.globalize_path(Slots.quick_path() + ".tmp")
	DirAccess.make_dir_recursive_absolute(quick_tmp)
	state.spirit_stones = 612
	Checkpoints.after_action(state, working, "trade_buy")
	check(not Checkpoints.pending_quick.is_empty(), "after_action queues pending_quick on failure")
	check(int(Checkpoints.pending_quick.achievements.counters.playtime_ms) >= 5400000, "pending_quick preserves reconciled achievement playtime")
	DirAccess.remove_absolute(quick_tmp)
	var win_working := ProjectSettings.globalize_path(working).replace("/", "\\")
	Checkpoints.retry_pending(-10.0, win_working, true)
	check(not Checkpoints.pending_quick.is_empty() and is_equal_approx(Checkpoints.retry_seconds, 5.0), "retry_pending clamps negative delta and matches normalized path")
	Checkpoints.retry_pending(5.0, win_working, true)
	check(Checkpoints.pending_quick.is_empty() and int(Files.read(Slots.quick_path()).spirit_stones) == 612, "retry_pending flushes via normalized Windows path")

	# Also verify direct flush_pending with normalized path.
	DirAccess.make_dir_recursive_absolute(quick_tmp)
	state.spirit_stones = 613
	Checkpoints.after_action(state, working, "trade_sell")
	DirAccess.remove_absolute(quick_tmp)
	check(Checkpoints.flush_pending(win_working) and int(Files.read(Slots.quick_path()).spirit_stones) == 613, "flush_pending matches normalized Windows path")
	Meta.stop()

func _test_a2_headless_black_transition() -> void:
	var veil := BlackTransition.new()
	veil.name = "TestHeadlessBlackTransition"
	root.add_child(veil)
	await veil.cover()
	check(is_instance_valid(veil) and is_equal_approx(veil.veil.color.a, 1.0), "MenuBlackTransition.cover completes cleanly in headless")
	await veil.reveal()
	await process_frame
	check(not is_instance_valid(veil), "MenuBlackTransition.reveal completes and frees cleanly in headless")

func _test_a3_a4_a5_a6_map_and_browser_guards(state: MapLoadoutState) -> void:
	var auto_raw := state.snapshot()
	auto_raw.save_info = {"save_kind": "auto", "playtime_ms": 10000, "playtime_complete": true}
	Files.write(Slots.auto_path, auto_raw)

	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = Slots.auto_path
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	await settle()
	check(map.startup_error.is_empty() and map.can_save_timed_checkpoint(), "isolated map ready and allows timed checkpoint")

	# A3: View-only modal dialog without active event_state phase must block timed & F2 checkpoints.
	map.event_state.active_id = ""
	map.event_state.phase = ""
	if map.chest_observation_dialog == null:
		map.chest_observation_dialog = Control.new()
		map.add_child(map.chest_observation_dialog)
	map.chest_observation_dialog.show()
	check(not map.can_save_timed_checkpoint(), "visible view-only dialog blocks can_save_timed_checkpoint")
	var quick_before := FileAccess.get_sha256(Slots.quick_path()) if FileAccess.file_exists(Slots.quick_path()) else ""
	map.loadout.spirit_stones = 9876
	var f2 := InputEventKey.new()
	f2.keycode = KEY_F2
	f2.physical_keycode = KEY_F2
	f2.pressed = true
	root.push_input(f2, true)
	await process_frame
	var quick_after := FileAccess.get_sha256(Slots.quick_path()) if FileAccess.file_exists(Slots.quick_path()) else ""
	check(quick_before == quick_after, "F2 quick save blocked while view-only dialog is open")
	map.chest_observation_dialog.hide()
	check(map.can_save_timed_checkpoint(), "hiding view-only dialog restores can_save_timed_checkpoint")

	# A4 & A5: SaveBrowser confirmation protects controller.close(), _loading blocks reentrancy,
	# disabled load_button blocks _request_slot(), and _exit_tree disconnects preview signals.
	var catalog := Catalog.new()
	catalog.index_path = dir_path.path_join("slots_302.json")
	catalog.legacy_path = Slots.auto_path
	catalog.manual_directory = dir_path
	var controller = map._ensure_save_browser_controller()
	controller.catalog_override = catalog
	map._open_system_menu()
	map.system_menu_controller._act("saves")
	await settle()
	var browser: Control = controller.browser
	check(is_instance_valid(browser) and browser.visible, "in-game save browser opens")

	# Empty manual slot has disabled load_button; _request_slot must stay a silent no-op.
	var empty_idx: int = browser.entries.size() - 1
	browser.select(empty_idx)
	var emitted := [false]
	browser.slot_requested.connect(func(_p): emitted[0] = true)
	browser.message.text = ""
	browser._request_slot()
	check(not emitted[0] and browser.message.text.is_empty(), "disabled load button blocks _request_slot cleanly")

	# Open delete confirmation on auto slot (row 1); controller.close() must not destroy browser.
	browser.select(1)
	browser._request_delete()
	check(is_instance_valid(browser.delete_dialog) and browser.delete_dialog.visible, "delete confirmation opens")
	controller.close()
	check(controller.is_open() and is_instance_valid(browser), "controller.close refuses to destroy browser while confirmation is open")
	browser._cancel_delete()

	# _loading reentrancy guard blocks close() and quick_load().
	controller._loading = true
	controller.close()
	check(controller.is_open(), "controller._loading blocks close()")
	controller._loading = false

	# Closing browser disconnects SavePreviewCapture signals on _exit_tree.
	var capture := root.get_node_or_null("SavePreviewCapture")
	var cb := Callable(browser, "_preview_updated")
	check(capture != null and capture.preview_ready.is_connected(cb), "SaveBrowser connects preview_ready while mounted")
	controller.close()
	await settle()
	check(not controller.is_open() and not capture.preview_ready.is_connected(cb) and not capture.preview_failed.is_connected(cb), "SaveBrowser disconnects preview signals on _exit_tree")

	# A6: System menu _close_help is idempotent and restores paused player + menu visibility.
	map.system_menu_controller._act("help")
	await settle()
	check(is_instance_valid(map.system_menu_controller.help_manual) and not map.system_menu_controller.menu.visible, "help manual opens from system menu")
	map.system_menu_controller._close_help()
	map.system_menu_controller._close_help()
	await settle()
	check(map.system_menu_controller.help_manual == null and map.system_menu_controller.menu.visible, "_close_help is idempotent and restores system menu")

	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	current_scene = null
	await settle()

func _finish() -> void:
	Meta.stop()
	Checkpoints.cancel_pending_quick()
	Session.clear_selection()
	Slots.auto_path = Slots.AUTO_PATH
	Session.index_path = Session.INDEX_PATH
	if not dir_path.is_empty(): _remove_tree(dir_path)
	print("SAVE_CHECKPOINTS_BROWSER_302: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
