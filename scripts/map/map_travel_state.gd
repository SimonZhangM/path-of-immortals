class_name MapTravelState
extends RefCounted

signal node_arrived(point_id: String)
signal departed(point_id: String)
signal route_checkpoint_reached(checkpoint_id: String, resume: Dictionary)
# One-shot arc-length checkpoints, indexed by the current route rather than distance polling.
var route_checkpoints: Dictionary = {}
var paused := false
var exploration_enabled := false
var revealed_points: Dictionary = {}
var revealed_routes: Dictionary = {}
var blocked_routes: Dictionary = {}
# Authoring locks survive story gate refreshes. Values are the far endpoints.
var unopened_routes: Dictionary = {}
var hidden_points: Dictionary = {}

# Curves and coordinates are detached content data. No Nodes or wall-clock access.
var node_positions: Dictionary = {}
var adjacency: Dictionary = {}
var current_node_id := ""
var last_arrival: Dictionary = {}
var destination_id := ""
var pending_destination_id := ""
var map_position := Vector2.ZERO
var mode := "idle"
var journey_node_count := 0
var walk_speed := 100.0
var run_speed := 180.0
var running_allowed := true
var _path: Array[Dictionary] = []
var _edge_index := 0
var _edge_distance := 0.0

func configure(points: Dictionary, edges: Array[Dictionary], start_id: String, walk: float, run: float) -> String:
	if not points.has(start_id) or walk <= 0 or run <= 0:
		return "地图玩家起点或移动速度无效。"
	node_positions = points.duplicate()
	exploration_enabled = false
	revealed_points.clear()
	revealed_routes.clear()
	adjacency.clear()
	unopened_routes.clear()
	route_checkpoints.clear()
	for id in points:
		if not points[id] is Vector2:
			return "地图节点坐标无效。"
		adjacency[id] = []
	var edge_ids := {}
	for edge in edges:
		if not edge.has_all(["id", "from", "to", "curve"]):
			return "地图路线字段不完整。"
		if edge_ids.has(edge.id) or not points.has(edge.from) or not points.has(edge.to) or not edge.curve is Curve2D:
			return "地图路线ID、连接或曲线无效。"
		edge_ids[edge.id] = true
		if edge.get("unopened", false): unopened_routes[edge.id] = edge.to
		var curve: Curve2D = edge.curve.duplicate()
		if curve.point_count < 2 or curve.get_baked_length() <= 0:
			return "地图路线长度无效。"
		if not curve.get_point_position(0).is_equal_approx(points[edge.from]) or not curve.get_point_position(curve.point_count - 1).is_equal_approx(points[edge.to]):
			return "地图路线端点与节点不吻合。"
		var forward := {"id": edge.id, "from": edge.from, "to": edge.to, "curve": curve, "reverse": false, "length": curve.get_baked_length()}
		var backward := forward.duplicate()
		backward.from = edge.to
		backward.to = edge.from
		backward.reverse = true
		adjacency[edge.from].append(forward)
		adjacency[edge.to].append(backward)
	for id in adjacency:
		adjacency[id].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
	walk_speed = walk
	run_speed = run
	current_node_id = start_id
	last_arrival.clear()
	destination_id = start_id
	map_position = points[start_id]
	pending_destination_id = ""
	mode = "idle"
	paused = false
	running_allowed = true
	_path.clear()
	journey_node_count = 0
	return ""

func current_route_id() -> String:
	if mode == "idle" or _edge_index >= _path.size(): return ""
	return _path[_edge_index].id

func next_node_id() -> String:
	if mode == "idle" or _edge_index >= _path.size(): return current_node_id
	return _path[_edge_index].to

func route_progress() -> float:
	# Arc length from the last arrival, including when traversing a curve backwards.
	if mode == "idle" or _edge_index >= _path.size(): return 0.0
	return clampf(_edge_distance / float(_path[_edge_index].length), 0.0, 1.0)

