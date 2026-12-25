extends SceneTree
## Core regression suite for 3-01: atomic writes, slot policy normalization,
## session index, playtime/achievement metadata, corrupted metadata resilience,
## and preview sidecar helpers.
const Files = preload("res://scripts/entry/save_file.gd")
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const Catalog = preload("res://scripts/entry/save_catalog.gd")
const Ops = preload("res://scripts/entry/save_operations.gd")
const Meta = preload("res://scripts/entry/save_metadata.gd")
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
const PreviewFiles = preload("res://scripts/entry/save_preview_files.gd")
const NewGameState = preload("res://scripts/entry/new_game_state.gd")

var checks := 0
var failures := 0
var dir_path := ""
var base_state: MapLoadoutState
var base_snapshot: Dictionary = {}

class StubMenuScene:
	extends Node
	var open := false
	func is_system_menu_open() -> bool:
		return open

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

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

func _make_state(stones := 100) -> MapLoadoutState:
	var prepared := MapLoadoutStore.candidate_from_snapshot(base_state, base_snapshot.duplicate(true))
	check(prepared.error.is_empty(), "clone isolated 3-01 fixture state: " + str(prepared.error))
	var state: MapLoadoutState = prepared.state
	state.spirit_stones = stones
	state.set_map_location("base.map.quyu.qingshizhen", "base.map.quyu.qingshizhen.point.n01")
	return state

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.get_node("GameSettings").apply_values({"background_pause": false, "auto_save": false, "quick_save": false})
	var playtime_node := root.get_node("SavePlaytime")
	playtime_node.set_process(false)

	dir_path = "user://test_301_%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	Slots.auto_path = dir_path.path_join("inventory_loadout.json")
	Session.index_path = dir_path.path_join("last_game_session.json")
	Session.clear_selection()
	Meta.stop()

	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "content registry loads")
	var made := NewGameState.create({"full_name": "沈清羽", "gender": "male", "root_selection": {"elements": ["water"]}}, registry)
	check(made.error.is_empty(), "create isolated 3-01 base character: " + str(made.error))
	if failures > 0:
		_finish()
		return
	base_state = made.state
	base_state.set_map_location("base.map.quyu.qingshizhen", "base.map.quyu.qingshizhen.point.n01")
	base_snapshot = base_state.snapshot()

	_test_formal_growth()
	_test_a1_atomic_tmp_cleanup()
	if OS.get_name() == "Windows": _test_locked_replacements()
	_test_a2_manual_achievements_and_adopt_isolation()
	_test_a3_session_id_clock_stop_and_playtime(playtime_node)
	_test_a4_path_normalization()
	_test_a5_corrupted_save_info_and_cache()
	_test_a6_preview_files_guardrails()
	_test_recorded_time()
	_test_retry_session(playtime_node)
	_finish()

func _test_formal_growth() -> void:
	var actor := _make_state()
	var path := dir_path.path_join("formal.json")
	var before := actor.snapshot()
	for condition in ["absent", "empty", "hp", "stamina", "spirit", "no roots", "six roots", "duplicate"]:
		var raw := before.duplicate(true)
		match condition:
			"absent": raw.erase("growth")
			"empty": raw.growth = {}
			"no roots": raw.growth.roots = []
			"six roots": raw.growth.roots = CultivationGrowth.ELEMENTS.slice(0, 6)
			"duplicate": raw.growth.roots = ["water", "water"]
			_: raw.growth.resources.erase(condition)
		check(Files.write(path, raw) == OK, "write damaged formal fixture " + condition)
		var hash_before := FileAccess.get_sha256(path)
		check(not MapLoadoutStore.load_into(actor, path, actor.initial_growth()).is_empty(), "reject formal " + condition)
		check(actor.snapshot() == before and FileAccess.get_sha256(path) == hash_before, "preserve actor and file " + condition)
	var damaged := _make_state()
	damaged.growth = {}
	var original := FileAccess.get_sha256(path)
	check(not MapLoadoutStore.save(damaged, path).is_empty() and FileAccess.get_sha256(path) == original, "no template on save")
	check(not MapLoadoutStore.candidate(damaged).error.is_empty(), "no template in a command candidate")
	var compatible := before.duplicate(true)
	compatible.growth.erase("experience")
	compatible.growth.resources.hp = 0
	compatible.growth.roots = CultivationGrowth.ELEMENTS.slice(0, 5)
	actor.growth.experience = 109
	check(actor.restore(compatible).is_empty() and actor.growth.experience == 0 and actor.growth.resources.hp == 0, "missing experience defaults independently, zero HP is real")

