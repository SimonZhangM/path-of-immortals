extends Node
const Metadata = preload("res://scripts/entry/save_metadata.gd")
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
const WindowCloseGuard = preload("res://scripts/entry/window_close_guard.gd")
var elapsed := 0.0
var _last_resume_usec := 0
var session_id := -1
var close_guard: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	close_guard = WindowCloseGuard.new()
	add_child(close_guard)
	_connect_settings.call_deferred()

func _connect_settings() -> void:
	var settings := get_node_or_null("/root/GameSettings")
	if settings!=null and not settings.settings_changed.is_connected(_sync_preferences):
		settings.settings_changed.connect(_sync_preferences)
	_sync_preferences()

func _sync_preferences() -> void:
	Checkpoints.sync_preferences()

func _process(delta: float) -> void:
	if Metadata.loading: return
	if Metadata.active_path.is_empty():
		elapsed = 0.0
		session_id = -1
		Checkpoints.cancel_pending_quick()
		return
	if session_id!=Metadata.session_id:
		elapsed = 0.0
		session_id = Metadata.session_id
		_sync_preferences()
		Checkpoints.discard_stale_pending()
	if not Metadata.is_counting_time(): return
	delta = Metadata.foreground_delta(delta, _last_resume_usec)
	_last_resume_usec = Metadata.focus_resumed_usec
	if not Checkpoints.pending_quick.is_empty():
		var scene := get_tree().current_scene
		var paused: bool = get_tree().paused or (is_instance_valid(close_guard) and close_guard.is_confirm_open())
		if scene!=null:
			if scene.has_method("is_system_menu_open") and scene.is_system_menu_open(): paused = true
			if scene.has_method("is_save_browser_open") and scene.is_save_browser_open(): paused = true
		var safe: bool = scene!=null and scene.has_method("can_save_timed_checkpoint") and scene.can_save_timed_checkpoint()
		Checkpoints.retry_pending(0.0 if paused else delta,Metadata.active_path,safe and not paused)
	elapsed += delta
	if elapsed >= 30.0:
		elapsed = 0.0
		var error := Metadata.flush()
		if error != OK: push_warning("游戏时长暂未保存："+error_string(error))

func _exit_tree() -> void:
	Checkpoints.flush_pending(Metadata.active_path)
	Metadata.stop()
