class_name MapDialogue
extends Control

signal advance_requested

const PLAYER_FRAMES = preload("res://scripts/presentation/player_portrait_frames.gd")
const STORY_PORTRAIT_FRAME := preload("res://assets/UI-portrait-putongren.webp")
const Settings = preload("res://scripts/settings/game_settings.gd")
const Illustration = preload("res://scripts/dialogue/dialogue_illustration.gd")
const Playback = preload("res://scripts/dialogue/dialogue_playback.gd")
const MARKER_BREATH_SECONDS := 2.6
const MARKER_MIN_ALPHA := 0.40
const NAMEPLATE_OFFSET_Y := -1.0
var player_status: MapPlayerStatus
var playback := Playback.new()
var _phase := ""

var backdrop: ColorRect
var background: TextureRect
var portrait: TextureRect
var portrait_rim: TextureRect
var _player_rim := false
var _body_mask: ShaderMaterial
var _cloud_light := preload("res://scripts/map/dialogue_cloud_light.gd").new()
var _round_rim := ShaderMaterial.new()
var text_label: RichTextLabel
var error_label: Label
var speaker_name: Label
var next_marker: TextureRect
var _marker_elapsed := 0.0
var picture: MapEventPicture
var root_display: Control
var _art: Dictionary = {}
var _textures: Dictionary = {}
var _pressed := false
var _press_position := Vector2.ZERO
var _dragged := false
var _follow_picture_opacity := false

func _init() -> void:
	name = "MapDialogue"
	z_index = 20
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	# Sample the map before drawing the picture, portraits and dialogue body.
	backdrop = ColorRect.new()
	backdrop.name = "StoryBackdrop"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.color = Color("#0B1219")
	var focus := ShaderMaterial.new()
	focus.shader = preload("res://scripts/ui/dialogue_backdrop.gdshader")
	backdrop.material = focus
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture = MapEventPicture.new()
	add_child(picture)
	root_display = preload("res://scripts/dialogue/dialogue_root_display.gd").new()
	picture.window.add_child(root_display)
	picture.window.resized.connect(root_display.update_layout)
	picture.layout_changed.connect(_layout)
	picture.opacity_changed.connect(func(alpha: float):
		if _follow_picture_opacity: _set_body_alpha(alpha))
	picture.dismissed.connect(func():
		root_display.dismiss()
		if _phase.is_empty(): hide())
	portrait = _image("SpeakerPortrait")
	portrait.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var portrait_mask := ShaderMaterial.new()
	portrait_mask.shader = preload("res://scripts/ui/portrait_mask.gdshader")
	portrait.material = portrait_mask
	# The portrait overlaps the aperture slightly; draw the rim on top.
	background = _image("DialogueBackground")
	background.add_child(_cloud_light)
	Settings.watch_effect(self, "ui_particles", _sync_cloud_light)
	_body_mask = ShaderMaterial.new()
	_body_mask.shader = preload("res://scripts/ui/dialogue_body_mask.gdshader")
	_body_mask.set_shader_parameter("ruyi_frame", MapEventPicture.RUYI_FRAME)
	portrait_rim = _image("SpeakerPortraitFrame")
	_round_rim.shader = preload("res://scripts/ui/dialogue_portrait_ring.gdshader")
	text_label = RichTextLabel.new()
	text_label.name = "DialogueText"
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text_label.scroll_active = false
	text_label.add_theme_color_override("default_color", Color.WHITE)
	var font := preload("res://scripts/ui/ui_fonts.gd").kaiti()
	text_label.add_theme_font_override("normal_font", font)
	# MapDialogueText uses the bold span exclusively for recognized place names.
	var location_font := preload("res://scripts/ui/ui_fonts.gd").simsun(700)
	text_label.add_theme_font_override("bold_font", location_font)
	add_child(text_label)
	speaker_name = Label.new()
	speaker_name.name = "SpeakerName"
	speaker_name.clip_text = true
	speaker_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	speaker_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speaker_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speaker_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speaker_name.add_theme_font_override("font", font)
	speaker_name.add_theme_color_override("font_color", Color.WHITE)
	add_child(speaker_name)
	error_label = Label.new()
	error_label.name = "DialogueError"
	error_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.add_theme_font_override("font",font)
	error_label.add_theme_color_override("font_color",Color("ffb8ad"))
	var notice := StyleBoxFlat.new()
	notice.bg_color = Color("101721f5")
	notice.set_corner_radius_all(6)
	notice.set_content_margin_all(6)
	error_label.add_theme_stylebox_override("normal",notice)
	error_label.hide()
	add_child(error_label)
	next_marker = _image("NextMarker")
	next_marker.hidden.connect(func():
		_marker_elapsed = 0.0
		next_marker.self_modulate.a = 1.0)
	resized.connect(_layout)

