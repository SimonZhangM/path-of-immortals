class_name GameAudio
extends Node

signal sound_played(kind: String)

const DEFAULT_SPELL_HIT := "magic"
const THUNDER := "base.spell.thunder_01"
const MOON_SLASH := "base.trait.ali.moon_slash"
const ORDINARY_HITS := ["hit", "pierce", "blunt", "bow", "whip"]
const COMBAT_DB := -8.0
const SPELL_STACK_THRESHOLD := 3
const SPELL_STACK_TRIM_DB := -6.0
# Match only overlapping attacks, not quiet tails. This is audible playback time.
const ATTACK_WINDOW := 0.15
const MAX_VOICES := 8
const IMPACTS := {
	"base.spell.fire_01": preload("res://assets/sfx-spell-fire-01.wav"),
	"base.spell.thunder_01": preload("res://assets/sfx-spell-thunder-01.wav"),
	"base.spell.thunder_03": preload("res://assets/sfx-spell-thunder-03.wav"),
	"base.spell.metal_01": preload("res://assets/sfx-spell-metal-01.wav"),
	"base.spell.wood_01": preload("res://assets/sfx-spell-wood-01.wav"),
	"base.spell.wood_05": preload("res://assets/sfx-spell-wood-05.wav"),
	"base.spell.water_01": preload("res://assets/sfx-spell-water-01.wav"),
	"base.spell.water_02": preload("res://assets/sfx-spell-water-02.wav"),
	"base.spell.water_03": preload("res://assets/sfx-spell-water-03.wav"),
	"base.spell.water_05": preload("res://assets/sfx-spell-water-05.wav"),
	"base.spell.earth_01": preload("res://assets/sfx-spell-earth-01.wav"),
	"base.spell.wind_01": preload("res://assets/sfx-spell-wind-01.wav"),
}
const DERIVED_IMPACTS := {
	CultivationLibrary.THUNDER_STRIKE: preload("res://assets/sfx-spell-thunder-strike.wav"),
	CultivationLibrary.THUNDER_CHAIN: preload("res://assets/sfx-spell-thunder-chain.wav"),
}
const SELF_CASTS := {
	"base.spell.metal_05": preload("res://assets/sfx-spell-metal-05.wav"),
	"base.spell.wood_07": preload("res://assets/sfx-spell-wood-07.wav"),
	"base.spell.earth_05": preload("res://assets/sfx-spell-earth-05.wav"),
}
const BREAKS := {
	"barrier_break": preload("res://assets/sfx-barrier-break.wav"),
	"armor_break": preload("res://assets/sfx-armor-break.wav"),
	"defense_break": preload("res://assets/sfx-defense-break.wav"),
}
const COMBAT_CUES := {
	MOON_SLASH: preload("res://assets/sfx-ali-moon-slash.wav"),
	"base.spell.wind_05": preload("res://assets/sfx-wind-dodge.wav"),
	"base.spell.metal_03": preload("res://assets/sfx-sword-screen.wav"),
	"base.spell.fire_05": preload("res://assets/sfx-flame-imbue.wav"),
	"base.spell.thunder_05": preload("res://assets/sfx-thunder-charge.wav"),
	"thunder_shield": preload("res://assets/sfx-thunder-shield.wav"),
	"talisman_block": preload("res://assets/sfx-talisman-block.wav"),
	"talisman_use": preload("res://assets/sfx-talisman-use.wav"),
	"pill_use": preload("res://assets/sfx-pill-use.wav"),
	"ape_slam": preload("res://assets/sfx-ape-slam.wav"),
	"wolf_claw": preload("res://assets/sfx-wolf-claw.wav"),
	"critical": preload("res://assets/sfx-critical.wav"),
	"critical_slash": preload("res://assets/sfx-critical-slash.wav"),
}
const ORGAN_CUES := {
	"base.organ.yanbilingyuan_lianbizhongchui": "ape_slam",
	"base.organ.yanbilingyuan_lianbizhongchui_shouxue": "ape_slam",
	"base.organ.shanlang_claw": "wolf_claw",
}
const MUSIC_DB := -6.0
const VICTORY_FADE_SECONDS := 0.15
const DEFEAT_FADE_SECONDS := 0.3
const STREAMS := {
	"click": preload("res://assets/click.ogg"),
	"pick": preload("res://assets/gameplay-bag-pick.ogg"),
	"place": preload("res://assets/gameplay-bag-place.ogg"),
	"invalid": preload("res://assets/gameplay-bag-invalid.ogg"),
	"hit": preload("res://assets/sword_slashing.ogg"),
	"pierce": preload("res://assets/sfx-chuanci.wav"),
	"throwable": preload("res://assets/sfx-anqi.wav"),
	"blunt": preload("res://assets/sfx-dunji-v1.wav"),
	"bow": preload("res://assets/sfx-bow-hit.wav"),
	"whip": preload("res://assets/sfx-whip-hit.wav"),
	"clapper": preload("res://assets/sfx-dunji-v1.wav"),
	"clapper_heavy": preload("res://assets/sfx-dunji-v1.wav"),
	"chase_hit": preload("res://assets/sfx-chase-hit.wav"),
	"chase_pierce": preload("res://assets/sfx-chase-pierce.wav"),
	"chase_blunt": preload("res://assets/sfx-chase-blunt.wav"),
	DEFAULT_SPELL_HIT: preload("res://assets/sfx-magic.ogg"),
	"restore": preload("res://assets/sfx-restore.ogg")
}
# Battles rebuild GameAudio. Keep the two draws independent across scenes and
# use a private generator so music choices never advance gameplay randomness.
static var _tracks := _read_tracks()
static var _result_rng := RandomNumberGenerator.new()
static var _remaining := {}
static var _last_track := {}

