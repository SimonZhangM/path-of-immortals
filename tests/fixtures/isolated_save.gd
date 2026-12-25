extends RefCounted
## One process per suite. Never reuse an existing directory or default slot.
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const Background = preload("res://scripts/entry/start_menu_background_cycle.gd")

static func _session() -> String:
	var appdata := OS.get_environment("APPDATA").replace("\\", "/")
	var session := appdata.get_base_dir()
	if session.get_base_dir() != ProjectSettings.globalize_path("res://artifacts").replace("\\", "/"): return ""
	if not session.get_file().begins_with("test-session-") or appdata.get_file() != "APPDATA": return ""
	if not OS.get_user_data_dir().replace("\\", "/").begins_with(appdata + "/"): return ""
	return "res://artifacts/" + session.get_file()

static func begin() -> String:
	var base := _session()
	if base.is_empty(): base = "res://artifacts"
	var folder := base + "/test-slots-%d-%d/" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base)) != OK or DirAccess.make_dir_absolute(ProjectSettings.globalize_path(folder)) != OK:
		push_error("Cannot create isolated test save directory")
		return ""
	Slots.auto_path = folder + "auto.json"
	Session.index_path = folder + "session.json"
	Session.clear_selection()
	Background.state_path = folder + "background.cfg"
	preload("res://scripts/settings/game_settings.gd").settings_path = folder + "settings.json"
	return folder

static func menu_snapshot() -> Dictionary:
	var registry := ContentRegistry.new()
	if not registry.load_base_content():
		push_error(str(registry.errors))
		return {}
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	if not made.error.is_empty():
		push_error(made.error)
		return {}
	var raw: Dictionary = made.state.snapshot()
	raw.save_info = {"save_kind": "auto", "playtime_ms": 1234000, "playtime_complete": true}
	return raw

## Inspect user:// only when it belongs to our launcher. For a direct Godot
## invocation, use the first isolated profile as the untouched control.
static func protected_paths() -> Array[String]:
	var folder := "user://"
	if _session().is_empty():
		folder = begin()
		if folder.is_empty(): return []
	var paths: Array[String] = []
	for name in ["inventory_loadout.json", "quick_save.json", "live_session.json", "manual_save_02.json", "save_slots.json", "last_game_session.json"]:
		var path := folder.path_join(name)
		if folder != "user://":
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file == null: return []
			file.store_string('{"fixture":"untouched"}')
			file.close()
		paths.append(path)
	return paths