func shortest_path(start_id: String, target_id: String) -> Array[Dictionary]:
	if hidden_points.has(target_id): return []
	if not node_positions.has(start_id) or not node_positions.has(target_id) or start_id == target_id:
		return []
	var distances := {start_id: 0.0}
	var previous := {}
	var open: Array = node_positions.keys()
	open.sort()
	while not open.is_empty():
		var nearest := -1
		var best := INF
		for i in open.size():
			var distance: float = distances.get(open[i], INF)
			if distance < best:
				best = distance
				nearest = i
		if nearest < 0:
			break
		var node: String = open[nearest]
		open.remove_at(nearest)
		if node == target_id:
			break
		for edge: Dictionary in adjacency[node]:
			if not edge_allowed(edge): continue
			if exploration_enabled and not revealed_routes.has(edge.id): continue
			var candidate: float = best + edge.length
			if candidate < float(distances.get(edge.to, INF)):
				distances[edge.to] = candidate
				previous[edge.to] = edge
	if not previous.has(target_id):
		return []
	var result: Array[Dictionary] = []
	var cursor := target_id
	while cursor != start_id:
		var edge: Dictionary = previous[cursor]
		result.push_front(edge)
		cursor = edge.from
	return result

func request_destination(target_id: String) -> bool:
	if hidden_points.has(target_id): return false
	if not node_positions.has(target_id):
		return false
	if exploration_enabled and not revealed_points.has(target_id): return false
	if mode != "idle":
		# Repeating the existing destination cancels a pending diversion, without
		# restarting this journey or changing its chosen animation midway.
		pending_destination_id = "" if target_id == destination_id else target_id
		return true
	var planned := _plan(target_id)
	if planned and mode!="idle": departed.emit(current_node_id)
	return planned

func edge_allowed(edge: Dictionary) -> bool:
	# A legacy save at a newly hidden point may walk outward, never back into it.
	if hidden_points.has(edge.to): return false
	if unopened_routes.has(edge.id) and not (edge.reverse and current_node_id == unopened_routes[edge.id]): return false
	# A point ID permits retreat towards that point. A boolean blocks both ways.
	return not blocked_routes.has(edge.id) or (blocked_routes[edge.id] is String and blocked_routes[edge.id]==edge.to) or hidden_points.has(edge.from) and edge.from==current_node_id

static func access_gates(stage: Dictionary, graph: Dictionary, current_point: String) -> Dictionary:
	var result := {"points":{},"routes":{}}
	if stage.is_empty(): return result
	var points: Array = stage.points.duplicate()
	var routes: Array = stage.routes.duplicate()
	# A pre-update save outside the corridor gets only a path back, without
	# teleportation or access to the services on those temporary transit nodes.
	if current_point not in points and graph.has(current_point):
		var queue: Array[String] = [current_point]
		var previous := {current_point:{}}
		var found := ""
		var index := 0
		while index<queue.size() and found.is_empty():
			var point: String = queue[index]
			index += 1
			for edge: Dictionary in graph[point]:
				if previous.has(edge.to): continue
				previous[edge.to] = edge
				if edge.to in points:
					found = edge.to
					break
				queue.append(edge.to)
		while not found.is_empty() and found!=current_point:
			var edge: Dictionary = previous[found]
			if edge.id not in routes: routes.append(edge.id)
			if edge.from not in points: points.append(edge.from)
			found = edge.from
	for point: String in graph:
		if point not in points: result.points[point] = true
		for edge: Dictionary in graph[point]:
			if edge.id not in routes: result.routes[edge.id] = true
	return result

func accessible_graph() -> Dictionary:
	var result := {}
	for id: String in adjacency:
		result[id] = []
		for edge: Dictionary in adjacency[id]:
			if edge_allowed(edge): result[id].append(edge)
	return result

func stop_at_current_node() -> bool:
	# Only valid at an arrival boundary; never teleport back along an edge.
	if not node_positions.has(current_node_id) or not map_position.is_equal_approx(node_positions[current_node_id]):
		return false
	pending_destination_id = ""
	return _plan(current_node_id)

func _plan(target_id: String) -> bool:
	var next_path := shortest_path(current_node_id, target_id)
	if target_id != current_node_id and next_path.is_empty():
		return false
	_path = next_path
	_edge_index = 0
	_edge_distance = 0.0
	destination_id = target_id
	journey_node_count = _path.size()
	mode = "idle" if _path.is_empty() else ("run" if running_allowed and journey_node_count > 1 else "walk")
	return true

func set_running_allowed(value: bool) -> void:
	running_allowed = value
	if mode != "idle":
		mode = "run" if running_allowed and journey_node_count > 1 else "walk"