var players: Dictionary = {}
# A new hit must not retune a previous tail or advance combat/music randomness.
var _hit_rng := RandomNumberGenerator.new()
var _voices := {}
# Spell fallbacks and ordinary magic damage share the file, but not the gain.
var _spell_pool: Array[AudioStreamPlayer] = []
var _spell_frame := -1
var _frame_spells: Array[AudioStreamPlayer] = []
var music: MusicPlayer
var _result_started := false
var _result_fade: Tween
var _battle_track: AudioStreamMP3
var battle_music_gain := db_to_linear(MUSIC_DB)
var _source_map_id := ""

static func _read_tracks() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/battle_music.json"))
	return parsed if parsed is Dictionary else {}

func configure(manager: GameManager, defer_music: bool = false, source_map_id: String = "") -> void:
	configure_effects()
	for bank: Dictionary in [IMPACTS, DERIVED_IMPACTS, SELF_CASTS, BREAKS, COMBAT_CUES]:
		for kind in bank:
			players[kind] = _combat_player(bank[kind])
	for kind in ORDINARY_HITS + [THUNDER, "critical", "critical_slash"]:
		players[kind].max_polyphony = 1
		_voices[kind] = [players[kind]]
	_source_map_id = source_map_id
	var regions: Variant = _tracks.get("maps")
	var fallback: Variant = _tracks.get("default", "")
	var path: Variant = regions.get(source_map_id, fallback) if regions is Dictionary else fallback
	_battle_track = MusicPlayer.load_track(path, true) as AudioStreamMP3
	if _battle_track == null and fallback is String and (not path is String or path != fallback):
		_battle_track = MusicPlayer.load_track(fallback, true) as AudioStreamMP3
	if _battle_track != null:
		# Use the resolved resource, including explicit aliases and fallback maps.
		var trim_db := float(_tracks.get("battle_trim_db", {}).get(_battle_track.resource_path, 0.0))
		battle_music_gain = db_to_linear(MUSIC_DB + trim_db)
	manager.inventory_interaction.connect(play)
	music = MusicPlayer.new()
	music.bus = "Music"
	music.name = "BattleMusic"
	music.music_gain = battle_music_gain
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
		var combat_sound: bool = kind.begins_with("chase_") or kind in ORDINARY_HITS or kind in ["throwable", "magic", "restore"]
		player.volume_db = COMBAT_DB if combat_sound else -4
		if kind == "clapper" or kind == "clapper_heavy":
			player.pitch_scale = 0.76 if kind == "clapper_heavy" else 1.14
			player.volume_db = -6 if kind == "clapper_heavy" else -9
		player.max_polyphony = MAX_VOICES if combat_sound else 3
		add_child(player)
		players[kind] = player

func start_music(fade_in := false) -> void:
	cancel_result_fade()
	_result_started = false
	if not is_instance_valid(music): return
	if _battle_track == null:
		music.stop()
		return
	var presentation := get_node_or_null("/root/MapPresentation") if is_inside_tree() else null
	if presentation != null and not _source_map_id.is_empty() and presentation.map_id == _source_map_id and presentation.music_state in ["playing", "resuming"]:
		presentation.suspend_for_overlay()
	var track := _battle_track.duplicate() as AudioStreamMP3
	track.loop = false
	music.stream = track
	music.music_gain = 0.0 if fade_in else battle_music_gain
	music.start_playback()

