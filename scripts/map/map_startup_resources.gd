extends RefCounted
## Prefetch only map-entry presentation, never the full inventory artwork.
signal progress_changed(value: float)
var retained: Array[Resource] = []

func prepare(tree: SceneTree, definition: Dictionary) -> void:
	progress_changed.emit(0.0)
	var paths: Dictionary = {}
	for path: String in MapStatusHeader.startup_textures(definition.get("title_image", "")): paths[path] = true
	# Dynamic player/dialogue textures are not PackedScene dependencies.
	_collect_textures(JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/player.json")), paths)
	for file: String in definition.get("event_files", []):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		if raw is Dictionary and raw.get("type") == "dialogue": _collect_textures(raw, paths)
	var pending: Array[String] = []
	var request_budget := Time.get_ticks_usec()
	for path: String in paths:
		if ResourceLoader.exists(path, "Texture2D") and ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			pending.append(path)
		if Time.get_ticks_usec()-request_budget > 6000:
			await tree.process_frame
			request_budget = Time.get_ticks_usec()
	var requested := pending.size()
	if requested == 0:
		progress_changed.emit(1.0)
		return
	while not pending.is_empty():
		var budget := Time.get_ticks_usec()
		for index in range(pending.size()-1, -1, -1):
			var path := pending[index]
			var status := ResourceLoader.load_threaded_get_status(path)
			if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				var resource := ResourceLoader.load_threaded_get(path) as Texture2D
				if resource != null:
					retained.append(resource)
			pending.remove_at(index)
			progress_changed.emit(float(requested - pending.size()) / requested)
			# Yield while binding completed resources; no GPU image readbacks here.
			if Time.get_ticks_usec()-budget > 6000: break
		await tree.process_frame

func _collect_textures(value: Variant, paths: Dictionary) -> void:
	if value is Dictionary:
		for child: Variant in value.values(): _collect_textures(child, paths)
	elif value is Array:
		for child: Variant in value: _collect_textures(child, paths)
	elif value is String and value.begins_with("res://") and value.get_extension() in ["png", "webp", "jpg"]:
		paths[value] = true
