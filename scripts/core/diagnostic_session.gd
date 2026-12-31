extends RefCounted
## A single writer owns all diagnostic files. No tree, gameplay objects or saves
## cross this boundary. The queue and small snapshots contain JSON values only.
const RECENT_LIMIT := 150
const QUEUE_LIMIT := 512
const ACTIVE_LIMIT := 64
const FILE_LIMIT := 4 * 1024 * 1024
const SESSION_LIMIT := 10
const TOTAL_LIMIT := 64 * 1024 * 1024
var heartbeat_ms := 5000
var stall_ms := 15000
var file_limit := FILE_LIMIT
var directory := ""
var session_id := ""
var _mutex := Mutex.new()
var _io_failed := false
var io_failed: bool:
	get:
		_mutex.lock()
		var value := _io_failed
		_mutex.unlock()
		return value
	set(value):
		_mutex.lock()
		_io_failed = value
		_mutex.unlock()
var _thread := Thread.new()
var _queue: Array = []
var _recent: Array = []
var _active: Dictionary = {}
var _context: Dictionary = {}
var _sequence := 0
var _operation := 0
var _dropped := 0
var _last_pulse := 0
var _stop := false
var _file: FileAccess
var _status := "running"
var _start_info: Dictionary = {}

func start(path: String, info: Dictionary = {}) -> bool:
	directory = path
	if FileAccess.file_exists(directory) or FileAccess.file_exists(directory.get_base_dir()): return false
	if DirAccess.make_dir_recursive_absolute(directory) != OK: return false
	session_id = "%s-%d-%d" % [Time.get_datetime_string_from_system().replace(":", "-"), OS.get_process_id(), Time.get_ticks_usec()]
	_last_pulse = Time.get_ticks_msec()
	_start_info = clean(info)
	_recover_and_prune()
	record("session.start", _start_info)
	_write_state("running")
	if io_failed: return false
	if _thread.start(_writer) != OK: return false
	return true

static func clean(value: Variant, depth := 0) -> Variant:
	if depth > 4: return "[depth limited]"
	if value is String or value is StringName: return str(value).left(2048)
	if value is Dictionary:
		var result := {}
		for key in value.keys().slice(0, 32): result[str(key).left(80)] = clean(value[key], depth + 1)
		return result
	if value is Array:
		var result: Array = []
		for entry in value.slice(0, 32): result.append(clean(entry, depth + 1))
		return result
	if value == null or value is bool or value is int or value is float: return value
	return "[non-JSON value omitted]"

func record(kind: String, fields: Dictionary = {}) -> void:
	var safe: Dictionary = clean(fields)
	# Hard bound even if an error or caller supplies an unusually large structure.
	if JSON.stringify(safe).length() > 8000: safe = {"truncated": true, "summary": JSON.stringify(safe).left(2000)}
	_mutex.lock()
	if not _stop: _enqueue(kind, safe)
	_mutex.unlock()

func _enqueue(kind: String, fields: Dictionary) -> void:
	_sequence += 1
	var entry := {"seq": _sequence, "time": Time.get_datetime_string_from_system(), "ticks_ms": Time.get_ticks_msec(), "kind": kind.left(100), "fields": fields}
	if _queue.size() >= QUEUE_LIMIT:
		_queue.pop_front()
		_dropped += 1
	_queue.append(entry)
	if kind != "heartbeat":
		_recent.append(entry)
		if _recent.size() > RECENT_LIMIT: _recent.pop_front()

func begin_operation(kind: String, fields: Dictionary) -> int:
	_mutex.lock()
	_operation += 1
	var id := _operation
	if _active.size() >= ACTIVE_LIMIT:
		_active.erase(_active.keys()[0])
		_dropped += 1
	_active[str(id)] = {"kind": kind, "started_ms": Time.get_ticks_msec()}
	_mutex.unlock()
	var payload := fields.duplicate()
	payload["operation"] = id
	payload["operation_kind"] = kind
	record("operation.begin", payload)
	return id

func end_operation(id: int, error: String, fields: Dictionary) -> void:
	_mutex.lock()
	var operation: Dictionary = _active.get(str(id), {})
	_active.erase(str(id))
	_mutex.unlock()
	var payload := fields.duplicate()
	payload.merge({"operation": id, "operation_kind": operation.get("kind", "unknown"), "elapsed_ms": Time.get_ticks_msec() - int(operation.get("started_ms", Time.get_ticks_msec())), "error": error}, true)
	record("operation.end" if error.is_empty() else "operation.failed", payload)

func pulse(context: Dictionary) -> void:
	var safe: Dictionary = clean(context)
	_mutex.lock()
	_context = safe
	_last_pulse = Time.get_ticks_msec()
	_mutex.unlock()

func snapshot() -> Dictionary:
	_mutex.lock()
	var result := {"session": session_id, "pid": OS.get_process_id(), "status": _status, "last_pulse_ms": _last_pulse, "context": _context.duplicate(true), "active_operations": _active.duplicate(true), "recent": _recent.duplicate(true), "dropped_records": _dropped, "startup": _start_info}
	_mutex.unlock()
	return result

