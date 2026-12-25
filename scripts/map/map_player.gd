class_name MapPlayer
extends AnimatedSprite2D

var _action_scales: Dictionary = {}
var _action_offsets: Dictionary = {}
var _definition: Dictionary = {}
var presentation_gender := "male"
var presentation_level := 1
var _requested_level := 1
var _locator: Node2D
# Optional per-layout draw order for streets that cross at different depths.
var route_depth: Callable

# This hint only selects artwork. Full save validation and identity restoration
# still happen in MapLoadoutStore, including recovery of legacy saves.
static func appearance_hint(snapshot: Dictionary) -> Dictionary:
	var narrative: Variant = snapshot.get("narrative")
	var identity: Variant = narrative.get("identity") if narrative is Dictionary else null
	var female: bool = identity is Dictionary and identity.get("gender") is String and identity.gender == "female"
	var growth: Variant = snapshot.get("growth")
	var realm: Variant = growth.get("realm") if growth is Dictionary else null
	var level := 1
	if (realm is int or realm is float) and realm >= 0 and realm <= 5 and int(realm) == realm:
		level += int(realm)
	return {"gender": "female" if female else "male", "level": level}

static func _available_level(definition: Dictionary, gender: String, requested: int) -> int:
	# Use the closest supplied lower realm until the next realm's art exists.
	var levels: Dictionary = definition.get("animations_by_level", {})
	for level in range(clampi(requested, 1, 6), 1, -1):
		if levels.get("level%d" % level, {}).has(gender): return level
	return 1

static func animation_set(definition: Dictionary, gender: String, level: int) -> Dictionary:
	var selected_level := _available_level(definition, gender, level)
	if selected_level > 1:
		return definition.animations_by_level["level%d" % selected_level][gender]
	return definition.get("animations_by_gender", {}).get(gender, definition.animations)

func configure(definition: Dictionary, gender: String = "male", level: int = 1) -> String:
	var initial_facing: String = definition.get("initial_facing", "right")
	if initial_facing not in ["left", "right"]:
		return "地图角色初始朝向无效：" + initial_facing
	var selected_gender := "female" if gender == "female" else "male"
	var selected_level := _available_level(definition, selected_gender, level)
	var animations := animation_set(definition, selected_gender, selected_level)
	if not animations.has_all(["idle", "walk", "run"]):
		return "地图角色动作配置不完整：" + selected_gender
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var base_frame_size := Vector2(definition.frame_size[0], definition.frame_size[1])
	_action_scales.clear()
	_action_offsets.clear()
	for action in ["idle", "walk", "run"]:
		var entry: Dictionary = animations[action]
		var dimensions: Array = entry.get("frame_size", definition.frame_size)
		var frame_size := Vector2(dimensions[0], dimensions[1])
		var texture := load(entry.texture) as Texture2D
		var auto_slice: bool = entry.get("auto_slice", false)
		var sheet_frames: int = entry.get("sheet_frames", entry.frames)
		var regions: Array = entry.get("frame_regions", [])
		if int(entry.frames) <= 0 or sheet_frames <= 0:
			return "地图角色精灵表帧数无效：" + action
		if not regions.is_empty():
			if regions.size() != sheet_frames or texture == null:
				return "地图角色切片数量无效：" + action
			for region in regions:
				if not region is Array or region.size() != 4:
					return "地图角色切片区域无效：" + action
				for value in region:
					if not (value is int or value is float) or float(value) != floorf(float(value)):
						return "地图角色切片坐标无效：" + action
				var rect := Rect2(region[0], region[1], region[2], region[3])
				if rect.size.x <= 0 or rect.size.y <= 0 or not Rect2(Vector2.ZERO, texture.get_size()).encloses(rect):
					return "地图角色切片区域越界：" + action
				if rect.size != Vector2(regions[0][2], regions[0][3]):
					return "地图角色切片尺寸须一致：" + action
			frame_size = Vector2(regions[0][2], regions[0][3])
		# Author-facing indices start at 1, following the configured source regions.
		var frame_order: Variant = entry.get("frame_order", range(1, int(entry.frames) + 1))
		if not frame_order is Array or frame_order.size() != int(entry.frames):
			return "地图角色播放顺序长度无效：" + action
		for source_frame in frame_order:
			if not (source_frame is int or source_frame is float):
				return "地图角色播放帧序号无效：" + action
			if float(source_frame) != floorf(float(source_frame)) or source_frame < 1 or source_frame > sheet_frames:
				return "地图角色播放帧序号越界：" + action
		# Optional relative durations preserve authored short frames.
		var durations: Variant = entry.get("frame_durations", [])
		if not durations is Array or (not durations.is_empty() and durations.size() != int(entry.frames)):
			return "地图角色逐帧时长数量无效：" + action
		for duration in durations:
			if not (duration is int or duration is float) or not is_finite(float(duration)) or float(duration) <= 0.0:
				return "地图角色逐帧时长无效：" + action
		if regions.is_empty() and auto_slice and texture != null:
			frame_size = Vector2(texture.get_width() / float(sheet_frames), texture.get_height())
		if frame_size.x <= 0 or frame_size.y <= 0 or texture == null or (regions.is_empty() and not auto_slice and texture.get_size() != Vector2(frame_size.x * sheet_frames, frame_size.y)):
			return "地图角色精灵表尺寸无效：" + action
		# Different-resolution sheets share a common displayed frame height.
		var display_height: float = entry.get("display_frame_height", base_frame_size.y)
		_action_scales[action] = float(definition.display_scale) * display_height / frame_size.y
		var foot: Array = entry.get("feet_offset", definition.feet_offset)
		_action_offsets[action] = Vector2(foot[0], foot[1])
		frames.add_animation(action)
		frames.set_animation_speed(action, entry.fps)
		frames.set_animation_loop(action, true)
		for playback_index in frame_order.size():
			var index := int(frame_order[playback_index]) - 1
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = Rect2(Vector2(index * frame_size.x, 0), frame_size)
			if not regions.is_empty():
				var region: Array = regions[index]
				frame.region = Rect2(region[0], region[1], region[2], region[3])
			elif auto_slice:
				# Slice by source columns even when trailing frames are excluded from playback.
				var left := roundf(index * texture.get_width() / float(sheet_frames))
				var right := roundf((index + 1) * texture.get_width() / float(sheet_frames))
				frame.region = Rect2(left, 0, right - left, texture.get_height())
			frames.add_frame(action, frame, 1.0 if durations.is_empty() else float(durations[playback_index]))
	_definition = definition.duplicate(true)
	presentation_gender = selected_gender
	presentation_level = selected_level
	_requested_level = clampi(level, 1, 6)
	sprite_frames = frames
	if not animation_changed.is_connected(_apply_animation_layout):
		animation_changed.connect(_apply_animation_layout)
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	flip_h = initial_facing == "left"
	play("idle")
	_apply_animation_layout()
	return ""

