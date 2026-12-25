extends RefCounted
## Independent reference data. Missing inputs must stop the test before setup.

static func manifest(path: String, key: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not data is Dictionary or not data.get(key) is Array or data[key].is_empty():
		push_error("Missing or invalid test input: %s (expected %s)" % [path, key])
		return {}
	return data

static func player_metrics() -> Dictionary:
	# 2026-12-01 adoption sheets. foot_y is source foot Y minus crop top.
	const PATH := "res://tests/fixtures/player_metrics.json"
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	for gender in ["male", "female"]:
		for action in ["idle", "walk", "run", "level2_idle"]:
			var entry: Variant = data[gender].get(action) if data is Dictionary and data.get(gender) is Dictionary else null
			if not entry is Dictionary or typeof(entry.get("foot_y")) not in [TYPE_INT, TYPE_FLOAT] or typeof(entry.get("height")) not in [TYPE_INT, TYPE_FLOAT] or entry.height <= 0:
				push_error("Missing or invalid test input: %s (%s/%s)" % [PATH, gender, action])
				return {}
	return data