func _test_a1_atomic_tmp_cleanup() -> void:
	var atomic_path := dir_path.path_join("atomic_target.json")
	check(Files.write(atomic_path, {"version": 1, "v": 1}) == OK, "SaveFile initial write succeeds")
	check(not FileAccess.file_exists(atomic_path + ".tmp"), "SaveFile initial write leaves no .tmp")
	# Force backup removal failure by placing a non-empty directory at target.bak.
	var bak_dir := ProjectSettings.globalize_path(atomic_path + ".bak")
	DirAccess.make_dir_recursive_absolute(bak_dir)
	var lock_file := FileAccess.open(bak_dir.path_join("keep.txt"), FileAccess.WRITE)
	lock_file.store_string("lock")
	lock_file.close()
	check(Files.write(atomic_path, {"version": 1, "v": 2}) != OK, "SaveFile fails cleanly when .bak cannot be removed")
	check(not FileAccess.file_exists(atomic_path + ".tmp"), "SaveFile cleans .tmp after backup-remove failure")
	check(int(Files.read(atomic_path).get("v", 0)) == 1, "SaveFile preserves original target on failure")
	_remove_tree(bak_dir)

	# GameSaveSession.remember delegates to Files.write and cleans .tmp on failure.
	var valid_save := dir_path.path_join("remember_a.json")
	var valid_save_b := dir_path.path_join("remember_b.json")
	var snap := _make_state(222).snapshot()
	snap.save_info = {"save_kind": "manual"}
	check(Files.write(valid_save, snap) == OK and Files.write(valid_save_b, snap) == OK, "write remember fixtures")
	check(Session.remember(valid_save) == OK, "remember initial save succeeds")
	check(not FileAccess.file_exists(Session.index_path + ".tmp"), "remember leaves no .tmp")
	var idx_bak_dir := ProjectSettings.globalize_path(Session.index_path + ".bak")
	DirAccess.make_dir_recursive_absolute(idx_bak_dir)
	var lf2 := FileAccess.open(idx_bak_dir.path_join("keep.txt"), FileAccess.WRITE)
	lf2.store_string("lock")
	lf2.close()
	check(Session.remember(valid_save_b) != OK, "remember fails cleanly when index .bak is blocked")
	check(not FileAccess.file_exists(Session.index_path + ".tmp"), "remember cleans .tmp on failure")
	check(Slots.same_path(Session._indexed_path(), valid_save), "remember preserves previous index on failure")
	_remove_tree(idx_bak_dir)

	# CultivationStore cleans .tmp on failure and succeeds cleanly on normal writes.
	var state := _make_state(300)
	var cult_path := dir_path.path_join("learning.cultivation.json")
	check(CultivationStore.save(state.knowledge, cult_path).is_empty(), "CultivationStore initial save succeeds")
	check(not FileAccess.file_exists(cult_path + ".tmp"), "CultivationStore leaves no .tmp on success")
	var cult_bak_dir := ProjectSettings.globalize_path(cult_path + ".bak")
	DirAccess.make_dir_recursive_absolute(cult_bak_dir)
	var lf3 := FileAccess.open(cult_bak_dir.path_join("keep.txt"), FileAccess.WRITE)
	lf3.store_string("lock")
	lf3.close()
	check(not CultivationStore.save(state.knowledge, cult_path).is_empty(), "CultivationStore fails cleanly when .bak is blocked")
	check(not FileAccess.file_exists(cult_path + ".tmp"), "CultivationStore cleans .tmp on failure")
	_remove_tree(cult_bak_dir)

