extends ColorRect
## Local to MapContent. The map camera, foreground and save preview all use
## the same unscaled coordinates. No exploration or save data belongs here.
const Options := preload("res://scripts/settings/game_settings.gd")
const PX_PER_METRE := 95.0 / 1.8
const METRES := [2, 5, 8, 11, 14] # Mortal through Nascent Soul. Higher realms see the whole map.
const BODY := Vector2(0, 43)
const PROJECTION := Vector2(1, 1.17)

var _travel: MapTravelState
var _state: MapLoadoutState
var _fog := ShaderMaterial.new()
var _realm := -1
var _radius := 0.0
var _feather := 0.0
var _moving_mist := true
var _age := 0.0
var _wake: Vector2
var _point := ""
var _opening := 0.54
var _forks := PackedVector3Array()

func _ready() -> void:
	set_process(false)

func configure(travel: MapTravelState, state: MapLoadoutState) -> void:
	_travel = travel
	_state = state
	process_priority = 1 # After the map advances the traveller.
	var background = get_parent().get_node("Background")
	size = background.texture.get_size()
	_forks.resize(4)
	_fog.shader = preload("sight.gdshader")
	_fog.set_shader_parameter(&"vapor", preload("res://assets/world_map_fog/volume.png"))
	_configure_lights(background)
	material = _fog
	visibility_changed.connect(_sync_visibility)
	Options.watch_effect(self, "map_environment", _set_motion)
	_state.changed.connect(_sync_realm)
	_sync_realm()

func _configure_lights(background) -> void:
	var facets := PackedVector2Array()
	for crystal in background.CRYSTALS:
		facets.append(Vector2(crystal[0].x, crystal[0].y))
	_fog.set_shader_parameter(&"facets", facets)

func _set_motion(enabled: bool) -> void:
	_moving_mist = enabled

func _sync_realm() -> void:
	var realm := int(_state.growth.get("realm", 0))
	if _realm == realm: return
	_realm = realm
	if realm >= METRES.size():
		hide()
		set_process(false)
		return
	_update_radius()
	show()
	# An incoming hidden map can be captured for an arrival save before it is shown.
	if not is_visible_in_tree(): _snap_to_player()

func _update_radius() -> void:
	_set_metres(METRES[_realm])

func _set_metres(metres: float) -> void:
	var radius := metres * PX_PER_METRE
	if is_equal_approx(_radius, radius): return
	_radius = radius
	_feather = minf(_radius * 0.578, 4.0 * PX_PER_METRE)
	_fog.set_shader_parameter(&"sight_px", _radius)
	_fog.set_shader_parameter(&"feather", _feather)

func _sync_visibility() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree(): _snap_to_player()

func _snap_to_player() -> void:
	_point = _travel.current_node_id
	_opening = 0.54
	_wake = _travel.map_position - BODY
	_update_shape(0.0)

func _process(delta: float) -> void:
	if _moving_mist:
		_age += delta
		_fog.set_shader_parameter(&"age", _age)
	var center := _travel.map_position - BODY
	if _travel.current_node_id != _point:
		_point = _travel.current_node_id
		_opening = 0.0
	elif _travel.mode == "idle" and _opening >= 0.54 and _wake == center:
		return
	_opening = minf(_opening + delta, 0.54)
	_update_shape(delta)

func _can_follow(edge: Dictionary) -> bool:
	return _travel.edge_allowed(edge) and (not _travel.exploration_enabled or _travel.revealed_routes.has(edge.id))

func _update_shape(delta: float) -> void:
	var center := _travel.map_position - BODY
	if _wake.distance_to(center) > 160.0 or _wake.distance_squared_to(center) < 0.01:
		_wake = center
	else:
		_wake = _wake.lerp(center, 1.0 - exp(-delta * 4.6))
	_fog.set_shader_parameter(&"actor", center)
	_fog.set_shader_parameter(&"wake", _wake)
	var origin: Vector2 = _travel.node_positions[_point]
	var opened := smoothstep(0.0, 0.54, _opening)
	var weight := opened * (1.0 - smoothstep(20.0, 202.0, origin.distance_to(_travel.map_position)))
	var i := 0
	for edge: Dictionary in _travel.adjacency[_point]:
		var target: Vector2 = _travel.node_positions[edge.to]
		if target.distance_to(origin) < 300.0 or not _can_follow(edge): continue
		# Retire a nearby guide before its short axis pivots across the traveller.
		var guide := target - Vector2(0, 30)
		var light := opened if edge.to == _travel.next_node_id() else weight
		light *= smoothstep(160.0, 284.0, center.distance_to(guide))
		if light <= 0.0: continue
		_forks[i] = Vector3(guide.x, guide.y, light)
		i += 1
		if i == _forks.size(): break
	for j in range(i, _forks.size()): _forks[j] = Vector3.ZERO
	_fog.set_shader_parameter(&"forks", _forks)

func _distance(pos: Vector2) -> float:
	return ((pos - (_travel.map_position - BODY)) * PROJECTION).length()

func in_range(pos: Vector2) -> bool:
	# Keep targeting stable throughout the soft edge, independent of animated noise.
	return _distance(pos) <= _radius + _feather

func nearby_road(pos: Vector2, tolerance: float) -> String:
	# At the waterfall even the only next dot can be entirely in darkness.
	# Pick a known outgoing road by its near section; never infer a new edge.
	if _travel.mode != "idle" or _travel.paused or _distance(pos) > _radius: return ""
	var closest := ""
	var best := tolerance * tolerance
	for edge: Dictionary in _travel.adjacency[_travel.current_node_id]:
		if not _can_follow(edge) or _distance(_travel.node_positions[edge.to]) <= _radius: continue
		var curve: Curve2D = edge.curve
		var distance := curve.get_closest_point(pos).distance_squared_to(pos)
		if distance < best:
			best = distance
			closest = edge.to
	return closest