func play_victory() -> void:
	_play_result("victory")

func play_defeat() -> void:
	_play_result("defeat")

func _play_result(result: String) -> void:
	if _result_started or not is_instance_valid(music): return
	_result_started = true
	_result_fade = play_result_track(music, result)

func cancel_result_fade() -> void:
	if _result_fade != null and _result_fade.is_valid():
		_result_fade.kill()
	_result_fade = null

static func _next_result_track(result: String) -> AudioStreamMP3:
	var paths: Variant = _tracks.get(result)
	if not paths is Array or paths.is_empty(): return null
	var remaining: Array = _remaining.get_or_add(result, [])
	if remaining.is_empty():
		remaining.assign(paths)
	while not remaining.is_empty():
		var index := _result_rng.randi_range(0, remaining.size() - 1)
		if remaining.size() > 1 and remaining[index] == _last_track.get(result):
			index = (index + _result_rng.randi_range(1, remaining.size() - 1)) % remaining.size()
		var path: Variant = remaining.pop_at(index)
		var track := MusicPlayer.load_track(path, true) as AudioStreamMP3
		if track != null:
			_last_track[result] = path
			return track
	return null

static func play_result_track(player: AudioStreamPlayer, result: String) -> Tween:
	# A silent track gap needs no fade. Starting playback clears the old gap.
	if not player.playing or player.stream_paused or is_zero_approx(player.volume_linear):
		_start_result_track(player, result)
		return null
	var fade := player.create_tween().set_ignore_time_scale(true)
	var duration := VICTORY_FADE_SECONDS if result == "victory" else DEFEAT_FADE_SECONDS
	var gain := "music_gain" if player is MusicPlayer else "volume_linear"
	fade.tween_property(player, gain, 0.0, duration)
	fade.tween_callback(_start_result_track.bind(player, result))
	return fade

static func _start_result_track(player: AudioStreamPlayer, result: String) -> void:
	player.stop()
	var track := _next_result_track(result)
	if track == null: return
	track = track.duplicate() as AudioStreamMP3
	track.loop = false
	player.stream = track
	var gain_db := MUSIC_DB + float(_tracks.get("result_trim_db", {}).get(_last_track[result], 0.0))
	if player is MusicPlayer:
		player.music_gain = db_to_linear(gain_db)
		player.start_playback()
	else:
		player.volume_db = gain_db
		player.play()

func _on_music_finished() -> void:
	if not _result_started:
		music.repeat_after_gap()
		return
	# The outgoing battle track may end before the result cue takes over.
	if _result_fade != null and _result_fade.is_running(): return
	var presentation := get_node_or_null("/root/MapPresentation") if is_inside_tree() else null
	if presentation == null or _source_map_id.is_empty() or presentation.transitioning:
		return
	if presentation.map_id == _source_map_id:
		presentation.enter_map({"id": _source_map_id, "music": presentation.playlist}, presentation.MUSIC_FADE, true)