func _test_locked_replacements() -> void:
	# Windows read handles allow staging a new file but block renaming the original.
	var state := _make_state(404)
	var paths := [dir_path + "manual.json", dir_path + "locked_quick.json", dir_path + "live.json", dir_path + "learning.json"]
	var writers := [
		func(path): return Files.write(path, {"v": 3}) == OK,
		func(path): return Files.write(path, {"v": 3}) == OK,
		func(path): return MapLoadoutStore.save(state, path).is_empty(),
		func(path): return CultivationStore.save(state.knowledge, path).is_empty(),
	]
	for index in paths.size():
		var path: String = paths[index]
		check(Files.write(path, {"v": 1}) == OK and Files.write(path, {"v": 2}) == OK, "seed distinct versions " + path)
		var original := FileAccess.get_sha256(path)
		var backup := FileAccess.get_sha256(path + ".bak")
		for locked: String in [path, path + ".bak"]:
			var handle := FileAccess.open(locked, FileAccess.READ)
			check(handle != null and not writers[index].call(path), "locked save rejects replacement " + locked)
			if handle != null: handle.close()
			check(FileAccess.get_sha256(path) == original and FileAccess.get_sha256(path + ".bak") == backup, "both versions preserved " + locked)
			check(not FileAccess.file_exists(path + ".tmp"), "no staged file after failure " + locked)
		check(writers[index].call(path) and FileAccess.get_sha256(path + ".bak") == original, "retry rotates exactly once " + path)
	# Fail the final rename after two complete replacements, including their backups.
	var hashes := {}
	for path: String in paths.slice(0, 3):
		for suffix in ["", ".bak"]: hashes[path + suffix] = FileAccess.get_sha256(path + suffix)
	var lock := FileAccess.open(paths[0], FileAccess.READ)
	check(lock != null and Files.write_arrival(paths[2], {"v":4}, {paths[1]:{"v":4}, paths[0]:{"v":4}}) != OK, "late arrival failure")
	if lock != null: lock.close()
	for path: String in hashes:
		check(FileAccess.get_sha256(path) == hashes[path], "arrival rollback preserves " + path)
	for entry in DirAccess.get_files_at(dir_path):
		if entry.ends_with(".tmp") or entry.contains(".rollback-"): check(false, "unexpected residue " + entry)

func _test_a2_manual_achievements_and_adopt_isolation() -> void:
	var working := Slots.working_path()
	var old_state := _make_state(900)
	var old_raw := old_state.snapshot()
	old_raw.save_info = {"save_kind": "session", "playtime_ms": 7200000, "playtime_complete": true, "checkpoint_reason": "map_arrival"}
	check(Files.write(working, old_raw) == OK, "write active working session with 2h playtime")
	Meta.stop()
	Meta.start(working)
	check(Meta.current_playtime_ms(working) >= 7200000, "active working session tracks 2h base playtime")

	var catalog := Catalog.new()
	catalog.index_path = dir_path.path_join("a2_slots.json")
	catalog.legacy_path = Slots.auto_path
	catalog.manual_directory = dir_path
	var manual_path: String = catalog.next_manual_slot().path
	old_state.achievements.counters.playtime_ms = 0
	check(Ops.store_manual(catalog, old_state, working, manual_path).is_empty(), "manual save succeeds")
	var saved_manual := Files.read(manual_path)
	check(int(saved_manual.achievements.counters.playtime_ms) >= 7200000, "manual save reconciles live playtime into achievements")
	check(not saved_manual.save_info.has("checkpoint_reason"), "manual save clears inherited checkpoint_reason")

	var quick_path := Slots.quick_path()
	check(Ops.store_manual(catalog, old_state, working, quick_path).is_empty(), "manual quick save succeeds")
	var saved_quick := Files.read(quick_path)
	check(int(saved_quick.achievements.counters.playtime_ms) >= 7200000, "manual quick save reconciles live playtime into achievements")
	check(saved_quick.save_info.get("checkpoint_reason", "") == "manual_save", "manual quick save tags checkpoint_reason")

	# Cross-save isolation: adopting a 60s manual save while working session has 2h active
	# must NEVER contaminate the adopted working file with the old 2h playtime.
	var fresh_state := _make_state(50)
	var fresh_manual := dir_path.path_join("fresh_manual.json")
	var fresh_raw := fresh_state.snapshot()
	fresh_raw.save_info = {"save_kind": "manual", "playtime_ms": 60000, "playtime_complete": true}
	fresh_raw.achievements.counters.playtime_ms = 60000
	check(Files.write(fresh_manual, fresh_raw) == OK, "write 60s manual save fixture")
	var restored := _make_state(0)
	check(MapLoadoutStore.load_into(restored, fresh_manual).is_empty(), "load 60s manual snapshot")
	var adopted := MapLoadoutStore.adopt_session(restored, fresh_manual)
	check(adopted.error.is_empty() and Slots.same_path(adopted.path, working), "adopt_session writes working file")
	var adopted_raw := Files.read(working)
	check(int(adopted_raw.save_info.get("playtime_ms", -1)) == 60000, "adopt_session keeps manual save playtime instead of old active session")
	check(int(adopted_raw.achievements.counters.playtime_ms) == 60000, "adopt_session does not leak old session playtime into achievements")
	Meta.stop()

