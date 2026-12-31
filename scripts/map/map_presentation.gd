extends Node

# Godot 4.7.2 can retain an object for each cold #include loaded on a worker.
# Keep only these small sources on the main thread before the first map request.
# Regional scenes, shaders and textures still load on demand.
const _MAP_SHADER_INCLUDES := [
	preload("res://scripts/map/river_surface.gdshaderinc"),
	preload("res://scripts/map/river_bend.gdshaderinc"),
	preload("res://scripts/map/mountain_mist.gdshaderinc"),
	preload("res://scripts/map/qingshizhen_falls.gdshaderinc"),
	preload("res://scripts/map/qingshizhen/street_wind.gdshaderinc"),
	preload("res://scripts/map/hepandaotian_wind.gdshaderinc"),
	preload("res://scripts/map/qingheyuan/canopy_wind.gdshaderinc"),
	preload("res://scripts/map/world_map_fog_layout.gdshaderinc"),
	preload("res://scripts/map/alchemy_fx/fields.gdshaderinc"),
	preload("res://scripts/ui/dialogue_ruyi_corner.gdshaderinc"),
	preload("res://scripts/ui/small_key_frame.gdshaderinc"),
]

# Presentation time only: survives map/battle scenes, never drives simulation.
const MUSIC_FADE := 3.0
const LOADING_MUSIC_FADE := 0.5
const WIPE_OUT := 1.0
const WIPE_IN := 1.0
const BATTLE_FADE := 0.5
const MUSIC_VOLUME := 0.501187 # Map music, -6 dB.
var music: MusicPlayer
var map_id := ""
var playlist: Array = []
var track_index := 0
var music_state := "stopped"
var transitioning := false
signal _fade_settled
var _fade: Tween
var _fade_serial := 0
var _layer: CanvasLayer
var _cover: ColorRect
var _mask: ShaderMaterial
var _loading_label: Label
var _loading_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	preload("res://scripts/settings/game_settings.gd").ensure_audio_buses()
	music = MusicPlayer.new()
	music.bus = "Music"
	music.name = "MapMusic"
	add_child(music)
	music.finished.connect(_next_track)
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_cover = ColorRect.new()
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	_mask = ShaderMaterial.new()
	_mask.shader = preload("res://scripts/map/map_wipe.gdshader")
	_cover.material = _mask
	_layer.add_child(_cover)
	_cover.hide()
	_loading_label = Label.new()
	_loading_label.name = "MapTransferLoading"
	_loading_label.text = "加载中…"
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_label.add_theme_font_size_override("font_size", 24)
	_loading_label.add_theme_color_override("font_color", Color("e6dfc3"))
	_layer.add_child(_loading_label)
	_loading_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_loading_label.offset_left = -180
	_loading_label.offset_right = 180
	_loading_label.offset_top = -100
	_loading_label.offset_bottom = -50
	_loading_label.hide()

func _input(_event: InputEvent) -> void:
	if transitioning:
		get_viewport().set_input_as_handled()

func validate_music(definition: Dictionary) -> String:
	var tracks: Variant = definition.get("music", [])
	if not tracks is Array:
		return "地图音乐必须为播放列表。"
	for path in tracks:
		if MusicPlayer.load_track(path) == null:
			return "地图音乐文件不存在或无法播放。"
	return ""

# A muted Music bus still owns a playback. A battle or overlay pause does not
# qualify for uninterrupted travel. Duplicated streams have no resource path.
func _can_continue(tracks: Array) -> bool:
	return music_state in ["playing", "resuming"] and not music.context_paused \
		and music.has_stream_playback() and track_index >= 0 and track_index < playlist.size() \
		and playlist[track_index] in tracks

func _continue_music(definition: Dictionary) -> bool:
	var tracks: Array = definition.get("music", [])
	if not _can_continue(tracks): return false
	# Publish the new owner only after the destination has committed. Preserve
	# both the cursor and the running fade, then follow the new playlist order.
	map_id = definition.get("id", "")
	if tracks != playlist:
		track_index = tracks.find(playlist[track_index])
		playlist = tracks.duplicate()
	return true