func close() -> void:
	_mutex.lock()
	var already_stopped := _stop
	_mutex.unlock()
	if already_stopped or not _thread.is_started(): return
	record("session.end", {"normal_tree_shutdown": true})
	_mutex.lock()
	_stop = true
	_mutex.unlock()
	_thread.wait_to_finish()

func _writer() -> void:
	_file = FileAccess.open(directory.path_join(session_id + ".jsonl"), FileAccess.WRITE)
	if _file == null: io_failed = true
	var next_heartbeat := Time.get_ticks_msec() + heartbeat_ms
	var stalled := false
	var peak_gap := 0
	while true:
		var now := Time.get_ticks_msec()
		_mutex.lock()
		var stopping := _stop
		var gap := now - _last_pulse
		var batch := _queue
		_queue = []
		_mutex.unlock()
		if gap >= stall_ms and not stalled and not stopping:
			stalled = true
			record("main_thread.stale", {"gap_ms": gap, "meaning": "suspected stall; loading, suspension or debugger may also cause this"})
		elif gap < stall_ms and stalled:
			stalled = false
			record("main_thread.resumed", {"gap_ms": gap, "peak_gap_ms": peak_gap})
			peak_gap = 0
		if stalled: peak_gap = maxi(peak_gap, gap)
		if not io_failed:
			for entry: Dictionary in batch: _write_line(entry)
			if _file != null and not batch.is_empty():
				_file.flush()
				if _file.get_error() != OK: io_failed = true
		if now >= next_heartbeat or stopping:
			if not stopping: record("heartbeat", {"main_thread_gap_ms": gap, "suspected_stall": stalled})
			_write_state("closed" if stopping else "running")
			next_heartbeat = now + heartbeat_ms
		if stopping: break
		OS.delay_msec(100)
	if _file != null: _file.close()
	_file = null

func _write_line(entry: Dictionary) -> void:
	if io_failed or _file == null: return
	if _file.get_position() >= file_limit:
		_file.close()
		var path := directory.path_join(session_id + ".jsonl")
		if FileAccess.file_exists(path + ".previous"): DirAccess.remove_absolute(path + ".previous")
		if DirAccess.rename_absolute(path, path + ".previous") != OK:
			io_failed = true
			_file = null
			return
		_file = FileAccess.open(path, FileAccess.WRITE)
		if _file == null:
			io_failed = true
			return
	_file.store_line(JSON.stringify(entry))

func _write_state(status: String) -> void:
	if io_failed: return
	_mutex.lock()
	_status = status
	_mutex.unlock()
	var state := snapshot()
	state["updated_at"] = Time.get_datetime_string_from_system()
	var path := directory.path_join(session_id + ".state.json")
	if not write_json(path, state): io_failed = true

static func write_json(path: String, value: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(value))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok:
		DirAccess.remove_absolute(tmp)
		return false
	if DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(tmp)
		return false
	return true

func _recover_and_prune() -> void:
	var sessions: Array = []
	var total := 0
	# Only our own timestamp-PID-ticks sessions may authorize sibling cleanup.
	var names := RegEx.create_from_string("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}-[0-9]{2}-[0-9]{2}-([1-9][0-9]{0,9})-[0-9]+$")
	for filename in DirAccess.get_files_at(directory):
		if not filename.ends_with(".state.json"): continue
		var stem := filename.trim_suffix(".state.json")
		var parsed := names.search(stem)
		if parsed == null: continue
		var path := directory.path_join(filename)
		var raw_text := FileAccess.get_file_as_string(path)
		if raw_text.is_empty(): continue
		var parser := JSON.new()
		if parser.parse(raw_text) != OK: continue
		var data: Variant = parser.data
		if not data is Dictionary or data.get("session") != stem: continue
		if data.get("status") not in ["running", "closed", "unclean"]: continue
		var pid: Variant = data.get("pid")
		if not (pid is int or pid is float) or pid != int(parsed.get_string(1)) or pid > 0x7fffffff: continue
		var active: bool = data.status == "running" and OS.is_process_running(int(pid))
		if data.status == "running" and not active:
			record("previous_session.unclean", {"session": data.get("session", filename), "last_context": data.get("context", {}), "meaning": "no clean shutdown marker; not proof of a crash"})
			data["status"] = "unclean"
			write_json(path, data)
		var paths: Array = []
		var bytes := 0
		for suffix in [".state.json", ".state.json.tmp", ".jsonl", ".jsonl.previous"]:
			var candidate := directory.path_join(stem + suffix)
			if FileAccess.file_exists(candidate):
				paths.append(candidate)
				var file := FileAccess.open(candidate, FileAccess.READ)
				if file != null: bytes += file.get_length(); file.close()
		total += bytes
		sessions.append({"name": filename, "active": active, "paths": paths, "bytes": bytes})
	sessions.sort_custom(func(a, b): return a.name < b.name)
	var remaining := sessions.size()
	for old: Dictionary in sessions:
		# Reserve room for this session. Never prune another live process's files.
		if remaining < SESSION_LIMIT and total <= TOTAL_LIMIT - 10 * 1024 * 1024: break
		if old.active: continue
		for path: String in old.paths: DirAccess.remove_absolute(path)
		total -= int(old.bytes)
		remaining -= 1
