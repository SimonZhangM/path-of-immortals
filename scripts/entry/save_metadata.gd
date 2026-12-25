extends RefCounted
## Presentation metadata only; never used by simulation or game-day arithmetic.
const Files = preload("res://scripts/entry/save_file.gd")
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Achievements = preload("res://scripts/core/game_achievements.gd")
static var active_path := ""
static var session_id := 0
static var started_ms := 0
static var base_ms := 0
static var complete_history := false
static var _focused := true
static var focus_resumed_usec := 0
static var loading := false
static var _pause_started_ms := 0
static var _paused_total_ms := 0

# The list, session clock and newly adopted copy must interpret old records alike.
# A missing record differs from a fresh character with exactly zero elapsed time.
static func recorded_time(raw: Dictionary) -> Dictionary:
	var info: Variant = raw.get("save_info")
	if info is Dictionary and Achievements.integer(info.get("playtime_ms")):
		var flag: Variant = info.get("playtime_complete")
		return {"ms": int(info.playtime_ms), "complete": flag is bool and flag}
	var ledger: Variant = raw.get("achievements")
	var counters: Variant = ledger.get("counters") if ledger is Dictionary else null
	var known: Variant = counters.get("playtime_ms") if counters is Dictionary else null
	if Achievements.integer(known) and known > 0:
		return {"ms": int(known), "complete": false}
	return {"ms": -1, "complete": false}

static func start(path: String) -> void:
	if path.is_empty() or Slots.same_path(path, "user://entry_flow_preview.json") or Slots.same_path(path, active_path): return
	if Slots.is_snapshot(path): return
	var raw := Files.read(path)
	if not raw.has("board_id"): return
	var recorded := recorded_time(raw)
	stop()
	active_path = path
	base_ms = maxi(0, recorded.ms)
	complete_history = recorded.complete
	session_id += 1
	started_ms = Time.get_ticks_msec()
	_pause_started_ms = started_ms
	_paused_total_ms = 0

static func is_counting_time() -> bool:
	return not active_path.is_empty() and _focused and not loading

static func set_application_focus(focused: bool) -> void:
	var was_running := is_counting_time()
	_focused = focused
	_update_pause(was_running)
	if not was_running and is_counting_time():
		focus_resumed_usec = Time.get_ticks_usec()

# The first frame after activation can include the last background frame.
static func foreground_delta(delta: float, last_resume_usec: int) -> float:
	if focus_resumed_usec == 0 or focus_resumed_usec == last_resume_usec: return delta
	return minf(delta, (Time.get_ticks_usec() - focus_resumed_usec) / 1000000.0)

static func set_loading(value: bool) -> void:
	var was_running := is_counting_time()
	loading = value
	_update_pause(was_running)

static func _update_pause(was_running: bool) -> void:
	var running := is_counting_time()
	if active_path.is_empty() or was_running == running: return
	var now := Time.get_ticks_msec()
	if running:
		_paused_total_ms += now - _pause_started_ms
	else:
		_pause_started_ms = now

static func current_playtime_ms(path: String) -> int:
	if path.is_empty() or not Slots.same_path(path, active_path): return -1
	var end_ms := Time.get_ticks_msec() if is_counting_time() else _pause_started_ms
	return mini(Achievements.LIMIT, base_ms + maxi(0, end_ms - started_ms - _paused_total_ms))

static func stamp(raw: Dictionary, path: String, metadata_source := "") -> Dictionary:
	var result := raw.duplicate(true)
	var source := path if metadata_source.is_empty() else metadata_source
	var previous := Files.read(source if FileAccess.file_exists(source) else source+".bak")
	var info: Dictionary = previous.get("save_info",{}) if previous.get("save_info",{}) is Dictionary else {}
	info = info.duplicate(true)
	# Only the explicit initial-character snapshot writer may add this marker.
	# Working sessions and later manual/quick/automatic copies must not inherit it.
	info.erase("new_character_start")
	info.version = 1
	var now_unix := Time.get_unix_time_from_system()
	info.saved_at_unix = int(now_unix)
	info.saved_at_unix_ms = int(now_unix * 1000.0)
	info.timezone_bias = int(Time.get_time_zone_from_system().bias)
	info.chapter_id = str(info.get("chapter_id","prologue"))
	if Slots.is_working(path): info.save_kind = "session"
	if not active_path.is_empty() and Slots.same_path(source, active_path):
		info.playtime_ms = current_playtime_ms(source)
		info.playtime_complete = complete_history
	elif previous.is_empty():
		info.playtime_ms = 0
		info.playtime_complete = true
	else:
		var recorded := recorded_time(previous)
		if recorded.ms >= 0:
			info.playtime_ms = recorded.ms
			info.playtime_complete = recorded.complete
		else:
			info.erase("playtime_ms")
			info.erase("playtime_complete")
	result.save_info = info
	return result

static func flush() -> Error:
	if active_path.is_empty(): return OK
	if Slots.is_snapshot(active_path): return ERR_UNAUTHORIZED
	# Read the latest committed gameplay state, not a stale scene snapshot.
	var raw := Files.read(active_path)
	if not raw.has("board_id"): return ERR_FILE_CORRUPT
	return Files.write(active_path,stamp(raw,active_path))

static func stop() -> void:
	if not active_path.is_empty():
		var error := flush()
		if error != OK: push_warning("游戏时长暂未保存："+error_string(error))
	active_path = ""
	loading = false
	started_ms = 0
	focus_resumed_usec = 0
	base_ms = 0
	complete_history = false
	_pause_started_ms = 0
	_paused_total_ms = 0