func _image(node_name: String) -> TextureRect:
	var image := TextureRect.new()
	image.name = node_name
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(image)
	return image

func prepare(registry: MapEventRegistry) -> String:
	for event: Dictionary in registry.events.values():
		if event.type != "dialogue":
			continue
		var textures: Dictionary = {}
		for key in ["background", "portrait"]:
			var texture := load(event.presentation[key]) as Texture2D
			var values: Array = event.presentation[key + "_region"]
			var region := Rect2(values[0], values[1], values[2], values[3])
			if texture == null or not Rect2(Vector2.ZERO, texture.get_size()).encloses(region):
				return "地图对话图片或裁切区域无效：" + key
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = region
			textures[key] = atlas
		textures.speakers = {event.speaker_id: textures.portrait}
		if event.presentation.has("next_image"):
			textures.next_marker = load(event.presentation.next_image)
		for speaker_id in event.get("speakers", {}):
			var speaker: Dictionary = event.speakers[speaker_id]
			if speaker.portrait.is_empty():
				textures.speakers[speaker_id] = null
				continue
			var texture := load(speaker.portrait) as Texture2D
			var values: Array = speaker.portrait_region
			var region := Rect2(values[0], values[1], values[2], values[3])
			if texture == null or not Rect2(Vector2.ZERO, texture.get_size()).encloses(region):
				return "地图说话者头像裁切区域无效：" + speaker_id
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = region
			textures.speakers[speaker_id] = atlas
		var art := Illustration.art_for(event)
		if not art.is_empty():
			var sequence_error := Illustration.sequence_error(art,event.lines.size())
			if not sequence_error.is_empty(): return sequence_error
			var frame_texture := load(art.frame) as Texture2D
			if art.has("frame_region"):
				var crop: Array = art.frame_region
				var frame_atlas := AtlasTexture.new()
				frame_atlas.atlas = frame_texture
				frame_atlas.region = Rect2(crop[0], crop[1], crop[2], crop[3])
				frame_texture = frame_atlas
			var images: Array[Dictionary] = []
			for page: Dictionary in art.get("pages",[art]):
				if not page.get("cut",false) is bool: return "剧情插图切换方式无效。"
				var transition: Variant = page.get("transition","")
				if transition not in ["","mirror_ripple"] or (transition!="" and (images.is_empty() or page.get("cut",false))):
					return "剧情插图转场无效：" + event.id
				var shot := {"cut":page.get("cut",false),"transition":transition}
				for key in ["image","female_image"]:
					if key=="female_image" and not page.has(key): continue
					if not page.get(key) is String or not ResourceLoader.exists(page[key],"Texture2D"):
						return "剧情场景图片无效：" + event.id
					shot[key] = load(page[key]) as Texture2D
					if shot[key]==null: return "剧情场景图片无效：" + page[key]
				images.append(shot)
			var slot: Array = art.image_slot
			if frame_texture == null or not Rect2(Vector2.ZERO, frame_texture.get_size()).encloses(Rect2(slot[0], slot[1], slot[2], slot[3])):
				return "地图事件插画窗口超出框架或图片无效。"
			textures.illustration_frame = frame_texture
			textures.illustration_images = images
		_textures[event.id] = textures
	return ""

