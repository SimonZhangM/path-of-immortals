extends MapEventPicture
## The picture owns both fades. Its first-qi effect lives through the outgoing fade.
signal exit_started
const FirstQiEffect := preload("res://scripts/presentation/breakthrough_vfx/first_qi.gd")
var _effect: FirstQiEffect

func _init() -> void:
	super._init()
	name="BreakthroughIllustration"
	z_index=20
	mouse_filter=Control.MOUSE_FILTER_STOP
	fade_in_seconds=1.0
	fade_out_seconds=1.0
	frame.hide()
	dismissed.connect(_clear_effect)
	opacity_changed.connect(_sync_effect_clock)

func present(texture: Texture2D, is_female := false) -> void:
	if requested_visible and illustration.texture == texture:
		return
	_clear_effect()
	window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	illustration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	previous_illustration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	configure(null,texture,[0,0,texture.get_width(),texture.get_height()])
	if not preload("res://scripts/settings/game_settings.gd").value("ui_particles", true): return
	_effect = FirstQiEffect.new()
	_effect.attach(illustration, is_female)
	_sync_effect_clock(modulate.a)

func _sync_effect_clock(alpha: float) -> void:
	# The picture holds at zero for preparation frames when loading the artwork.
	if _effect != null:
		_effect.set_process(alpha > 0.0)

func _clear_effect() -> void:
	if _effect == null:
		return
	illustration.material = null
	_effect.free()
	_effect = null

func dismiss(immediate := false) -> void:
	if not requested_visible: return
	exit_started.emit()
	super.dismiss(immediate)

func handle_input(event: InputEvent) -> bool:
	if not is_visible_in_tree(): return false
	var advance: bool=event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
	if event is InputEventKey:
		advance=event.pressed and not event.echo and (event.keycode==KEY_SPACE or event.physical_keycode==KEY_SPACE)
	if advance and requested_visible and _group_tween==null: dismiss()
	get_viewport().set_input_as_handled()
	return true
