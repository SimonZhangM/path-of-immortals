class_name MapEventPicture
extends Control

signal dismissed
signal layout_changed
signal opacity_changed(alpha: float)
const FADE_IN_SECONDS := 0.5
const FADE_OUT_SECONDS := 0.5
const CROSSFADE_SECONDS := 0.5
const RUYI_FRAME := preload("res://assets/map-event-picframe-ruyi.png")
# Keep the established dialogue and choice-button layout independent of the
# transparent margins on the new frame. The JSON slot is in texture pixels.
const STORY_LAYOUT_SIZE := Vector2(1471, 907)
const STORY_LAYOUT_WINDOW := Rect2(62, 91, 1349, 758)
var fade_in_seconds := FADE_IN_SECONDS
var fade_out_seconds := FADE_OUT_SECONDS
var frame: TextureRect
var illustration: TextureRect
var previous_illustration: TextureRect
var window: Control
var _slot := Rect2()
var _ruyi_clip: ShaderMaterial
var _ripple: ShaderMaterial
var requested_visible := false
var _requested_frame: Texture2D
var _requested_image: Texture2D
var _requested_slot := Rect2()
var _group_tween: Tween
var _image_tween: Tween
var _fading_out := false
var _revision := 0

func _init() -> void:
	name = "EventPicture"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	window = Control.new()
	window.name = "ImageWindow"
	window.clip_contents = true
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(window)
	previous_illustration = TextureRect.new()
	previous_illustration.name = "PreviousIllustration"
	previous_illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	previous_illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	previous_illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	previous_illustration.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	window.add_child(previous_illustration)
	previous_illustration.hide()
	illustration = TextureRect.new()
	illustration.name = "Illustration"
	illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(illustration)
	frame = TextureRect.new()
	frame.name = "Frame"
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	illustration.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(frame)
	hide()

func configure(frame_texture: Texture2D, image_texture: Texture2D, image_slot: Array, cut := false, ripple_from: Texture2D = null) -> void:
	var slot := Rect2(image_slot[0], image_slot[1], image_slot[2], image_slot[3])
	if requested_visible and _same_texture(_requested_frame,frame_texture) and _same_texture(_requested_image,image_texture) and _requested_slot==slot:
		return
	requested_visible = true
	_requested_frame = frame_texture
	_requested_image = image_texture
	_requested_slot = slot
	_revision += 1
	var revision := _revision
	var entering := not visible
	var was_fading_out := _fading_out
	var frame_changed := not _same_texture(frame.texture,frame_texture)
	_fading_out = false
	if cut:
		_cancel_group_tween()
		_install(frame_texture,image_texture,slot,false)
		_set_group_alpha(1.0)
		show()
		return
	# A same-frame image change must not restart an unfinished entrance curve.
	if entering or was_fading_out or frame_changed: _cancel_group_tween()
	if not entering and frame_changed:
		# A changed frame ends one complete picture before introducing the next.
		_fading_out = true
		_fade_group(0,fade_out_seconds,func():
			if revision!=_revision: return
			_fading_out = false
			_install(frame_texture,image_texture,slot,false)
			_fade_group(1,fade_in_seconds))
		return
	var ripple := ripple_from!=null and not was_fading_out and illustration.texture==ripple_from
	_install(frame_texture,image_texture,slot,not entering,ripple)
	if entering:
		_set_group_alpha(0)
		show()
		_fade_group(1,fade_in_seconds)
	elif was_fading_out:
		# Same-frame continuations cancel an outgoing fade without replaying it.
		_fade_group(1,fade_in_seconds*(1-modulate.a))
	elif modulate.a<1 and _group_tween==null:
		_fade_group(1,fade_in_seconds*(1-modulate.a))

func dismiss(immediate := false) -> void:
	if not requested_visible: return
	requested_visible = false
	_revision += 1
	var revision := _revision
	_cancel_group_tween()
	_fading_out = true
	_fade_group(0,0.0 if immediate else fade_out_seconds,func():
		if revision!=_revision: return
		_fading_out = false
		_cancel_image_tween()
		hide()
		dismissed.emit())

