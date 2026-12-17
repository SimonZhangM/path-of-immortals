extends CanvasLayer
## Isolated art preview: no save creation, map loading, or gameplay mutation.
signal closed
const Screen = preload("res://scripts/entry/loading_screen.gd")
const EntryMusic = preload("res://scripts/entry/entry_music.gd")
var view: Screen
var elapsed := 0.0
var duration := 10.0
var finished := false
var _closing := false

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	view = Screen.new()
	view.name = "LoadingScreen"
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	duration = maxf(0.1, float(view.config.preview_seconds))

func _process(delta: float) -> void:
	if finished: return
	elapsed = minf(elapsed + delta, duration)
	# Demonstration only. The reusable view itself has no timer-driven progress.
	var ratio := elapsed / duration
	view.set_progress(lerpf(ratio, smoothstep(0.0, 1.0, ratio), 0.65))
	finished = elapsed >= duration

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_preview()
	get_viewport().set_input_as_handled()

func close_preview() -> void:
	if _closing: return
	_closing = true
	if is_inside_tree(): EntryMusic.ensure_for(get_tree())
	closed.emit()
	queue_free()
