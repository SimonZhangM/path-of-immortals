extends HBoxContainer
## Story options share the picture's entrance, or its curve when introduced later.
var _dialogue: MapDialogue
var _entrance: Tween
var _following_picture := false
var _presented := false

func _init(dialogue_view: MapDialogue) -> void:
	_dialogue = dialogue_view
	hide()
	visibility_changed.connect(_visibility_changed)
	_dialogue.picture.opacity_changed.connect(_picture_opacity_changed)

func _visibility_changed() -> void:
	if not visible:
		stop_entrance()
		_presented = false
		modulate.a = 1
		return
	# Hiding/showing the whole map must not replay an already-present choice.
	if _presented or not is_inside_tree(): return
	_presented = true
	var picture := _dialogue.picture
	if not picture.requested_visible:
		modulate.a = 1
		return
	if picture.modulate.a < 1.0:
		_following_picture = true
		modulate.a = picture.modulate.a
		return
	modulate.a = 0
	# Bind to the dialogue so the system menu pauses this entrance as well.
	_entrance = _dialogue.create_tween().set_ignore_time_scale(true)
	_entrance.tween_property(self,"modulate:a",1.0,picture.fade_in_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_entrance.finished.connect(func(): _entrance = null)
	picture.play_after_preparation_frame(_entrance)

func _picture_opacity_changed(alpha: float) -> void:
	if not _following_picture or not visible: return
	if not _dialogue.picture.requested_visible:
		_following_picture = false
		return
	modulate.a = alpha
	if is_equal_approx(alpha,1.0): _following_picture = false

func stop_entrance() -> void:
	if _entrance!=null: _entrance.kill()
	_entrance = null
	_following_picture = false

func _exit_tree() -> void:
	stop_entrance()