func _combat_player(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = "Effects"
	player.stream = stream
	player.volume_db = COMBAT_DB
	player.max_polyphony = MAX_VOICES
	add_child(player)
	return player

func play_spell(event: Dictionary) -> void:
	var id: String = event.get("item_id", "")
	match event.kind:
		"item_activated":
			if SELF_CASTS.has(id):
				play(id)
				return
		"spell_impact":
			if IMPACTS.has(id):
				play(id)
				return
		"damage":
			# A derived contact can carry its parent's spell ID.
			var effect: String = event.get("derived_effect", "")
			if DERIVED_IMPACTS.has(effect):
				play(effect)
				return
		_:
			return
	_play_common_spell()

func _play_common_spell() -> void:
	# Different presentation batches can land in one frame. Keep previous tails
	# on their own voices and trim only the group that reached the threshold.
	var frame := Engine.get_process_frames()
	if _spell_frame != frame:
		_spell_frame = frame
		_frame_spells.clear()
	if _spell_pool.is_empty():
		var first := _combat_player(players[DEFAULT_SPELL_HIT].stream)
		first.max_polyphony = 1
		_spell_pool.append(first)
	var voice := _next_voice(_spell_pool)
	_frame_spells.append(voice)
	if _frame_spells.size() == SPELL_STACK_THRESHOLD:
		for active in _frame_spells:
			active.volume_db = COMBAT_DB + SPELL_STACK_TRIM_DB
	else:
		voice.volume_db = COMBAT_DB + (SPELL_STACK_TRIM_DB if _frame_spells.size() > SPELL_STACK_THRESHOLD else 0.0)
	voice.play()
	sound_played.emit(DEFAULT_SPELL_HIT)

func _next_voice(pool: Array) -> AudioStreamPlayer:
	var oldest: AudioStreamPlayer = pool[0]
	for voice: AudioStreamPlayer in pool:
		if not voice.playing: return voice
		if voice.get_playback_position() > oldest.get_playback_position(): oldest = voice
	if pool.size() == MAX_VOICES:
		oldest.stop()
		return oldest
	var extra := _combat_player(oldest.stream)
	extra.max_polyphony = 1
	pool.append(extra)
	return extra

func _play_attack(kind: String) -> void:
	var voice := _next_voice(_voices[kind])
	voice.volume_db = COMBAT_DB
	if kind in ORDINARY_HITS:
		voice.pitch_scale = _hit_rng.randf_range(0.96, 1.04)
	# Either sound can arrive first, even in separate presentation batches.
	if kind in [THUNDER, "hit", "pierce"]:
		var competing := ["hit", "pierce"] if kind == THUNDER else [THUNDER]
		for other in competing:
			for active: AudioStreamPlayer in _voices[other]:
				if active.playing and active.get_playback_position() < ATTACK_WINDOW * active.pitch_scale:
					active.volume_db = COMBAT_DB + (2.0 if other == THUNDER else -3.0)
					voice.volume_db = COMBAT_DB + (2.0 if kind == THUNDER else -3.0)
	voice.play()

func play(kind: String) -> void:
	if not players.has(kind): return
	if _voices.has(kind):
		_play_attack(kind)
	else:
		players[kind].play()
	sound_played.emit(kind)

func play_battle_hit(event: Dictionary, item: ItemData, rapid: bool, critical := false, breaking := false) -> void:
	# Both forms use the same trait. The three arcs are one recorded contact.
	if event.get("trait_id") == MOON_SLASH:
		play(MOON_SLASH)
		return
	# Both contacts in a rapid pair keep their short damage-type cues.
	var cue := _damage_cue(event, item)
	if rapid:
		cue = "chase_" + cue
	elif ORGAN_CUES.has(event.get("item_id", "")):
		cue = ORGAN_CUES[event.item_id]
	elif item != null and item.category == "weapon":
		match item.combat.get("subcategory", ""):
			"弓": cue = "bow"
			"鞭": cue = "whip"
	play(cue)
	if not critical or item == null or item.category != "weapon": return
	# Only the existing full slash has a 120 ms swing before contact. Its
	# matching layer carries that lead-in, so no delayed callback survives a restart.
	var accent := "critical_slash" if cue == "hit" else "critical"
	var voice := _next_voice(_voices[accent])
	voice.volume_db = COMBAT_DB + (3.0 if cue in ["pierce", "blunt"] else 0.0)
	if rapid: voice.volume_db = -11.0
	if breaking: voice.volume_db = -14.0
	voice.play()
	sound_played.emit(accent)

# Breakthrough playback retains the original damage-type cues.
static func impact_kind(event: Dictionary, registry: ContentRegistry) -> String:
	return _damage_cue(event, registry.get_item(event.get("item_id", "")))

static func _damage_cue(event: Dictionary, item: ItemData) -> String:
	if item != null and item.category == "throwable": return "throwable"
	if item != null and item.category == "spell": return DEFAULT_SPELL_HIT
	# An attached packet may arrive before the source's own damage.
	var damage_type := item.activation_damage_type() if item != null else ""
	if damage_type.is_empty(): damage_type = event.get("damage_type", "")
	return {"穿刺": "pierce", "钝击": "blunt", "法术型": DEFAULT_SPELL_HIT}.get(damage_type, "hit")

func stop_all() -> void:
	cancel_result_fade()
	if is_instance_valid(music):
		music.stop()
	for kind in players:
		if not _voices.has(kind): players[kind].stop()
	_frame_spells.clear()
	for pool: Array in _voices.values() + [_spell_pool]:
		for voice: AudioStreamPlayer in pool:
			voice.stop()
			voice.volume_db = COMBAT_DB

func _exit_tree() -> void:
	stop_all()
