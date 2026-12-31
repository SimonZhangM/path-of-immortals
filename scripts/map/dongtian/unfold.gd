extends RefCounted
## After the bridge receipt, knowledge of the roads comes from quest completion.
## The tour changes only drawing and framing. It never simulates an arrival.
const Glow := preload("res://scripts/map/map_route_reveal.gd")
const Settings := preload("res://scripts/settings/game_settings.gd")
const WAVES := [["r05"], ["r06"], ["r07","r08"]]
const PAN := 0.74
const HOLD := 0.44

static func reveal_paths(graph: Dictionary, exploration: MapExplorationState) -> void:
	for edges: Array in graph.values():
		for edge: Dictionary in edges:
			if edge.reverse: continue
			for wave: Array in WAVES:
				if edge.id.get_extension() not in wave: continue
				exploration.revealed[edge.from] = true
				exploration.revealed[edge.to] = true
				exploration.full_routes[edge.id] = true
				break

func play(map: Control) -> void:
	map._end_drag()
	map._clear_hover()
	map._cancel_recenter()
	var groups := []
	var overview := Rect2(map.travel.map_position, Vector2.ZERO)
	var zoom: float = map.zoom_factor
	for wave: Array in WAVES:
		var roads: Array[MapRoute] = []
		var bounds := Rect2()
		for road: MapRoute in map.content.get_node("Routes").get_children():
			if road.route_id.get_extension() not in wave or not road.visible: continue
			var dot: MapRoutePoint = road.get_node(road.end_point)
			if map.exploration.visited.has(dot.point_id): continue
			if roads.is_empty(): bounds.position = road.curve.get_point_position(0)
			for p in road.curve.get_baked_points(): bounds = bounds.expand(p)
			roads.append(road)
			road.reveal_ratio = 0.0
			road.hide()
			dot.hide()
		if roads.is_empty(): continue
		groups.append({"roads":roads,"center":bounds.get_center()})
		overview = overview.merge(bounds)
		# One framing scale avoids pumping between waves. At normal zoom the
		# map edge would stop the second pan well before the steps are centred.
		var focus := bounds.get_center()
		var margin: Vector2 = focus.min(map._source_size() - focus)
		var needed: Vector2 = map.map_viewport.size * 0.5 / margin / map._fit_scale()
		zoom = minf(map.MAX_ZOOM,maxf(zoom,maxf(needed.x,needed.y)))
	if groups.is_empty(): return
	for group: Dictionary in groups:
		await _pan(map,group.center,zoom)
		if not is_instance_valid(map) or not map.is_inside_tree(): return
		var duration := 0.0
		for road: MapRoute in group.roads:
			road.show()
			var dot: MapRoutePoint = road.get_node(road.end_point)
			duration = maxf(duration,Glow.travel_time(road.curve.get_baked_length()))
			if Settings.value("map_particles",true):
				Glow.new().mount(road,false,dot)
		var tween := map.create_tween()
		tween.tween_method(_extend.bind(group.roads,map),0.0,duration,duration)
		tween.tween_interval(HOLD)
		await tween.finished
		if not is_instance_valid(map) or not map.is_inside_tree(): return
	# Keep the player in view with the newly opened paths at the user's zoom.
	var half_view: Vector2 = map.map_viewport.size * 0.5 / (map._fit_scale() * map.zoom_factor)
	var overview_target: Vector2 = overview.get_center().max(map.travel.map_position - half_view + Vector2(110,120))
	await _pan(map,overview_target,map.zoom_factor)
	if is_instance_valid(map) and map.is_inside_tree(): map._refresh_cursor()

func _pan(map: Control, target: Vector2, zoom: float) -> void:
	var content: Node2D = map.content
	var start: Vector2 = (map.map_viewport.size * 0.5 - content.position) / content.scale
	var scale: float = content.scale.x / map._fit_scale()
	var tween := map.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(_frame.bind(map,start,target,scale,zoom),0.0,1.0,PAN)
	await tween.finished

func _frame(t: float, map: Control, start: Vector2, target: Vector2, from_zoom: float, to_zoom: float) -> void:
	map._game_settings.request_smooth_frames()
	var content: Node2D = map.content
	content.scale = Vector2.ONE * map._fit_scale() * lerpf(from_zoom,to_zoom,t)
	content.position = map._bounded_position(map.map_viewport.size * 0.5 - start.lerp(target,t) * content.scale)

func _extend(elapsed: float, roads: Array[MapRoute], map: Control) -> void:
	map._game_settings.request_smooth_frames()
	for road in roads:
		var duration := Glow.travel_time(road.curve.get_baked_length())
		var t := 1.0 if is_equal_approx(elapsed,duration) else clampf(elapsed/duration,0.0,1.0)
		road.reveal_ratio = 1.0 if t>=1.0 else Glow.front(t)
		var dot: MapRoutePoint = road.get_node(road.end_point)
		dot.visible = t >= 0.84
		dot.self_modulate.a = smoothstep(0.84,1.0,t)
