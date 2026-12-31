extends Node
## Persisted player preferences (`user://settings.json`). UI edits a draft; only
## Apply commits gameplay and writes disk atomically. Missing or invalid fields fall
## back safely to defaults, and renderer settings never alter the simulation clock.
signal settings_changed
signal foreground_changed(focused: bool)
signal map_environment_changed(enabled: bool)
signal map_particles_changed(enabled: bool)
signal ui_particles_changed(enabled: bool)
signal battle_decorations_changed(enabled: bool)

const EFFECT_KEYS := ["map_environment", "map_particles", "ui_particles", "battle_decorations"]
const BOOLEAN_KEYS := [
	"dialogue_auto", "background_pause", "auto_save", "quick_save", "invert_zoom",
	"shortcut_hints", "beginner_guides", "background_mute", "custom_cursor", "cursor_glow"
] + EFFECT_KEYS

const DEFAULTS_PATH := "res://data/settings/defaults.json"
const SaveFile = preload("res://scripts/entry/save_file.gd")
const SETTINGS_SCHEMA := 1
# Keep the two existing numeric preferences. Never pass the mode ID to Engine.
const FPS_SMART := -1
const FRAME_HOLD_SECONDS := 3.0
const MIN_WINDOW := Vector2i(1280, 720)
const WINDOW_RESOLUTIONS: Array[Vector2i] = [
	MIN_WINDOW, Vector2i(1280, 800),
	Vector2i(1366, 768), Vector2i(1440, 900),
	Vector2i(1600, 900), Vector2i(1680, 1050),
	Vector2i(1920, 1080), Vector2i(1920, 1200),
	Vector2i(2560, 1440), Vector2i(2560, 1600),
	Vector2i(3840, 2160), Vector2i(3840, 2400)
]
static var settings_path := "user://settings.json"
const AUDIO_BUSES := {"volume_master": "Master", "volume_music": "Music", "volume_effects": "Effects"}
const PAGE_KEYS := {
	"game": ["dialogue_speed", "dialogue_auto", "battle_speed", "background_pause", "beginner_guides", "auto_save", "quick_save"],
	"controls": ["bindings", "invert_zoom", "shortcut_hints"],
	"display": ["display_mode", "resolution", "fps_limit"] + EFFECT_KEYS,
	"audio": ["volume_master", "volume_music", "volume_effects", "background_mute"],
	"other": ["custom_cursor", "cursor_size", "cursor_glow"]
}
const BINDING_CONTEXTS := [
	["map_character", "map_inventory", "map_techniques", "map_world_map", "map_tasks", "map_breakthrough", "map_task_tracker", "map_quick_save", "map_quick_load"],
	# The tracker remains interactive during quest dialogue.
	["map_task_tracker", "dialogue_continue"],
	# The inventory shortcut is also handled before battle pause/speed input.
	["map_inventory", "battle_pause", "speed_half", "speed_normal", "speed_double"]
]
const ACTION_NAMES := {
	"map_character": "打开角色",
	"map_quick_save": "地图快速存档",
	"map_quick_load": "读取快速存档",
	"map_tasks": "打开任务", "map_breakthrough": "打开突破", "map_task_tracker": "开关任务追踪",
	"map_inventory": "打开储物袋", "map_techniques": "打开功法", "map_world_map": "打开世界地图",
	"dialogue_continue": "继续对话", "battle_pause": "战斗暂停／继续", "speed_half": "战斗0.5倍速",
	"speed_normal": "战斗1倍速", "speed_double": "战斗2倍速"
}
static var _defaults: Dictionary = {}
static var _values: Dictionary = {}
static var _window_defaults_captured := false
var _base_gain: Dictionary = {}
var _focused := true
var _minimized := false
var _waiting_for_focus := false
var _windows_focus := false
var _focus_seen_last_frame := false
var _frame_hold: Timer
var _owns_pause := false
var _owns_mute := false
var _preview_active := false

static func _ensure_defaults() -> void:
	if not _defaults.is_empty(): return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFAULTS_PATH))
	_defaults = raw if raw is Dictionary else {}
	_defaults["display_mode"] = "borderless"
	_defaults["resolution"] = Vector2i(2560, 1440)
	for action: String in _defaults.get("bindings", {}):
		_defaults.bindings[action] = int(_defaults.bindings[action])
	if _defaults.bindings.dialogue_continue in [KEY_LEFT, KEY_RIGHT]:
		_defaults.bindings.dialogue_continue = KEY_SPACE
	_defaults["fps_limit"] = int(_defaults.get("fps_limit", 60))
	_values = _defaults.duplicate(true)

