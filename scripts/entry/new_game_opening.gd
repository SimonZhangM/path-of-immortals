extends Control
## The router owns map readiness. This view only gates the visual/audio handoff.
signal completed

const CLIP := "res://assets/opening-qingshi.ogv"
const HOLD_AT := 6.0
const PLAYBACK_LIMIT := 10.0
const SKIP_FADE := 0.32

var video := VideoStreamPlayer.new()
var skip_button := Button.new()
var status := Label.new()
var done := false
var _started := false
var _skipping := false
var _progress := 0.0
var _play_time := 0.0
var _hint_time := 0.0

func _ready() -> void:
	name = "NewGameOpening"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	video.name = "Chapter"
	video.expand = true
	video.bus = "Effects"
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video.finished.connect(_finish)
	add_child(video)
	video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["SimSun", "宋体", "Noto Serif CJK SC", "serif"])
	skip_button.text = "跳过  Esc"
	skip_button.name = "Skip"
	skip_button.set_meta(&"silent_ui_click", true)
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	skip_button.pressed.connect(skip)
	add_child(skip_button)
	skip_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	status.name = "LoadingProgress"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	for label: Control in [skip_button, status]:
		label.add_theme_font_override("font", font)
		label.add_theme_color_override("font_color", Color("f6eac7"))
		label.add_theme_color_override("font_outline_color", Color("10221de0"))
		label.add_theme_constant_override("outline_size", 4)
		label.hide()
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("0a1a1faa") if state == "normal" else Color("153833ee")
		style.set_corner_radius_all(6)
		style.set_content_margin_all(12)
		skip_button.add_theme_stylebox_override(state, style)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var scale_factor := minf(size.x / 1920.0, size.y / 1080.0)
	var font_size := maxi(16, roundi(22 * scale_factor))
	skip_button.add_theme_font_size_override("font_size", font_size)
	status.add_theme_font_size_override("font_size", font_size)
	skip_button.offset_right = -42 * scale_factor
	skip_button.offset_bottom = -30 * scale_factor
	skip_button.offset_left = skip_button.offset_right - 148 * scale_factor
	skip_button.offset_top = skip_button.offset_bottom - 54 * scale_factor
	status.offset_top = -86 * scale_factor
	status.offset_bottom = -20 * scale_factor

func start() -> void:
	if _started or done: return
	_started = true
	video.play()
	if not video.is_playing(): _finish()

func set_progress(value: float) -> void:
	_progress = value
	status.text = "加载中  %d%%" % floori(100.0 * value)
	if value >= 1.0:
		status.hide()
		if video.paused: video.paused = false

func _process(delta: float) -> void:
	if not _started or done or _skipping: return
	if _hint_time > 0.0 and not skip_button.is_hovered():
		_hint_time -= delta
		if _hint_time <= 0.0: skip_button.hide()
	if video.paused: return
	_play_time += delta
	# Hold the fully lit frame before the baked two-second fade on slower devices.
	if _progress < 1.0 and video.stream_position >= HOLD_AT:
		video.paused = true
		status.show()
	elif not video.is_playing() or _play_time > PLAYBACK_LIMIT:
		# A stalled decoder must never strand a valid new character.
		_finish()

func allow_skip_gui(event: InputEvent) -> bool:
	if not _started or done or _skipping or not is_inside_tree() or get_tree().paused: return false
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_SPACE]:
		skip()
	elif event is InputEventMouseMotion and event.relative.length_squared() > 0.0:
		_hint_time = 2.0
		skip_button.show()
		# GUI needs the exit motion too, otherwise hover keeps the hint visible.
		return true
	return event is InputEventMouse and skip_button.visible and skip_button.get_global_rect().has_point(event.position)

func skip() -> void:
	if not _started or done or _skipping: return
	_skipping = true
	skip_button.hide()
	if not is_inside_tree():
		_finish()
		return
	var fade := create_tween().set_parallel().set_ignore_time_scale(true)
	fade.tween_property(video, "modulate:a", 0.0, SKIP_FADE)
	fade.tween_property(video, "volume", 0.0, SKIP_FADE)
	await fade.finished
	_finish()

func _finish() -> void:
	if done: return
	done = true
	video.stop()
	video.hide()
	skip_button.hide()
	status.visible = _progress < 1.0
	completed.emit()
