extends Node
const Session = preload("res://scripts/core/diagnostic_session.gd")
const ErrorLogger = preload("res://scripts/core/diagnostic_error_logger.gd")
var session: RefCounted
var error_logger: Logger
var _next_sample := 0
var _last_scene := ""
var _last_paused := false
var _reported_io_failure := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Test tools can explicitly disable or isolate diagnostics without changing saves.
	if "--diagnostics-off" in OS.get_cmdline_user_args(): return
	session = Session.new()
	var fingerprints := {}
	for path in ["res://project.godot", "res://scripts/map/map_screen.gd", "res://scripts/core/game_manager.gd", "res://scripts/simulation/battle_simulation.gd"]:
		if FileAccess.file_exists(path): fingerprints[path.get_file()] = FileAccess.get_sha256(path)
	if not session.start("user://logs/diagnostics", {"engine": Engine.get_version_info().string, "build": ProjectSettings.get_setting("application/config/version", "development"), "key_code_sha256": fingerprints, "os": OS.get_name(), "renderer": RenderingServer.get_current_rendering_method(), "adapter": RenderingServer.get_video_adapter_name(), "mode": "medium", "schema": 1}):
		session = null
		push_warning("运行诊断日志无法开启；游戏仍可继续。")
		return
	RuntimeTrace.session = session
	error_logger = ErrorLogger.new()
	error_logger.sink = session
	OS.add_logger(error_logger)
	print("[DIAGNOSTICS] " + ProjectSettings.globalize_path("user://logs/diagnostics") + " / " + session.session_id)

func _process(_delta: float) -> void:
	if session == null: return
	var now := Time.get_ticks_msec()
	if now < _next_sample: return
	_next_sample = now + 1000
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if is_instance_valid(scene) else ""
	var context := {"scene": path, "tree_paused": get_tree().paused, "focused": get_window().has_focus()}
	if is_instance_valid(scene) and scene.has_method("diagnostic_context"):
		context.merge(scene.diagnostic_context())
	var overlay := get_tree().root.get_node_or_null("GameLoadingOverlay")
	if is_instance_valid(overlay): context["loading_progress"] = overlay.get("progress")
	var managers := get_tree().get_nodes_in_group("diagnostic_battle")
	if not managers.is_empty() and is_instance_valid(managers[0]) and managers[0].has_method("diagnostic_context"):
		context["battle"] = managers[0].diagnostic_context()
	if path != _last_scene:
		RuntimeTrace.event("scene.changed", {"from": _last_scene, "to": path})
		_last_scene = path
	if get_tree().paused != _last_paused:
		_last_paused = get_tree().paused
		RuntimeTrace.event("pause.changed", {"paused": _last_paused})
	session.pulse(context)
	if session.io_failed and not _reported_io_failure:
		_reported_io_failure = true
		push_warning("运行诊断日志写入失败；已停止落盘，游戏仍可继续。")

func _notification(what: int) -> void:
	if session == null or what not in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]: return
	var focused := what == NOTIFICATION_APPLICATION_FOCUS_IN
	RuntimeTrace.event("window.focus", {"focused": focused})
	# Bound the trace to the first draw after activation, even if the next
	# one-second heartbeat never arrives. A quick switch away cancels it.
	if RenderingServer.frame_pre_draw.is_connected(_focus_draw_begin):
		RenderingServer.frame_pre_draw.disconnect(_focus_draw_begin)
	if RenderingServer.frame_post_draw.is_connected(_focus_draw_end):
		RenderingServer.frame_post_draw.disconnect(_focus_draw_end)
	if focused and DisplayServer.get_name() != "headless":
		RenderingServer.frame_pre_draw.connect(_focus_draw_begin, CONNECT_ONE_SHOT)
		RenderingServer.frame_post_draw.connect(_focus_draw_end, CONNECT_ONE_SHOT)

func _focus_draw_begin() -> void:
	RuntimeTrace.event("window.draw_begin", {"driver": RenderingServer.get_current_rendering_driver_name(), "vsync": DisplayServer.window_get_vsync_mode()})

func _focus_draw_end() -> void:
	RuntimeTrace.event("window.draw_end")

func _exit_tree() -> void:
	if error_logger != null:
		OS.remove_logger(error_logger)
		error_logger.sink = null
	RuntimeTrace.session = null
	if session != null: session.close()
	error_logger = null
	session = null
