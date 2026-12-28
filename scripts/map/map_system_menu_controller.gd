extends Node
const StoryChoiceRow = preload("res://scripts/map/map_story_choice_row.gd")
const Menu = preload("res://scripts/map/map_system_menu.gd")
const Metadata = preload("res://scripts/entry/save_metadata.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const SettingsPanel = preload("res://scripts/settings/settings_panel.gd")
var map
var menu: Control
var settings: Control
var help_manual: Control
var _suspended_panels: Dictionary = {}
var _map_title_was_visible := false
var _player_was_playing := false
var _dialogue_focus: Control

func is_open() -> bool:
	return is_instance_valid(menu)

func open() -> void:
	if is_open() or map.loadout==null or not map.startup_error.is_empty() or MapPresentation.transitioning: return
	if map.is_save_browser_open() or map.is_exit_open(): return
	var panels: Array = [map.character_screen,map.companion_screen,map.inventory_screen,map.technique_screen,map.task_screen,map.breakthrough_screen,map.world_map]
	var fullscreen_open := panels.any(func(panel): return is_instance_valid(panel) and panel.visible)
	var dialogue_open: bool = map.can_pause_story()
	if map.event_state!=null and map.event_state.is_active() and not fullscreen_open and not dialogue_open: return
	_dialogue_focus = map.get_viewport().gui_get_focus_owner() if dialogue_open else null
	if dialogue_open:
		panels.append_array([map.dialogue, map.reward_dialog])
		# Choice rows sit beside the dialogue. Their focused buttons also receive native GUI input.
		for child in map.get_children():
			if child is StoryChoiceRow: panels.append(child)
	if dialogue_open and map.qinglan_departure_controller!=null:
		panels.append(map.qinglan_departure_controller.document)
	if dialogue_open and map.old_lamp_controller!=null:
		panels.append(map.old_lamp_controller.document)
	_map_title_was_visible = map.status_header.map_title.visible
	_player_was_playing = map.player.is_playing()
	for panel: Control in panels:
		if is_instance_valid(panel) and panel.visible:
			_suspended_panels[panel] = panel.process_mode
			panel.process_mode = Node.PROCESS_MODE_DISABLED
	menu = Menu.new()
	map.add_child(menu)
	menu.z_index = 200
	menu.action_requested.connect(_act)
	ItemTooltipHost.for_control(map).dismiss()
	map._end_drag()
	map._clear_hover()
	map.player.pause()
	map._update_optional_view_visibility()

func close() -> void:
	if not is_open() or menu.busy or map.is_save_browser_open() or is_instance_valid(settings) or is_instance_valid(help_manual): return
	menu.queue_free()
	menu = null
	for panel: Control in _suspended_panels:
		if is_instance_valid(panel): panel.process_mode = _suspended_panels[panel]
	_suspended_panels.clear()
	if _player_was_playing: map.player.play()
	map.status_header.map_title.visible = _map_title_was_visible
	map._update_optional_view_visibility()
	if is_instance_valid(_dialogue_focus) and _dialogue_focus.is_visible_in_tree(): _dialogue_focus.grab_focus()
	_dialogue_focus = null

func return_from_saves() -> void:
	if not is_open(): return
	menu.show()
	map.player.pause()
	map.status_header.map_title.visible = _map_title_was_visible
	map._update_optional_view_visibility()

func _act(action: String) -> void:
	if not is_open() or not menu.visible or menu.busy: return
	match action:
		"resume": close()
		"saves":
			map._open_save_browser()
			if map.is_save_browser_open():
				menu.hide()
		"settings":
			if is_instance_valid(settings): return
			settings = SettingsPanel.new()
			map.add_child(settings)
			settings.z_index = menu.z_index+10
			settings.closed.connect(_close_settings)
			menu.hide()
		"help":
			if is_instance_valid(help_manual): return
			help_manual = preload("res://scripts/map/map_help_manual.gd").new()
			help_manual.initial_page = _help_page_for_context()
			help_manual.z_index = menu.z_index+10
			help_manual.closed.connect(_close_help)
			menu.hide()
			map.add_child(help_manual)
		"main_menu", "quit": _leave(action)

func _help_page_for_context() -> String:
	if map.is_inventory_open() or map.is_technique_open(): return "bag"
	if map.is_breakthrough_open(): return "cultivation"
	if map.is_character_open() or map.is_companion_open() or map.is_story_dialogue_open(): return "basic"
	return "map"

func _close_help() -> void:
	if not is_instance_valid(help_manual): return
	help_manual.hide()
	help_manual.queue_free()
	help_manual = null
	if is_instance_valid(menu): menu.show()
	map.player.pause()
	map._update_optional_view_visibility()

func _close_settings() -> void:
	if not is_instance_valid(settings): return
	settings.queue_free()
	settings = null
	if is_instance_valid(menu): menu.show()
	map.player.pause()
	map._update_optional_view_visibility()

func _leave(action: String) -> void:
	menu.busy = true
	var error: String = map._save_loadout(true)
	if error.is_empty() and Session.remember(map.inventory_save_path)!=OK:
		error = "续玩记录保存失败，请重试。"
	if not error.is_empty():
		menu.message.text = "保存失败，仍留在游戏中。\n"+error
		menu.busy = false
		return
	# Resolve a pending save before the scene switch, while the menu can still recover.
	var guard = get_node("/root/SavePlaytime").close_guard
	if not await guard.confirm_pending(map, action=="main_menu"):
		if is_instance_valid(menu): menu.busy = false
		return
	if action=="quit":
		preload("res://scripts/entry/save_checkpoints.gd").cancel_pending_quick()
		Metadata.stop()
		# Keep the complete frame until the window closes, including the shortcut rail.
		get_tree().quit()
		return
	Metadata.set_loading(true)
	var transition := preload("res://scripts/entry/menu_black_transition.gd").new()
	transition.name = "MenuBlackTransition"
	get_tree().root.add_child(transition)
	await transition.cover()
	if not is_instance_valid(self) or not is_instance_valid(map) or not is_inside_tree():
		Metadata.set_loading(false)
		if is_instance_valid(transition): transition.queue_free()
		return
	await MapPresentation.fade_out(false,0.2)
	if not is_instance_valid(self) or not is_instance_valid(map) or not is_inside_tree():
		Metadata.set_loading(false)
		if is_instance_valid(transition): transition.queue_free()
		return
	# The busy modal already pauses gameplay and blocks input during the music fade.
	# Deactivate only when removing the scene, so no UI layer disappears early.
	map.deactivate_location()
	var result := _open_main_menu(get_tree())
	if result!=OK:
		Metadata.set_loading(false)
		map.activate_location()
		MapPresentation.enter_map(map.definition,0.2)
		if is_instance_valid(menu):
			menu.busy = false
			menu.message.text = "主菜单打开失败，请重试。"
		await transition.reveal()
	else:
		# Only a successful handoff can discard a checkpoint the player waived.
		preload("res://scripts/entry/save_checkpoints.gd").cancel_pending_quick()
		Metadata.stop()
		# The controller is removed with its map; the root-owned transition finishes itself.
		transition.reveal_after_scene()

func _open_main_menu(tree: SceneTree) -> Error:
	return tree.change_scene_to_file("res://scenes/entry/start_menu.tscn")