func present(event: Dictionary, line: String, speaker_id: String = "", phase: String = "dialogue", line_index: int = 0) -> void:
	var body_was_present := not _phase.is_empty() and visible and background.visible
	_phase = phase
	mouse_filter = Control.MOUSE_FILTER_STOP
	var art := Illustration.art_for(event)
	var page := Illustration.page_at(art,line_index)
	var page_text: String = art.get("page_text", "")
	var page_dialogue := phase=="illustration" and page>=0 and not page_text.is_empty()
	var show_dialogue := phase in ["dialogue","dialogue_paused"] or page_dialogue
	_art = event.presentation
	portrait_rim.texture = null
	_player_rim = false
	background.texture = _textures[event.id].background
	portrait.texture = _textures[event.id].speakers.get(speaker_id, _textures[event.id].portrait)
	var resolved_speaker: String = event.speaker_id if speaker_id.is_empty() else speaker_id
	if player_status != null and resolved_speaker == "base.map_player.chen_yu":
		portrait.texture = PLAYER_FRAMES.portrait_for(player_status.cultivation_rank_id, player_status.gender)
		speaker_name.text = player_status.display_name
		if _art.get("speaker_rims",false):
			portrait_rim.texture = STORY_PORTRAIT_FRAME
			_player_rim = true
	else:
		portrait.texture = PLAYER_FRAMES.npc_portrait(portrait.texture)
		var speaker: Dictionary = event.get("speakers", {}).get(resolved_speaker, {})
		speaker_name.text = speaker.get("name", event.get("speaker_name", ""))
		if _art.get("speaker_rims",false) and speaker.has("portrait_frame"):
			portrait_rim.texture = load(speaker.portrait_frame)
	var ordinary_rim := portrait_rim.texture == STORY_PORTRAIT_FRAME
	portrait_rim.material = _round_rim if ordinary_rim else null
	# The full canvas already has uniform scale. Avoid rounding its two axes separately.
	portrait_rim.stretch_mode = TextureRect.STRETCH_SCALE if ordinary_rim else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# The source regions used by the ink panel belong to the shared story atlas.
	background.material = _body_mask if portrait_rim.texture != null and _art.background == "res://assets/map-event-chatframe.webp" else null
	_sync_cloud_light(Settings.value("ui_particles", true))
	if not body_was_present:
		_cloud_light.restart()
	portrait_rim.visible = show_dialogue and portrait_rim.texture!=null
	next_marker.texture = _textures[event.id].get("next_marker")
	# A gallery caption is fully visible and never starts ordinary auto playback.
	set_line_text(page_text if page_dialogue else line,phase=="dialogue")
	background.visible = show_dialogue
	portrait.visible = show_dialogue and portrait.texture!=null
	text_label.visible = show_dialogue
	speaker_name.visible = show_dialogue and _art.has("name_rect")
	next_marker.visible = phase == "dialogue" and next_marker.texture != null
	var show_picture: bool = not art.is_empty() and (page>=0 if art.has("pages") else line_index>=int(art.get("start_line",0)))
	if art.has("end_line"):
		show_picture = show_picture and line_index<=int(art.end_line)
	# Only a joint entrance follows the picture. An authored later illustration
	# must never make an already visible dialogue box disappear and fade in again.
	if not body_was_present: _follow_picture_opacity = show_picture
	elif not show_picture or not show_dialogue: _follow_picture_opacity = false
	_set_body_alpha(picture.modulate.a if _follow_picture_opacity else 1.0)
	if show_picture:
		# The dialogue registry can be prepared before the saved identity is restored.
		var images: Array = _textures[event.id].illustration_images
		var shot: Dictionary = images[maxi(0,page)]
		# Only ripple from the preceding shot. Resuming inside the new page is a normal entrance.
		var ripple_from: Texture2D = null
		if shot.transition=="mirror_ripple" and page>0 and line_index==int(art.pages[page].line):
			ripple_from = _shot_texture(images[page-1])
		var target_image := _shot_texture(shot)
		picture.configure(_textures[event.id].illustration_frame, target_image, art.image_slot, shot.cut, ripple_from)
		root_display.present(art.get("root_display",{}),line_index,target_image.get_size())
	else:
		root_display.dismiss()
		picture.dismiss()
	show()
	_layout()

