extends RefCounted
## A UI preference shared by all slots of one character. It is independent of
## gameplay checkpoints, including the snapshot retained during a battle.
const File = preload("res://scripts/entry/save_file.gd")
const Settings = preload("res://scripts/settings/game_settings.gd")
var _path := ""
var _records := {}

func _init(id: String) -> void:
	if id.length() != 32 or not id.is_valid_hex_number(false): return
	_path = "user://guides_%s.json" % id
	_records = File.read(_path)
	if _records.is_empty(): _records = File.read(_path + ".bak")

func enabled() -> bool:
	return not _path.is_empty() and Settings.value("beginner_guides", true)

func available(key: String) -> bool:
	return not _records.has(key) and enabled()

func remember(key: String, reason := "learned") -> void:
	if key.is_empty() or _path.is_empty() or _records.get(key) == reason: return
	if _records.has(key) and reason != "learned": return
	_records[key] = reason
	if File.write_record(_path, _records) != OK:
		push_warning("无法保存新手导引记录，本次游玩仍然有效。")
