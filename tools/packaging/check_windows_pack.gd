extends SceneTree
## Run externally against the exported PCK. Do not ship test scripts in the game.
const World = preload("res://scripts/map/world_map_catalog.gd")

const EXPECTED_MAIN_SCENE := "res://scenes/entry/start_menu.tscn"
const EXPECTED_USER_DIR := "苍澜界"
const TOOLTIP_THEME := "res://data/ui/global_tooltip_theme.tres"
const TOOLTIP_FONT := "res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf"
const TEST_DUMMY := "base.test.dummy"
const TRIAL_PUPPET := "base.enemy.shilianmukui"
const REQUIRED_RESOURCES := {
	"res://scenes/entry/start_menu.tscn": "PackedScene",
	"res://scenes/entry/character_preparation.tscn": "PackedScene",
	"res://scenes/maps/session_start.tscn": "PackedScene",
	TOOLTIP_THEME: "Theme",
	TOOLTIP_FONT: "FontFile",
	"res://assets/fonts/NotoColorEmoji-Regular.ttf": "FontFile",
	"res://assets/opening-qingshi.ogv": "VideoStream",
}
const EXCLUDED_FILES := [
	"res://data/enemies/test_dummy.json",
	"res://scenes/main/cultivation_preview.tscn",
	"res://scenes/maps/gathering_preview.tscn",
	"res://scripts/map/map_gathering_preview.gd",
]

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var config_error := _check_release_settings()
	if not config_error.is_empty():
		_fail(config_error)
		return
	var ui_error := _check_ui_and_entry_assets()
	if not ui_error.is_empty():
		_fail(ui_error)
		return
	var residue_error := _check_excluded_dev_files()
	if not residue_error.is_empty():
		_fail(residue_error)
		return
	var registry := ContentRegistry.new()
	if not registry.load_base_content():
		_fail(str(registry.errors))
		return
	var rules: Dictionary = MapLoadoutState.Achievements.catalog().get("enemy_rules", {})
	if registry.has_enemy(TEST_DUMMY) or rules.has(TEST_DUMMY):
		_fail("Dev enemy or achievement rule leaked into release pack: " + TEST_DUMMY)
		return
	if not registry.has_enemy(TRIAL_PUPPET) or not rules.has(TRIAL_PUPPET):
		_fail("Missing trial opponent or achievement rule: " + TRIAL_PUPPET)
		return
	var inventory := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	if not inventory.error.is_empty():
		_fail(inventory.error)
		return
	var world := World.new()
	if world.locations.is_empty():
		_fail("Missing world locations")
		return
	var event_count := 0
	for location: Dictionary in world.locations.values():
		var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(location.map_definition))
		if definition.id != location.map_id or not world._points_by_map.has(location.map_id):
			_fail("Invalid map registration: " + location.map_id)
			return
		var events := MapEventRegistry.new()
		var points := World.layout_points(definition.layout_scene)
		if points.is_empty():
			_fail("Missing authored map points: " + location.map_id)
			return
		var error := events.load_files(definition.event_files, points.keys())
		if not error.is_empty():
			_fail(location.map_id + ": " + error)
			return
		event_count += events.events.size()
		for event: Dictionary in events.events.values():
			if event.type == "encounter":
				error = registry.enemy_battle_error(event.enemy_id)
			elif event.type == "gathering" and event.item_id != "base.currency.spirit_stones" and not inventory.state.records.has(event.item_id):
				error = "Unknown gathering reward: " + event.item_id
			if not error.is_empty():
				_fail(event.id + ": " + error)
				return
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	print("PACK CHECK OK maps=", world.locations.size(), " events=", event_count, " version=", version)
	quit()

func _check_release_settings() -> String:
	var main_scene := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if main_scene != EXPECTED_MAIN_SCENE:
		return "Unexpected main_scene in pack: " + main_scene
	if not bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)):
		return "Expected application/config/use_custom_user_dir=true in pack"
	var user_dir := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if user_dir != EXPECTED_USER_DIR:
		return "Unexpected custom_user_dir_name in pack: " + user_dir
	var version := str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	if version.is_empty():
		return "Missing application/config/version in pack"
	var start_menu := _read_json_dict("res://data/ui/start_menu.json")
	if start_menu.is_empty() or str(start_menu.get("version", "")).strip_edges() != version:
		return "start_menu.json version does not match application/config/version: " + version
	return ""

func _check_ui_and_entry_assets() -> String:
	if ProjectSettings.get_setting("gui/theme/custom", "") != TOOLTIP_THEME:
		return "Missing or unexpected global tooltip theme in pack"
	for path: String in REQUIRED_RESOURCES:
		var type_hint: String = REQUIRED_RESOURCES[path]
		if not ResourceLoader.exists(path, type_hint):
			return "Missing required pack resource (%s): %s" % [type_hint, path]
		var loaded := ResourceLoader.load(path, type_hint)
		if loaded == null:
			return "Failed to load required pack resource (%s): %s" % [type_hint, path]
	var theme := load(TOOLTIP_THEME) as Theme
	if not theme.has_font("font", "TooltipLabel") or theme.get_font("font", "TooltipLabel") != load(TOOLTIP_FONT):
		return "Unexpected tooltip font in pack"
	var credits := _read_json_dict("res://data/ui/credits.json")
	if credits.is_empty() or not credits.get("creators") is Array or credits.creators.is_empty() or not credits.get("licenses") is Array or credits.licenses.is_empty():
		return "Invalid or missing credits.json"
	var settings_ui := _read_json_dict("res://data/ui/system_settings.json")
	if settings_ui.is_empty() or not settings_ui.get("tabs") is Array or settings_ui.tabs.is_empty():
		return "Invalid or missing system_settings.json"
	var help_manual := _read_json_dict("res://data/ui/help_manual.json")
	if help_manual.is_empty() or not help_manual.get("pages") is Array or help_manual.pages.is_empty():
		return "Invalid or missing help_manual.json"
	for page: Variant in help_manual.pages:
		if not page is Dictionary:
			return "Invalid help_manual.json page entry"
		var image_path := str(page.get("texture", ""))
		if image_path.is_empty() or not ResourceLoader.exists(image_path, "Texture2D"):
			return "Missing help manual page texture: " + image_path
	return ""

func _check_excluded_dev_files() -> String:
	for path: String in EXCLUDED_FILES:
		if FileAccess.file_exists(path) or ResourceLoader.exists(path):
			return "Excluded dev file leaked into release pack: " + path
	return ""

func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
