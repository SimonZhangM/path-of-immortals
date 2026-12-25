extends Node
## Read only routing metadata here; the map validates/restores the complete save.
@export var inventory_save_path := MapLoadoutStore.DEFAULT_PATH
var startup_error := ""
var defer_map_music := false
const MapScene = preload("res://scripts/map/map_scene_loader.gd")
const StartupResources = preload("res://scripts/map/map_startup_resources.gd")
const LoadingOverlay = preload("res://scripts/entry/game_loading_overlay.gd")
var _started := false
var _entry_job: MapScene
var _active_overlay: CanvasLayer
var _destination: Control
var _cancelled := false
var _session_op := 0
var _resource_op := 0
var _requested_path := ""

func _exit_tree() -> void:
	if is_instance_valid(_active_overlay) or is_instance_valid(_destination):
		cancel_loading()

func cancel_loading() -> void:
	if _cancelled: return
	_cancelled = true
	if _entry_job != null: _entry_job.cancelled = true
	if is_instance_valid(_destination):
		if _destination.startup_progress.is_connected(_show_progress):
			_destination.startup_progress.disconnect(_show_progress)
		_destination.hide()
		# A running job owns the map until outstanding texture requests settle.
		if _entry_job == null or _entry_job.ready:
			_destination.deactivate_location()
			_destination.queue_free()
		_destination = null
	var session = MapLoadoutStore.GameSaveSession
	if session.resume_requested and session.active_path == _requested_path:
		session.clear_selection()
	RuntimeTrace.end(_resource_op, "cancelled")
	RuntimeTrace.end(_session_op, "cancelled")
	_resource_op = 0
	_session_op = 0
	# An external scene replacement may bypass both reveal and the menu handoff.
	if is_instance_valid(_active_overlay): _active_overlay.queue_free()

func _show_progress(value: float) -> void:
	if is_instance_valid(_active_overlay) and not _cancelled:
		_active_overlay.set_progress(lerpf(0.32, 0.98, clampf(value, 0.0, 1.0)))

func _ready() -> void:
	start.call_deferred()

static func saved_location(path: String) -> Dictionary:
	return StartupResources.read_header(path).location

func start() -> void:
	if _started or _cancelled or not is_inside_tree(): return
	_started = true
	await _start_with_loading(MapLoadoutStore.GameSaveSession.resume_requested)

func _load_map_scene(path: String, overlay: CanvasLayer = null) -> PackedScene:
	_resource_op = RuntimeTrace.begin("map.resource_load", {"resource": path})
	var result := await _load_map_scene_impl(path, overlay)
	RuntimeTrace.end(_resource_op, "" if result != null else "resource_load_failed")
	_resource_op = 0
	return result

func _load_map_scene_impl(path: String, overlay: CanvasLayer = null) -> PackedScene:
	if not ResourceLoader.exists(path, "PackedScene"): return null
	# Godot 4.7.2 leaves map dependencies alive after worker loading in headless mode.
	if DisplayServer.get_name() == "headless":
		var scene := load(path) as PackedScene
		if overlay != null: overlay.set_progress(0.32)
		return scene
	_entry_job = MapScene.new()
	_entry_job.load_entry(get_tree(), path)
	while not _entry_job.ready:
		if _cancelled: return null
		if overlay != null: overlay.set_progress(lerpf(0.05, 0.32, _entry_job.progress))
		await get_tree().process_frame
	if _cancelled: return null
	if overlay != null: overlay.set_progress(0.32)
	return _entry_job.scene

func _start_with_loading(require_save := true) -> void:
	_requested_path = MapLoadoutStore.GameSaveSession.active_path
	_session_op = RuntimeTrace.begin("session.load", {"require_save": require_save, "file": inventory_save_path.get_file()})
	await _start_with_loading_impl(require_save)
	RuntimeTrace.end(_session_op, startup_error)
	_session_op = 0