static func value(key: String, fallback: Variant = null) -> Variant:
	_ensure_defaults()
	var result: Variant = _values.get(key, fallback)
	return result.duplicate(true) if result is Dictionary or result is Array else result

# Connect a bound method once. Godot drops it with the effect owner. Explicit
# keys avoid restarting unrelated effects when e.g. the audio volume changes.
static func watch_effect(owner: Node, key: String, apply: Callable) -> void:
	if not owner.is_inside_tree():
		owner.ready.connect(watch_effect.bind(owner, key, apply), CONNECT_ONE_SHOT)
		return
	var service := owner.get_node_or_null("/root/GameSettings")
	if service != null:
		var event := Signal(service, key + "_changed")
		if not event.is_connected(apply): event.connect(apply)
	apply.call(value(key, true))

func _notify_changes(previous: Dictionary) -> void:
	for key: String in EFFECT_KEYS:
		if previous.get(key, true) != _values[key]:
			emit_signal(key + "_changed", _values[key])
	settings_changed.emit()

static func values_snapshot() -> Dictionary:
	_ensure_defaults()
	return _values.duplicate(true)

static func ensure_audio_buses() -> void:
	for bus_name: String in ["Music", "Effects"]:
		if AudioServer.get_bus_index(bus_name) >= 0: continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Check window mode before gameplay and save clocks process a frame.
	process_priority = -100
	_frame_hold = Timer.new()
	_frame_hold.one_shot = true
	_frame_hold.ignore_time_scale = true
	_frame_hold.wait_time = FRAME_HOLD_SECONDS
	_frame_hold.timeout.connect(_apply_frame_limit)
	add_child(_frame_hold)
	_ensure_defaults()
	ensure_audio_buses()
	if DisplayServer.get_name() != "headless":
		get_window().min_size = MIN_WINDOW
	_windows_focus = DisplayServer.get_name() == "Windows"
	if _windows_focus:
		get_window().dpi_changed.connect(_update_window_icon, CONNECT_DEFERRED)
		_update_window_icon()
	if not _window_defaults_captured:
		var window := get_window()
		var mode := "windowed" if window.mode in [Window.MODE_WINDOWED, Window.MODE_MAXIMIZED, Window.MODE_MINIMIZED] else "borderless"
		var dimensions := window.size
		if DisplayServer.get_name() == "headless":
			dimensions = Vector2i(int(ProjectSettings.get_setting("display/window/size/window_width_override", 2560)), int(ProjectSettings.get_setting("display/window/size/window_height_override", 1440)))
			mode = "borderless" if int(ProjectSettings.get_setting("display/window/size/mode", 3)) >= 3 else "windowed"
		if mode == "windowed":
			var sizes := available_resolutions()
			if not sizes.has(dimensions): dimensions = sizes.back()
		_defaults.display_mode = mode
		_defaults.resolution = dimensions
		_values.display_mode = mode
		_values.resolution = dimensions
		_window_defaults_captured = true
	for key: String in AUDIO_BUSES:
		_base_gain[key] = AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(AUDIO_BUSES[key]))
	load_persisted(settings_path, false)
	_apply_bindings(_values.bindings)
	_apply_frame_limit()
	_apply_audio(_values)
	if _display_out_of_sync():
		_apply_display()
	# The project manager can create the main window before Windows activates it.
	# This initial sample gates playtime only. A real focus-out pauses gameplay.
	var headless := DisplayServer.get_name() == "headless"
	set_process(not headless)
	if not headless and get_window().mode == Window.MODE_MINIMIZED:
		_sync_window_mode(true)
	else:
		_waiting_for_focus = not headless and not get_window().has_focus()
		preload("res://scripts/entry/save_metadata.gd").set_application_focus(not _waiting_for_focus)

static func serialize_values(values: Dictionary) -> Dictionary:
	var out := {"schema": SETTINGS_SCHEMA}
	for keys: Array in PAGE_KEYS.values():
		for key: String in keys:
			if not values.has(key): continue
			var item: Variant = values[key]
			if key == "resolution" and item is Vector2i:
				out[key] = [item.x, item.y]
			elif key == "bindings" and item is Dictionary:
				var serialized_bindings := {}
				for action: String in ACTION_NAMES:
					if item.has(action): serialized_bindings[action] = int(item[action])
				out[key] = serialized_bindings
			else:
				out[key] = item.duplicate(true) if item is Dictionary or item is Array else item
	return out