func finish_loading_music(definition: Dictionary, play_destination := true, job: RefCounted = null) -> void:
	var entry := get_tree().root.get_node_or_null("EntryMusic")
	var has_entry: bool = entry is AudioStreamPlayer and entry.has_stream_playback()
	var has_source: bool = music.has_stream_playback() or has_entry
	preload("res://scripts/entry/entry_music.gd").finish_for(get_tree(), LOADING_MUSIC_FADE)
	if play_destination and not has_entry and (job == null or not job.cancelled) and _continue_music(definition):
		return
	if has_source:
		await fade_out(false, LOADING_MUSIC_FADE)
	else:
		_cancel_fade()
		music.stop()
		music_state = "stopped"
	if play_destination and (job == null or not job.cancelled):
		enter_map(definition, LOADING_MUSIC_FADE)

func enter_map(definition: Dictionary, seconds: float = MUSIC_FADE, after_track := false) -> void:
	preload("res://scripts/entry/entry_music.gd").finish_for(get_tree(), seconds)
	if _continue_music(definition): return
	var next_id: String = definition.get("id", "")
	var tracks: Array = definition.get("music", [])
	var same_playback := next_id == map_id and tracks == playlist and music.has_stream_playback()
	_cancel_fade()
	var resume := same_playback and music_state == "paused"
	if not resume:
		music.stop()
		map_id = next_id
		playlist = tracks.duplicate()
		track_index = 0
		music.music_gain = 0.0
		music.set_context_paused(false)
		if not _play_track(after_track):
			music_state = "stopped"
			return
	else:
		if after_track:
			music.music_gain = 0.0
			music.hold_for_track_gap()
		music.set_context_paused(false)
	music_state = "resuming"
	if seconds <= 0.0:
		music.music_gain = MUSIC_VOLUME
		music_state = "playing"
		return
	_fade = create_tween().set_ignore_time_scale(true)
	if after_track: _fade.tween_interval(MusicPlayer.TRACK_GAP_SECONDS)
	_fade.tween_property(music, "music_gain", MUSIC_VOLUME, seconds)
	_fade.tween_callback(func():
		if music_state == "resuming": music_state = "playing"
	)

func _play_track(after_track := false) -> bool:
	if playlist.is_empty(): return false
	var loaded := MusicPlayer.load_track(playlist[track_index])
	if loaded == null: return false
	var stream := loaded.duplicate() as AudioStream
	if stream == null: return false
	if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis:
		stream.loop = false
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	music.stream = stream
	music.start_playback(0.0, after_track)
	return music.has_stream_playback()

func _next_track() -> void:
	# A track may end during a fade: advance without changing fade or gain.
	if playlist.is_empty() or music_state in ["stopped", "paused"]:
		return
	track_index = (track_index + 1) % playlist.size()
	if not _play_track(true):
		music_state = "stopped"

func _cancel_fade() -> void:
	_fade_serial += 1
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = null
	_fade_settled.emit()

func suspend_for_overlay() -> Dictionary:
	var saved := {"map_id":map_id,"stream":music.stream,"state":music_state,"paused":music.context_paused}
	_cancel_fade()
	music.set_context_paused(true)
	music_state="paused"
	return saved

func resume_from_overlay(saved: Dictionary) -> void:
	# A transition may have selected another map while the old view was closing.
	if saved.is_empty() or transitioning or saved.map_id!=map_id or saved.stream!=music.stream or music_state!="paused": return
	music.set_context_paused(bool(saved.paused))
	music_state=str(saved.state)
	if music_state in ["playing","resuming"]:
		music.music_gain=MUSIC_VOLUME
		music_state="playing"

func fade_out(pause_for_battle: bool, seconds: float = MUSIC_FADE) -> void:
	_cancel_fade()
	if seconds <= 0.0 or not is_inside_tree():
		music.music_gain = 0.0
		if pause_for_battle:
			music.set_context_paused(true)
			music_state = "paused"
		else:
			music.stop()
			music_state = "stopped"
		return
	music_state = "pausing" if pause_for_battle else "leaving"
	var serial := _fade_serial
	_fade = create_tween().set_ignore_time_scale(true)
	_fade.tween_property(music, "music_gain", 0.0, seconds)
	_fade.tween_callback(func():
		if serial != _fade_serial: return
		if pause_for_battle:
			music.set_context_paused(true)
			music_state = "paused"
		else:
			music.stop()
			music_state = "stopped"
		_fade_settled.emit()
	)
	await _fade_settled

