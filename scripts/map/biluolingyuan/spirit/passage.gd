extends RefCounted
## Presentation only. MapTransfer disables the live map and owns the commit
## and rollback. Follow the same player and keep the map's normal zoom intact.
const Stones = preload("stones.gd")
const Receive = preload("receive.gd")
const Gate = preload("gate.gd")
const APPROACH := .66
const SEND_END := APPROACH + 2.43
const ARRIVE_END := 4.23
var _channel: String
var _gate: Gate
var _gate_time: float
var _arrival: Receive
var _normal_focus: Vector2
var _original: Transform2D
var _original_size: Vector2
var _points: Color
var _roads: Color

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
	_frame_map(source, 0., Gate.CENTER, 634.)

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
	_original = content.transform
	_original_size = map.map_viewport.size
	_normal_focus = (.5 * map.map_viewport.size - content.position) / content.scale
	_points = content.get_node("Points").modulate
	_roads = content.get_node("Routes").modulate

func _frame_map(map: Control, amount: float, center: Vector2, width: float) -> void:
	var area: Vector2 = map.map_viewport.size
	if area.x <= 0. or area.y <= 0.: return
	var content: Node2D = map.content
	if amount <= 0. and area == _original_size:
		content.transform = _original
		return
	var normal: float = map._fit_scale() * map.zoom_factor
	var close := maxf(normal, minf(area.x / width, area.y / 322.))
	# Interpolate screen offsets, so a map-edge landing never swings past
	# its final screen position and doubles back as the zoom changes.
	var origin := .5 * area - _normal_focus * normal
	var target := .5 * area - center * close
	content.scale = Vector2.ONE * lerpf(normal, close, amount)
	content.position = map._bounded_position(origin.lerp(target, amount))

func _depart(map: Control, elapsed: float) -> void:
	_frame_map(map, smoothstep(0., APPROACH+.22, elapsed), Vector2(2362,363), 634.)
	_gate.seek(_gate_time + elapsed, elapsed - APPROACH)

func _land(map: Control, elapsed: float) -> void:
	var pullback := smoothstep(3.23, ARRIVE_END, elapsed)
	_frame_map(map, 1.-pullback, _arrival.position - Vector2(0,22), 572.)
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
