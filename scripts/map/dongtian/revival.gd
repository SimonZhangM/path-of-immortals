extends RefCounted
## Keep the first bloom animated. Later scenery follows the saved story stage.

const WAVE := preload("res://scripts/map/dongtian/revival.gdshader")
const ChestLight = preload("res://scripts/map/dongtian/chest_light.gd")
const Ambience = preload("res://scripts/map/map_ambience.gd")
const RETURN_TIME := 0.75
const MIRROR_FADE_OUT := 1.5
var _green_music: Array
var _ambience: Ambience
var _light: ChestLight
var _ground: Sprite2D
var _occluders: Array[Polygon2D] = []
var _green: Texture2D
var _duration: float
var _feather: float

func mount(map: Control, config: Dictionary, stage: Dictionary) -> void:
	_ground = map.content.get_node("Background")
	_ambience = map.get_node("MapAmbience")
	if not config.get("music") is Array or config.music.is_empty() or not MapPresentation.validate_music(config).is_empty():
		map.startup_error = "洞天木灵气配乐无效。"
		return
	_green_music = config.music
	# Foreground cutouts use the same full-size image and UVs as the ground.
	for layer in map.content.get_children():
		if layer is Polygon2D and layer.texture == _ground.texture:
			_occluders.append(layer)
	if not stage.is_empty():
		apply_stage(map, stage)
		return
	# A save between the first glow and the wave resumes with ambience only.
	if MountainSideQuests.story(map.loadout, MountainSideQuests.BRIDGE).active == "bloom":
		_set_music(map, [], 0.0)
	_green = load(config.texture)
	if _green == null or _green.get_size() != _ground.texture.get_size():
		map.startup_error = "洞天复绿底图与原图尺寸不一致。"
		return
	_duration = config.duration
	_feather = config.feather
	_set_plaque(map, 0.0)

func apply_stage(map: Control, stage: Dictionary) -> void:
	var ground := load(stage.texture) as Texture2D
	if ground == null or ground.get_size() != _ground.texture.get_size():
		map.startup_error = "洞天阶段底图与原图尺寸不一致。"
		return
	if stage.has("title_image"):
		var plaque := map.status_header.map_title.texture as AtlasTexture
		var art := load(stage.title_image) as Texture2D
		if art == null or art.get_size() != plaque.region.size:
			map.startup_error = "洞天阶段吊牌尺寸不一致。"
			return
		plaque.atlas = art
		map.definition.title_image = stage.title_image
	_finish(ground)
	_set_music(map, stage.get("music", _green_music), MapPresentation.MUSIC_FADE)
	_ambience.set_transition_progress(1.0)
	_set_plaque(map, 1.0)

func _set_music(map: Control, tracks: Array, seconds: float) -> void:
	if map.definition.music == tracks: return
	map.definition.music = tracks
	_ambience.keep_during_music_gap = tracks.is_empty()
	# A staged destination chooses its playlist now, but the transfer owns playback.
	if not map._location_active or MapPresentation.map_id != map.definition.id: return
	if tracks.is_empty():
		MapPresentation.fade_out(false, seconds)
	else:
		MapPresentation.enter_map(map.definition, seconds)

func _set_plaque(map: Control, alpha: float) -> void:
	# Panels restore visibility from this map instance when they close.
	var plaque: TextureRect = map.status_header.map_title
	if bool(map.definition.show_map_title) != (alpha > 0.0):
		map.definition.show_map_title = alpha > 0.0
		plaque.visible = map.definition.show_map_title
	plaque.modulate.a = alpha

func _finish(texture: Texture2D) -> void:
	_ground.texture = texture
	_ground.material = null
	for layer in _occluders:
		layer.texture = texture
		layer.material = null

func light_mirror(map: Control) -> void:
	if _light!=null: return
	_set_music(map, [], MIRROR_FADE_OUT)
	_light = ChestLight.new()
	_light.begin(map)

func extinguish() -> void:
	if _light==null: return
	_light.hide()
	_light.queue_free()
	_light = null

func play(map: Control) -> void:
	if _light!=null: _light.follow_wave(map.player)
	var origin: Vector2 = map.travel.map_position
	var extent := _green.get_size()
	var farthest := origin.max(extent - origin).length()
	var wave := ShaderMaterial.new()
	wave.shader = WAVE
	wave.set_shader_parameter("restored_map", _green)
	wave.set_shader_parameter("origin_px", origin)
	wave.set_shader_parameter("feather_px", _feather)
	wave.set_shader_parameter("radius_px", -0.5 * _feather)
	_ground.material = wave
	for layer in _occluders: layer.material = wave
	_set_music(map, _green_music, _duration)

	map._cancel_recenter()
	var content: Node2D = map.content
	var focus: Vector2 = (map.map_viewport.size * 0.5 - content.position) / content.scale
	# Keep the character and header in view. Clear the side panels so the
	# distant arch and the trees on both edges are visible as the wave arrives.
	var guides: Array[CanvasItem] = [
		content.get_node("Points"), content.get_node("Routes"),
		map.quest_tracker_controller.markers, map.quest_tracker_controller.tracker,
		map.shortcut_bar,
	]
	var colors: Array[Color] = []
	for item in guides: colors.append(item.modulate)
	var tree := map.get_tree()
	var settings := tree.root.get_node("GameSettings")
	var elapsed := 0.0
	while elapsed < _duration + RETURN_TIME:
		await tree.process_frame
		if not is_instance_valid(map) or not map.is_inside_tree() or map.is_queued_for_deletion(): return
		if tree.paused: continue
		settings.request_smooth_frames()
		elapsed = minf(elapsed + minf(tree.root.get_process_delta_time(), 0.075), _duration + RETURN_TIME)
		var t := minf(elapsed / _duration, 1.0)
		_ambience.set_transition_progress(t)
		if _light!=null:
			if t>=1.0: extinguish()
			else: _light.wave_progress = t
		if _ground.material == wave:
			# Start the breeze as the last corner turns green, before the camera returns.
			var width := _feather * lerpf(0.4, 1.0, smoothstep(0.0, 0.45, t))
			wave.set_shader_parameter("feather_px", width)
			wave.set_shader_parameter("radius_px", lerpf(-0.5 * width, farthest + 0.5 * width, t))
			if t >= 1.0: _finish(_green)

		# Ease out to the full width without changing the player's chosen zoom.
		var returning := smoothstep(_duration, _duration + RETURN_TIME, elapsed)
		if returning > 0.0:
			_set_plaque(map, returning)
		var wide := smoothstep(0.0, 0.62, t) * (1.0 - returning)
		var center: Vector2 = map.map_viewport.size * 0.5
		content.scale = Vector2.ONE * map._fit_scale() * lerpf(map.zoom_factor, 1.0, wide)
		content.position = map._bounded_position(center - focus.lerp(extent * 0.5, wide) * content.scale)
		var opacity := 1.0 - smoothstep(0.0, 0.3, elapsed) + returning
		for i in guides.size():
			guides[i].modulate = Color(colors[i], colors[i].a * opacity)