# The nearest normalized map edge determines movement, independent of camera zoom.
# Exit: sweep towards that edge. Arrival: reveal away from that edge.
static func direction(point: Vector2, extent: Vector2, arriving: bool) -> Vector2:
	var offset := point / extent - Vector2(0.5, 0.5)
	var result := Vector2(signf(offset.x), 0) if absf(offset.x) >= absf(offset.y) else Vector2(0, signf(offset.y))
	if result == Vector2.ZERO:
		result = Vector2.RIGHT
	return -result if arriving else result

func _wipe(direction_value: Vector2, revealing: bool, seconds: float, fade_music: bool) -> void:
	_mask.set_shader_parameter("direction", direction_value)
	_mask.set_shader_parameter("revealing", revealing)
	_mask.set_shader_parameter("progress", 0.0)
	var duration := maxf(seconds, 0.001)
	var started := Time.get_ticks_usec()
	var initial_gain := music.music_gain
	while true:
		var progress := clampf(float(Time.get_ticks_usec() - started) / (duration * 1000000.0), 0.0, 1.0)
		_mask.set_shader_parameter("progress", progress)
		if fade_music:
			music.music_gain = lerpf(initial_gain, MUSIC_VOLUME if revealing else 0.0, progress)
		if progress >= 1.0 or not is_inside_tree():
			break
		await get_tree().process_frame

# The owner stays in the tree through the transition, even while disabled.
func play_transition_cue(owner_node: Node, cue: Dictionary) -> void:
	var clip := load(cue.file) as AudioStreamWAV
	if clip == null or clip.loop_mode != AudioStreamWAV.LOOP_DISABLED: return
	var player := AudioStreamPlayer.new()
	player.name = "TransitionCue"
	player.bus = &"Effects"
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.stream = clip
	player.volume_db = cue.gain_db
	owner_node.add_child(player)
	player.finished.connect(player.queue_free, CONNECT_ONE_SHOT)
	player.play()

func cover_map(outgoing: Vector2, target_tracks: Array = []) -> void:
	transitioning = true
	_cover.material = _mask
	_cover.modulate.a = 1.0
	_cover.show()
	var keep_music := _can_continue(target_tracks)
	if not keep_music:
		_cancel_fade()
		music_state = "leaving"
	await _wipe(outgoing, false, WIPE_OUT, not keep_music)
	if not keep_music:
		# Retain the outgoing cursor for a possible rollback.
		if music.has_stream_playback():
			music.set_context_paused(true)
			music_state = "paused"
		else:
			music_state = "stopped"
	_loading_label.modulate.a = 0.55
	_loading_label.show()
	_loading_tween = create_tween().set_loops().set_ignore_time_scale(true)
	_loading_tween.tween_property(_loading_label,"modulate:a",1.0,0.6)
	_loading_tween.tween_property(_loading_label,"modulate:a",0.55,0.6)
	# Present black/loading feedback before synchronous scene-tree work begins.
	if DisplayServer.get_name() == "headless": await get_tree().process_frame
	else: await RenderingServer.frame_post_draw

func _hide_map_loading() -> void:
	if _loading_tween != null and _loading_tween.is_valid(): _loading_tween.kill()
	_loading_label.hide()

func abandon_map(source_id: String) -> void:
	_hide_map_loading()
	_cover.hide()
	if map_id == source_id:
		_cancel_fade()
		music.stop()
		music_state = "stopped"
	transitioning = false

func reveal_map(source: Control, destination: Control, incoming: Vector2) -> void:
	_hide_map_loading()
	# Preparation and the arrival checkpoint succeeded under the opaque cover.
	source.hide()
	destination.show()
	get_tree().current_scene = destination
	if source.has_method("deactivate_location"): source.deactivate_location()
	if destination.has_method("activate_location"): destination.activate_location()
	await _reveal_region(destination.definition, incoming)

