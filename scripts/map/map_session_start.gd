extends Node
## Read only routing metadata here; the map validates/restores the complete save.
@export var inventory_save_path := MapLoadoutStore.DEFAULT_PATH
var startup_error := ""
var defer_map_music := false
const LoadingOverlay = preload("res://scripts/entry/game_loading_overlay.gd")
var _started := false

func _ready() -> void:
	start.call_deferred()

static func saved_location(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): path += ".bak"
	if not FileAccess.file_exists(path): return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return {}
	var raw: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not raw is Dictionary: return {}
	var location: Variant = raw.get("map_location", {})
	return MapLoadoutState.normalized_map_location(location) if MapLoadoutState.valid_map_location(location) else {}

func start() -> void:
	if _started: return
	_started = true
	await _start_with_loading(MapLoadoutStore.GameSaveSession.resume_requested)

func _load_map_scene(path: String, overlay: CanvasLayer = null) -> PackedScene:
	var op := RuntimeTrace.begin("map.resource_load", {"resource": path})
	var result := await _load_map_scene_impl(path, overlay)
	RuntimeTrace.end(op, "" if result != null else "resource_load_failed")
	return result

func _load_map_scene_impl(path: String, overlay: CanvasLayer = null) -> PackedScene:
	if not ResourceLoader.exists(path, "PackedScene"): return null
	var error := ResourceLoader.load_threaded_request(path, "PackedScene")
	if error != OK: return null
	while true:
		var resource_progress: Array = []
		var status := ResourceLoader.load_threaded_get_status(path, resource_progress)
		if overlay != null and not resource_progress.is_empty():
			overlay.set_progress(lerpf(0.05, 0.32, clampf(float(resource_progress[0]), 0.0, 1.0)))
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			if overlay != null: overlay.set_progress(0.32)
			return ResourceLoader.load_threaded_get(path) as PackedScene
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS: return null
		await get_tree().process_frame
	return null

func _start_with_loading(require_save := true) -> void:
	var op := RuntimeTrace.begin("session.load", {"require_save": require_save, "file": inventory_save_path.get_file()})
	await _start_with_loading_impl(require_save)
	RuntimeTrace.end(op, startup_error)

func _start_with_loading_impl(require_save := true) -> void:
	# Reuse the new-character chapter when present. Reads get the ordinary illustration.
	var overlay := LoadingOverlay.show_for(get_tree(), null, true)
	# Ensure the loading UI is rendered before any synchronous metadata work.
	if DisplayServer.get_name() == "headless": await get_tree().process_frame
	else: await RenderingServer.frame_post_draw
	var parsed_catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
	if not parsed_catalog is Dictionary or not parsed_catalog.get("scenes") is Dictionary or not parsed_catalog.has("default_map"):
		await _loading_failed(overlay, "地图入口配置无法读取。")
		return
	var catalog: Dictionary = parsed_catalog
	var path := MapLoadoutStore.session_path(inventory_save_path)
	if require_save and not MapLoadoutStore.GameSaveSession.has_save(path):
		await _loading_failed(overlay, "最后使用的存档已不可读取。")
		return
	var location := saved_location(path)
	var map_id: String = location.get("map_id", catalog.default_map)
	if not catalog.scenes.has(map_id): map_id = catalog.default_map
	overlay.set_progress(0.05)
	var scene := await _load_map_scene(catalog.scenes[map_id], overlay)
	if scene == null:
		await _loading_failed(overlay, "地图资源读取失败，请稍后重试。")
		return
	var destination = scene.instantiate()
	if not location.is_empty():
		var found := false
		var points_node := destination.get_node_or_null("MapViewport/MapContent/Points")
		if points_node != null:
			for point in points_node.get_children():
				if point is MapRoutePoint and point.point_id == location.point_id: found = true; break
		if not found:
			if map_id != catalog.default_map:
				destination.free()
				scene = await _load_map_scene(catalog.scenes[catalog.default_map], overlay)
				if scene == null:
					await _loading_failed(overlay, "默认地图资源读取失败。")
					return
				destination = scene.instantiate()
			push_warning("存档落点已失效，使用默认地图起点。")
	destination.inventory_save_path = path
	# Keep map music silent until the complete map is ready to be revealed.
	destination.defer_map_music = true
	destination.staged_startup = true
	destination.defer_optional_views = true
	destination.process_mode = Node.PROCESS_MODE_DISABLED
	# Explicit resume/new-game is a new timeline, unlike map transfers or battle returns.
	# Reset before _setup_events can hide signs using the previous run's depletion.
	MapEventState.begin_session()
	var progress_listener := func(value: float): overlay.set_progress(lerpf(0.32, 0.98, clampf(value, 0.0, 1.0)))
	destination.startup_progress.connect(progress_listener)
	get_tree().root.add_child(destination)
	if destination.startup_error.is_empty():
		await destination.initialize_staged(overlay.opening != null)
	destination.startup_progress.disconnect(progress_listener)
	if destination.startup_error.is_empty() and not destination.location_save_error.is_empty():
		destination.startup_error = destination.location_save_error
	if not destination.startup_error.is_empty():
		startup_error = destination.startup_error
		destination.deactivate_location()
		destination.queue_free()
		await _loading_failed(overlay, "存档读取失败：" + startup_error)
		return
	# Restore and render first; the completed cover remains during source audio fade.
	if DisplayServer.get_name() == "headless": await get_tree().process_frame
	else: await RenderingServer.frame_post_draw
	overlay.set_progress(1.0)
	MapLoadoutStore.GameSaveSession.resume_requested = false
	if overlay.opening != null and not overlay.opening.done:
		await overlay.opening.completed
	destination.defer_map_music = defer_map_music
	await MapPresentation.finish_loading_music(destination.definition, not defer_map_music)
	await overlay.reveal()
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
	if MapPresentation.music.playing:
		await MapPresentation.fade_out(false, MapPresentation.LOADING_MUSIC_FADE)
	# The overlay survives the router, so release it when the new scene appears.
	var tree := get_tree()
	if tree == null:
		if is_instance_valid(overlay): overlay.queue_free()
		queue_free()
		return
	tree.scene_changed.connect(overlay.queue_free, CONNECT_ONE_SHOT)
	if tree.change_scene_to_file("res://scenes/entry/start_menu.tscn") != OK:
		if tree.scene_changed.is_connected(overlay.queue_free):
			tree.scene_changed.disconnect(overlay.queue_free)
		if is_instance_valid(overlay): overlay.queue_free()
		queue_free()
