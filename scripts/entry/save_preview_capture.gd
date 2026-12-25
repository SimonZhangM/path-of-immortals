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
	_capture({path: raw})

func on_arrival_written(snapshots: Dictionary) -> void:
	_capture(snapshots)

func _capture(snapshots: Dictionary) -> void:
	if DisplayServer.get_name() == "headless" or pending >= 4: return
	var targets := {}
	var location: Dictionary = {}
	var now := Time.get_unix_time_from_system() * 1000.0
	for path: String in snapshots:
		if pending + targets.size() >= 4: break
		var raw: Dictionary = snapshots[path]
		var info: Dictionary = raw.get("save_info", {})
		if info.get("save_kind", "") not in ["manual", "quick", "auto"]: continue
		# A delayed retry cannot be illustrated by the current map.
		if absf(now - float(info.get("saved_at_unix_ms", 0))) > 2000: continue
		var at: Dictionary = raw.get("map_location", {})
		if at.is_empty() or (not targets.is_empty() and at != location): continue
		var digest := FileAccess.get_sha256(path)
		if digest.is_empty(): continue
		location = at
		targets[path] = digest
	if targets.is_empty(): return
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
		var viewport := SubViewport.new()
		viewport.size = SIZE
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport.transparent_bg = false
		add_child(viewport)
		viewport.add_child(frozen)
		for path: String in targets:
			var image_path := PreviewFiles.image_path(path, targets[path])
			_pending_images[image_path] = int(_pending_images.get(image_path, 0)) + 1
		pending += targets.size()
		_finish(viewport, targets)
		return

func _restore_drawers(source: Node, target: Node) -> void:
	if source is MapRoute:
		target.set_script(source.get_script())
		target.curve = source.curve.duplicate() if source.curve != null else null
		for property in ["route_id", "start_point", "end_point", "dash_spacing", "dash_length", "line_width", "light_color", "glow_color", "shadow_color", "shadow_width", "exploration_full", "exploration_hint_start", "exploration_hint_end", "exploration_hint_length"]:
			target.set(property, source.get(property))
	if target is AnimatedSprite2D: target.pause()
	for i in source.get_child_count(): _restore_drawers(source.get_child(i), target.get_child(i))

func _finish(viewport: SubViewport, targets: Dictionary) -> void:
	var tree := get_tree()
	if tree != null:
		await tree.process_frame
		await RenderingServer.frame_post_draw
	var texture := viewport.get_texture() if is_instance_valid(viewport) else null
	var image := texture.get_image() if texture != null else null
	if is_instance_valid(viewport): viewport.queue_free()
	var bytes := image.save_webp_to_buffer(true, 0.85) if image != null else PackedByteArray()
	for path: String in targets:
		var digest: String = targets[path]
		var image_path := PreviewFiles.image_path(path, digest)
		_pending_images[image_path] -= 1
		if _pending_images[image_path] == 0: _pending_images.erase(image_path)
		pending -= 1
		# A slot may already have been overwritten or removed while drawing.
		if digest not in PreviewFiles.retained_hashes(path): continue
		var error := _publish(image_path, bytes)
		if error == OK:
			PreviewFiles.prune(path)
			preview_ready.emit(path)
		else:
			push_warning("存档已保存，位置截图写入失败：" + error_string(error))
			preview_failed.emit(path)

func _publish(image_path: String, bytes: PackedByteArray) -> Error:
	if bytes.is_empty(): return ERR_UNAVAILABLE
	var target := ProjectSettings.globalize_path(image_path)
	var tmp := target.trim_suffix(".webp") + ".tmp.webp"
	var backup := target.trim_suffix(".webp") + ".bak.webp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	var stored := file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	file.close()
	if not stored and error == OK: error = ERR_FILE_CANT_WRITE
	var had_target := FileAccess.file_exists(target)
	if error == OK and had_target:
		if FileAccess.file_exists(backup): error = DirAccess.remove_absolute(backup)
		if error == OK: error = DirAccess.rename_absolute(target, backup)
	if error == OK:
		error = DirAccess.rename_absolute(tmp, target)
		if had_target:
			if error == OK: DirAccess.remove_absolute(backup)
			else: DirAccess.rename_absolute(backup, target)
	if error != OK and FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
	return error
