extends RefCounted
## Visible snapshots are independent from the transactional live session.
const Files = preload("res://scripts/entry/save_file.gd")
const TECHNIQUE_VIEW_SUFFIX := ".technique-view.cfg"
const AUTO_PATH := "user://inventory_loadout.json"
static var auto_path := AUTO_PATH

static func quick_path() -> String:
	return auto_path.get_base_dir().path_join("quick_save.json")

static func working_path() -> String:
	return auto_path.get_base_dir().path_join("live_session.json")

static func normalized_path(path: String) -> String:
	if path.is_empty(): return ""
	return ProjectSettings.globalize_path(path).replace("\\","/").simplify_path()

static func same_path(first: String, second: String) -> bool:
	if first.is_empty() or second.is_empty(): return false
	var a := normalized_path(first)
	var b := normalized_path(second)
	return a.nocasecmp_to(b) == 0 if OS.get_name() == "Windows" else a == b

static func is_quick(path: String) -> bool:
	return same_path(path,quick_path())

static func is_working(path: String) -> bool:
	return same_path(path,working_path())

static func is_system(path: String) -> bool:
	return is_auto(path) or is_quick(path)

static func is_snapshot(path: String) -> bool:
	return is_system(path) or is_manual(path)

static func is_auto(path: String) -> bool:
	return same_path(path,auto_path)

static func is_manual(path: String) -> bool:
	if path.is_empty() or is_system(path) or is_working(path): return false
	var source := path if FileAccess.file_exists(path) else path+".bak"
	if not FileAccess.file_exists(source): return false
	var info: Variant = Files.read(source).get("save_info",{})
	return info is Dictionary and info.get("save_kind","")=="manual"
