extends RefCounted
## Read-only routing: tracked targets are marked unless explicitly suppressed.
var definitions := {}
var scene_ids := {}

func _init() -> void:
	var session: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
	for id: String in session.scenes: scene_ids[session.scenes[id]] = id
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/world_map_locations.json"))
	for location: Dictionary in world.locations.values():
		var definition_path: String = location.get("map_definition", "")
		if not location.map_id.is_empty() and not definition_path.is_empty():
			definitions[location.map_id] = JSON.parse_string(FileAccess.get_file_as_string(definition_path))

func exit_toward(current: String, destination: String) -> Dictionary:
	if current==destination: return {}
	var queue := [{"map_id":current,"first":{}}]
	var seen := {current:true}
	while not queue.is_empty():
		var step: Dictionary = queue.pop_front()
		for exit: Dictionary in definitions.get(step.map_id,{}).get("exits",[]):
			var next_id: String = scene_ids.get(exit.scene,"")
			if next_id.is_empty() or seen.has(next_id): continue
			var first: Dictionary = exit if step.first.is_empty() else step.first
			if next_id==destination:
				return {"map_id":current,"point_id":first.point_id,"destination_map_id":destination,"kind":"exit"}
			seen[next_id] = true
			queue.append({"map_id":next_id,"first":first})
	return {}

func targets_for(entry: Dictionary, current_map: String, events: Dictionary = {}) -> Array:
	var targets := QuestTracking.targets(entry)
	# Collection objectives can discover every matching node in the loaded map,
	# including future sources not listed in the task's authored fallback route.
	var items := {}
	for objective: Dictionary in QuestTracking.objectives(entry):
		var item_id: String = objective.get("gathering_item_id", "")
		if not item_id.is_empty(): items[item_id] = true
	for event: Dictionary in events.values():
		if event.get("type") != "gathering" or not items.has(event.get("item_id", "")): continue
		var point_id: String = event.point_id
		if targets.any(func(target: Dictionary): return target.map_id == current_map and target.point_id == point_id): continue
		targets.append({"map_id":current_map, "point_id":point_id})
	return targets

func markers_for(entry: Dictionary, current_map: String, events: Dictionary = {}) -> Array:
	var targets := targets_for(entry,current_map,events)
	var local := targets.filter(func(target: Dictionary): return target.map_id==current_map)
	# Work in the current task scene first; false is an explicit scene exception.
	if not local.is_empty():
		return local.filter(func(target: Dictionary): return bool(target.get("point_marker",true)))
	for target: Dictionary in targets:
		var exit := exit_toward(current_map,target.map_id)
		if not exit.is_empty(): return [exit]
	return []
