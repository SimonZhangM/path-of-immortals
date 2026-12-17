extends RefCounted
## Explicit visible snapshots; transaction commits never call this implicitly.
const Files = preload("res://scripts/entry/save_file.gd")
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Metadata = preload("res://scripts/entry/save_metadata.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const Settings = preload("res://scripts/settings/game_settings.gd")
static var pending_quick: Dictionary = {}
static var pending_source := ""
static var retry_seconds := 0.0

static func cancel_pending_quick() -> void:
	pending_quick.clear()
	pending_source = ""
	retry_seconds = 0.0

static func sync_preferences() -> void:
	if not bool(Settings.value("quick_save",true)): cancel_pending_quick()

static func write(state: MapLoadoutState, source_path: String, kind: String, reason: String) -> String:
	# Empty/standalone fixture paths must never touch the user's shared snapshots.
	if not Slots.is_working(source_path): return ""
	if kind != "quick": return "此入口仅支持快速存档。"
	sync_preferences()
	if not bool(Settings.value("quick_save",true)): return ""
	return _write_quick(state, source_path, reason)

static func quick_save_now(state: MapLoadoutState, source_path: String) -> String:
	if not Slots.is_working(source_path): return "当前没有可保存的游戏进度。"
	return _write_quick(state, source_path, "manual_save")

static func commit_arrival(state: MapLoadoutState, path: String, crossed_map := false) -> String:
	var quick := bool(Settings.value("quick_save", true))
	var auto := crossed_map and bool(Settings.value("auto_save", true))
	if not Slots.is_working(path) or not (quick or auto):
		return MapLoadoutStore.save(state, path)
	var working := Metadata.stamp(MapLoadoutStore.snapshot_for_save(state, path), path)
	# One arrival, one timestamp. Only the metadata differs between the three files.
	var snapshots := {}
	if quick: snapshots[Slots.quick_path()] = _arrival_snapshot(working, "quick")
	if auto: snapshots[Slots.auto_path] = _arrival_snapshot(working, "auto")
	var error := Files.write_arrival(path, working, snapshots)
	if error != OK: return "转场保存失败：" + error_string(error)
	state.achievements = working.achievements
	if quick: _snapshot_committed(Slots.quick_path(), "quick")
	else: _snapshot_committed(Slots.auto_path, "auto")
	return ""

static func _arrival_snapshot(working: Dictionary, kind: String) -> Dictionary:
	var snapshot := working.duplicate()
	snapshot.save_info = working.save_info.duplicate()
	snapshot.save_info.save_kind = kind
	snapshot.save_info.checkpoint_reason = "map_arrival"
	return snapshot

static func _write_quick(state: MapLoadoutState, source_path: String, reason: String) -> String:
	var target := Slots.quick_path()
	var snapshot := Metadata.stamp(MapLoadoutStore.snapshot_for_save(state, source_path), source_path)
	snapshot.save_info.save_kind = "quick"
	snapshot.save_info.checkpoint_reason = reason
	var error := Files.write(target,snapshot)
	if error!=OK: return "存档保存失败，原记录保留："+error_string(error)
	_snapshot_committed(target, "quick")
	return ""

static func _snapshot_committed(target: String, kind: String) -> void:
	if kind=="quick": cancel_pending_quick()
	# Continue also discovers the latest snapshot if the optional index write fails.
	if Session.remember(target)!=OK: push_warning("存档已保存，续玩索引暂未更新。")

static func after_action(state: MapLoadoutState, source_path: String, reason: String) -> void:
	# Call only AFTER a successful transaction. A checkpoint failure must not
	# report the transaction itself as failed and invite duplicate purchases.
	var error := write(state,source_path,"quick",reason)
	if error.is_empty(): return
	pending_quick = Metadata.stamp(MapLoadoutStore.snapshot_for_save(state, source_path), source_path)
	pending_quick.save_info.save_kind = "quick"
	pending_quick.save_info.checkpoint_reason = reason
	pending_source = source_path
	retry_seconds = 5.0
	push_warning("操作已完成，快速存档等待重试："+error)

static func flush_pending(source_path: String) -> bool:
	sync_preferences()
	if pending_quick.is_empty(): return false
	if not Slots.same_path(source_path, pending_source):
		cancel_pending_quick()
		return false
	if Files.write(Slots.quick_path(),pending_quick)==OK:
		_snapshot_committed(Slots.quick_path(), "quick")
		return true
	return false

static func retry_pending(seconds: float, source_path: String, safe: bool) -> void:
	sync_preferences()
	if pending_quick.is_empty(): return
	if not Slots.same_path(source_path, pending_source):
		cancel_pending_quick()
		return
	retry_seconds = maxf(0.0,retry_seconds-maxf(0.0,seconds))
	if not safe or retry_seconds>0.0: return
	retry_seconds = 5.0
	flush_pending(source_path)
