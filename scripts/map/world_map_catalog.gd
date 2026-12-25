extends RefCounted

# Read-only presentation data. Node membership comes from the shipped layouts,
# without instantiating travel scenes or changing the player's visit ledger.
static var _cached_data: Dictionary = {}
static var _cached_points_by_map: Dictionary = {}
static var _initialized := false
var data: Dictionary
var locations: Dictionary
var regions: Dictionary
var _points_by_map: Dictionary

# Events bind to authored points, even when a point is not scored for exploration.
static func layout_points(layout_path: String) -> Dictionary:
	var layout: PackedScene = load(layout_path)
	var state := layout.get_state()
	var points := {}
	for node in state.get_node_count():
		for property in state.get_node_property_count(node):
			if state.get_node_property_name(node,property) == &"point_id":
				var point_id := str(state.get_node_property_value(node,property))
				if not point_id.is_empty(): points[point_id] = true
	return points

static func _ensure_loaded() -> void:
	if _initialized: return
	_initialized = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/world_map_locations.json"))
	_cached_data = parsed if parsed is Dictionary else {"locations": {}, "regions": {}}
	var session_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
	var session: Dictionary = session_raw if session_raw is Dictionary else {"scenes": {}}
	var scenes: Dictionary = session.get("scenes", {})
	for location: Dictionary in _cached_data.get("locations", {}).values():
		var map_id: String = location.map_id
		if map_id.is_empty() or not scenes.has(map_id) or _cached_points_by_map.has(map_id): continue
		var definition_path: String = location.get("map_definition", "")
		if definition_path.is_empty(): continue
		var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(definition_path))
		assert(definition.id == map_id, "World location must match its map definition")
		var points := layout_points(definition.layout_scene)
		# Progress-only exclusions must not remove a legacy character's way out.
		var exploration: Dictionary = definition.get("exploration", {})
		for key in ["excluded_points", "progress_excluded_points"]:
			for excluded: String in exploration.get(key, []):
				points.erase(excluded)
		_cached_points_by_map[map_id] = points

func _init() -> void:
	_ensure_loaded()
	data = _cached_data
	locations = data.get("locations", {})
	regions = data.get("regions", {})
	_points_by_map = _cached_points_by_map

func location_for_map(map_id: String) -> String:
	if not map_id.is_empty():
		for location_id: String in locations:
			if locations[location_id].map_id == map_id: return location_id
	return ""

func region_progress(region_id: String, visited: Dictionary) -> Dictionary:
	var total := 0
	var count := 0
	var counted_maps: Dictionary = {}
	for location: Dictionary in locations.values():
		var map_id: String = location.map_id
		if location.region_id != region_id or counted_maps.has(map_id): continue
		counted_maps[map_id] = true
		var valid: Dictionary = _points_by_map.get(map_id,{})
		total += valid.size()
		var seen: Dictionary = {}
		for point_id: String in visited.get(map_id,[]):
			if valid.has(point_id): seen[point_id] = true
		count += seen.size()
	return {"visited":count,"total":total,"ratio":float(count)/total if total > 0 else 0.0}