func set_route_checkpoint(checkpoint_id: String, route_id: String, progress: float) -> void:
	if not route_checkpoints.has(route_id): route_checkpoints[route_id] = {}
	route_checkpoints[route_id][checkpoint_id] = clampf(progress, 0.000001, 0.999999)

func remove_route_checkpoint(checkpoint_id: String, route_id: String) -> void:
	if route_checkpoints.has(route_id): route_checkpoints[route_id].erase(checkpoint_id)

func restore_route_checkpoint(saved: Dictionary) -> bool:
	var from: String = saved.get("from", "")
	var to: String = saved.get("to", "")
	var target: String = saved.get("destination", "")
	if not adjacency.has(from) or not node_positions.has(target): return false
	var selected: Dictionary = {}
	for edge: Dictionary in adjacency[from]:
		if edge.id == saved.get("route_id") and edge.to == to and edge_allowed(edge): selected = edge
	if selected.is_empty(): return false
	var was_exploring := exploration_enabled
	exploration_enabled = false
	var tail := shortest_path(to, target)
	exploration_enabled = was_exploring
	if to != target and tail.is_empty(): return false
	_path = [selected]
	_path.append_array(tail)
	_edge_index = 0
	var raw_progress: Variant = saved.get("progress")
	if not (raw_progress is int or raw_progress is float) or not is_finite(float(raw_progress)): return false
	var offset: float = clampf(float(raw_progress), 0.0, 1.0) * selected.length
	_edge_distance = selected.length - offset if selected.reverse else offset
	current_node_id = from
	destination_id = target
	pending_destination_id = saved.get("pending_destination", "")
	journey_node_count = _path.size()
	mode = "run" if running_allowed and journey_node_count > 1 else "walk"
	map_position = selected.curve.sample_baked(offset)
	paused = true
	return true

func advance(delta: float) -> void:
	var remaining := maxf(delta, 0.0)
	while remaining > 0 and mode != "idle" and not paused:
		var edge := _path[_edge_index]
		if not edge_allowed(edge) and is_zero_approx(_edge_distance):
			stop_at_current_node()
			return
		var speed := run_speed if mode == "run" else walk_speed
		var checkpoint := ""
		var checkpoint_distance: float = INF
		var markers: Dictionary = route_checkpoints.get(edge.id, {})
		var marker_ids: Array = markers.keys()
		marker_ids.sort()
		for id: String in marker_ids:
			var offset: float = float(markers[id]) * edge.length
			var distance: float = edge.length - offset if edge.reverse else offset
			if distance + 0.000001 >= _edge_distance and distance < checkpoint_distance:
				checkpoint = id
				checkpoint_distance = distance
		if not checkpoint.is_empty() and checkpoint_distance <= _edge_distance + remaining * speed + 0.000001:
			remaining = maxf(remaining - (checkpoint_distance - _edge_distance) / speed, 0.0)
			_edge_distance = checkpoint_distance
			var progress: float = markers[checkpoint]
			map_position = edge.curve.sample_baked(progress * edge.length)
			markers.erase(checkpoint)
			route_checkpoint_reached.emit(checkpoint, {"route_id":edge.id,"from":edge.from,"to":edge.to,"progress":progress,"destination":destination_id,"pending_destination":pending_destination_id})
			continue
		var time_to_node: float = (edge.length - _edge_distance) / speed
		if remaining + 0.000000001 < time_to_node:
			_edge_distance += remaining * speed
			var offset: float = edge.length - _edge_distance if edge.reverse else _edge_distance
			map_position = edge.curve.sample_baked(offset)
			return
		remaining = maxf(remaining - time_to_node, 0.0)
		# Record the actual incoming edge before any arrival listener pauses,
		# replans, saves or opens an encounter at this node.
		last_arrival = {"from": edge.from, "to": edge.to}
		current_node_id = edge.to
		map_position = node_positions[current_node_id]
		_edge_index += 1
		_edge_distance = 0.0
		if not pending_destination_id.is_empty():
			var next_target := pending_destination_id
			pending_destination_id = ""
			mode = "idle"
			_plan(next_target)
		elif _edge_index >= _path.size():
			mode = "idle"
		# Emit at every node, before consuming time along the next edge.
		# A story listener can pause here even when this is a passing node.
		node_arrived.emit(current_node_id)
