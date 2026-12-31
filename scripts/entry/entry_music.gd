extends "res://scripts/ui/music_player.gd"
## One player for the entire pre-game flow, independent of individual pages.
const NODE_NAME := "EntryMusic"
const CONFIG := "res://data/ui/start_menu.json"
const HEAD_SILENCE := 0.120
const HEAD_FADE := 0.180
static var _pending_player: AudioStreamPlayer
var _fade: Tween
var _target_gain := 1.0
var playlist: Array = []
var track_index := 0

static func ensure_for(tree: SceneTree) -> AudioStreamPlayer:
	var existing := tree.root.get_node_or_null(NODE_NAME)
	if existing != null:
		if existing.is_queued_for_deletion():
			existing.name = "EntryMusicEnding"
		else:
			existing.cancel_fade_out()
			return existing
	if is_instance_valid(_pending_player) and not _pending_player.is_queued_for_deletion():
		return _pending_player
	var player = load("res://scripts/entry/entry_music.gd").new()
	player.name = NODE_NAME
	_pending_player = player
	# The root is locked while the initial scene enters the tree.
	# Defer attachment and reuse the pending player if another page requests it.
	tree.root.add_child.call_deferred(player)
	return player

static func finish_for(tree: SceneTree, seconds: float) -> void:
	var player := tree.root.get_node_or_null(NODE_NAME)
	if player != null and not player.is_queued_for_deletion():
		player.fade_out(seconds)
		return
	if is_instance_valid(_pending_player):
		var pending := _pending_player
		_pending_player = null
		if not pending.is_queued_for_deletion():
			pending.stop()
			pending.queue_free()

func _ready() -> void:
	if _pending_player == self: _pending_player = null
	if is_queued_for_deletion(): return
	process_mode = Node.PROCESS_MODE_ALWAYS
	preload("res://scripts/settings/game_settings.gd").ensure_audio_buses()
	bus = "Music"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	var config: Variant = parsed.get("music") if parsed is Dictionary else null
	if not config is Dictionary or not config.get("playlist") is Array or config.playlist.is_empty():
		push_warning("开始菜单音乐列表无效：" + CONFIG)
		return
	playlist = config.playlist.duplicate()
	finished.connect(_next_track)
	var db: Variant = config.get("volume_db", -6.0)
	if not (db is float or db is int) or not is_finite(db): db = -6.0
	_target_gain = db_to_linear(float(db))
	music_gain = _target_gain
	_play_track()

func _track_gain_at(position: float) -> float:
	# Suppress the two opening clicks without moving the music or a paused cursor.
	if position <= HEAD_SILENCE: return 0.0
	if position < HEAD_SILENCE + HEAD_FADE:
		return 0.5 - 0.5 * cos(PI * (position - HEAD_SILENCE) / HEAD_FADE)
	return super._track_gain_at(position)

func _play_track(after_track := false) -> void:
	# Try each slot at most once. A failed load will never emit finished.
	for _attempt in playlist.size():
		var source := MusicPlayer.load_track(playlist[track_index], true)
		if source != null:
			var track := source.duplicate() as AudioStreamMP3
			track.loop = false
			stream = track
			start_playback(0.0, after_track)
			return
		track_index = (track_index + 1) % playlist.size()
	stop()
	stream = null

func _next_track() -> void:
	if playlist.is_empty(): return
	track_index = (track_index+1)%playlist.size()
	_play_track(true)

func cancel_fade_out() -> void:
	if _fade != null and _fade.is_valid(): _fade.kill()
	_fade = null
	music_gain = _target_gain
	# Muting a stream makes playing false but retains its playback position.
	if not has_stream_playback(): _play_track()

func fade_out(seconds: float) -> void:
	if _fade != null and _fade.is_valid(): _fade.kill()
	if seconds <= 0.0 or not is_inside_tree():
		stop()
		queue_free()
		return
	_fade = create_tween().set_ignore_time_scale(true)
	_fade.tween_property(self, "music_gain", 0.0, seconds)
	_fade.tween_callback(stop)
	_fade.tween_callback(queue_free)
