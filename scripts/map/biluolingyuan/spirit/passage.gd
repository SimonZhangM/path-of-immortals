extends RefCounted
## Presentation only. The caller owns story progress and locks travel.
## Follow the same player and keep the map's normal zoom intact.
const Dew = preload("dew.gd")
const Stones = preload("stones.gd")
const Receive = preload("receive.gd")
const Gate = preload("gate.gd")
const ArrayEcho = preload("array_echo.gd")
const Options = preload("res://scripts/settings/game_settings.gd")
const APPROACH := .66
const SEND_END := APPROACH + 2.43
const ARRIVE_END := 4.23
const SPRING_PAN := 1.25
const SPRING_HOLD := 3.0
const SPRING_END := 2.0 * SPRING_PAN + SPRING_HOLD
const LOWER_HAND := .75
var _channel: String
var _gate: Gate
var _gate_time: float
var _arrival: Receive
var _normal_focus: Vector2
var _points: Color
var _roads: Color
var _markers: Color

func show_spring(map: Control) -> void:
	_remember(map)
	_markers = map.quest_tracker_controller.markers.modulate
	await _play(map, SPRING_END, _spring)
	if is_instance_valid(map) and not map.is_queued_for_deletion():
		# Restore even if this retained map stopped being the current scene.
		_spring(map, SPRING_END)
		map._refresh_cursor()

func _spring(map: Control, elapsed: float) -> void:
	var progress := minf(elapsed, SPRING_END - elapsed)
	var focus := _normal_focus
	if elapsed > SPRING_PAN + SPRING_HOLD:
		focus = map.player.transform * map.player.offset
	_glimpse(map, focus, Dew.ORIGIN, progress)

func _glimpse(map: Control, focus: Vector2, target: Vector2, progress: float) -> void:
	_pan_map(map, focus, target, smoothstep(0., SPRING_PAN, progress))
	map._sight.show_glimpse(target, smoothstep(.18, SPRING_PAN, progress))
	# Conceal signs and the tracker without changing any exploration state.
	var alpha := 1. - smoothstep(0., .43, progress)
	map.content.get_node("Points").modulate = Color(_points, _points.a * alpha)
	map.content.get_node("Routes").modulate = Color(_roads, _roads.a * alpha)
	map.quest_tracker_controller.markers.modulate = Color(_markers, _markers.a * alpha)

func frame_array(map: Control, animate: bool) -> void:
	_remember(map)
	_markers = map.quest_tracker_controller.markers.modulate
	if not animate:
		# Restore the view under the saved conversation without replaying the cue.
		_toward_array(map, SPRING_PAN)

func raise_jade(map: Control, first: bool) -> void:
	var lead := SPRING_PAN if first else LOWER_HAND
	var echo: ArrayEcho
	if Options.value("map_particles", true):
		echo = ArrayEcho.new()
		echo.name = "JadeEcho"
		map.content.add_child(echo)
	await _play(map, lead + ArrayEcho.DURATION, _array_frame.bind(first, lead, echo))
	if is_instance_valid(echo): echo.queue_free()

func _array_frame(map: Control, elapsed: float, first: bool, lead: float, echo: ArrayEcho) -> void:
	_toward_array(map, elapsed if first else SPRING_PAN)
	if echo: echo.seek(elapsed - lead)

func _toward_array(map: Control, elapsed: float) -> void:
	_glimpse(map, _normal_focus, Gate.CENTER, elapsed)
	map.dialogue.backdrop.self_modulate.a = 1. - smoothstep(0., .43, elapsed)

func leave_array(map: Control) -> void:
	map.dialogue.backdrop.self_modulate.a = 1.
	await _play(map, SPRING_PAN, _back_to_spring)
	if is_instance_valid(map) and not map.is_queued_for_deletion():
		_back_to_spring(map, SPRING_PAN)
		map._refresh_cursor()

func _back_to_spring(map: Control, elapsed: float) -> void:
	_glimpse(map, map.player.transform * map.player.offset, Gate.CENTER, SPRING_PAN - elapsed)

func send(source: Control, point: String) -> void:
	_channel = Stones.SOURCES[point]
	_gate = source.mountain_side_controller.cavern.departure()
	if not _gate: return
	_gate_time = _gate.t
	_remember(source)
	await _play(source, SEND_END, _depart)

func rollback(source: Control) -> void:
	if not _gate: return
	source.mountain_side_controller.cavern.rollback()
	_pan_map(source, _normal_focus, Gate.CENTER, 0.)

func prepare_arrival(destination: Control) -> void:
	if not _gate: return
	_remember(destination)
	_arrival = Receive.new()
	_arrival.name = "WoodArrival"
	destination.content.add_child(_arrival)
	_arrival.mount(destination.player, _channel)
	# Do this beneath the opaque transition, after saving the real landing.
	_land(destination, 0.)

func receive(destination: Control) -> void:
	if not _arrival: return
	await _play(destination, ARRIVE_END, _land)
	if is_instance_valid(_arrival) and _arrival.is_inside_tree():
		_arrival.leave_glimmer(destination.loadout)

func _remember(map: Control) -> void:
	map._cancel_recenter()
	var content: Node2D = map.content
	_normal_focus = (.5 * map.map_viewport.size - content.position) / content.scale
	_points = content.get_node("Points").modulate
	_roads = content.get_node("Routes").modulate

func _pan_map(map: Control, focus: Vector2, target: Vector2, amount: float) -> void:
	# Clamp both endpoints before easing so the camera slows down at map edges.
	var content: Node2D = map.content
	var center: Vector2 = map.map_viewport.size * .5
	var origin: Vector2 = map._bounded_position(center - focus * content.scale)
	var destination: Vector2 = map._bounded_position(center - target * content.scale)
	content.position = origin.lerp(destination, amount)

func _depart(map: Control, elapsed: float) -> void:
	_pan_map(map, _normal_focus, Gate.CENTER, smoothstep(0., APPROACH+.22, elapsed))
	_gate.seek(_gate_time + elapsed, elapsed - APPROACH)

func _land(map: Control, elapsed: float) -> void:
	var opacity := smoothstep(3.69, ARRIVE_END, elapsed)
	map.content.get_node("Points").modulate = Color(_points, _points.a * opacity)
	map.content.get_node("Routes").modulate = Color(_roads, _roads.a * opacity)
	_arrival.seek(elapsed)

func _play(map: Control, duration: float, frame: Callable) -> void:
	var tree := map.get_tree()
	var presentation := tree.root.get_node("MapPresentation")
	var settings := tree.root.get_node("GameSettings")
	presentation.transitioning = true
	var elapsed := 0.
	while elapsed < duration:
		await tree.process_frame
		if not is_instance_valid(map) or not map.is_inside_tree() or map.is_queued_for_deletion(): break
		if tree.current_scene != null and tree.current_scene != map: break
		if tree.paused: continue
		settings.request_smooth_frames()
		elapsed = minf(elapsed + minf(tree.root.get_process_delta_time(), .075), duration)
		frame.call(map, elapsed)
	presentation.transitioning = false