func _test_a3_session_id_clock_stop_and_playtime(playtime_node: Node) -> void:
	var state := _make_state(111)
	var sess_a := dir_path.path_join("sess_a.json")
	var sess_b := dir_path.path_join("sess_b.json")
	var raw_a := state.snapshot()
	raw_a.save_info = {"save_kind": "session", "playtime_ms": 1000, "playtime_complete": true}
	var raw_b := state.snapshot()
	raw_b.save_info = {"save_kind": "session", "playtime_ms": 2000, "playtime_complete": false}
	Files.write(sess_a, raw_a)
	Files.write(sess_b, raw_b)

	Meta.stop()
	Meta.start(sess_a)
	var id_a := Meta.session_id
	Meta.set_application_focus(false)
	Meta.set_application_focus(true)
	playtime_node._process(0.1)
	check(playtime_node.session_id == id_a, "SavePlaytime records active session_id")

	# Queue a pending quick checkpoint and switch sessions immediately (same ms possible).
	Checkpoints.pending_quick = raw_a.duplicate(true)
	Checkpoints.pending_source = sess_a
	Meta.start(sess_b)
	var id_b := Meta.session_id
	check(id_b == id_a + 1, "SaveMetadata.session_id strictly increments on session switch")
	# Simulate identical millisecond start timestamp to verify session_id catches it regardless.
	Meta.started_ms = Meta.started_ms
	playtime_node._process(0.1)
	check(playtime_node.session_id == id_b, "SavePlaytime detects session switch via session_id")
	check(Checkpoints.pending_quick.is_empty(), "SavePlaytime cancels stale pending_quick on session switch")

	# Verify single-read clock consistency in stamp().
	var stamped := Meta.stamp(raw_b, sess_b)
	check(int(stamped.save_info.saved_at_unix) == int(int(stamped.save_info.saved_at_unix_ms) / 1000), "stamp saved_at_unix matches saved_at_unix_ms")

	# Verify scene without is_save_browser_open does not crash SavePlaytime._process.
	var stub := StubMenuScene.new()
	root.add_child(stub)
	var prev_scene := current_scene
	current_scene = stub
	playtime_node._process(0.05)
	check(true, "SavePlaytime handles scene without is_save_browser_open")
	current_scene = prev_scene
	stub.queue_free()

	Meta.stop()
	check(Meta.active_path.is_empty() and not Meta.complete_history and Meta._pause_started_ms == 0 and Meta._paused_total_ms == 0, "SaveMetadata.stop resets all pause and history fields")

