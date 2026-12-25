extends SceneTree
## Core regression suite for 3-03: MapPresentation fade cancellation & empty-playlist
## state, MapScreen/MapTransfer exit & modal guards, WorldMapCatalog caching &
## WorldMap/Sidebar safety, MapShortcutState ghost-unread prevention & Bar/Button
## guards, WorldCalendar negative numbers, MapTravelState & MapRoutePoint edges.
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Files = preload("res://scripts/entry/save_file.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const Meta = preload("res://scripts/entry/save_metadata.gd")
const MapTransfer = preload("res://scripts/map/map_transfer.gd")
const WorldMap = preload("res://scripts/map/map_world_map.gd")
const WorldMapCatalog = preload("res://scripts/map/world_map_catalog.gd")
const ShortcutState = preload("res://scripts/map/map_shortcut_state.gd")
const ShortcutBar = preload("res://scripts/map/map_shortcut_bar.gd")
const ShortcutButton = preload("res://scripts/map/map_shortcut_button.gd")
const NewGameState = preload("res://scripts/entry/new_game_state.gd")

var checks := 0
var failures := 0
var dir_path := ""

class StubEmptyMap:
	extends Control
	var definition: Dictionary = {"id": "test.empty", "music": []}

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
	root.get_node("GameSettings").apply_values({"background_pause": false, "auto_save": false, "quick_save": false})

	dir_path = "user://test_303_%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	Slots.auto_path = dir_path.path_join("inventory_loadout.json")
	Session.index_path = dir_path.path_join("last_game_session.json")
	Session.clear_selection()
	Meta.stop()

	await _test_a1_map_presentation()
	await _test_a4_world_map_and_catalog()
	await _test_a5_shortcuts()
	_test_a6_calendar_travel_and_route_point()
	await _test_a2_a3_map_exit_and_session_fallback()
	_finish()

func _test_a1_map_presentation() -> void:
	var presentation := root.get_node("MapPresentation")
	presentation.enter_map({"id": "test.empty", "music": []}, 0.0)
	check(presentation.music_state == "stopped", "empty playlist leaves music_state stopped")
	await presentation.fade_out(false, 0.0)
	check(presentation.music_state == "stopped", "zero-second fade_out stops synchronously")

	# Starting a long fade_out and immediately cancelling must resolve the awaiting coroutine.
	var resolved := [false]
	var runner := func() -> void:
		await presentation.fade_out(false, 5.0)
		resolved[0] = true
	runner.call()
	await process_frame
	check(not resolved[0], "long fade_out still pending before cancel")
	presentation._cancel_fade()
	await process_frame
	check(resolved[0], "cancelling fade_out wakes awaiting coroutine without hanging")

	# cancel_map on an empty-playlist map ends stopped and non-transitioning.
	var stub := StubEmptyMap.new()
	await presentation.cancel_map(stub, Vector2.RIGHT)
	check(presentation.music_state == "stopped" and not presentation.transitioning, "cancel_map on empty playlist ends stopped and clears transitioning")
	stub.free()

func _test_a4_world_map_and_catalog() -> void:
	var c1 := WorldMapCatalog.new()
	var c2 := WorldMapCatalog.new()
	check(not c1.locations.is_empty() and c1.locations.size() == c2.locations.size(), "WorldMapCatalog caches static locations")
	var p1 := c1.region_progress("base.world_region.qinglanshanlu", {"base.map.quyu.qingshizhen": ["base.map.quyu.qingshizhen.point.n01"]})
	var p2 := c2.region_progress("base.world_region.qinglanshanlu", {"base.map.quyu.qingshizhen": ["base.map.quyu.qingshizhen.point.n01"]})
	check(p1.total > 0 and p1 == p2, "WorldMapCatalog cached points produce identical region progress")

	var wm := WorldMap.new()
	root.add_child(wm)
	await process_frame
	var settings := root.get_node("GameSettings")
	var cb := Callable(wm, "_refresh_shortcut_hints")
	check(settings.settings_changed.is_connected(cb), "MapWorldMap connects settings_changed while mounted")
	# Missing title texture falls back cleanly to location_name text without div-by-zero.
	wm.sidebar.location_name.text = "测试地名"
	wm.sidebar._display_title("res://assets/nonexistent_title_303.webp")
	check(wm.sidebar.location_name.visible and not wm.sidebar.location_title.visible, "WorldMapSidebar missing title image falls back to text cleanly")
	wm.queue_free()
	await settle()
	check(not settings.settings_changed.is_connected(cb), "MapWorldMap disconnects settings_changed on _exit_tree")

func _test_a5_shortcuts() -> void:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "content loads for shortcut test")
	var made := NewGameState.create({"full_name": "江月", "gender": "female", "root_selection": {"elements": ["water"]}}, registry)
	check(made.error.is_empty(), "create isolated state for shortcut test")
	var state: MapLoadoutState = made.state
	# Simulate an older observed ledger with empty locations while player is only in qingshizhen:
	# world shortcut is still locked, so it must NOT get a ghost unread badge.
	state.set_map_location("base.map.quyu.qingshizhen", "base.map.quyu.qingshizhen.point.n01")
	state.map_shortcuts = {
		"version": 1,
		"collapsed": false,
		"unlocked": ["base.map_shortcut.character", "base.map_shortcut.bag"],
		"unread": [],
		"observed": {"items": {}, "books": {}, "quests": {}, "locations": {}},
	}
	ShortcutState.sync(state)
	check("base.map_shortcut.world" not in state.map_shortcuts.unlocked, "world shortcut remains locked when only qingshizhen visited")
	check("base.map_shortcut.world" not in state.map_shortcuts.unread, "locked world shortcut does not receive ghost unread badge")

	var raw := state.snapshot()
	var character := "base.map_shortcut.character"
	var extension := "base.map_shortcut.extension"
	var books := "base.map_shortcut.techniques"
	var trial := "base.map_shortcut.breakthrough"
	raw.map_shortcuts.unlocked.append_array([character, extension, extension, books, books, trial, trial])
	raw.map_shortcuts.unread = [character, character, books, books, trial, trial, extension, extension]
	check(state.restore(JSON.parse_string(JSON.stringify(raw))).is_empty(), "repeated shortcut IDs do not invalidate a save")
	check(state.map_shortcuts.unlocked == [character, "base.map_shortcut.bag", extension], "recover ordered unlocks without stale dynamic entries")
	check(state.mark_map_shortcut_read("map_character") and state.map_shortcuts.unread == [extension], "one read clears all duplicate alerts, preserving extensions")

	# MapShortcutBar handles missing 'collapsed' key in refresh() and unknown _hovered in _show_hint().
	var bar := ShortcutBar.new()
	root.add_child(bar)
	await process_frame
	bar.set_collapsed(true, false)
	bar.refresh({})
	check(not bar.collapsed, "MapShortcutBar.refresh({}) safely resets collapsed without key crash")
	bar._hovered = "base.map_shortcut.nonexistent"
	bar._show_hint()
	check(not bar.tooltip.visible, "MapShortcutBar._show_hint ignores unknown hovered id")
	var tip = bar.tooltip
	tip.present(ShortcutState.entry_for_action("map_inventory"))
	tip.shortcut_label.text = "On-screen keyboard"
	tip.shortcut_label.show()
	await settle()
	check(tip.rows.size.x <= tip.content.size.x and tip.shortcut_label.text == "On-screen keyboard", "long shortcut label fits without truncation")
	tip.present(ShortcutState.entry_for_action("map_character"))
	await settle()
	check(tip.shortcut_label.get_theme_font_size("font_size") == tip.KEY_FONT_SIZE, "short key regains regular type size")
	bar.queue_free()
	await settle()

	# MapShortcutButton._hover_to outside tree must not crash.
	var detached := ShortcutButton.new()
	detached._hover_to(1.0)
	check(true, "MapShortcutButton._hover_to outside tree is safe")
	detached.free()

