extends RefCounted

# Read-only presentation data. Node membership comes from the shipped layouts,
# without instantiating travel scenes or changing the player's visit ledger.
static var _cached_data: Dictionary = {}
static var _maps_by_id: Dictionary = {}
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

static func _ensure_data() -> void:
	if not _cached_data.is_empty(): return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/world_map_locations.json"))
	_cached_data = parsed if parsed is Dictionary else {"locations": {}, "regions": {}}

# Cards need the interior's own scenery, even when it shares the entrance marker.
static func map_details(map_id: String) -> Dictionary:
	if _maps_by_id.is_empty():
		_ensure_data()
		for location: Dictionary in _cached_data.get("locations", {}).values():
			var id: String = location.get("map_id", "")
			if not id.is_empty(): _maps_by_id[id] = location
			_maps_by_id.merge(location.get("interiors", {}))
	return _maps_by_id.get(map_id, {})

# Playable interiors can have events, music and routes before they have world markers.
static func definition_paths() -> Dictionary:
	_ensure_data()
	var paths := {}
	for location: Dictionary in _cached_data.get("locations", {}).values():
		var map_id: String = location.get("map_id", "")
		var path: String = location.get("map_definition", "")
		if not map_id.is_empty() and not path.is_empty(): paths[map_id] = path
		var interiors: Dictionary = location.get("interiors", {})
		for interior_id: String in interiors:
			paths[interior_id] = interiors[interior_id].map_definition
	return paths

# Read only the destination metadata before the wipe. Loading the layouts here
# would block the scene loader and defeat the staged transfer.
static func music_for_map(map_id: String) -> Array:
	var path: String = definition_paths().get(map_id, "")
	if path.is_empty() or not FileAccess.file_exists(path): return []
	var definition: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if definition is Dictionary and definition.get("id") == map_id and definition.get("music") is Array:
		return definition.music
	return []

static func _ensure_loaded() -> void:
	if _initialized: return
	_initialized = true
	_ensure_data()
	var session_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
	var session: Dictionary = session_raw if session_raw is Dictionary else {"scenes": {}}
	var scenes: Dictionary = session.get("scenes", {})
	var paths := definition_paths()
	for map_id: String in paths:
		if not scenes.has(map_id): continue
		var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(paths[map_id]))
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
			var entry: Dictionary = locations[location_id]
			if entry.map_id == map_id or entry.get("interiors",{}).has(map_id): return location_id
	return ""

func region_progress(region_id: String, visited: Dictionary) -> Dictionary:
	var total := 0
	var count := 0
	for map_id: String in _points_by_map:
		var location: Dictionary = locations[location_for_map(map_id)]
		if location.region_id != region_id: continue
		var valid: Dictionary = _points_by_map[map_id]
		total += valid.size()
		var seen: Dictionary = {}
		for point_id: String in visited.get(map_id,[]):
			if valid.has(point_id): seen[point_id] = true
		count += seen.size()
	return {"visited":count,"total":total,"ratio":float(count)/total if total > 0 else 0.0}