func apply_gender(gender: String) -> String:
	return apply_appearance(gender, _requested_level)

func apply_appearance(gender: String, level: int = 1) -> String:
	var selected_gender := "female" if gender == "female" else "male"
	if _definition.is_empty(): return ""
	var selected_level := _available_level(_definition, selected_gender, level)
	if selected_gender == presentation_gender and selected_level == presentation_level:
		_requested_level = clampi(level, 1, 6)
		return ""
	# Identity is restored after map construction. Keep the current location,
	# facing and action when selecting the corresponding presentation assets.
	var previous_action := animation
	var previous_facing := flip_h
	var was_playing := is_playing()
	var phase := (float(frame) + frame_progress) / sprite_frames.get_frame_count(previous_action)
	var error := configure(_definition, selected_gender, level)
	if not error.is_empty(): return error
	flip_h = previous_facing
	play(previous_action)
	var next_frame := phase * sprite_frames.get_frame_count(previous_action)
	set_frame_and_progress(int(next_frame), fmod(next_frame, 1.0))
	if not was_playing: pause()
	_apply_animation_layout()
	return ""

func _apply_animation_layout() -> void:
	if _action_scales.has(String(animation)):
		scale = Vector2.ONE * float(_action_scales[String(animation)])
		offset = _action_offsets[String(animation)]
		if _locator != null: _align_locator()

func _align_locator() -> void:
	_locator.position = offset
	# Fit the original 96px ring around the torso at every pose's sprite scale.
	var frame_height := sprite_frames.get_frame_texture(animation, 0).get_height()
	_locator.scale = Vector2.ONE * frame_height * 0.85 / 96.0

func show_locator() -> void:
	if _locator == null:
		_locator = preload("res://scenes/maps/player_locator_ring.tscn").instantiate()
		add_child(_locator)
		_align_locator()
	_locator.show()
	var animation_player: AnimationPlayer = _locator.get_node("AnimationPlayer")
	animation_player.play(&"pulse")
	animation_player.seek(0, true)
	_locator.get_node("Lifetime").start()

func action_scale_in_canvas(action: String) -> Vector2:
	# Presentation overlays must include the map camera's current zoom/fit scale.
	return get_parent().get_global_transform_with_canvas().get_scale() * float(_action_scales.get(action, scale.x))

func present(travel: MapTravelState) -> void:
	var movement := travel.map_position - position
	if absf(movement.x) > 0.001:
		flip_h = movement.x < 0
	position = travel.map_position
	if route_depth.is_valid():
		z_index = route_depth.call(travel)
	var action := "idle" if travel.paused else travel.mode
	if animation != StringName(action):
		play(action)