func _test_a6_calendar_travel_and_route_point() -> void:
	check(WorldCalendar.chinese_number(-1) == "负一", "chinese_number handles -1 without reverse indexing")
	check(WorldCalendar.chinese_number(-25) == "负二十五", "chinese_number handles -25 cleanly")
	check(WorldCalendar.chinese_number(0) == "零" and WorldCalendar.chinese_number(10) == "十", "chinese_number preserves non-negative values")

	var unconfigured := MapTravelState.new()
	check(not unconfigured.stop_at_current_node(), "unconfigured MapTravelState.stop_at_current_node returns false safely")

	var travel := MapTravelState.new()
	var curve := Curve2D.new()
	curve.add_point(Vector2.ZERO)
	curve.add_point(Vector2(100, 0))
	check(travel.configure({"a": Vector2.ZERO, "b": Vector2(100, 0)}, [{"id": "r1", "from": "a", "to": "b", "curve": curve}], "a", 100.0, 180.0).is_empty(), "configure minimal travel graph")
	check(not travel.restore_route_checkpoint({"route_id": "r1", "from": "a", "to": "b", "destination": "b", "progress": null}), "restore_route_checkpoint rejects null progress")
	check(not travel.restore_route_checkpoint({"route_id": "r1", "from": "a", "to": "b", "destination": "b", "progress": "bad"}), "restore_route_checkpoint rejects string progress")
	check(travel.restore_route_checkpoint({"route_id": "r1", "from": "a", "to": "b", "destination": "b", "progress": 2.5}), "restore_route_checkpoint clamps out-of-range numeric progress")
	check(travel.map_position.is_equal_approx(Vector2(100, 0)), "clamped progress lands at end of curve")

	# MapRoutePoint with zero scale must not produce NaN/INF nameplate scale.
	var pt := MapRoutePoint.new()
	pt.location_note = "测试点"
	pt.scale = Vector2.ZERO
	var sign_node := Sprite2D.new()
	sign_node.name = "Sign"
	pt.add_child(sign_node)
	root.add_child(pt)
	pt.show_location_name(true)
	check(pt._nameplate != null and is_finite(pt._nameplate.scale.x) and is_finite(pt._nameplate.scale.y), "MapRoutePoint zero scale keeps finite nameplate scale")
	pt.queue_free()

