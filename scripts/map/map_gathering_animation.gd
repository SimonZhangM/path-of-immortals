class_name MapGatheringAnimation
extends Control

signal finished

var sprite := AnimatedSprite2D.new()
var frame_count := 0
var duration_seconds := 0.0
var content_rect := Rect2()
var _frame_size := Vector2.ZERO
var _display_size := 384.0
var _playing := false

func _init() -> void:
	name = "MapGatheringAnimation"
	z_index = 43
	mouse_filter = MOUSE_FILTER_STOP
	hide()
	# The transparent full-screen control blocks input without dimming the map.
	sprite.name = "GatheringTool"
	sprite.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(sprite)
	sprite.animation_finished.connect(_on_finished)
	resized.connect(func(): _layout.call_deferred())

func prepare(options: MapGatheringOptions, method_id: String) -> String:
	var config := options.gathering_animation
	if config.is_empty(): return "采集动画尚未配置。"
	var method: Dictionary = {}
	for entry: Dictionary in options.methods:
		if entry.id == method_id: method = entry
	if method.is_empty() or not _positive_number(method.get("animation_duration_seconds")):
		return "采集动画时长无效。"
	for key in ["columns", "rows", "frame_count", "display_size"]:
		if not ContentRegistry._positive_integer(config.get(key)): return "采集动画尺寸无效。"
	var dimensions: Variant = config.get("frame_size")
	if not dimensions is Array or dimensions.size() != 2: return "采集动画单帧尺寸无效。"
	for value: Variant in dimensions:
		if not ContentRegistry._positive_integer(value): return "采集动画单帧尺寸无效。"
	var frame_size := Vector2(dimensions[0], dimensions[1])
	var bounds: Variant = config.get("content_rect")
	if not bounds is Array or bounds.size() != 4: return "采集动效可视区域无效。"
	for value: Variant in bounds:
		if not ContentRegistry._nonnegative_integer(value): return "采集动效可视区域无效。"
	var rect := Rect2(bounds[0], bounds[1], bounds[2], bounds[3])
	if not rect.has_area() or not Rect2(Vector2.ZERO, frame_size).encloses(rect): return "采集动效可视区域越界。"
	var fps: Variant = config.get("fps")
	if not _positive_number(fps): return "采集动画帧率无效。"
	var texture_path: Variant = config.get("texture")
	if not texture_path is String or not ResourceLoader.exists(texture_path, "Texture2D"): return "采集动画图片缺失。"
	var texture := load(texture_path) as Texture2D
	if texture == null or texture.get_size() != frame_size * Vector2(config.columns, config.rows): return "采集精灵图尺寸不符。"
	if config.frame_count > config.columns * config.rows: return "采集动画帧数超出图片范围。"
	var cycle: Array[AtlasTexture] = []
	for index in int(config.frame_count):
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(Vector2(index % int(config.columns), index / int(config.columns)) * frame_size, frame_size)
		frame.filter_clip = true
		cycle.append(frame)
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(&"gathering")
	frames.set_animation_speed(&"gathering", float(fps))
	frames.set_animation_loop(&"gathering", false)
	duration_seconds = float(method.animation_duration_seconds)
	# Repeat the configured cycle. Current methods span exactly one, two or
	# three full cycles (herbalism 30 FPS, mining 25 FPS).
	var frame_units := duration_seconds * float(fps)
	frame_count = maxi(1, ceili(frame_units - 0.000001))
	for index in frame_count:
		frames.add_frame(&"gathering", cycle[index % cycle.size()], minf(1.0, frame_units - index))
	sprite.stop()
	sprite.sprite_frames = frames
	sprite.animation = &"gathering"
	content_rect = rect
	_frame_size = frame_size
	_display_size = float(config.display_size)
	sprite.offset = frame_size * 0.5 - content_rect.get_center()
	sprite.flip_h = false
	return ""

static func _positive_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) > 0.0

func play_prepared() -> void:
	_playing = true
	show()
	_layout()
	sprite.play(&"gathering")
	sprite.set_frame_and_progress(0, 0.0)

func dismiss() -> void:
	_playing = false
	sprite.stop()
	hide()

func _layout() -> void:
	if _frame_size.x <= 0.0: return
	# Fixed union-of-frames bounds keep the whole motion centered without jitter.
	sprite.position = size * 0.5
	var ui_scale := minf(size.x / 1920.0, size.y / 1080.0)
	sprite.scale = Vector2.ONE * ui_scale * _display_size / maxf(_frame_size.x, _frame_size.y)

func _on_finished() -> void:
	if not _playing: return
	_playing = false
	hide()
	finished.emit()
