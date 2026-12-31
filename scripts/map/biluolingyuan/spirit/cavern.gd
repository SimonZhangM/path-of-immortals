extends Node2D
## Only the spirit cavern creates these layers. The save owns the jade and the
## quest step. The visual clock never advances the quest or requests a trip.
const Ali = preload("res://scripts/quests/ali_spring_quest.gd")
const Options = preload("res://scripts/settings/game_settings.gd")
const Dew = preload("dew.gd")
const Heart = preload("heart.gd")
const Gate = preload("gate.gd")
const GEM_AREA := Rect2(334,142,126,145)
const ROOT_AREA := Rect2(995,0,740,729)

var _map: Control
var _dew: Dew
var _heart: Heart
var _gate: Gate
var _wind := false
var _particles := false
var _jade_fallen := false
var _ready_to_travel := false
var _clock := 0.
var _approach := 0.

func mount(map: Control) -> void:
	_map = map
	name = "SpiritVein"
	map.content.get_node("Background").add_child(self)
	process_priority = 1
	map.loadout.changed.connect(_sync_story)
	_sync_story()
	Options.watch_effect(self, "map_environment", _set_wind)
	Options.watch_effect(self, "map_particles", _set_particles)

func _set_wind(enabled: bool) -> void:
	_wind = enabled
	_sync_layers()

func _set_particles(enabled: bool) -> void:
	_particles = enabled
	_sync_layers()

func _sync_story() -> void:
	_jade_fallen = Ali.jade_fallen(_map.loadout)
	var story := Ali.saved(_map.loadout)
	_ready_to_travel = Ali.jade_collected(_map.loadout) and Ali.target(_map.loadout) == Ali.ARRAY and not story.get("deferred", false)
	_sync_layers()

func _sync_layers() -> void:
	var active := _wind or _particles
	visible = active
	set_process(active)
	if not _particles or not _ready_to_travel: _stop_gate()
	if _particles and not _jade_fallen and _dew == null:
		_dew = Dew.new()
		_dew.name = "Jade"
		add_child(_dew)
		_dew.mount(get_parent().texture)
	if _dew != null: _dew.visible = _particles and not _jade_fallen
	if active and _heart == null:
		_heart = Heart.new()
		_heart.name = "WoodHeart"
		add_child(_heart)
		_heart.mount(get_parent().texture)
	if _heart != null: _heart.configure(_wind, _particles)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_clock += delta
	var content: Node2D = _map.content
	var view := Rect2(-content.position / content.scale, _map.map_viewport.size / content.scale)
	_heart.visible = ROOT_AREA.intersects(view)
	if _heart.visible: _heart.seek(_clock, _wind)
	if _particles and not _jade_fallen:
		_dew.visible = GEM_AREA.intersects(view)
		if _dew.visible: _dew.seek(_clock)
	if not _particles or not _ready_to_travel: return
	var trip: MapTravelState = _map.travel
	if trip.next_node_id() != Ali.ARRAY:
		_stop_gate()
		return
	# Start the two grooves as the traveller climbs the last flight.
	if trip.current_node_id != Ali.ARRAY and trip.route_progress() < .11: return
	_approach += delta
	_show_gate().seek(.61 + _approach)

func _show_gate() -> Gate:
	if _gate == null:
		_gate = Gate.new()
		_gate.name = "WoodArray"
		_map.content.add_child(_gate)
		_gate.mount(_map.player, _map.content.get_node("Points/N06"), _map.content.get_node("Routes/R38_N25_N06"))
	_gate.show()
	return _gate

func _stop_gate() -> void:
	if _gate != null and _gate.visible: _gate.restore()
	_approach = 0.

func departure() -> Gate:
	if not _particles or not _ready_to_travel: return null
	# A restored confirmation can precede the first visible frame of the map.
	var gate := _show_gate()
	_approach = maxf(_approach, 1.34)
	gate.seek(.61 + _approach)
	return gate

func rollback() -> void:
	_stop_gate()
	if _particles and _ready_to_travel: departure()