func _test_shortcut_retry(map) -> void:
	var state: MapLoadoutState = map.loadout
	var path: String = map.inventory_save_path
	var block := ProjectSettings.globalize_path(path + ".tmp")
	var character := "base.map_shortcut.character"
	state.notify_map_shortcut(character)
	check(map._save_loadout(true).is_empty(), "save shortcut baseline")
	var digest := FileAccess.get_sha256(path)
	check(DirAccess.make_dir_absolute(block) == OK, "block preference writes")
	map.set_character_open(true)
	check(map.is_character_open() and character not in state.map_shortcuts.unread, "failed read save preserves current view")
	map.set_character_open(false)
	var collapsed: bool = not state.map_shortcuts.collapsed
	map.shortcut_bar.collapsed_changed.emit(collapsed)
	check(map.shortcut_bar.collapsed == collapsed and map.status_header._save_notice.is_visible_in_tree(), "failed fold keeps preference and warns")
	check(FileAccess.get_sha256(path) == digest, "both failed writes leave original file intact")
	check(DirAccess.remove_absolute(block) == OK, "restore preference writes")
	map.set_character_open(true)
	var saved: Dictionary = Files.read(path).map_shortcuts
	check(saved.collapsed == collapsed and character not in saved.unread, "next open saves latest fold and read together")
	check(not map.status_header._save_notice.is_visible_in_tree(), "retry clears own warning")
	map.set_character_open(false)
	check(DirAccess.make_dir_absolute(block) == OK, "block fold alone")
	map.shortcut_bar.collapsed_changed.emit(not collapsed)
	check(map.status_header._save_notice.is_visible_in_tree(), "fold alone warns")
	check(DirAccess.remove_absolute(block) == OK, "restore after fold")
	map.status_header.show_save_notice("另一条提示", true)
	map.set_character_open(true)
	check(Files.read(path).map_shortcuts.collapsed != collapsed and map.status_header._save_notice.text == "另一条提示", "fold retry preserves unrelated notice")
	map.set_character_open(false)

	# A failed preference save must never force a different working file or later gameplay to disk.
	check(DirAccess.make_dir_absolute(block) == OK, "block save before switching paths")
	map.shortcut_bar.collapsed_changed.emit(collapsed)
	check(DirAccess.remove_absolute(block) == OK, "restore before switching paths")
	map.inventory_save_path = dir_path.path_join("other.json")
	map.set_character_open(true)
	check(map.is_character_open() and not FileAccess.file_exists(map.inventory_save_path), "no retry into a different file")
	map.set_character_open(false)
	map.inventory_save_path = path
	check(DirAccess.make_dir_absolute(block) == OK, "block save before a later change")
	map.shortcut_bar.collapsed_changed.emit(not collapsed)
	check(DirAccess.remove_absolute(block) == OK, "unblock after change")
	state.notify_map_shortcut("base.map_shortcut.extension")
	digest = FileAccess.get_sha256(path)
	map.set_character_open(true)
	check(map.is_character_open() and FileAccess.get_sha256(path) == digest, "no stale retry after a different revision")
	map.set_character_open(false)