func _install(frame_texture: Texture2D, image_texture: Texture2D, slot: Rect2, crossfade: bool, ripple := false) -> void:
	frame.texture = frame_texture
	_slot = slot
	var source: Texture2D = frame_texture.atlas if frame_texture is AtlasTexture else frame_texture
	if source == RUYI_FRAME and frame_texture.get_size() == RUYI_FRAME.get_size():
		if _ruyi_clip == null:
			_ruyi_clip = ShaderMaterial.new()
			_ruyi_clip.shader = preload("res://scripts/ui/dialogue_ruyi_clip.gdshader")
		_ruyi_clip.set_shader_parameter("slot_size", slot.size)
	else:
		_ruyi_clip = null
	# Both pages must expose the map through the same curls during a crossfade.
	illustration.material = _ruyi_clip
	previous_illustration.material = _ruyi_clip
	if not _same_texture(illustration.texture,image_texture):
		_cancel_image_tween()
		previous_illustration.texture = illustration.texture
		illustration.texture = image_texture
		if crossfade and previous_illustration.texture!=null:
			_image_tween = create_tween().set_ignore_time_scale(true)
			if ripple and _ruyi_clip!=null and previous_illustration.texture.get_size()==image_texture.get_size():
				# Both images share the covered UVs. Only the illustration folds, never the frame.
				previous_illustration.hide()
				illustration.modulate.a = 1
				_ripple = ShaderMaterial.new()
				_ripple.shader = preload("res://scripts/ui/dialogue_mirror_ripple.gdshader")
				_ripple.set_shader_parameter("previous_image",previous_illustration.texture)
				_ripple.set_shader_parameter("window_size",window.size)
				_ripple.set_shader_parameter("slot_size",slot.size)
				illustration.material = _ripple
				_image_tween.tween_method(func(t: float): _ripple.set_shader_parameter("progress",t),0.0,1.0,CROSSFADE_SECONDS)
			else:
				# An opaque old image under the incoming image avoids a transparent dip.
				previous_illustration.show()
				illustration.modulate.a = 0
				_image_tween.tween_property(illustration,"modulate:a",1.0,CROSSFADE_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_image_tween.finished.connect(_finish_image_tween)
			play_after_preparation_frame(_image_tween)
		else:
			previous_illustration.texture = null
	layout_changed.emit()

func _fade_group(alpha: float, seconds: float, finished := Callable()) -> void:
	if seconds<=0 or is_equal_approx(modulate.a,alpha):
		_set_group_alpha(alpha)
		if finished.is_valid(): finished.call()
		return
	_group_tween = create_tween().set_ignore_time_scale(true)
	_group_tween.tween_method(_set_group_alpha,modulate.a,alpha,seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_group_tween.finished.connect(func():
		_group_tween = null
		if finished.is_valid(): finished.call())
	play_after_preparation_frame(_group_tween)

func play_after_preparation_frame(tween: Tween) -> void:
	# Loading artwork or saving a dialogue line can make the current frame long.
	# Its delta reaches tweens next frame: present the initial opacity first,
	# then start on a fresh frame instead of consuming the whole fade at once.
	tween.pause()
	if not is_inside_tree(): return
	await get_tree().process_frame
	if not is_inside_tree(): return
	await get_tree().process_frame
	if not is_inside_tree(): return
	if tween.is_valid() and is_zero_approx(tween.get_total_elapsed_time()):
		tween.play()

func _set_group_alpha(alpha: float) -> void:
	modulate.a = alpha
	opacity_changed.emit(alpha)

func _cancel_group_tween() -> void:
	if _group_tween!=null: _group_tween.kill()
	_group_tween = null

func _cancel_image_tween() -> void:
	if _image_tween!=null: _image_tween.kill()
	_finish_image_tween()

func _finish_image_tween() -> void:
	_image_tween = null
	illustration.modulate.a = 1
	previous_illustration.hide()
	previous_illustration.texture = null
	if _ripple!=null:
		illustration.material = _ruyi_clip
		_ripple = null

func _same_texture(first: Texture2D, second: Texture2D) -> bool:
	if first==second: return true
	if first is AtlasTexture and second is AtlasTexture:
		return first.atlas==second.atlas and first.region==second.region and first.margin==second.margin
	return false

func layout_for(view_size: Vector2, dialogue_rect: Rect2) -> void:
	if frame.texture == null:
		return
	var gap := 16.0 * view_size.x / 1920.0
	var top := view_size.y * 0.3
	var available_height := maxf(1.0, dialogue_rect.position.y - gap - top)
	var layout_size := STORY_LAYOUT_SIZE if _ruyi_clip != null else frame.texture.get_size()
	var layout_window := STORY_LAYOUT_WINDOW if _ruyi_clip != null else _slot
	var factor := minf(dialogue_rect.size.x / layout_size.x, available_height / layout_size.y)
	var previous_height := layout_size.y * factor
	# Enlarge around the previous bottom center, preserving the dialogue gap.
	factor *= (4.0 / 3.0) * 1.25
	size = layout_size * factor
	position = Vector2((view_size.x - size.x) * 0.5, top + previous_height - size.y)
	window.position = layout_window.position * factor
	window.size = layout_window.size * factor
	illustration.size = window.size
	previous_illustration.size = window.size
	if _ruyi_clip != null:
		var ratio := window.size / _slot.size
		frame.stretch_mode = TextureRect.STRETCH_SCALE
		frame.size = frame.texture.get_size() * ratio
		frame.position = window.position - _slot.position * ratio
		_ruyi_clip.set_shader_parameter("window_size", window.size)
		if _ripple!=null: _ripple.set_shader_parameter("window_size",window.size)
	else:
		frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.position = Vector2.ZERO
		frame.size = size
