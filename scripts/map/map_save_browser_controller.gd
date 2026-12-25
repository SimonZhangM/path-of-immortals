extends Node
const Browser = preload("res://scripts/entry/save_browser.gd")
const Operations = preload("res://scripts/entry/save_operations.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const Metadata = preload("res://scripts/entry/save_metadata.gd")
const Loading = preload("res://scripts/entry/game_loading_overlay.gd")
var map
var browser: Control
var catalog_override: RefCounted
var _loading := false

func is_open() -> bool:
	return is_instance_valid(browser) and browser.visible

func open() -> void:
	if _loading or is_open() or map.loadout==null or not map.startup_error.is_empty() or MapPresentation.transitioning: return
	if map.is_exit_open(): return
	if not map.is_system_menu_open():
		if map.is_world_map_open() or map.is_inventory_open() or map.is_technique_open() or map.is_character_open() or map.is_task_open() or map.is_breakthrough_open(): return
		if map.event_state!=null and map.event_state.is_active(): return
	browser = Browser.new()
	browser.in_game = true
	if catalog_override!=null: browser.catalog = catalog_override
	browser.z_index = 200 if map.is_system_menu_open() else 80
	map.add_child(browser)
	var shade := ColorRect.new()
	shade.name = "SaveBrowserShade"
	shade.color = Color(0,0,0,0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	browser.add_child(shade)
	browser.move_child(shade,0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	browser.closed.connect(close)
	browser.action_requested.connect(store)
	browser.delete_requested.connect(delete_slot)
	browser.slot_requested.connect(load_slot)
	ItemTooltipHost.for_control(map).dismiss()
	map._end_drag()
	map._clear_hover()
	map.player.pause()
	map._update_optional_view_visibility()

func close() -> void:
	if _loading or not is_instance_valid(browser) or browser.busy or browser._confirmation_open(): return
	browser.queue_free()
	browser = null
	if map.is_system_menu_open():
		map.system_menu_controller.return_from_saves()
	else:
		map.player.play()
		map.status_header.map_title.visible = bool(map.definition.get("show_map_title",true))
		map._update_optional_view_visibility()

func _prepare_breakthrough(protect_quick: bool) -> String:
	var run = map.breakthrough_session.runtime
	if run==null or run.phase not in ["running","paused"]: return ""
	if run.save_path!=map.inventory_save_path: return "突破存档位置已变化，请重新打开存读档。"
	return run.pause_for_snapshot(protect_quick)

func store(path: String) -> void:
	if not is_open() or browser.busy: return
	var error := _prepare_breakthrough(Session.Slots.is_quick(path))
	if error.is_empty():
		error = Operations.store_manual(browser.catalog,map.loadout,map.inventory_save_path,path)
	browser.refresh()
	if not error.is_empty(): browser.show_error(error)

func delete_slot(path: String) -> void:
	if not is_open() or browser.busy: return
	var error: String = Operations.delete_slot(browser.catalog,path)
	browser.refresh()
	if not error.is_empty(): browser.show_error(error)

func load_slot(path: String) -> void:
	if _loading or not is_open() or browser.busy: return
	browser.busy = true
	var error := await _load_snapshot(path)
	if not error.is_empty() and is_instance_valid(browser):
		browser.busy = false
		browser.refresh()
		browser.show_error(error)

func quick_load() -> void:
	if _loading or not Session.Slots.is_working(map.inventory_save_path): return
	var path := Session.Slots.quick_path()
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"):
		if map.status_header != null: map.status_header.show_save_notice("尚无快速存档", true)
		return
	var error := await _load_snapshot(path)
	if not error.is_empty() and is_instance_valid(map) and map.status_header != null:
		map.status_header.show_save_notice(error, true)

func _load_snapshot(path: String) -> String:
	if _loading: return ""
	if not Session.has_save(path):
		return "该存档已不可读取，当前游戏保持。"
	var revision_before: int = map.loadout.revision
	var pause_error := _prepare_breakthrough(Session.Slots.is_quick(path))
	if not pause_error.is_empty(): return pause_error
	# Never overwrite the selected autosave with the state the player is leaving.
	var just_saved: bool = revision_before!=int(map.loadout.revision) and map._saved_loadout_revision==map.loadout.revision
	if not just_saved and not Session.Slots.same_path(path, map.inventory_save_path):
		var error: String = MapLoadoutStore.save(map.loadout,map.inventory_save_path)
		if not error.is_empty(): return error
	var previous_path := Session.active_path
	var previous_slot := Session.source_slot_path
	if not Session.begin_resume(path):
		return "该存档已不可读取，当前游戏保持。"
	_loading = true
	Metadata.set_loading(true)
	map.deactivate_location()
	var tree := get_tree()
	var overlay := Loading.show_for(tree, null, true)
	if DisplayServer.get_name() == "headless": await tree.process_frame
	else: await RenderingServer.frame_post_draw
	var result := _open_session_scene(tree)
	_loading = false
	if result!=OK:
		overlay.queue_free()
		Session.clear_selection()
		Session.active_path = previous_path
		Session.source_slot_path = previous_slot
		Metadata.set_loading(false)
		map.activate_location()
		MapPresentation.enter_map(map.definition,0.0)
		return "读取页面打开失败，当前游戏保持。"
	Metadata.stop()
	return ""

func _open_session_scene(tree: SceneTree) -> Error:
	return tree.change_scene_to_file("res://scenes/maps/session_start.tscn")
