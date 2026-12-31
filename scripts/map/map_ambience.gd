extends Node
## A region owns its loops. Only the travelling character moves the listener.

class Calls:
	var calls: Array[AudioStreamWAV] = []
	var call_gains: Array[float] = []
	var last := -1
	var threshold := 1.0

class Layer extends Calls:
	var player: AudioStreamPlayer
	var gain: float
	var transition: String
	var weight := 1.0

class Local extends Calls:
	var points: Dictionary
	var delay: Array
	var cooldown: Array
	var stationary: bool

# A quick exit and re-entry must not make the first call play again immediately.
static var _next_allowed_msec := 0
static var _local_until := {}
var _rng := RandomNumberGenerator.new()
var _travel: MapTravelState
var _levels: Dictionary
var _layers: Array[Layer] = []
var _peaks := {}
var _local_at := {}
var _pending: Local
var _local_wait := 0.0
var _speaking: Local
var _gap := 0.0
var _proximity := 0.0
var _voice: AudioStreamPlayer
var _voice_gain := 0.0
var _wait := 0.0
var _presence := 0.0
var _focus := 1.0
var keep_during_music_gap := false
@onready var _map: Control = get_parent()

func _ready() -> void:
	# Outgoing regions stop processing before the transfer fades to black.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)

func _player(label: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = label
	player.bus = &"Effects"
	player.volume_linear = 0.0
	add_child(player)
	return player

func configure(config: Variant, travel: MapTravelState) -> String:
	if not config is Dictionary or not config.get("layers", []) is Array or not config.get("point_levels", {}) is Dictionary:
		return "地图环境音配置无效。"
	if not config.get("local_calls", []) is Array or not config.get("route_peaks", {}) is Dictionary:
		return "地图环境音点声或路径配置无效。"
	_travel = travel
	var layers: Array = config.get("layers", [])
	_levels = config.get("point_levels", {})
	# A region with only local calls needs neither a silent loop nor blank levels.
	if layers.is_empty():
		if config.get("local_calls", []).is_empty() or not _levels.is_empty() or not config.get("route_peaks", {}).is_empty():
			return "无循环声部的地图仅可配置近场点声。"
	else:
		if _levels.size() != travel.node_positions.size(): return "环境音地点数量不匹配。"
		for id: String in travel.node_positions:
			if not _valid_levels(_levels.get(id), layers.size()): return "环境音地点强度无效：" + id
	for data: Variant in layers:
		if not data is Dictionary or not _valid_number(data.get("gain_db"), -80, 0):
			return "环境音底声增益无效。"
		var stream := _audio(data.get("loop")) as AudioStreamOggVorbis
		if stream == null or not stream.loop: return "环境音需要循环 Ogg：" + str(data.get("loop"))
		var layer := Layer.new()
		if data.get("transition", "") not in ["", "out", "in"]:
			return "地图环境音渐变方向无效。"
		layer.transition = data.get("transition", "")
		if layer.transition == "in": layer.weight = 0.0
		layer.player = _player("Loop%d" % _layers.size())
		layer.player.stream = stream
		layer.gain = db_to_linear(data.gain_db)
		if data.has("clock"):
			var bg: Node = _map.content.get_node("Background")
			if not data.clock is String or not bg.has_method("bind_ambience_clock") or not bg.bind_ambience_clock(data.clock, layer.player):
				return "地图环境音同步源无效：" + str(data.clock)
		if not _load_calls(layer, data.get("calls", []), data.get("call_threshold", 1.0)):
			return "环境音点声需要有效增益及单次 WAV。"
		_layers.append(layer)
	var peaks: Dictionary = config.get("route_peaks", {})
	if not peaks.is_empty():
		for edges: Array in travel.adjacency.values():
			for edge: Dictionary in edges:
				if edge.reverse or not peaks.has(edge.id): continue
				var peak: Variant = peaks[edge.id]
				if not peak is Dictionary or not _valid_number(peak.get("at"), 0.001, 0.999) or not _valid_levels(peak.get("levels"), _layers.size()):
					return "环境音路中强度无效：" + edge.id
				_peaks[edge.id] = {"from":edge.from, "at":peak.at, "levels":peak.levels}
		if _peaks.size() != peaks.size(): return "环境音路径不存在。"
	for data: Variant in config.get("local_calls", []):
		if not data is Dictionary or not data.get("points") is Dictionary or data.points.is_empty():
			return "环境音点声缺少地点。"
		if not _valid_range(data.get("delay")) or not _valid_range(data.get("cooldown")) or not data.get("stationary", false) is bool:
			return "环境音点声时间无效。"
		var cue := Local.new()
		cue.points = data.points
		cue.delay = data.delay
		cue.cooldown = data.cooldown
		cue.stationary = data.get("stationary", false)
		if not _load_calls(cue, data.get("calls"), data.get("threshold", 0.4)) or cue.calls.is_empty():
			return "环境音近场点声无效。"
		for id: Variant in data.points:
			if not travel.node_positions.has(id) or _local_at.has(id) or not _valid_number(data.points[id], 0.001, 1.0):
				return "环境音点声地点无效或重复：" + str(id)
			_local_at[id] = cue
	_voice = _player("Call")
	_wait = maxf(_rng.randf_range(10, 18), (_next_allowed_msec - Time.get_ticks_msec()) / 1000.0)
	set_process(true)
	return ""

static func _valid_number(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and value >= low and value <= high

static func _valid_levels(values: Variant, count: int) -> bool:
	if not values is Array or values.size() != count: return false
	for value: Variant in values:
		if not _valid_number(value, 0.0, 1.0): return false
	return true

static func _valid_range(pair: Variant) -> bool:
	return pair is Array and pair.size() == 2 and _valid_number(pair[0], 0.0, 3600.0) and _valid_number(pair[1], pair[0], 3600.0)

static func _audio(path: Variant) -> AudioStream:
	if not path is String or not ResourceLoader.exists(path, "AudioStream"): return null
	return load(path) as AudioStream

static func _load_calls(bank: Calls, clips: Variant, threshold: Variant) -> bool:
	if not clips is Array or not _valid_number(threshold, 0.0, 1.0): return false
	bank.threshold = threshold
	for cue: Variant in clips:
		if not cue is Dictionary or not _valid_number(cue.get("gain_db"), -80, 0): return false
		var clip := _audio(cue.get("file")) as AudioStreamWAV
		if clip == null or clip.loop_mode != AudioStreamWAV.LOOP_DISABLED: return false
		bank.calls.append(clip)
		bank.call_gains.append(db_to_linear(cue.gain_db))
	return true

func _process(delta: float) -> void:
	var active: bool = _map._location_active and _map.is_visible_in_tree() and _map.can_process() \
		and not MapPresentation.transitioning and MapPresentation.map_id == _map.definition.id \
		and (MapPresentation.music_state in ["playing", "resuming"] or keep_during_music_gap) \
		and not _map.is_breakthrough_open() and not _map._breakthrough_adjusting and not _map.is_changing_realm()
	if not active and _presence == 0.0: return
	_presence = move_toward(_presence, 1.0 if active else 0.0, delta / (1.2 if active else 0.18))
	var quiet: bool = not active or not _map._region_view_active() or _map.event_state.is_active() \
		or _travel.paused or _map.is_story_dialogue_open()
	_focus = move_toward(_focus, 0.55 if quiet else 1.0, delta * 1.8)
	if _presence == 0.0: _voice.stop()
	var eligible: Layer = null if _layers.is_empty() else _mix_loops()
	if not _local_at.is_empty():
		_update_local(delta, quiet or _presence < 1.0)
		if _speaking != null: return # Local playback already applied proximity.
	_voice.volume_linear = _voice_gain * _presence * _focus
	if quiet or _presence < 1.0 or eligible == null: return
	# Reserve the shared voice for an approaching local cue and its trailing gap.
	if _pending != null or _gap > 0.0: return
	_wait -= delta
	if _wait <= 0.0:
		_play(eligible, 1.0)
		_wait = _rng.randf_range(65, 100)
		_next_allowed_msec = Time.get_ticks_msec() + ceili(_wait * 1000.0)

# The same progress drives the visible scenery and the equal-power crossfade.
# A restored scene can select its final mix before any player starts.
func set_transition_progress(progress: float) -> void:
	var t := smoothstep(0.0, 1.0, progress)
	for layer in _layers:
		match layer.transition:
			"out": layer.weight = sqrt(1.0 - t)
			"in": layer.weight = sqrt(t)

func _mix_loops() -> Layer:
	var origin: Array = _levels[_travel.current_node_id]
	var target: Array = _levels[_travel.next_node_id()]
	var progress := _travel.route_progress()
	var peak: Dictionary = _peaks.get(_travel.current_route_id(), {})
	if not peak.is_empty():
		var pivot: float = peak.at if peak.from == _travel.current_node_id else 1.0 - peak.at
		if progress <= pivot:
			target = peak.levels
			progress /= pivot
		else:
			origin = peak.levels
			progress = (progress - pivot) / (1.0 - pivot)
	progress = smoothstep(0.0, 1.0, progress)
	var eligible: Layer
	for i in _layers.size():
		var layer := _layers[i]
		if layer.weight == 0.0:
			if layer.player.has_stream_playback():
				layer.player.volume_linear = 0.0
				layer.player.stop()
			continue
		var amount := lerpf(origin[i], target[i], progress) * layer.weight
		layer.player.volume_linear = amount * layer.gain * _presence * _focus
		if _presence == 0.0:
			layer.player.stream_paused = true
		elif layer.player.stream_paused:
			layer.player.stream_paused = false
		elif not layer.player.has_stream_playback():
			layer.player.play()
		if amount >= layer.threshold and not layer.calls.is_empty(): eligible = layer
	return eligible

func _play(bank: Calls, amount: float) -> void:
	var count := bank.calls.size()
	var index: int
	if count > 1 and bank.last >= 0:
		index = (bank.last + _rng.randi_range(1, count - 1)) % count
	else:
		index = _rng.randi_range(0, count - 1)
	bank.last = index
	_voice.stream = bank.calls[index]
	_voice_gain = bank.call_gains[index]
	_voice.volume_linear = _voice_gain * amount * _focus * _presence
	_voice.play()

# Only consider the two ends of the current path. Shortcuts across water or
# between buildings must not activate a sound on an unrelated road.
func _amount(cue: Local) -> float:
	if cue == null: return 0.0
	var a := _travel.current_node_id
	var b := _travel.next_node_id()
	var start: float = cue.points.get(a, 0.0)
	var end: float = cue.points.get(b, 0.0)
	var amount := lerpf(start, end, smoothstep(0.0, 1.0, _travel.route_progress()))
	if start > 0.0 and end > 0.0 or amount <= 0.0: return amount
	var center: Vector2 = _travel.node_positions[a if start > 0.0 else b]
	return amount * (1.0 - smoothstep(65.0, 155.0, _travel.map_position.distance_to(center)))

func _update_local(delta: float, quiet: bool) -> void:
	if _speaking != null:
		_proximity = move_toward(_proximity, _amount(_speaking), delta * 5.0)
		_voice.volume_linear = _voice_gain * _presence * _focus * _proximity
		if _proximity <= 0.0: _voice.stop()
		if _voice.playing: return
		_speaking = null
		_gap = 4.0
	_gap = maxf(0.0, _gap - delta)
	# At most one pending phrase. Leaving its zone cancels the wait.
	var cue: Local = _local_at.get(_travel.current_node_id)
	var dest: Local = _local_at.get(_travel.next_node_id())
	if _amount(dest) > _amount(cue): cue = dest
	var level := _amount(cue)
	var now := Time.get_ticks_msec()
	if quiet or _gap > 0.0 or cue == null or level < cue.threshold \
		or (cue.stationary and _travel.mode != "idle") or now < _local_until.get(cue.calls[0].resource_path, 0):
		_pending = null
		return
	if cue != _pending:
		_pending = cue
		_local_wait = _rng.randf_range(cue.delay[0], cue.delay[1])
	_local_wait -= delta
	# Count the dwell while a layer call finishes without cutting it short.
	if _local_wait > 0.0 or _voice.playing: return
	_proximity = level
	_speaking = cue
	_pending = null
	_play(cue, level)
	var rest := _rng.randf_range(cue.cooldown[0], cue.cooldown[1])
	_local_until[cue.calls[0].resource_path] = now + ceili((rest + _voice.stream.get_length()) * 1000.0)