func _test_a4_path_normalization() -> void:
	var norm_dir := dir_path.path_join("norm")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(norm_dir))
	var auto_user := norm_dir.path_join("inventory_loadout.json")
	var quick_user := norm_dir.path_join("quick_save.json")
	var manual_user := norm_dir.path_join("manual_save_03.json")
	var auto_abs_win := ProjectSettings.globalize_path(auto_user).replace("/", "\\")
	var quick_abs_win := ProjectSettings.globalize_path(quick_user).replace("/", "\\")
	var manual_abs_win := ProjectSettings.globalize_path(manual_user).replace("/", "\\")

	check(Slots.same_path(auto_user, auto_abs_win), "same_path matches user:// and Windows globalized path")
	check(Slots.same_path(Session.PREVIEW_PATH, ProjectSettings.globalize_path(Session.PREVIEW_PATH).replace("/", "\\")), "same_path matches preview path variants")

	var raw := _make_state(777).snapshot()
	raw.save_info = {"save_kind": "auto"}
	Files.write(auto_user, raw)
	var mraw := raw.duplicate(true)
	mraw.save_info = {"save_kind": "manual"}
	Files.write(manual_user, mraw)

	var catalog := Catalog.new()
	catalog.index_path = norm_dir.path_join("slots.json")
	catalog.legacy_path = auto_user
	catalog.manual_directory = norm_dir
	check(catalog.is_system(auto_abs_win) and catalog.is_system(quick_abs_win), "SaveCatalog.is_system handles normalized Windows paths")
	check(catalog.describe(auto_abs_win, 2).save_kind == "auto", "SaveCatalog.describe classifies globalized auto path as auto")
	check(catalog.describe(quick_abs_win, 1).save_kind == "quick", "SaveCatalog.describe classifies globalized quick path as quick")
	check(catalog.register(manual_user) == OK, "register manual user path")
	var count_before := catalog.paths().size()
	check(catalog.register(manual_abs_win) == OK, "re-register globalized equivalent path succeeds without duplicating")
	check(catalog.paths().size() == count_before, "no duplicate slot registered for equivalent normalized path")

	var state := _make_state(888)
	check(Ops.store_manual(catalog, state, manual_user, manual_abs_win).is_empty(), "store_manual accepts globalized equivalent of registered slot")
	check(int(Files.read(manual_user).spirit_stones) == 888, "store_manual wrote to normalized slot")
	var preference := ConfigFile.new()
	preference.set_value("technique", "last_book_id", "base.cultivation_book.wood_03")
	check(preference.save(manual_user + Slots.TECHNIQUE_VIEW_SUFFIX)==OK, "seed slot-local view")
	check(Ops.delete_slot(catalog, manual_abs_win).is_empty(), "delete_slot accepts globalized equivalent of registered slot")
	check(not FileAccess.file_exists(manual_user), "delete_slot removed target via normalized path")
	check(not FileAccess.file_exists(manual_user + Slots.TECHNIQUE_VIEW_SUFFIX), "reusing the deleted slot cannot inherit a previous view")

	check(preference.save(manual_user + Slots.TECHNIQUE_VIEW_SUFFIX)==OK, "seed orphan view without a save")
	check(not Ops.delete_slot(catalog, manual_abs_win).is_empty() and FileAccess.file_exists(manual_user + Slots.TECHNIQUE_VIEW_SUFFIX), "preference alone does not constitute a deletable save")

	# SaveMetadata.current_playtime_ms matches normalized path.
	var work_user := norm_dir.path_join("custom_work.json")
	var wraw := raw.duplicate(true)
	wraw.save_info = {"save_kind": "session", "playtime_ms": 45000, "playtime_complete": true}
	Files.write(work_user, wraw)
	Meta.start(work_user)
	var work_abs_win := ProjectSettings.globalize_path(work_user).replace("/", "\\")
	check(Meta.current_playtime_ms(work_abs_win) >= 45000, "SaveMetadata.current_playtime_ms recognizes normalized path")
	Meta.stop()

