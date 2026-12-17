extends RefCounted
## Ordinary travel keeps session event records; only the resume router resets them.
const TRAVEL_DAYS := 1

static func run(source: Control, exit: Dictionary) -> String:
	var tree := source.get_tree()
	var presentation := tree.root.get_node("MapPresentation")
	var path: String = exit.scene
	if not ResourceLoader.exists(path,"PackedScene"):
		return "暂时无法前往，请稍后重试。"
	if ResourceLoader.load_threaded_request(path,"PackedScene") != OK:
		return "目的地图读取失败，请稍后重试。"
	var operation := RuntimeTrace.begin("map.transfer_load", {"target_scene":path})
	var started := Time.get_ticks_usec()
	var source_mode := source.process_mode
	if not source.travel.node_positions.has(exit.point_id):
		return "当前位置节点无效。"
	var outgoing: Vector2 = presentation.direction(source.travel.node_positions[exit.point_id],source._source_size(),false)
	source.exit_dialog.hide()
	source.process_mode = Node.PROCESS_MODE_DISABLED
	# Resource reading proceeds during the outgoing animation. No scene building
	# occurs until the black cover has reached the screen.
	await presentation.cover_map(outgoing)
	var error := ""
	while true:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED: break
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			error = "目的地图读取失败，请稍后重试。"
			break
		await tree.process_frame
	var destination: Control
	if error.is_empty():
		var scene := ResourceLoader.load_threaded_get(path) as PackedScene
		if scene == null:
			error = "目的地图资源无效。"
		else:
			destination = scene.instantiate()
			destination.staged_startup = true
			destination.defer_optional_views = true
			destination.defer_map_music = true
			destination.defer_location_save = true
			destination.inventory_save_path = source.inventory_save_path
			destination.transfer_snapshot = source.loadout.snapshot()
			destination.arrival_point_id = exit.target_point
			destination.arrival_facing = exit.get("target_facing", "")
			destination.hide()
			destination.process_mode = Node.PROCESS_MODE_DISABLED
			var points := destination.get_node_or_null("MapViewport/MapContent/Points")
			var found := false
			if points != null:
				for point in points.get_children():
					if point is MapRoutePoint and point.point_id == exit.target_point:
						found = true
						break
			if not found: error = "目的地路径节点不存在。"
	if error.is_empty():
		tree.root.add_child(destination)
		if destination.startup_error.is_empty(): await destination.initialize_staged()
		error = destination.startup_error
	if error.is_empty():
		# A separate status model prevents preparation/failure from mutating the
		# still-live source HUD. Saved growth restores resources on the destination.
		destination.loadout.set_map_location(destination.definition.id,destination.travel.current_node_id)
		var crossed_map: bool = destination.definition.id != source.definition.id
		if crossed_map:
			error = destination.loadout.advance_days(TRAVEL_DAYS,"base.map_action.transfer")
		if error.is_empty():
			error = destination.commit_arrival(crossed_map)
	RuntimeTrace.end(operation,error,{"preparation_ms":(Time.get_ticks_usec()-started)/1000.0,
		"stages":destination.startup_timings if is_instance_valid(destination) else {}})
	if not error.is_empty():
		if is_instance_valid(destination):
			if destination.is_inside_tree(): destination.queue_free()
			else: destination.free()
		if is_instance_valid(source):
			await presentation.cancel_map(source,-outgoing)
			if is_instance_valid(source):
				source.process_mode = source_mode
				if is_instance_valid(source.exit_dialog): source.exit_dialog.show()
		return error
	# Notify other views only after the arrival and its event records are committed.
	destination.loadout.changed.emit()
	var incoming: Vector2 = presentation.direction(destination.travel.node_positions[exit.target_point],destination._source_size(),true)
	await presentation.reveal_map(source,destination,incoming)
	destination.process_mode = source_mode
	source.queue_free()
	return ""