func _start_with_loading_impl(require_save := true) -> void:
	# Reuse the new-character chapter when present. Reads get the ordinary illustration.
	var overlay := LoadingOverlay.show_for(get_tree(), null, true)
	_active_overlay = overlay
	# Ensure the loading UI is rendered before any synchronous metadata work.
	if DisplayServer.get_name() == "headless": await get_tree().process_frame
	else: await RenderingServer.frame_post_draw
	if _cancelled: return
	var parsed_catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
	if not parsed_catalog is Dictionary or not parsed_catalog.get("scenes") is Dictionary \
			or not parsed_catalog.get("default_map") is String \
			or not parsed_catalog.scenes.get(parsed_catalog.default_map) is String:
		await _loading_failed(overlay, "地图入口配置无法读取。")
		return
	var catalog: Dictionary = parsed_catalog
	var path := MapLoadoutStore.session_path(inventory_save_path)
	if require_save and not MapLoadoutStore.GameSaveSession.has_save(path):
		await _loading_failed(overlay, "最后使用的存档已不可读取。")
		return
	var header := StartupResources.read_header(path)
	var location: Dictionary = header.location
	var map_id: String = location.get("map_id", catalog.default_map)
	if not catalog.scenes.get(map_id) is String: map_id = catalog.default_map
	overlay.set_progress(0.05)
	var scene := await _load_map_scene(catalog.scenes[map_id], overlay)
	if _cancelled or (_entry_job != null and _entry_job.cancelled): return
	var destination = MapScene.instantiate_map(scene, map_id)
	if destination == null:
		await _loading_failed(overlay, "地图资源读取失败，请稍后重试。")
		return
	if not location.is_empty() and not MapScene.has_point(destination, location.point_id):
		if map_id != catalog.default_map:
			destination.free()
			scene = await _load_map_scene(catalog.scenes[catalog.default_map], overlay)
			if _cancelled or (_entry_job != null and _entry_job.cancelled): return
			destination = MapScene.instantiate_map(scene, catalog.default_map)
			if destination == null:
				await _loading_failed(overlay, "默认地图资源读取失败。")
				return
		push_warning("存档落点已失效，使用默认地图起点。")
	destination.startup_appearance = header.appearance
	destination.inventory_save_path = path
	# Keep map music silent until the complete map is ready to be revealed.
	destination.defer_map_music = true
	destination.staged_startup = true
	destination.defer_optional_views = true
	destination.process_mode = Node.PROCESS_MODE_DISABLED
	# Explicit resume/new-game is a new timeline, unlike map transfers or battle returns.
	# Reset before _setup_events can hide signs using the previous run's depletion.
	MapEventState.begin_session()
	_destination = destination
	destination.startup_progress.connect(_show_progress)
	get_tree().root.add_child(destination)
	if _cancelled: return
	if destination.startup_error.is_empty():
		_entry_job = MapScene.new()
		await _entry_job.initialize_entry(destination, overlay.opening != null)
		if _cancelled or _entry_job.cancelled: return
	destination.startup_progress.disconnect(_show_progress)
	if destination.startup_error.is_empty() and not destination.location_save_error.is_empty():
		destination.startup_error = destination.location_save_error
	if not destination.startup_error.is_empty():
		startup_error = destination.startup_error
		destination.deactivate_location()
		destination.queue_free()
		_destination = null
		await _loading_failed(overlay, "存档读取失败：" + startup_error)
		return
	# Restore and render first; the completed cover remains during source audio fade.
	if DisplayServer.get_name() == "headless": await get_tree().process_frame
	else: await RenderingServer.frame_post_draw
	if _cancelled: return
	overlay.set_progress(1.0)
	MapLoadoutStore.GameSaveSession.resume_requested = false
	if overlay.opening != null and not overlay.opening.done:
		await overlay.opening.completed
		if _cancelled: return
	destination.defer_map_music = defer_map_music
	await MapPresentation.finish_loading_music(destination.definition, not defer_map_music, _entry_job)
	if _cancelled: return
	await overlay.reveal()
	if _cancelled: return
	_active_overlay = null
	_destination = null
	destination.process_mode = Node.PROCESS_MODE_INHERIT
	MapLoadoutStore.SaveMetadata.start(destination.inventory_save_path)
	get_tree().current_scene = destination
	queue_free()

func _loading_failed(overlay: CanvasLayer, message: String) -> void:
	startup_error = message
	MapLoadoutStore.GameSaveSession.resume_error = message
	MapLoadoutStore.GameSaveSession.clear_selection()
	# A failed in-game read must not leave map audio under the returning menu.
	# Menu-origin failures keep their existing entry playlist uninterrupted.
	if MapPresentation.music.has_stream_playback():
		await MapPresentation.fade_out(false, MapPresentation.LOADING_MUSIC_FADE)
	if _cancelled: return
	# The overlay survives the router, so release it when the new scene appears.
	var tree := get_tree()
	if tree == null:
		if is_instance_valid(overlay): overlay.queue_free()
		queue_free()
		return
	_active_overlay = null
	tree.scene_changed.connect(overlay.queue_free, CONNECT_ONE_SHOT)
	if tree.change_scene_to_file("res://scenes/entry/start_menu.tscn") != OK:
		if tree.scene_changed.is_connected(overlay.queue_free):
			tree.scene_changed.disconnect(overlay.queue_free)
		if is_instance_valid(overlay): overlay.queue_free()
		queue_free()
