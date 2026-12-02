extends CanvasLayer
## Root-owned veil survives scene removal; never expose the viewport clear color.
var veil: ColorRect

func _ready() -> void:
	layer = 250
	process_mode = Node.PROCESS_MODE_ALWAYS
	veil = ColorRect.new()
	veil.color = Color(0, 0, 0, 0)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func cover() -> void:
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(veil, "color:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	await RenderingServer.frame_post_draw

func reveal() -> void:
	# At least one incoming frame must exist before the black cover fades away.
	await RenderingServer.frame_post_draw
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(veil, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	queue_free()

func reveal_after_scene() -> void:
	await get_tree().scene_changed
	await reveal()

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouse or event is InputEventAction or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
