extends Node
## Freeze visible map artwork at the save boundary; render outside the game tree.
## Never move the live camera or hide UI to capture a screenshot.
signal preview_ready(path: String)
signal preview_failed(path: String)
const Observer = preload("res://scripts/entry/save_snapshot_observer.gd")
const PreviewFiles = preload("res://scripts/entry/save_preview_files.gd")
const SIZE := Vector2i(1024, 569)
var pending := 0
var _pending_images: Dictionary = {}

func is_capturing(image_path: String) -> bool:
	return _pending_images.has(image_path)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Observer.receiver = weakref(self)

func _exit_tree() -> void:
	Observer.receiver = null

func on_snapshot_written(path: String, raw: Dictionary) -> void:
	if DisplayServer.get_name() == "headless" or pending >= 4: return
	var info: Dictionary = raw.get("save_info", {})
	if info.get("save_kind", "") not in ["manual", "quick", "auto"]: return
	# A delayed retry carries an old scene state; do not label today's view as its photo.
	if absf(Time.get_unix_time_from_system()*1000.0 - float(info.get("saved_at_unix_ms", 0))) > 2000: return
	var location: Dictionary = raw.get("map_location", {})
	for map in get_tree().get_nodes_in_group("save_preview_maps"):
		if map.definition.get("id", "") != location.get("map_id", ""): continue
		if map.travel == null or map.travel.current_node_id != location.get("point_id", ""): continue
		if map.player == null or map.content == null: continue
		var frozen := map.content.duplicate(0) as Node2D
		_restore_drawers(map.content, frozen)
		frozen.visible = true
		frozen.modulate = Color.WHITE
		frozen.process_mode = Node.PROCESS_MODE_DISABLED
		var source_size: Vector2 = map._source_size()
		var width := minf(1800.0, map.map_viewport.size.x / maxf(map.content.scale.x, 0.01))
		var region_size := Vector2(width, width * SIZE.y / float(SIZE.x))
		region_size *= minf(1.0, minf(source_size.x / region_size.x, source_size.y / region_size.y))
		var focus: Vector2 = map.player.position
		var frame: Texture2D = map.player.sprite_frames.get_frame_texture(map.player.animation, map.player.frame)
		if frame != null:
			var frame_image := frame.get_image()
			if frame_image != null:
				var body := frame_image.get_used_rect()
				var center_offset: Vector2 = Vector2(body.get_center()) - frame.get_size()*0.5 + map.player.offset
				if map.player.flip_h: center_offset.x = -center_offset.x
				focus += center_offset * map.player.scale
		var origin := focus - region_size*0.5
		origin = origin.clamp(Vector2.ZERO, (source_size - region_size).max(Vector2.ZERO))
		frozen.scale = Vector2.ONE * SIZE.x / region_size.x
		frozen.position = -origin * frozen.scale
		var hash_value := FileAccess.get_sha256(path)
		if hash_value.is_empty():
			frozen.queue_free()
			return
		var viewport := SubViewport.new()
		viewport.size = SIZE
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport.transparent_bg = false
		add_child(viewport)
		viewport.add_child(frozen)
		var image_path := PreviewFiles.image_path(path, hash_value)
		_pending_images[image_path] = int(_pending_images.get(image_path, 0)) + 1
		pending += 1
		_finish(viewport, path, hash_value)
		return

func _restore_drawers(source: Node, target: Node) -> void:
	if source is MapRoute:
		target.set_script(source.get_script())
		target.curve = source.curve.duplicate() if source.curve != null else null
		for property in ["route_id", "start_point", "end_point", "dash_spacing", "dash_length", "line_width", "light_color", "glow_color", "shadow_color", "shadow_width", "exploration_full", "exploration_hint_start", "exploration_hint_end", "exploration_hint_length"]:
			target.set(property, source.get(property))
	if target is AnimatedSprite2D: target.pause()
	for i in source.get_child_count(): _restore_drawers(source.get_child(i), target.get_child(i))

func _finish(viewport: SubViewport, path: String, hash_value: String) -> void:
	var tree := get_tree()
	if tree != null:
		await tree.process_frame
		await RenderingServer.frame_post_draw
	var image_path := PreviewFiles.image_path(path, hash_value)
	if _pending_images.has(image_path):
		_pending_images[image_path] = int(_pending_images[image_path]) - 1
		if int(_pending_images[image_path]) <= 0: _pending_images.erase(image_path)
	if hash_value in PreviewFiles.retained_hashes(path):
		var texture: ViewportTexture = viewport.get_texture() if is_instance_valid(viewport) else null
		var image: Image = texture.get_image() if texture != null else null
		var error := ERR_UNAVAILABLE
		if image != null:
			var target := ProjectSettings.globalize_path(image_path)
			var tmp := target.trim_suffix(".webp") + ".tmp.webp"
			var backup := target.trim_suffix(".webp") + ".bak.webp"
			error = image.save_webp(tmp, true, 0.85)
			if error == OK:
				var had_target := FileAccess.file_exists(target)
				if had_target:
					if FileAccess.file_exists(backup): DirAccess.remove_absolute(backup)
					error = DirAccess.rename_absolute(target, backup)
				if error == OK:
					error = DirAccess.rename_absolute(tmp, target)
					if error != OK and had_target and FileAccess.file_exists(backup):
						DirAccess.rename_absolute(backup, target)
				if error == OK and FileAccess.file_exists(backup):
					DirAccess.remove_absolute(backup)
				if error != OK and FileAccess.file_exists(tmp):
					DirAccess.remove_absolute(tmp)
			elif FileAccess.file_exists(tmp):
				DirAccess.remove_absolute(tmp)
		if error == OK:
			PreviewFiles.prune(path)
			preview_ready.emit(path)
		else:
			push_warning("存档已保存，位置截图写入失败：" + error_string(error))
			preview_failed.emit(path)
	if is_instance_valid(viewport): viewport.queue_free()
	pending = maxi(0, pending - 1)
