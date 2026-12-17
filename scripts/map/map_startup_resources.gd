extends RefCounted
## Prefetch only map-entry presentation, never the full inventory artwork.
signal progress_changed(value: float)
var retained: Array[Resource] = []

func prepare(tree: SceneTree, definition: Dictionary, with_chapter := false) -> void:
	progress_changed.emit(0.0)
	var paths: Dictionary = {}
	for path: String in MapStatusHeader.startup_textures(definition.get("title_image", "")): paths[path] = true
	# Dynamic player/dialogue textures are not PackedScene dependencies.
	var player: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/player.json"))
	if with_chapter:
		# New characters always start at mortal. Avoid uploading later realm sheets
		# while the player is watching the chapter.
		player.erase("animations_by_level")
		# These controllers prepare dialogue art synchronously in _setup_inventory.
		# Retain the same resources up front to avoid a long mid-video stall.
		for model: GDScript in [QuestStory, RiverQuest, HerbQuest, HomecomingQuest, QinglanDepartureQuest,
				RiverBountyQuest, OldBenchQuest, FishingNetQuest, MerchantRoadQuest]:
			_collect_textures(model.data.scenes, paths)
			_collect_textures(model.data.get("speakers", {}), paths)
	var sheets: Dictionary = {}
	_collect_textures(player, sheets)
	paths.merge(sheets)
	for file: String in definition.get("event_files", []):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		if raw is Dictionary and raw.get("type") == "dialogue": _collect_textures(raw, paths)
	# The local side-story controller prepares its dialogue illustrations too.
	# Prefetch these dynamic dependencies rather than synchronously decoding the
	# town's full set while constructing controllers after a return trip.
	for id: String in MountainSideQuests.IDS:
		for key: String in MountainSideQuests.data.quests[id].scenes:
			if MountainSideQuests.data.quests[id].scenes[key].location.map_id == definition.id:
				_collect_textures(MountainSideQuests.event(id,key),paths)
	var pending: Array[String] = []
	var request_budget := Time.get_ticks_usec()
	var batch_size := 0
	for path: String in paths:
		if ResourceLoader.exists(path, "Texture2D") and ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			pending.append(path)
			batch_size += 1
			# Idle, walk and run atlases can each contain tens of megapixels.
			# Avoid uploading both genders' entire set in the same video frame.
			if with_chapter and sheets.has(path):
				while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					await tree.process_frame
		if Time.get_ticks_usec()-request_budget > 6000 or (with_chapter and batch_size >= 4):
			await tree.process_frame
			batch_size = 0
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