func _test_a5_corrupted_save_info_and_cache() -> void:
	var bad_dir := dir_path.path_join("bad_info")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(bad_dir))
	var bad_auto := bad_dir.path_join("inventory_loadout.json")
	var bad_work := bad_dir.path_join("work_bad.json")
	var raw := _make_state(333).snapshot()
	raw.save_info = {
		"save_kind": "auto",
		"playtime_ms": null,
		"saved_at_unix": null,
		"saved_at_unix_ms": "not_a_number",
		"timezone_bias": null,
		"chapter_id": "prologue",
	}
	Files.write(bad_auto, raw)
	var catalog := Catalog.new()
	catalog.index_path = bad_dir.path_join("slots.json")
	catalog.legacy_path = bad_auto
	var row1 := catalog.describe(bad_auto, 2)
	var row2 := catalog.describe(bad_auto, 2)
	check(row1.readable and row1.location == "青石镇" and not row1.picture.is_empty(), "SaveCatalog.describe tolerates null/malformed save_info fields")
	check(row1.saved_at != "未记录" and row1.saved_at == row2.saved_at and row2.location == "青石镇", "SaveCatalog cached config lookup stays consistent across calls")
	check(Slots.same_path(Session.resume_path(bad_auto), bad_auto), "GameSaveSession.resume_path tolerates null/malformed timestamp fields")

	var wraw := raw.duplicate(true)
	wraw.save_info.save_kind = "session"
	Files.write(bad_work, wraw)
	Meta.start(bad_work)
	check(Slots.same_path(Meta.active_path, bad_work) and Meta.base_ms == 0, "SaveMetadata.start tolerates null playtime_ms")
	Meta.stop()

func _test_a6_preview_files_guardrails() -> void:
	var prev_dir := dir_path.path_join("preview_guard")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(prev_dir))
	var save_p := prev_dir.path_join("slot.json")
	check(PreviewFiles.expected_path(save_p).is_empty(), "expected_path returns empty when file is missing")
	Files.write(save_p, {"version": 2, "v": 1})
	var active_hash := FileAccess.get_sha256(save_p)
	var active_img := PreviewFiles.image_path(save_p, active_hash)
	var stale_hash := "a".repeat(64)
	var stale_img := PreviewFiles.image_path(save_p, stale_hash)
	var inflight_tmp := active_img.trim_suffix(".webp") + ".tmp.webp"
	for p: String in [active_img, stale_img, inflight_tmp]:
		var f := FileAccess.open(p, FileAccess.WRITE)
		f.store_string("x")
		f.close()
	# Calling prune with .bak suffix must still prune stale previews for base path,
	# preserve active hash, and never delete in-flight .tmp.webp.
	PreviewFiles.prune(save_p + ".bak")
	check(FileAccess.file_exists(active_img), "prune retains active preview image")
	check(not FileAccess.file_exists(stale_img), "prune removes stale 64-hex preview even when called with .bak path")
	check(FileAccess.file_exists(inflight_tmp), "prune ignores in-flight .tmp.webp")