func _test_bag_close_retry(map) -> void:
	var state: MapLoadoutState = map.loadout
	var path: String = map.inventory_save_path
	var block := ProjectSettings.globalize_path(path + ".tmp")
	var bag := "base.map_shortcut.bag"
	for timing: String in ["prefs", "before", "after", "path"]:
		state.notify_map_shortcut(bag)
		check(map._save_loadout(true).is_empty(), "bag with unread item saved")
		var digest := FileAccess.get_sha256(path)
		var old_count := state.formations.size()
		check(DirAccess.make_dir_absolute(block) == OK, "block bag writes")
		if timing == "before":
			check(state.save_formation("入袋前",state.formation_icons[0]).is_empty(), "pending earlier gameplay")
		if timing == "prefs":
			map.shortcut_bar.collapsed_changed.emit(not state.map_shortcuts.collapsed)
		map.set_inventory_open(true)
		check(map.is_inventory_open() and bag not in state.map_shortcuts.unread, "bag opens and clears unread locally")
		if timing == "after":
			check(state.save_formation("入袋后",state.formation_icons[0]).is_empty(), "pending later gameplay")
		if timing == "path":
			map.inventory_save_path = dir_path.path_join("different-bag.json")
		map.set_inventory_open(false)
		if timing == "path":
			check(not FileAccess.file_exists(map.inventory_save_path), "bag never retries into a different file")
			map.inventory_save_path = path
		var blocked := timing != "prefs"
		check(map.is_inventory_open() == blocked, "only preference edits can leave on failure: "+timing)
		var notices := 0
		for child in map.get_children():
			if child is AcceptDialog and child.visible:
				notices += 1
				child.hide()
				child.canceled.emit()
		check(notices == int(blocked), "blocking error only for gameplay: "+timing)
		check(FileAccess.get_sha256(path)==digest and map._saved_loadout_revision != state.revision, "failure keeps disk and dirty state")
		check(DirAccess.remove_absolute(block)==OK, "unblock bag writes")
		if blocked:
			map.set_inventory_open(false)
		else:
			check(map.status_header._save_notice.is_visible_in_tree(), "preference warning survives closing bag")
			map.set_character_open(true)
			map.set_character_open(false)
		var saved := Files.read(path)
		check(not map.is_inventory_open() and map._saved_loadout_revision == state.revision, "recovered save commits")
		check(bag not in saved.map_shortcuts.unread and saved.map_shortcuts.collapsed == state.map_shortcuts.collapsed, "read marker and collapse persist")
		check(saved.get("formations", []).size() == old_count + int(timing in ["before", "after"]), "gameplay edits survive retry and occur once")
		check(not map.status_header._save_notice.is_visible_in_tree(), "no stale shortcut warning")

