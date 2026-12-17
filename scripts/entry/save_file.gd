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

static func encode_snapshot(value: Dictionary) -> String:
	var output := value
	var balance: Variant = value.get("spirit_stones")
	if balance is int and balance>MapLoadoutState.JSON_SAFE_STONES:
		output = value.duplicate()
		output.spirit_stones = str(balance)
	return JSON.stringify(output,"\t")

static func _stage(path: String, value: Dictionary) -> Error:
	var file := FileAccess.open(path+".tmp", FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	var stored := file.store_string(encode_snapshot(value))
	file.flush()
	var error := file.get_error()
	file.close()
	return ERR_FILE_CANT_WRITE if not stored and error == OK else error

static func _write_impl(path: String, value: Dictionary) -> Error:
	var target := ProjectSettings.globalize_path(path)
	var tmp := target+".tmp"
	var error := _stage(path, value)
	if error != OK:
		if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
		return error
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path+".bak"):
			error = DirAccess.remove_absolute(target+".bak")
			if error != OK:
				if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
				return error
		error = DirAccess.rename_absolute(target,target+".bak")
		if error != OK:
			if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
			return error
	error = DirAccess.rename_absolute(tmp,target)
	if error != OK:
		if FileAccess.file_exists(path+".bak"):
			DirAccess.rename_absolute(target+".bak",target)
		if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
	return error

## Stage the working file and all enabled arrival slots before publishing. Keep the old
## primaries and backups recoverable through every fallible rename.
static func write_arrival(working_path: String, working: Dictionary, snapshots: Dictionary) -> Error:
	var records := {working_path: working}
	records.merge(snapshots)
	var moves: Array[PackedStringArray] = []
	var cleanup: Array[String] = []
	var error := OK
	for path: String in records:
		error = _stage(path, records[path])
		var target := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(target + ".tmp"): cleanup.append(target + ".tmp")
		if error != OK: break
		if FileAccess.file_exists(target):
			var backup := target + ".bak"
			if FileAccess.file_exists(backup):
				var previous := backup + ".arrival-" + str(Time.get_ticks_usec())
				moves.append(PackedStringArray([backup, previous]))
				cleanup.append(previous)
			moves.append(PackedStringArray([target, backup]))
		moves.append(PackedStringArray([target + ".tmp", target]))
	var completed := 0
	if error == OK:
		for move in moves:
			error = DirAccess.rename_absolute(move[0], move[1])
			if error != OK: break
			completed += 1
	if error != OK:
		for index in range(completed - 1, -1, -1):
			var move := moves[index]
			var rollback := DirAccess.rename_absolute(move[1], move[0])
			if rollback != OK:
				push_error("无法还原转场存档，已保留恢复文件：" + move[1])
				return rollback
	for path in cleanup:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			push_warning("转场临时文件尚未清理：" + path)
	if error == OK:
		for path: String in snapshots:
			SnapshotObserver.notify(path, snapshots[path])
	return error