func _deserialize_values(raw: Dictionary) -> Dictionary:
	_ensure_defaults()
	var loaded := _defaults.duplicate(true)
	for key: String in BOOLEAN_KEYS:
		if raw.get(key) is bool: loaded[key] = raw[key]
	if raw.get("dialogue_speed") is String and raw.dialogue_speed in ["slow", "medium", "fast", "instant"]:
		loaded.dialogue_speed = raw.dialogue_speed
	if raw.get("cursor_size") is String and raw.cursor_size in ["normal", "medium", "large"]:
		loaded.cursor_size = raw.cursor_size
	if _number(raw.get("battle_speed")) and float(raw.battle_speed) in [0.5, 1.0, 2.0]:
		loaded.battle_speed = float(raw.battle_speed)
	if _valid_frame_mode(raw.get("fps_limit")):
		loaded.fps_limit = int(raw.fps_limit)
	for key: String in AUDIO_BUSES:
		if _number(raw.get(key)) and is_finite(float(raw[key])) and float(raw[key]) >= 0.0 and float(raw[key]) <= 1.0:
			loaded[key] = float(raw[key])
	if raw.get("display_mode") is String and raw.display_mode in ["windowed", "borderless"]:
		loaded.display_mode = raw.display_mode
	var raw_res: Variant = raw.get("resolution")
	if raw_res is Array and raw_res.size() == 2:
		# Check both components before Vector2i narrows them to signed 32-bit.
		if _whole_in_range(raw_res[0], 1280, 0x7fffffff) and _whole_in_range(raw_res[1], 720, 0x7fffffff):
			loaded.resolution = Vector2i(int(raw_res[0]), int(raw_res[1]))
	if loaded.display_mode == "borderless":
		loaded.resolution = native_resolution()
	else:
		var candidates := available_resolutions()
		if not candidates.has(loaded.resolution) and not candidates.is_empty():
			loaded.resolution = candidates.back()
	if raw.get("bindings") is Dictionary:
		loaded.bindings = _restore_bindings(raw.bindings)
	return loaded

static func _restore_bindings(raw: Dictionary) -> Dictionary:
	var restored: Dictionary = _defaults.bindings.duplicate()
	for action: String in ACTION_NAMES:
		if raw.has(action) and _binding_error(action, raw[action]).is_empty():
			restored[action] = int(raw[action])
	# Reset a whole collision group together. A restored default may collide
	# with another custom key, but each pass can only remove custom bindings.
	for _pass in ACTION_NAMES.size():
		var conflicts := _binding_conflicts(restored)
		if conflicts.is_empty(): break
		for action: String in conflicts:
			restored[action] = _defaults.bindings[action]
	return restored if validate_bindings(restored).is_empty() else _defaults.bindings.duplicate()

static func _read_settings_file(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path): return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
		return {}
	return parser.data

func load_persisted(path := "", emit_change := true) -> bool:
	_ensure_defaults()
	var target := settings_path if path.is_empty() else path
	var raw: Dictionary = _read_settings_file(target)
	if raw.is_empty() and not target.is_empty() and FileAccess.file_exists(target + ".bak"):
		raw = _read_settings_file(target + ".bak")
	var loaded_from_disk := not raw.is_empty()
	var previous := _values
	_values = _deserialize_values(raw) if loaded_from_disk else _defaults.duplicate(true)
	if emit_change:
		_apply_bindings(_values.bindings)
		_apply_frame_limit()
		if _display_out_of_sync():
			_apply_display()
		_preview_active = false
		_apply_audio(_values)
		_update_focus_effects()
		_notify_changes(previous)
	return loaded_from_disk

func _update_window_icon() -> void:
	# Windows uses a 32 px large icon at 96 DPI. Prefilter before the native resize.
	var dpi := DisplayServer.screen_get_dpi(get_window().current_screen)
	var pixels := roundi(32.0 * dpi / 96.0) if dpi > 0 else 32
	var texture := load(ProjectSettings.get_setting("application/config/icon")) as Texture2D
	if texture == null: return
	DisplayServer.set_icon(_resize_window_icon(texture.get_image(), pixels))