func _test_a2_a3_map_exit_and_session_fallback() -> void:
	# A2: View-only modal dialog blocks _try_open_exit; invalid point_id rejected by MapTransfer.
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = Slots.working_path()
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	await settle()
	check(map.startup_error.is_empty(), "isolated river map loads for exit guard test")
	_test_shortcut_retry(map)
	_test_bag_close_retry(map)
	var exit_point := "base.map.quyu.qingshihewan.point.east_exit"
	map.travel.current_node_id = exit_point
	map.travel.map_position = map.travel.node_positions[exit_point]
	map.travel.stop_at_current_node()
	if map.chest_observation_dialog == null:
		map.chest_observation_dialog = Control.new()
		map.add_child(map.chest_observation_dialog)
	map.chest_observation_dialog.show()
	check(not map._try_open_exit(exit_point), "view-only modal dialog blocks _try_open_exit")
	map.chest_observation_dialog.hide()
	check(map._try_open_exit(exit_point) and map.is_exit_open(), "hiding view-only modal allows _try_open_exit")
	# Reentrancy guard: MapPresentation.transitioning blocks _complete_exit.
	var presentation := root.get_node("MapPresentation")
	presentation.transitioning = true
	map._complete_exit()
	check(map.is_exit_open(), "_complete_exit ignores calls while MapPresentation.transitioning is true")
	presentation.transitioning = false
	map._cancel_exit()
	var transfer_err := await MapTransfer.run(map, {"scene": "res://scenes/maps/qingshizhen.tscn", "point_id": "base.map.quyu.qingshihewan.point.missing", "target_point": "base.map.quyu.qingshizhen.point.n25"})
	check(transfer_err == "当前位置节点无效。", "MapTransfer rejects missing source point_id cleanly")
	check(ResourceLoader.load_threaded_get_status("res://scenes/maps/qingshizhen.tscn") == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "missing source does not start a load")

	# A3: Obsolete point on default map falls back without reloading default scene twice.
	var raw: Dictionary = map.loadout.snapshot()
	raw.map_location = {"map_id": "base.map.quyu.qingshihewan", "point_id": "base.map.quyu.qingshihewan.point.obsolete_303"}
	var save_p := dir_path.path_join("default_obsolete.json")
	check(Files.write(save_p, raw) == OK, "write default-map obsolete-point fixture")
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	current_scene = null
	await settle()

	var router = load("res://scenes/maps/session_start.tscn").instantiate()
	router.inventory_save_path = save_p
	router.defer_map_music = true
	root.add_child(router)
	current_scene = router
	while is_instance_valid(router) or root.has_node("GameLoadingOverlay"): await process_frame
	await settle()
	var resumed = current_scene
	check(is_instance_valid(resumed) and resumed.startup_error.is_empty() and resumed.definition.id == "base.map.quyu.qingshihewan" and resumed.travel.current_node_id == exit_point, "default-map obsolete point reuses scene and falls back to default node")
	Meta.stop()
	resumed.deactivate_location()
	resumed.queue_free()
	current_scene = null
	await settle()

func _finish() -> void:
	Meta.stop()
	Session.clear_selection()
	Slots.auto_path = Slots.AUTO_PATH
	Session.index_path = Session.INDEX_PATH
	if not dir_path.is_empty(): _remove_tree(dir_path)
	print("MAP_NAVIGATION_WORLD_303: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