func cancel_map(source: Control, incoming: Vector2) -> void:
	_hide_map_loading()
	await _reveal_region(source.definition, incoming)

func _reveal_region(definition: Dictionary, incoming: Vector2) -> void:
	# Recheck the actual track: it may have ended during the black cover.
	var keep_music := _continue_music(definition)
	if not keep_music:
		enter_map(definition, 0.0)
		music.music_gain = 0.0
		music_state = "resuming" if music.has_stream_playback() else "stopped"
	await _wipe(incoming, true, WIPE_IN, not keep_music)
	if not keep_music:
		music_state = "playing" if music.has_stream_playback() else "stopped"
	_cover.hide()
	transitioning = false

func _begin_battle_fade(source: Node) -> void:
	source.process_mode = Node.PROCESS_MODE_DISABLED
	transitioning = true
	_cover.material = null
	_cover.color = Color.BLACK
	_cover.modulate.a = 0.0
	_cover.show()
	_cancel_fade()

func cover_battle_entry(source: Node) -> void:
	_begin_battle_fade(source)
	music_state = "pausing"
	await _uniform_fade(1.0, music, 0.0)
	music.set_context_paused(true)
	music_state = "paused"

func cancel_battle_entry(source: Node) -> void:
	music.set_context_paused(false)
	music_state = "resuming"
	await _uniform_fade(0.0, music, MUSIC_VOLUME)
	music_state = "playing" if music.has_stream_playback() else "stopped"
	_cover.hide()
	source.process_mode = Node.PROCESS_MODE_INHERIT
	transitioning = false

func change_battle_scene(source: Node, destination: Node, source_view: CanvasItem, destination_view: CanvasItem, entering_battle: bool, battle_audio: GameAudio, covered := false) -> void:
	var region_music_continues: bool = not entering_battle and music_state in ["playing", "resuming"] and map_id == destination.definition.get("id", "")
	destination.process_mode = Node.PROCESS_MODE_DISABLED
	if entering_battle:
		if not covered: await cover_battle_entry(source)
	else:
		_begin_battle_fade(source)
		# The return transition now owns the outgoing gain, even on a fast exit.
		battle_audio.cancel_result_fade()
		var outgoing_music := music if region_music_continues else battle_audio.music
		await _uniform_fade(1.0, outgoing_music, MUSIC_VOLUME if region_music_continues else 0.0)
		battle_audio.music.stop()
	source_view.hide()
	destination_view.show()
	get_tree().current_scene = destination
	if source.has_method("deactivate_location"): source.deactivate_location()
	if destination.has_method("activate_location"): destination.activate_location()
	if entering_battle:
		battle_audio.start_music(true)
		await _uniform_fade(0.0, battle_audio.music, battle_audio.battle_music_gain)
	else:
		enter_map(destination.definition, 0.0)
		if not region_music_continues:
			music.music_gain = 0.0
		music_state = "resuming"
		await _uniform_fade(0.0, music, MUSIC_VOLUME)
		music_state = "playing" if music.has_stream_playback() else "stopped"
	_cover.hide()
	destination.process_mode = Node.PROCESS_MODE_INHERIT
	transitioning = false

func _uniform_fade(alpha: float, player: MusicPlayer, gain: float) -> void:
	# One presentation-only wall clock keeps picture and sound in sync, even
	# after a slow loading/render frame. It never advances simulation time.
	var started := Time.get_ticks_usec()
	var initial_alpha := _cover.modulate.a
	var initial_gain := player.music_gain
	while true:
		var progress := clampf(float(Time.get_ticks_usec() - started) / (BATTLE_FADE * 1000000.0), 0.0, 1.0)
		_cover.modulate.a = lerpf(initial_alpha, alpha, progress)
		player.music_gain = lerpf(initial_gain, gain, progress)
		if progress >= 1.0 or not is_inside_tree():
			break
		await get_tree().process_frame

func _exit_tree() -> void:
	_cancel_fade()
	if is_instance_valid(music):
		music.stop()
