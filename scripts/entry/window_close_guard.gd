extends Node
## Handles OS window close requests (X button / Alt+F4) safely across scenes.
const MapScene = preload("res://scripts/map/map_scene_loader.gd")
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
const Metadata = preload("res://scripts/entry/save_metadata.gd")
const SaveSession = preload("res://scripts/entry/game_save_session.gd")

signal _recovery_answered(leave: bool)

const Recovery = preload("res://scripts/entry/quick_save_recovery.gd")
const Operations = preload("res://scripts/entry/save_operations.gd")
const Catalog = preload("res://scripts/entry/save_catalog.gd")
var _recovery: Recovery
var _layer: CanvasLayer
var _dialog: MapExitDialog
var _quitting := false
var _pending_save_path := ""
var _paused_map: Node = null
var _waiting_for_transition := false
var _suspended_modes := {}
var _previous_focus: Control

func _ready() -> void:
	name = "WindowCloseGuard"
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().set_auto_accept_quit(false)

func is_confirm_open() -> bool:
	return (is_instance_valid(_dialog) and _dialog.visible) or _recovering()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		handle_close_request()

func _input(event: InputEvent) -> void:
	if _recovering():
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			if event.pressed: _answer_recovery(false)
		else:
			_recovery.handle_confirmation_input(event)
	elif is_confirm_open():
		_dialog.handle_confirmation_input(event)

func handle_close_request() -> void:
	if _quitting or _waiting_for_transition or is_confirm_open():
		return
	# A confirmed journey owns its arrival transaction. Ask on the scene that
	# actually survives, even if that scene would normally allow silent exit.
	var in_transition := _transition_pending()
	if in_transition:
		_waiting_for_transition = true
		while _transition_pending():
			await get_tree().process_frame
		_waiting_for_transition = false
	var scene := get_tree().current_scene
	var battle_ui := _find_battle_ui(scene)
	if battle_ui != null:
		battle_ui.request_window_close()
		return
	if _is_map_screen(scene):
		if in_transition:
			_show_confirm(scene, scene.inventory_save_path, "确定要退出游戏吗？", "", "")
		else:
			_handle_map_close(scene)
		return
	if in_transition: return # An unrelated scene replaced the whole transition.
	if scene != null and scene.has_method("cancel_loading"):
		scene.cancel_loading()
	_quit_cleanly("")

func _transition_pending() -> bool:
	var presentation := get_node_or_null("/root/MapPresentation")
	if presentation != null and presentation.transitioning: return true
	# The exit button defers travel by one frame to finish its input callback.
	var scene := get_tree().current_scene
	return _is_map_screen(scene) and scene.get("transfer_queued") == true

func _find_battle_ui(scene: Node) -> Node:
	if scene == null:
		return null
	if scene.has_method("request_window_close"):
		return scene
	var child := scene.get_node_or_null("MainUI")
	if child != null and child.has_method("request_window_close"):
		return child
	return null

func _is_map_screen(scene: Node) -> bool:
	return scene != null and scene.has_method("can_save_timed_checkpoint") and scene.has_method("_save_loadout")

func _can_silent_save_map(map: Node) -> bool:
	var presentation := get_node_or_null("/root/MapPresentation")
	if presentation != null and presentation.get("transitioning"):
		return false
	if map.has_method("is_changing_realm") and map.is_changing_realm():
		return false
	if map.event_state == null or map.event_state.is_active():
		return false
	if map.has_method("_has_visible_modal_dialog") and map._has_visible_modal_dialog():
		return false
	if map.has_method("is_breakthrough_open") and map.is_breakthrough_open():
		return false
	if map.has_method("is_save_browser_open") and map.is_save_browser_open():
		return false
	if map.has_method("is_exit_open") and map.is_exit_open():
		return false
	if map.has_method("is_system_menu_open") and map.is_system_menu_open():
		var ctrl = map.get("system_menu_controller")
		if ctrl != null and is_instance_valid(ctrl.get("settings")):
			return false
	return true

func _handle_map_close(map: Node) -> void:
	if not String(map.get("startup_error")).is_empty() or map.get("loadout") == null:
		_quit_cleanly("")
		return
	if map.has_method("is_system_menu_open") and map.is_system_menu_open():
		var ctrl = map.get("system_menu_controller")
		if ctrl != null and is_instance_valid(ctrl.get("menu")) and ctrl.menu.get("busy"):
			return
	var save_path := String(map.get("inventory_save_path"))
	if _can_silent_save_map(map):
		_quitting = true
		var error: String = map._save_loadout(true)
		if error.is_empty() and SaveSession.remember(save_path) != OK:
			error = "续玩记录保存失败。"
		if error.is_empty():
			_quit_cleanly(save_path)
			return
		_quitting = false
		_show_confirm(map, save_path, "保存失败，仍要退出吗？", "", error)
		return
	_show_confirm(map, save_path, "确定要退出游戏吗？", "当前交互尚未完成，进度可能丢失", "")

