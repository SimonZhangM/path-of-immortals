extends RefCounted
## Common checks for initial entry, travel and battle return without a retained map.

# Keep a cold entry job alive independently of the requesting scene. A worker
# loading textures may need the main thread, so never join it during _exit_tree.
static var _pending: Array = []
var ready := false
var cancelled := false
var progress := 0.0
var scene: PackedScene

static func preparing_entry() -> bool:
	return not _pending.is_empty()

static func cancel_entries() -> void:
	for job in _pending: job.cancelled = true

# The router may leave the tree while the map is joining its registry worker
# or fetching texture requests. Keep that drain alive until the last await.
func initialize_entry(destination: Control, with_chapter: bool) -> void:
	_pending.append(self)
	await destination.initialize_staged(with_chapter, self)
	if cancelled:
		destination.deactivate_location()
		destination.queue_free()
	ready = true
	_pending.erase(self)

func load_entry(tree: SceneTree, path: String) -> void:
	_pending.append(self)
	# Prepare the shared color font alongside cold scene loading, off the UI thread.
	var emoji_task := WorkerThreadPool.add_task(UiFonts.warm_dialogue_emoji)
	var worker := Thread.new()
	var _scripts: Array[Script]
	if worker.start(prepare_scripts.bind(path)) == OK:
		while worker.is_alive(): await tree.process_frame
		_scripts = worker.wait_to_finish()
	else:
		_scripts = prepare_scripts(path)
	# Once requested, always fetch the terminal result, even after cancellation.
	if not cancelled and ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
		while true:
			var values: Array = []
			var status := ResourceLoader.load_threaded_get_status(path, values)
			if not values.is_empty(): progress = clampf(float(values[0]), 0.0, 1.0)
			if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if status in [ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_FAILED]:
					scene = ResourceLoader.load_threaded_get(path) as PackedScene
				break
			await tree.process_frame
	# Drain this task on cancellation too, before releasing the entry job.
	while not WorkerThreadPool.is_task_completed(emoji_task): await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(emoji_task)
	ready = true
	_pending.erase(self)

# Godot 4.7.2 can retain objects when the resource pool loads cold nested scripts.
# Load only the destination's scripts here. Keep references until the worker
# hands off its scene, without keeping maps or their backgrounds resident.
static func prepare_scripts(path: String) -> Array[Script]:
	var scripts: Array[Script] = []
	var scenes: Array[String] = [path]
	var visited := {}
	while not scenes.is_empty():
		var scene_path: String = scenes.pop_back()
		if visited.has(scene_path): continue
		visited[scene_path] = true
		for dependency: String in ResourceLoader.get_dependencies(scene_path):
			var parts := dependency.split("::")
			var resource_path := parts[0]
			if resource_path.begins_with("uid://"):
				var uid := ResourceUID.text_to_id(resource_path)
				if ResourceUID.has_id(uid):
					resource_path = ResourceUID.get_id_path(uid)
				elif parts.size() > 2:
					resource_path = parts[2]
			match resource_path.get_extension():
				"tscn", "scn":
					scenes.append(resource_path)
				"gd", "gdc":
					if visited.has(resource_path): continue
					visited[resource_path] = true
					var script := load(resource_path) as Script
					if script != null: scripts.append(script)
	return scripts

static func instantiate_map(scene: PackedScene, expected_id: String) -> Control:
	if scene == null or not scene.can_instantiate() or expected_id.is_empty(): return null
	var node := scene.instantiate()
	if node == null: return null
	if node is Control and _matches(node, expected_id): return node
	node.free()
	return null

static func _matches(node: Control, expected_id: String) -> bool:
	var script := node.get_script() as Script
	if script == null or script != load("res://scripts/map/map_screen.gd"): return false
	if not node.get_node_or_null("MapViewport") is Control: return false
	var content := node.get_node_or_null("MapViewport/MapContent")
	if not content is Node2D or not content.get_node_or_null("Points") is Node2D \
			or not content.get_node_or_null("Routes") is Node2D: return false
	var path: String = node.definition_path
	if not FileAccess.file_exists(path): return false
	var definition: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not definition is Dictionary or not definition.get("id") is String or definition.id != expected_id:
		return false
	var points := content.get_node("Points")
	if points.get_child_count() == 0: return false
	for point in points.get_children():
		if not point is MapRoutePoint or not point.point_id.begins_with(expected_id + ".point."): return false
	for route in content.get_node("Routes").get_children():
		if not route is MapRoute: return false
	return true

static func has_point(map: Control, id: String) -> bool:
	for point: MapRoutePoint in map.get_node("MapViewport/MapContent/Points").get_children():
		if point.point_id == id: return true
	return false
