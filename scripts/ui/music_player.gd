class_name MusicPlayer
extends AudioStreamPlayer
## Keep routing pauses independent from silence on the Music/Master buses.

const TRACK_END_FADE_SECONDS := 3.0
const TRACK_GAP_SECONDS := 3.0
var context_paused := false
var _track_gain := 1.0
var _gap := Timer.new()
# Scene transitions and the track's own envelope are independent.
var music_gain := 1.0:
	set(value):
		music_gain = maxf(value, 0.0)
		_apply_music_gain()

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gap.one_shot = true
	_gap.ignore_time_scale = true
	add_child(_gap)

# The loader's type hint alone also accepts some non-audio imports.
static func load_track(path: Variant, mp3_only := false) -> AudioStream:
	var track: AudioStream
	if path is String and not path.is_empty() and ResourceLoader.exists(path, "AudioStream"):
		track = load(path) as AudioStream
	if track != null and (not mp3_only or track is AudioStreamMP3):
		var duration := track.get_length()
		if is_finite(duration) and duration > 0.0:
			return track
	push_warning("音乐资源无效：" + str(path))
	return null

func hold_for_track_gap() -> void:
	# Keep the playback cursor so reloads, overlays and mute preserve the gap.
	_gap.start(TRACK_GAP_SECONDS)
	_track_gain = 0.0
	_apply_music_gain()
	refresh_pause()

func start_playback(from_position: float = 0.0, after_track := false) -> void:
	# Set gain before play() can queue audio. Explicit changes cancel old gaps.
	if after_track:
		hold_for_track_gap()
	else:
		_gap.stop()
		_track_gain = _track_gain_at(from_position) if stream != null else 1.0
		_apply_music_gain()
	play(from_position)
	refresh_pause()
	_refresh_track_gain()

func repeat_after_gap() -> void:
	start_playback(0.0, true)

func set_context_paused(value: bool) -> void:
	context_paused = value
	refresh_pause()
	_refresh_track_gain()

func _track_gain_at(position: float) -> float:
	var length := stream.get_length()
	if length <= 0.0: return 1.0
	var seconds_left := maxf(length - position, 0.0) / pitch_scale
	var fade_duration := minf(TRACK_END_FADE_SECONDS, length / pitch_scale)
	return clampf(seconds_left / fade_duration, 0.0, 1.0)

func _refresh_track_gain() -> void:
	if not playing or stream == null or stream_paused: return
	_track_gain = _track_gain_at(get_playback_position())
	_apply_music_gain()

func _apply_music_gain() -> void:
	volume_linear = music_gain * _track_gain

func _process(_delta: float) -> void:
	# AudioServer has no mute/volume change signal. This also sees external bus
	# changes while the scene tree is paused by background focus handling.
	refresh_pause()
	_refresh_track_gain()

func refresh_pause() -> void:
	var muted := false
	for bus_name: String in ["Master", bus]:
		var index := AudioServer.get_bus_index(bus_name)
		if index >= 0 and (AudioServer.is_bus_mute(index) or AudioServer.get_bus_volume_linear(index) <= 0.0):
			muted = true
			break
	var paused := context_paused or muted
	if not _gap.is_stopped(): _gap.paused = paused
	stream_paused = paused or not _gap.is_stopped()