func _show_confirm(map: Node, save_path: String, heading_text: String, note: String, error_text: String) -> void:
	_pause_map(map, save_path)
	_dialog.present_confirmation(heading_text, note)
	_dialog.confirm_button.get_node("Caption").text = "退出游戏"
	_dialog.cancel_button.get_node("Caption").text = "取消"
	if not error_text.is_empty():
		_dialog.show_error(error_text)

func _pause_map(map: Node, save_path: String) -> void:
	_pending_save_path = save_path
	_paused_map = map
	# The map receives _input before this autoload. Suspend its whole branch
	# without altering the simulation's pause flags, saving, or pausing the tree.
	_previous_focus = get_viewport().gui_get_focus_owner()
	if is_instance_valid(_previous_focus): _previous_focus.release_focus()
	if map is Control:
		ItemTooltipHost.for_control(map).dismiss()
	if map.has_method("_end_drag"): map._end_drag()
	_suspend(map)
	var controller = map.get("system_menu_controller")
	if is_instance_valid(controller) and is_instance_valid(controller.settings):
		_suspend(controller.settings) # Settings normally processes even when paused.
	map.tree_exiting.connect(_forget_map, CONNECT_ONE_SHOT)
	_ensure_dialog()

func _recovering() -> bool:
	return is_instance_valid(_recovery) and _recovery.visible

# Shared by window close, system-menu Quit and Return to title. A false flush
# alone also means "nothing queued", which must never open the warning.
func confirm_pending(map: Node, to_menu: bool) -> bool:
	if _recovering(): return false
	var path: String = map.inventory_save_path
	if not Checkpoints.has_pending_for(path) or Checkpoints.flush_pending(path): return true
	if not is_instance_valid(_paused_map): _pause_map(map, path)
	_dialog.hide()
	if not is_instance_valid(_recovery):
		_recovery = Recovery.new()
		_layer.add_child(_recovery)
		_recovery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_recovery.cancelled.connect(_answer_recovery.bind(false))
		_recovery.confirmed.connect(_answer_recovery.bind(true))
		_recovery.retry_requested.connect(_retry_quick)
		_recovery.archive_requested.connect(_archive_quick)
	_recovery.offer(to_menu)
	var leave: bool = await _recovery_answered
	return leave

func _retry_quick() -> void:
	if not _recovering() or not _recovery.retry_button.visible: return
	if Checkpoints.flush_pending(_pending_save_path):
		_recovery.resolved()
	else:
		_recovery.error_label.text = "重试失败，请检查文件占用和写入权限。"

func _archive_quick() -> void:
	if not _recovering() or not _recovery.archive_button.visible: return
	var catalog = Catalog.new()
	var controller = _paused_map.get("save_browser_controller")
	if is_instance_valid(controller) and controller.catalog_override != null:
		catalog = controller.catalog_override
	var result := Operations.rescue_quick(catalog, _pending_save_path)
	if not result.error.is_empty():
		_recovery.error_label.text = result.error
		return
	_recovery.resolved(result.slot)

func _answer_recovery(leave: bool) -> void:
	if not _recovering(): return
	if leave and not _recovery.approve_leave(): return
	_recovery.hide()
	# A confirmed OS close can still wait several frames for background work.
	if not leave or not _quitting: _restore_map()
	_recovery_answered.emit(leave)

func _suspend(node: Node) -> void:
	_suspended_modes[node] = node.process_mode
	node.process_mode = Node.PROCESS_MODE_DISABLED

func _ensure_dialog() -> void:
	if is_instance_valid(_dialog):
		return
	_layer = CanvasLayer.new()
	_layer.name = "WindowCloseGuardLayer"
	_layer.layer = 120
	add_child(_layer)
	_dialog = MapExitDialog.new()
	_dialog.name = "WindowCloseConfirmDialog"
	_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	_dialog.use_board_change_art()
	_layer.add_child(_dialog)
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.confirmed.connect(_on_confirmed)
	_dialog.cancelled.connect(_on_cancelled)

func _on_cancelled() -> void:
	if _quitting: return
	_restore_map()

func _restore_map() -> void:
	if is_instance_valid(_paused_map) and _paused_map.tree_exiting.is_connected(_forget_map):
		_paused_map.tree_exiting.disconnect(_forget_map)
	for node in _suspended_modes:
		if is_instance_valid(node): node.process_mode = _suspended_modes[node]
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_forget_map()

func _forget_map() -> void:
	var interrupted := _recovering()
	if interrupted: _recovery.hide()
	if is_instance_valid(_dialog):
		_dialog.hide()
	_suspended_modes.clear()
	_previous_focus = null
	_paused_map = null
	_pending_save_path = ""
	if interrupted: _recovery_answered.emit(false)

func _on_confirmed() -> void:
	if _quitting or not _dialog.visible: return
	_dialog.set_busy(true)
	_quit_cleanly(_pending_save_path)

func _quit_cleanly(save_path: String) -> void:
	_quitting = true
	if not save_path.is_empty():
		if not await confirm_pending(get_tree().current_scene, false):
			_quitting = false
			return
		Checkpoints.cancel_pending_quick()
	Metadata.stop()
	# Keep pumping frames while a cold map load finishes its resource work.
	MapScene.cancel_entries()
	while MapScene.preparing_entry(): await get_tree().process_frame
	get_tree().quit()
