extends RefCounted
## Small atomic JSON boundary shared by game saves and the slot index.
const SnapshotObserver = preload("res://scripts/entry/save_snapshot_observer.gd")

static func read(path: String) -> Dictionary:
	var op := RuntimeTrace.begin("save.read", {"file": path.get_file()})
	var result := _read_impl(path)
	RuntimeTrace.end(op, "" if not result.is_empty() else "missing_or_invalid", {"file": path.get_file()})
	return result

static func _read_impl(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path): return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return {}
	var value: Variant = JSON.parse_string(file.get_as_text())
	return value if value is Dictionary else {}

static func write(path: String, value: Dictionary) -> Error:
	var op := RuntimeTrace.begin("save.write", {"file": path.get_file()})
	var result := _write_impl(path, value)
	RuntimeTrace.end(op, "" if result == OK else error_string(result))
	if result == OK and value.has("board_id"): SnapshotObserver.notify(path, value)
	return result

static func _write_impl(path: String, value: Dictionary) -> Error:
	var file := FileAccess.open(path+".tmp", FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	file.store_string(JSON.stringify(value,"\t"))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK: return error
	var target := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path+".bak"):
			error = DirAccess.remove_absolute(target+".bak")
			if error != OK: return error
		error = DirAccess.rename_absolute(target,target+".bak")
		if error != OK: return error
	error = DirAccess.rename_absolute(target+".tmp",target)
	if error != OK and FileAccess.file_exists(path+".bak"):
		DirAccess.rename_absolute(target+".bak",target)
	return error