static func _resize_window_icon(icon: Image, pixels: int) -> Image:
	# Keep transparent pixels from darkening the gold rim during downsampling.
	icon.premultiply_alpha()
	icon.resize(pixels, pixels, Image.INTERPOLATE_LANCZOS)
	var result := icon.duplicate() as Image
	for y in pixels:
		for x in pixels:
			var color := icon.get_pixel(x, y)
			if color.a == 0.0 or color.a == 1.0: continue
			# Soften only the contour, then restore straight alpha for Windows.
			var neighbors := icon.get_pixel(maxi(x - 1, 0), y) + icon.get_pixel(mini(x + 1, pixels - 1), y)
			neighbors += icon.get_pixel(x, maxi(y - 1, 0)) + icon.get_pixel(x, mini(y + 1, pixels - 1))
			color = (color * 4.0 + neighbors) / 8.0
			var edge := Color(color.r / color.a, color.g / color.a, color.b / color.a, color.a)
			result.set_pixel(x, y, edge if color.a > 0.02 else Color.TRANSPARENT)
	return result

func _process(_delta: float) -> void:
	# Windows can keep or even grant focus while minimizing, with no focus-out.
	var window := get_window()
	var minimized := window.mode == Window.MODE_MINIMIZED
	if minimized != _minimized:
		_sync_window_mode(minimized)
	if minimized: return
	if _windows_focus:
		_sample_window_focus(window.has_focus())
	elif _waiting_for_focus and window.has_focus():
		_resume_window.call_deferred()

func _sample_window_focus(has_focus: bool) -> void:
	# WM_ACTIVATE and WM_ACTIVATEAPP can arrive in different frames. Only
	# re-arm after observing the window unfocused or receiving a real focus-in.
	if not has_focus:
		if _focused and not _waiting_for_focus:
			set_application_focus(false)
		_waiting_for_focus = true
		_focus_seen_last_frame = false
		return
	if not _waiting_for_focus: return
	# Let one foreground frame finish before releasing pause and mute. Never
	# require a draw signal to resume: Windows may skip drawing an occluded frame.
	if not _focus_seen_last_frame:
		_focus_seen_last_frame = true
		RuntimeTrace.event("window.resume_pending", {"paused": get_tree().paused, "muted": AudioServer.is_bus_mute(0)})
		return
	_resume_window.call_deferred()

func _sync_window_mode(minimized: bool) -> void:
	_minimized = minimized
	_focus_seen_last_frame = false
	_waiting_for_focus = not minimized
	if minimized: _apply_focus(false)

func _resume_window() -> void:
	if not is_inside_tree() or not _waiting_for_focus or _minimized: return
	if _windows_focus and not _focus_seen_last_frame: return
	var window := get_window()
	if window.mode != Window.MODE_MINIMIZED and window.has_focus():
		set_application_focus(true)

static func _valid_frame_mode(mode: Variant) -> bool:
	return _number(mode) and float(mode) in [float(FPS_SMART), 30.0, 60.0]

# Visible motion renews a single real-time timer. No per-frame settings writes.
func request_smooth_frames() -> void:
	if not _focused or _values.fps_limit != FPS_SMART: return
	var was_idle := _frame_hold.is_stopped()
	_frame_hold.start()
	if was_idle: _apply_frame_limit()

func _apply_frame_limit() -> void:
	var cap := int(_values.fps_limit)
	if cap == FPS_SMART:
		cap = 30 if _frame_hold.is_stopped() else 60
		if not _focused: cap = 15
	else:
		_frame_hold.stop()
	if Engine.max_fps != cap: Engine.max_fps = cap

func defaults_for_page(page: String) -> Dictionary:
	_ensure_defaults()
	var result := {}
	for key: String in PAGE_KEYS.get(page, []):
		var item: Variant = _defaults[key]
		result[key] = item.duplicate(true) if item is Dictionary or item is Array else item
	return result

func available_resolutions() -> Array:
	var maximum := Vector2i(2560, 1440)
	if DisplayServer.get_name() != "headless":
		maximum = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size
		# Leave room for the OS title bar and border in windowed mode.
		maximum -= Vector2i(24, 56)
	var result: Array = []
	for candidate: Vector2i in WINDOW_RESOLUTIONS:
		if candidate.x <= maximum.x and candidate.y <= maximum.y: result.append(candidate)
	# A resized or maximized client area is transient, never a new preset.
	if result.is_empty(): result.append(MIN_WINDOW)
	return result

func native_resolution() -> Vector2i:
	if DisplayServer.get_name() == "headless": return Vector2i(_defaults.resolution)
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())