func _test_recorded_time() -> void:
	var catalog := Catalog.new()
	catalog.index_path = dir_path.path_join("clock_slots.json")
	catalog.legacy_path = Slots.auto_path
	catalog.manual_directory = dir_path
	var state := _make_state()
	var raw := state.snapshot()
	var work := Slots.working_path()
	var quick := Slots.quick_path()
	for flag in ["false", null, {}, [], 1, false, true]:
		raw.save_info = {"playtime_ms": 55555, "playtime_complete": flag}
		check(Files.write(work, raw) == OK, "seed playtime flag")
		var digest := FileAccess.get_sha256(work)
		var row := catalog.describe(work, 3)
		var complete: bool = flag is bool and flag
		check(row.duration == "00:00:55" and row.duration_note.contains("此前时长未记录") == (not complete), "list accepts only a boolean history flag")
		Meta.start(work)
		check(Meta.base_ms == 55555 and Meta.complete_history == complete and FileAccess.get_sha256(work) == digest, "clock keeps valid milliseconds without rewriting the source on start")
		Meta.stop()
	var limit := Meta.Achievements.LIMIT
	for invalid in [-1, 123.75, limit + 1, "120000", INF, NAN]:
		raw.save_info = {"playtime_ms": invalid, "playtime_complete": true}
		raw.achievements.counters.playtime_ms = 0
		check(Meta.recorded_time(raw) == {"ms": -1, "complete": false}, "invalid time with no evidence stays unknown")
		raw.achievements.counters.playtime_ms = 120000
		check(Meta.recorded_time(raw) == {"ms": 120000, "complete": false}, "fall back to a verified ledger value")
	raw.save_info = {"save_kind": "quick", "playtime_ms": limit + 1000, "playtime_complete": true}
	check(Files.write(quick, raw) == OK and catalog.describe(quick, 1).duration == "00:02:00", "list falls back to ledger on overflow")
	var before := FileAccess.get_sha256(quick)
	check(MapLoadoutStore.load_into(state, quick).is_empty() and MapLoadoutStore.adopt_session(state, quick).error.is_empty(), "adopt snapshot with excessive metadata")
	Meta.start(work)
	check(Meta.base_ms == 120000 and not Meta.complete_history and FileAccess.get_sha256(quick) == before, "adoption normalizes the working copy only")
	Meta.stop()
	raw.save_info.playtime_ms = limit
	check(Files.write(quick, raw) == OK and MapLoadoutStore.load_into(state, quick).is_empty(), "load legal time ceiling")
	check(MapLoadoutStore.adopt_session(state, quick).error.is_empty(), "adopt legal ceiling")
	Meta.start(work)
	Meta.started_ms -= 1500
	check(Meta.current_playtime_ms(work) == limit and Meta.complete_history, "elapsed time saturates at the ledger limit")
	var settings := root.get_node("GameSettings")
	settings.apply_values({"quick_save": true, "auto_save": true}, false)
	check(Checkpoints.commit_arrival(state, work, true).is_empty(), "working, quick and auto arrival at ceiling")
	var manual: String = catalog.next_manual_slot().path
	check(Ops.store_manual(catalog, state, work, manual).is_empty(), "manual save at ceiling")
	for path: String in [work, quick, Slots.auto_path, manual]:
		var saved := Files.read(path)
		check(saved.save_info.playtime_ms == limit and saved.achievements.counters.playtime_ms == limit and MapLoadoutStore.load_into(state, path).is_empty(), "readable capped snapshot " + path)
	Meta.stop()
	settings.apply_values({"quick_save": false, "auto_save": false}, false)

func _test_retry_session(clock: Node) -> void:
	var settings := root.get_node("GameSettings")
	settings.apply_values({"quick_save": true}, false)
	var state := _make_state(515)
	var work := Slots.working_path()
	var quick := Slots.quick_path()
	check(Files.write(work, state.snapshot()) == OK, "new working character")
	Meta.start(work)
	check(DirAccess.make_dir_absolute(quick + ".tmp") == OK, "block first-frame quick save")
	Checkpoints.after_action(state, work, "first_frame")
	check(DirAccess.remove_absolute(quick + ".tmp") == OK, "restore quick save path")
	clock._process(0.0)
	check(Checkpoints.pending_quick.get("spirit_stones") == 515 and Checkpoints.retry_seconds == 5.0, "first tick preserves this session's failed checkpoint")
	settings.set_application_focus(false)
	clock._process(6.0)
	check(Checkpoints.retry_seconds == 5.0 and clock.elapsed == 0.0, "background holds both timers")
	settings.set_application_focus(true)
	clock._process(5.0)
	check(Checkpoints.retry_seconds > 0.0 and clock.elapsed < 5.0, "activation frame cannot charge a background gap")
	check(Checkpoints.flush_pending(work) and Files.read(quick).save_info.checkpoint_reason == "first_frame", "retained checkpoint can commit")
	var digest := FileAccess.get_sha256(quick)
	check(DirAccess.make_dir_absolute(quick + ".tmp") == OK, "block outgoing session")
	Checkpoints.after_action(state, work, "outgoing")
	check(DirAccess.remove_absolute(quick + ".tmp") == OK and not Checkpoints.pending_quick.is_empty(), "outgoing retry queued")
	Meta.stop()
	Meta.start(work)
	check(not Checkpoints.flush_pending(work) and Checkpoints.pending_quick.is_empty() and FileAccess.get_sha256(quick) == digest, "same working path cannot flush a previous session before first tick")
	Meta.stop()
	settings.apply_values({"quick_save": false}, false)

func _finish() -> void:
	Meta.stop()
	Session.clear_selection()
	Slots.auto_path = Slots.AUTO_PATH
	Session.index_path = Session.INDEX_PATH
	if not dir_path.is_empty(): _remove_tree(dir_path)
	print("SAVE_STORAGE_ATOMIC_301: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
