extends ShaderMaterial

# Only the world map creates this material. Visits come from the same predicate
# as the markers; no discovery state survives switching scenes or save slots.
const HIDDEN_RADIUS := -38.0
const PERIOD := 32.0
const ATLAS := "res://data/world/world_map_fog_atlas.json"
var _items: Array
var _areas := PackedVector4Array()
var _opening := -1
var _elapsed := 0.0
var _phase := 0.0

func _init(catalog: Dictionary) -> void:
	shader = preload("res://scripts/map/world_map_fog.gdshader")
	set_shader_parameter("cloud", load("res://assets/world_map_fog/volume.png"))
	set_shader_parameter("bank", load("res://assets/world_map_fog/bank.png"))
	set_shader_parameter("tiles", load("res://assets/world_map_fog/areas.png"))
	set_shader_parameter("decor", load("res://assets/world_map_fog/decor.png"))
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ATLAS))
	_items = atlas.items
	_areas.resize(_items.size())
	var locations: Dictionary = catalog.locations
	if atlas.source_size != catalog.source_size or _items.size() != locations.size():
		push_error("世界地图尺寸或地点数量有变，请复核散雾分区并运行 node tools/build_world_map_fog.cjs --write")
	for item: Dictionary in _items:
		if not locations.has(item.id) or locations[item.id].position != item.position:
			push_error("世界地图地点已变更，请重建散雾分区：" + item.id)

func present(discovered: Callable, arrival: String) -> void:
	_opening = -1
	_elapsed = 0.0
	for i in _items.size():
		var item: Dictionary = _items[i]
		var radius := HIDDEN_RADIUS
		if discovered.call(item.id):
			if item.id == arrival:
				_opening = i
			else:
				radius = item.radius
		_areas[i] = Vector4(item.position[0], item.position[1], i, radius)
	set_shader_parameter("areas", _areas)

func advance(delta: float) -> void:
	_phase = fmod(_phase + delta, PERIOD)
	set_shader_parameter("seconds", _phase)
	if _opening < 0: return
	_elapsed += delta
	var item: Dictionary = _items[_opening]
	var progress := smoothstep(0.0, item.seconds, _elapsed)
	_areas[_opening].w = lerpf(HIDDEN_RADIUS, item.radius, progress)
	set_shader_parameter("areas", _areas)
	if progress >= 1.0: _opening = -1

func marker_opacity() -> float:
	return 1.0 if _opening < 0 else smoothstep(0.39, 0.83, _elapsed)