func validate_values(draft: Dictionary) -> String:
	var combined := values_snapshot()
	for key: Variant in draft:
		if not combined.has(key): return "未知设置项。"
		combined[key] = draft[key]
	for key: String in BOOLEAN_KEYS:
		if not combined[key] is bool: return "设置开关值无效。"
	if combined.dialogue_speed not in ["slow", "medium", "fast", "instant"]: return "对话速度无效。"
	if combined.cursor_size not in ["normal", "medium", "large"]: return "指针大小无效。"
	if not _number(combined.battle_speed) or float(combined.battle_speed) not in [0.5, 1.0, 2.0]: return "战斗倍速无效。"
	if not _valid_frame_mode(combined.fps_limit): return "请选择30帧、60帧或智能帧率。"
	for key: String in AUDIO_BUSES:
		if not _number(combined[key]) or not is_finite(float(combined[key])) or float(combined[key]) < 0.0 or float(combined[key]) > 1.0:
			return "音量必须在0%至100%之间。"
	if combined.display_mode not in ["windowed", "borderless"]: return "显示模式无效。"
	if not combined.resolution is Vector2i: return "分辨率无效。"
	if combined.resolution.x < MIN_WINDOW.x or combined.resolution.y < MIN_WINDOW.y:
		# A small screen may still use its own native size in fullscreen.
		if combined.display_mode != "borderless" or combined.resolution != native_resolution(): return "分辨率无效。"
	if combined.display_mode == "windowed" and not available_resolutions().has(combined.resolution): return "该窗口分辨率超出当前显示器可用范围。"
	return validate_bindings(combined.bindings)

static func _number(item: Variant) -> bool:
	return item is int or item is float

static func _whole_in_range(value: Variant, minimum: int, maximum: int) -> bool:
	return _number(value) and is_finite(value) and value >= minimum and value <= maximum and int(value) == value

static func _binding_error(action: String, raw: Variant) -> String:
	if not _whole_in_range(raw, KEY_SPACE, KEY_CODE_MASK): return "按键值无效。"
	var key := int(raw)
	if key in [KEY_ESCAPE, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
		return "请选择一个有效按键，Esc保留用于返回。"
	if action == "dialogue_continue" and key in [KEY_LEFT, KEY_RIGHT]:
		return "左右方向键用于切换话题，请为继续对话选择其他按键。"
	# Godot 4.7 formats unknown codes as Unicode, even in gaps between
	# special keys. Only named keys are valid physical bindings.
	if key <= KEY_SECTION:
		if OS.find_keycode_from_string(OS.get_keycode_string(key)) == key: return ""
	elif (key >= KEY_TAB and key <= KEY_F35) or key in [KEY_MENU, KEY_HYPER, KEY_HELP] \
			or (key >= KEY_BACK and key <= KEY_VOLUMEUP) or (key >= KEY_MEDIAPLAY and key <= KEY_JIS_KANA) \
			or (key >= KEY_KP_MULTIPLY and key <= KEY_KP_9):
		return ""
	return "按键值无效。"

static func _binding_conflicts(bindings: Dictionary) -> Array[String]:
	var conflicts: Array[String] = []
	for context: Array in BINDING_CONTEXTS:
		var used := {}
		for action: String in context:
			var key := int(bindings[action])
			if used.has(key):
				if not conflicts.has(used[key]): conflicts.append(used[key])
				if not conflicts.has(action): conflicts.append(action)
			else:
				used[key] = action
	return conflicts

static func validate_bindings(bindings: Variant) -> String:
	if not bindings is Dictionary or bindings.size() != ACTION_NAMES.size(): return "按键列表不完整。"
	for action: String in ACTION_NAMES:
		var error := _binding_error(action, bindings.get(action))
		if not error.is_empty(): return error
	var conflicts := _binding_conflicts(bindings)
	if not conflicts.is_empty():
		return "按键冲突：%s与%s使用同一个键。" % [ACTION_NAMES[conflicts[0]], ACTION_NAMES[conflicts[1]]]
	return ""

func apply_values(draft: Dictionary, persist := true) -> String:
	var error := validate_values(draft)
	if not error.is_empty(): return error
	var updated := values_snapshot()
	for key: Variant in draft: updated[key] = draft[key].duplicate(true) if draft[key] is Dictionary or draft[key] is Array else draft[key]
	updated.fps_limit = int(updated.fps_limit)
	for action: String in ACTION_NAMES: updated.bindings[action] = int(updated.bindings[action])
	if updated.display_mode == "borderless": updated.resolution = native_resolution()
	if persist and not settings_path.is_empty():
		var dir_err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(settings_path).get_base_dir())
		if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
			return "设置保存失败，请检查用户目录写入权限。"
		if SaveFile.write(settings_path, serialize_values(updated)) != OK:
			return "设置保存失败，请检查用户目录写入权限。"
	var previous := _values
	_values = updated
	_apply_bindings(_values.bindings)
	_apply_frame_limit()
	if (draft.has("resolution") or draft.has("display_mode")) and _display_out_of_sync():
		_apply_display()
	_preview_active = false
	_apply_audio(_values)
	_update_focus_effects()
	_notify_changes(previous)
	return ""