func _shot_texture(shot: Dictionary) -> Texture2D:
	if player_status!=null and player_status.gender=="female" and shot.has("female_image"):
		return shot.female_image
	return shot.image

func dismiss(immediate := false) -> void:
	_clear_error()
	_phase = ""
	playback.suspend()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_follow_picture_opacity = picture.visible
	if _follow_picture_opacity:
		_set_body_alpha(picture.modulate.a)
	else:
		for view in [background,portrait,portrait_rim,text_label,speaker_name,next_marker]: view.hide()
	picture.dismiss(immediate)
	if not picture.visible: hide()

func _set_body_alpha(alpha: float) -> void:
	backdrop.modulate.a = alpha
	for view in [background,portrait,portrait_rim,text_label,speaker_name,next_marker]: view.modulate.a = alpha

# Keep the full speech and the retry message in separate layout regions.
func show_error(message: String) -> void:
	playback.finish_reveal()
	playback.suspend()
	error_label.size.x = background.size.x
	error_label.text = message
	error_label.show()
	_layout_error()
	# Wrapped Label metrics settle after the container's deferred size update.
	_layout_error.call_deferred()

func _clear_error() -> void:
	error_label.hide()
	error_label.text = ""

func _layout_error() -> void:
	if not error_label.visible: return
	var scale_factor := minf(size.x/1920.0,size.y/1080.0)
	error_label.add_theme_font_size_override("font_size",maxi(16,roundi(24*scale_factor)))
	# Wrap at the final width before asking Label for its minimum height.
	error_label.size.x = background.size.x
	error_label.size.y = error_label.get_combined_minimum_size().y
	var top := background.get_rect().end.y+12*scale_factor
	error_label.position = Vector2(background.position.x,minf(top,size.y-error_label.size.y-6))

func set_line_text(line: String, animate := true) -> void:
	_clear_error()
	preload("res://scripts/dialogue/map_dialogue_text.gd").apply(text_label,line)
	playback.begin([text_label],str(Settings.value("dialogue_speed","medium")),animate)

func _sync_cloud_light(enabled: bool) -> void:
	_cloud_light.visible = enabled and _body_mask != null and background.material == _body_mask

func _process(delta: float) -> void:
	if not is_visible_in_tree() or _phase!="dialogue" or get_tree().paused:
		playback.suspend()
		return
	if _cloud_light.visible:
		_cloud_light.advance(delta)
	if next_marker.visible:
		# Leave modulate for the shared illustration/dialogue fade.
		_marker_elapsed = fmod(_marker_elapsed + delta, MARKER_BREATH_SECONDS)
		var pulse := 0.5 + 0.5 * cos(TAU * _marker_elapsed / MARKER_BREATH_SECONDS)
		next_marker.self_modulate.a = lerpf(MARKER_MIN_ALPHA, 1.0, pulse)
	if playback.advance(delta,str(Settings.value("dialogue_speed","medium")),not error_label.visible and bool(Settings.value("dialogue_auto",false))):
		advance_requested.emit()

func request_advance() -> void:
	if not is_visible_in_tree() or _phase.is_empty(): return
	if _phase=="dialogue" and playback.finish_reveal(): return
	playback.suspend()
	advance_requested.emit()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = true
			_dragged = false
			_press_position = event.position
		else:
			var clicked: bool = _pressed and not _dragged and event.position.distance_to(_press_position) <= 6.0
			_pressed = false
			if clicked:
				request_advance()
	elif event is InputEventMouseMotion and _pressed:
		_dragged = _dragged or event.position.distance_to(_press_position) > 6.0
	accept_event()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_VISIBILITY_CHANGED:
		_pressed = false
		_dragged = false
		playback.suspend()

