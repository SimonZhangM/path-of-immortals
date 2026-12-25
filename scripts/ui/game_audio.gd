class_name GameAudio
extends Node

signal sound_played(kind: String)

const DEFAULT_SPELL_HIT := "magic"
const STREAMS := {
	"click": preload("res://assets/click.ogg"),
	"pick": preload("res://assets/gameplay-bag-pick.ogg"),
	"place": preload("res://assets/gameplay-bag-place.ogg"),
	"invalid": preload("res://assets/gameplay-bag-invalid.ogg"),
	"hit": preload("res://assets/sword_slashing.ogg"),
	"pierce": preload("res://assets/sfx-chuanci.wav"),
	"throwable": preload("res://assets/sfx-anqi.wav"),
	"blunt": preload("res://assets/sfx-dunji-v1.wav"),
	"clapper": preload("res://assets/sfx-dunji-v1.wav"),
	"clapper_heavy": preload("res://assets/sfx-dunji-v1.wav"),
	"chase_hit": preload("res://assets/sfx-chase-hit.wav"),
	"chase_pierce": preload("res://assets/sfx-chase-pierce.wav"),
	"chase_blunt": preload("res://assets/sfx-chase-blunt.wav"),
	DEFAULT_SPELL_HIT: preload("res://assets/sfx-magic.ogg"),
	"restore": preload("res://assets/sfx-restore.ogg")
}
var players: Dictionary = {}
var music: MusicPlayer
var _victory_started := false
var _battle_track: AudioStreamMP3
var _source_map_id := ""

func configure(manager: GameManager, defer_music: bool = false, source_map_id: String = "") -> void:
	configure_effects()
	_source_map_id = source_map_id
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/battle_music.json"))
	var tracks: Dictionary = parsed if parsed is Dictionary else {}
	var regions: Variant = tracks.get("maps")
	var fallback: Variant = tracks.get("default", "")
	var path: Variant = regions.get(source_map_id, fallback) if regions is Dictionary else fallback
	_battle_track = MusicPlayer.load_track(path, true) as AudioStreamMP3
	if _battle_track == null and fallback is String and (not path is String or path != fallback):
		_battle_track = MusicPlayer.load_track(fallback, true) as AudioStreamMP3
	manager.inventory_interaction.connect(play)
	music = MusicPlayer.new()
	music.bus = "Music"
	music.name = "BattleMusic"
	music.music_gain = db_to_linear(-6.0)
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)
	music.finished.connect(_on_music_finished)
	manager.battle_restarted.connect(start_music)
	if not defer_music:
		start_music()

func configure_effects() -> void:
	if not players.is_empty(): return
	preload("res://scripts/settings/game_settings.gd").ensure_audio_buses()
	for kind in STREAMS:
		var player := AudioStreamPlayer.new()
		player.bus = "Effects"
		player.stream = STREAMS[kind]
		var combat_sound: bool = kind.begins_with("chase_") or kind in ["hit", "pierce", "throwable", "blunt", "magic", "restore"]
		player.volume_db = -8 if combat_sound else -4
		if kind == "clapper" or kind == "clapper_heavy":
			player.pitch_scale = 0.76 if kind == "clapper_heavy" else 1.14
			player.volume_db = -6 if kind == "clapper_heavy" else -9
		player.max_polyphony = 8 if combat_sound else 3
		add_child(player)
		players[kind] = player

func start_music() -> void:
	_victory_started = false
	if not is_instance_valid(music): return
	if _battle_track == null:
		music.stop()
		return
	var presentation := get_node_or_null("/root/MapPresentation") if is_inside_tree() else null
	if presentation != null and not _source_map_id.is_empty() and presentation.map_id == _source_map_id and presentation.music_state in ["playing", "resuming"]:
		presentation.suspend_for_overlay()
	var track := _battle_track.duplicate() as AudioStreamMP3
	track.loop = true
	track.loop_offset = 0.0
	music.stream = track
	music.music_gain = db_to_linear(-6.0)
	music.start_playback()

func play_victory() -> void:
	if _victory_started or not is_instance_valid(music): return
	_victory_started = true
	music.stop()
	var track := preload("res://assets/victory-song2.mp3").duplicate() as AudioStreamMP3
	track.loop = false
	music.stream = track
	music.music_gain = db_to_linear(-6.0)
	music.start_playback()

func _on_music_finished() -> void:
	var presentation := get_node_or_null("/root/MapPresentation") if is_inside_tree() else null
	if presentation == null or not _victory_started or _source_map_id.is_empty() or presentation.transitioning:
		return
	if presentation.map_id == _source_map_id:
		presentation.enter_map({"id": _source_map_id, "music": presentation.playlist})

func play(kind: String) -> void:
	if players.has(kind):
		players[kind].play()
		sound_played.emit(kind)

static func impact_kind(event: Dictionary, registry: ContentRegistry) -> String:
	var item := registry.get_item(event.get("item_id", ""))
	if item != null and item.category == "throwable": return "throwable"
	if item != null and item.category == "spell": return DEFAULT_SPELL_HIT
	# An attached packet may arrive before the source's own damage.
	var damage_type := item.activation_damage_type() if item != null else ""
	if damage_type.is_empty(): damage_type = event.get("damage_type", "")
	return {"穿刺": "pierce", "钝击": "blunt", "法术型": DEFAULT_SPELL_HIT}.get(damage_type, "hit")

func stop_all() -> void:
	if is_instance_valid(music):
		music.stop()
	for player in players.values():
		player.stop()

func _exit_tree() -> void:
	stop_all()
