extends SceneTree
const Session = preload("res://scripts/core/diagnostic_session.gd")
const SaveFile = preload("res://scripts/entry/save_file.gd")
var checks := 0
var failures: Array = []
var base := "user://diagnostic-tests/" + str(Time.get_ticks_usec())

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); push_error(message)

func read_state(s) -> Dictionary:
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(s.directory.path_join(s.session_id + ".state.json")))
	return value if value is Dictionary else {}

func rows(s) -> Array:
	var result: Array = []
	for suffix in [".jsonl.previous", ".jsonl"]:
		var path: String = s.directory.path_join(s.session_id + suffix)
		if not FileAccess.file_exists(path): continue
		for line in FileAccess.get_file_as_string(path).split("\n", false):
			var value: Variant = JSON.parse_string(line)
			check(value is Dictionary, "Each line is valid JSON")
			if value is Dictionary: result.append(value)
	return result

func run() -> void:
	var live = root.get_node("RuntimeDiagnostics").session
	check(live != null, "Autoload diagnostics enabled")
	var s = Session.new()
	s.heartbeat_ms = 100
	s.stall_ms = 300
	check(s.start(base + "/session", {"test": true}), "Start isolated session")
	s.pulse({"map": "test.map", "node": "n01", "tree_paused": true})
	var op: int = s.begin_operation("test.operation", {"node": "n02"})
	s.end_operation(op, "", {"result": "done"})
	var failed: int = s.begin_operation("test.failure", {})
	s.end_operation(failed, "expected_failure", {})
	# Deliberately block the main test thread: the independent writer must survive.
	OS.delay_msec(650)
	var stalled := read_state(s)
	check(stalled.context.map == "test.map", "Last map persists during main-thread stall")
	check(rows(s).any(func(r): return r.kind == "main_thread.stale"), "Writer detects blocked main thread")
	s.pulse({"map": "test.map", "node": "n02", "tree_paused": true})
	OS.delay_msec(150)
	s.close()
	var entries := rows(s)
	check(entries.any(func(r): return r.kind == "main_thread.resumed" and r.fields.get("peak_gap_ms", 0) >= s.stall_ms), "Recovery preserves the preceding stall duration")
	check(entries.any(func(r): return r.kind == "operation.end" and r.fields.operation == op and r.fields.elapsed_ms >= 0), "Operation correlation and duration")
	check(entries.any(func(r): return r.kind == "operation.failed" and r.fields.error == "expected_failure"), "Failure reason recorded")
	check(read_state(s).status == "closed", "Normal shutdown marked closed")
	check(read_state(s).active_operations.is_empty(), "Completed operations cleared")
	check(read_state(s).context.tree_paused, "Pause context does not imply a crash")

	var rotation = Session.new()
	rotation.file_limit = 4096
	check(rotation.start(base + "/rotation"), "Rotation session starts")
	for i in 220: rotation.record("stress", {"i": i, "message": "x".repeat(500)})
	rotation.close()
	check(rotation.snapshot().recent.size() == 150, "Recent operation ring bounded at 150")
	check(FileAccess.file_exists(rotation.directory.path_join(rotation.session_id + ".jsonl.previous")), "File rotates")
	for suffix in [".jsonl", ".jsonl.previous"]:
		var file := FileAccess.open(rotation.directory.path_join(rotation.session_id + suffix), FileAccess.READ)
		check(file != null and file.get_length() < 6000, "Each rotated file bounded")
	var before: int = rotation.snapshot().recent.size()
	rotation.record("after_close")
	check(rotation.snapshot().recent.size() == before, "Late callbacks ignored after close")

	var recovery_dir := base + "/recovery"
	DirAccess.make_dir_recursive_absolute(recovery_dir)
	var live_id := "2000-01-01T00-00-00-%d-1" % OS.get_process_id()
	var stale_id := "2000-02-01T00-00-00-2147483647-1"
	Session.write_json(recovery_dir.path_join(live_id+".state.json"), {"status":"running", "pid":OS.get_process_id(), "session":live_id})
	Session.write_json(recovery_dir.path_join(stale_id+".state.json"), {"status":"running", "pid":2147483647, "session":stale_id, "context":{"node":"last-node"}})
	for i in 12:
		var id := "2000-01-%02dT00-00-00-100-1" % (i+2)
		Session.write_json(recovery_dir.path_join(id+".state.json"), {"session":id,"status":"closed","pid":100})
	var protected_files := {}
	var invalid := "1999-01-01T00-00-00-100-1"
	for stem in ["00-notes", invalid, "1999-01-02T00-00-00-101-1"]:
		for suffix in [".state.json", ".state.json.tmp", ".jsonl", ".jsonl.previous"]:
			var name := recovery_dir.path_join(stem+suffix)
			var fields := {"session":stem, "status":"running","pid":100}
			if stem==invalid: fields.pid = {}
			Session.write_json(name,fields)
			protected_files[name] = FileAccess.get_sha256(name)
	var recovery = Session.new()
	check(recovery.start(recovery_dir), "Recovery session starts")
	recovery.close()
	for name in protected_files:
		check(FileAccess.file_exists(name) and FileAccess.get_sha256(name)==protected_files[name], "Unknown or malformed file untouched: "+name)
	check(FileAccess.file_exists(recovery_dir.path_join(live_id+".state.json")), "Other active sessions never pruned")
	check(Array(DirAccess.get_files_at(recovery_dir)).filter(func(p): return p.ends_with(".state.json") and not protected_files.has(recovery_dir.path_join(p))).size() == 10, "Managed session retention bounded")
	check(rows(recovery).any(func(r): return r.kind == "previous_session.unclean" and r.fields.session == stale_id), "Unclosed previous session identified")
	check(not rows(recovery).any(func(r): return r.kind == "previous_session.unclean" and r.fields.session == live_id), "Live parallel process not called crashed")

	var blocked := base + "/blocked"
	var file := FileAccess.open(blocked, FileAccess.WRITE)
	file.store_string("not a directory")
	file.close()
	var disabled = Session.new()
	check(not disabled.start(blocked + "/logs"), "Unavailable logging fails without changing gameplay")

	var save := base + "/isolated-save.json"
	check(SaveFile.write(save, {"value": 17}) == OK, "Instrumented save succeeds")
	check(SaveFile.read(save).value == 17, "Instrumented read keeps payload")
	check(SaveFile.read(base + "/missing.json").is_empty(), "Missing save behavior preserved")
	RuntimeTrace.detail("disabled_probe")
	push_warning("DIAGNOSTICS_TEST_EXPECTED_WARNING")
	var deadline := Time.get_ticks_msec() + 300
	while Time.get_ticks_msec() < deadline: await process_frame
	var live_rows := rows(live)
	check(live_rows.any(func(r): return r.kind == "engine.error" and "DIAGNOSTICS_TEST_EXPECTED_WARNING" in str(r.fields)), "Godot warning callback captured")
	check(live_rows.any(func(r): return r.kind == "operation.begin" and r.fields.operation_kind == "save.write"), "Save write boundary captured")
	check(not live_rows.any(func(r): return r.kind == "detail.disabled_probe"), "Detailed extension disabled by default")
	print("DIAGNOSTICS_TESTS: ", checks, " checks, ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)