func _layout() -> void:
	if _art.is_empty() or size.x <= 0 or size.y <= 0:
		return
	var source_size := background.texture.get_size()
	# Artwork shrinks to two thirds; text uses its own responsive size.
	var text_factor := minf(size.x * 0.88 / 1930.0, size.y * 0.34 / 371.0)
	var factor := minf(size.x * 0.88 / source_size.x, size.y * 0.34 / source_size.y) * 2.0 / 3.0
	background.size = source_size * factor
	_cloud_light.fit_panel(factor)
	background.position = Vector2(size.x * 0.5, size.y * 0.75) - background.size * 0.5
	if picture.visible:
		picture.layout_for(size, background.get_rect())
	var shift := float(_art.get("offset_y", 0.0)) * minf(size.x / 1920.0, size.y / 1080.0)
	background.position.y += shift
	if picture.visible:
		picture.position.y += shift
	var slot: Array = _art.portrait_slot
	var center := Vector2(slot[0] + slot[2] * 0.5, slot[1] + slot[3] * 0.5)
	var portrait_size := portrait.texture.get_size() if portrait.texture!=null else Vector2.ONE
	portrait_size *= float(_art.portrait_max_size) / maxf(portrait_size.x, portrait_size.y)
	portrait.size = portrait_size * factor
	if _art.get("portrait_fills_slot", false):
		portrait.size = Vector2(slot[2], slot[3]) * factor
	portrait.position = background.position + center * factor - portrait.size * 0.5
	if portrait_rim.visible:
		var anchor := background.position+center*factor
		# PS-aligned player/NPC files use identical canvas size, scale and center.
		var rim_scale := 446.0/PLAYER_FRAMES.RING_REFERENCE_SIZE*factor
		portrait.size = Vector2.ONE*PLAYER_FRAMES.PORTRAIT_SOURCE_SIZE*rim_scale
		portrait_rim.position = anchor-PLAYER_FRAMES.SOURCE_CENTER*rim_scale
		portrait_rim.size = PLAYER_FRAMES.SOURCE_SIZE*rim_scale
		portrait.position = anchor-portrait.size*0.5
	portrait.material.set_shader_parameter("portrait_size", portrait.size)
	var text_rect: Array = _art.text_rect
	text_label.position = background.position + Vector2(text_rect[0], text_rect[1]) * factor
	var text_font_size := maxi(15, roundi(36.0 * text_factor) - 1)
	text_label.add_theme_font_size_override("normal_font_size", text_font_size)
	text_label.add_theme_font_size_override("bold_font_size", text_font_size)
	var text_size := Vector2(text_rect[2], text_rect[3]) * factor
	text_label.size = text_size
	# Keep the authored text window after responsive font shaping.
	text_label.set_deferred("size", text_size)
	if speaker_name.visible:
		var name_rect: Array = _art.name_rect
		speaker_name.position = background.position + Vector2(name_rect[0], name_rect[1]) * factor
		if background.material == _body_mask:
			speaker_name.position.y += NAMEPLATE_OFFSET_Y
			_body_mask.set_shader_parameter("nameplate_offset_y", NAMEPLATE_OFFSET_Y / factor)
		var name_box := Vector2(name_rect[2], name_rect[3]) * factor
		var name_size := maxi(15, roundi(28.0 * text_factor))
		var name_font := speaker_name.get_theme_font("font")
		while name_size > 12 and name_font.get_string_size(speaker_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > name_box.x - 12 * factor:
			name_size -= 1
		speaker_name.add_theme_font_size_override("font_size", name_size)
		speaker_name.size = name_box
	_layout_error()
	if next_marker.visible:
		var next_rect: Array = _art.next_rect
		next_marker.position = background.position + Vector2(next_rect[0], next_rect[1]) * factor
		next_marker.size = Vector2(next_rect[2], next_rect[3]) * factor
		# Single-line text is vertically centered in this authored text window.
		next_marker.position.y = text_label.position.y + text_size.y * 0.5 - next_marker.size.y * 0.5
