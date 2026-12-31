extends RefCounted
## Ordinary travel keeps session event records; only the resume router resets them.
const MapScene = preload("res://scripts/map/map_scene_loader.gd")
const WorldCatalog = preload("res://scripts/map/world_map_catalog.gd")
const Ali = MountainSideQuests.Ali
const Options = preload("res://scripts/settings/game_settings.gd")
const TRAVEL_DAYS := 1
const INTERRUPTED := "原地图已离开，转场取消。"

static func _owns_transfer(tree: SceneTree, source, standalone: bool) -> bool:
	return is_instance_valid(source) and source.is_inside_tree() and not source.is_queued_for_deletion() \
		and (tree.current_scene == source or (standalone and tree.current_scene == null))

static func run(source: Control, exit: Dictionary) -> String:
	var tree := source.get_tree()
	var standalone := tree.current_scene == null
	if not _owns_transfer(tree, source, standalone): return INTERRUPTED
	if exit.point_id in [QinglanDepartureQuest.data.town_pass.exit,QinglanDepartureQuest.data.locations.gate.point_id] and source.travel.current_node_id!=exit.point_id:
		return "请先走到出口。"
	var north_error := QinglanDepartureQuest.north_exit_error(source.loadout,exit.point_id)
	if not north_error.is_empty(): return north_error
	var shrine_trip := QinglanDepartureQuest.shrine_trip(source.loadout,exit)
	if shrine_trip and not QinglanDepartureQuest.crossing_shrine(source.loadout):
		return "请先听阿璃说完。"
	var door_trip: bool = exit.point_id in [MountainSideQuests.DOOR,MountainSideQuests.GARDEN_ENTRY]
	if door_trip and (source.travel.current_node_id!=exit.point_id or not MountainSideQuests.door_trip_allowed(source.loadout,exit.point_id,exit.target_point)):
		return "现在还不能穿过石门。"
	var to_cavern: bool = exit.point_id == Ali.LANDING
	if to_cavern and (source.definition.id != Ali.SHRINE or source.travel.current_node_id != Ali.LANDING \
			or not Ali.can_return_to_cavern(source.loadout, exit.target_point)):
		return "古阵暂时无法传送。"
	var presentation := tree.root.get_node("MapPresentation")
	var path: String = exit.scene
	if not ResourceLoader.exists(path,"PackedScene"):
		return "暂时无法前往，请稍后重试。"
	if not source.travel.node_positions.has(exit.point_id):
		return "当前位置节点无效。"
	var _scripts := MapScene.prepare_scripts(path)
	if ResourceLoader.load_threaded_request(path,"PackedScene") != OK:
		return "目的地图读取失败，请稍后重试。"
	var operation := RuntimeTrace.begin("map.transfer_load", {"target_scene":path})
	var started := Time.get_ticks_usec()
	var source_mode := source.process_mode
	var source_id: String = source.definition.id
	var target_id: String = exit.target_point.get_slice(".point.", 0)
	var outgoing: Vector2 = presentation.direction(source.travel.node_positions[exit.point_id],source._source_size(),false)
	var restore_dialog: bool = source.exit_dialog.visible
	source.exit_dialog.hide()
	source.process_mode = Node.PROCESS_MODE_DISABLED
	var story_trip: bool = source_id == Ali.MAP and exit.point_id == Ali.ARRAY and Ali.crossing(source.loadout)
	var from_array: bool = story_trip and exit.target_point == Ali.LANDING
	var passage
	if from_array and Options.value("map_particles", true):
		passage = load("res://scripts/map/biluolingyuan/spirit/passage.gd").new()
		await passage.send(source, exit.point_id)
	# Resource reading proceeds during the outgoing animation. No scene building
	# occurs until the black cover has reached the screen.
	if _owns_transfer(tree, source, standalone):
		await presentation.cover_map(outgoing, WorldCatalog.music_for_map(target_id))
	var error := ""
	while true:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED: break
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			# Fetch our failed request once so a retry can read the repaired file.
			if status == ResourceLoader.THREAD_LOAD_FAILED:
				ResourceLoader.load_threaded_get(path)
			error = "目的地图读取失败，请稍后重试。"
			break
		await tree.process_frame
	var destination: Control
	var scene: PackedScene
	if error.is_empty():
		scene = ResourceLoader.load_threaded_get(path) as PackedScene
		if not _owns_transfer(tree, source, standalone): error = INTERRUPTED
	if error.is_empty():
		destination = MapScene.instantiate_map(scene, target_id)
		if destination == null:
			error = "目的地图资源无效。"
		elif not MapScene.has_point(destination, exit.target_point):
			error = "目的地路径节点不存在。"
		else:
			destination.staged_startup = true
			if from_array or to_cavern or door_trip: destination.zoom_factor = source.zoom_factor
			destination.defer_optional_views = true
			destination.defer_map_music = true
			destination.defer_location_save = true
			destination.inventory_save_path = source.inventory_save_path
			destination.transfer_snapshot = source.loadout.snapshot()
			destination.arrival_point_id = exit.target_point
			destination.arrival_facing = exit.get("target_facing", "")
			destination.hide()
			destination.process_mode = Node.PROCESS_MODE_DISABLED
	if error.is_empty():
		tree.root.add_child(destination)
		if destination.startup_error.is_empty(): await destination.initialize_staged()
		error = destination.startup_error
	# An external scene change can also land while the destination is staging.
	# Never advance time or publish a checkpoint for a departed source.
	if not _owns_transfer(tree, source, standalone): error = INTERRUPTED
	if error.is_empty():
		# A separate status model prevents preparation/failure from mutating the
		# still-live source HUD. Saved growth restores resources on the destination.
		destination.loadout.set_map_location(destination.definition.id,destination.travel.current_node_id)
		var crossed_map: bool = destination.definition.id != source.definition.id
		if story_trip:
			error = Ali.land(destination.loadout)
		elif door_trip:
			error = MountainSideQuests.land_at_door(destination.loadout)
		elif crossed_map and not to_cavern:
			error = destination.loadout.advance_days(TRAVEL_DAYS,"base.map_action.transfer")
			if error.is_empty() and shrine_trip:
				error = QinglanDepartureQuest.land_from_shrine(destination.loadout)
		if error.is_empty():
			error = destination.commit_arrival(crossed_map)
	RuntimeTrace.end(operation,error,{"preparation_ms":(Time.get_ticks_usec()-started)/1000.0,
		"stages":destination.startup_timings if is_instance_valid(destination) else {}})
	if not error.is_empty():
		if is_instance_valid(destination):
			if destination.is_inside_tree(): destination.queue_free()
			else: destination.free()
		if error == INTERRUPTED:
			presentation.abandon_map(source_id)
		else:
			if passage: passage.rollback(source)
			await presentation.cancel_map(source,-outgoing)
			if _owns_transfer(tree, source, standalone):
				source.process_mode = source_mode
				if restore_dialog and is_instance_valid(source.exit_dialog):
					source.exit_dialog.show()
		return error
	# Notify other views only after the arrival and its event records are committed.
	destination.loadout.changed.emit()
	var incoming: Vector2 = presentation.direction(destination.travel.node_positions[exit.target_point],destination._source_size(),true)
	if passage: passage.prepare_arrival(destination)
	if from_array or to_cavern:
		presentation.play_transition_cue(destination, Ali.data.transition_audio.array)
	await presentation.reveal_map(source,destination,incoming)
	if passage and _owns_transfer(tree, destination, false):
		await passage.receive(destination)
	if is_instance_valid(destination) and tree.current_scene == destination:
		destination.process_mode = source_mode
	if is_instance_valid(source): source.queue_free()
	return ""
