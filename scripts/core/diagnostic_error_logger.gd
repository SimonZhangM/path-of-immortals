extends Logger
var sink: RefCounted

func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	# Disk failures in diagnostics must never recursively generate more logs.
	var target := sink
	if target == null or target.io_failed or "diagnostic_" in file: return
	var traces: Array = []
	for trace in script_backtraces.slice(0, 4):
		var text := str(trace).left(2048)
		if "diagnostic_" in text: return
		traces.append(text)
	target.record("engine.error", {"function": function, "file": file, "line": line, "code": code, "message": rationale, "type": error_type, "backtraces": traces})

func _log_message(_message: String, _error: bool) -> void:
	pass # Ordinary console output stays in Godot's own log, without duplication.