func _apply_bindings(bindings: Dictionary) -> void:
	for action: String in ACTION_NAMES:
		if not InputMap.has_action(action): InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var event := InputEventKey.new()
		event.physical_keycode = int(bindings[action])
		InputMap.action_add_event(action, event)

func _display_out_of_sync() -> bool:
	if DisplayServer.get_name() == "headless": return false
	var window := get_window()
	if _values.display_mode == "borderless":
		return window.mode != Window.MODE_FULLSCREEN
	return window.mode != Window.MODE_WINDOWED or window.borderless or window.size != _values.resolution

func _apply_display() -> void:
	if DisplayServer.get_name() == "headless": return
	var window := get_window()
	if _values.display_mode == "borderless":
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		window.borderless = false
		window.size = _values.resolution
		var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		window.position = usable.position + (usable.size - window.size) / 2

func preview_audio(draft: Dictionary) -> void:
	var preview := values_snapshot()
	for key: String in AUDIO_BUSES:
		if draft.has(key) and _number(draft[key]) and is_finite(float(draft[key])):
			preview[key] = clampf(float(draft[key]), 0.0, 1.0)
	_preview_active = true
	_apply_audio(preview)

func cancel_preview() -> void:
	if not _preview_active: return
	_preview_active = false
	_apply_audio(_values)

func _apply_audio(values: Dictionary) -> void:
	ensure_audio_buses()
	for key: String in AUDIO_BUSES:
		var index := AudioServer.get_bus_index(AUDIO_BUSES[key])
		if index >= 0:
			AudioServer.set_bus_volume_linear(index, float(_base_gain.get(key, 1.0)) * float(values[key]))

func _notification(what: int) -> void:
	if not is_inside_tree() or _base_gain.is_empty(): return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: set_application_focus(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or (_windows_focus and what == NOTIFICATION_WM_WINDOW_FOCUS_IN):
		# Windows may send focus-in before updating the minimized flag.
		# Sample both together before allowing the next gameplay frame.
		if DisplayServer.get_name() == "headless":
			set_application_focus(true)
		else:
			_waiting_for_focus = true

func set_application_focus(focused: bool) -> void:
	_waiting_for_focus = false
	_focus_seen_last_frame = false
	# A focus event may precede the next mode sample. Never resume a minimized window.
	if DisplayServer.get_name() != "headless" and is_inside_tree() and get_window().mode == Window.MODE_MINIMIZED:
		_minimized = true
	_apply_focus(focused and not _minimized)

func is_foreground() -> bool:
	return _focused

func _apply_focus(focused: bool) -> void:
	var changed := _focused != focused
	_focused = focused
	_apply_frame_limit()
	preload("res://scripts/entry/save_metadata.gd").set_application_focus(focused)
	_update_focus_effects()
	if changed:
		if is_inside_tree():
			RuntimeTrace.event("window.applied", {"focused": focused, "paused": get_tree().paused, "muted": AudioServer.is_bus_mute(0), "minimized": _minimized})
		foreground_changed.emit(focused)

func _update_focus_effects() -> void:
	var tree := get_tree() if is_inside_tree() else null
	var should_pause: bool = not _focused and bool(value("background_pause", true))
	if tree != null:
		if should_pause and not _owns_pause and not tree.paused:
			_owns_pause = true
			tree.paused = true
		elif not should_pause and _owns_pause:
			_owns_pause = false
			tree.paused = false
	var should_mute: bool = not _focused and bool(value("background_mute", true))
	if should_mute and not _owns_mute and not AudioServer.is_bus_mute(0):
		_owns_mute = true
		AudioServer.set_bus_mute(0, true)
	elif not should_mute and _owns_mute:
		_owns_mute = false
		AudioServer.set_bus_mute(0, false)

func _exit_tree() -> void:
	if _owns_pause and is_inside_tree(): get_tree().paused = false
	_owns_pause = false
	if _owns_mute: AudioServer.set_bus_mute(0, false)
	_owns_mute = false
