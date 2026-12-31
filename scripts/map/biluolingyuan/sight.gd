extends "res://scripts/map/pangenyouku/sight.gd"
## Use the same metre, falloff, idle behaviour and road visibility
## as the cave. The pool changes the local radius, never the saved realm.
const FULL_DISTANCE := 3.0 * PX_PER_METRE
const OUTER_DISTANCE := 7.5 * PX_PER_METRE
const CORE_REALM := 3
# Main pool in 2670 x 1780 map coordinates, west bank to the shallows to the
# eastern ledge. The closing edge lies behind the suspended roots.
static var shore := PackedVector2Array([
	Vector2(734,472),Vector2(626,509),Vector2(581,558),Vector2(567,637),
	Vector2(581,688),Vector2(647,817),Vector2(703,866),Vector2(782,906),
	Vector2(919,949),Vector2(1029,976),Vector2(1334,1020),Vector2(1506,1021),
	Vector2(1519,985),Vector2(1516,956),Vector2(1494,914),Vector2(1501,872),
	Vector2(1520,839),Vector2(1560,814),Vector2(1602,808),Vector2(1662,807),
	Vector2(1707,756),Vector2(1759,728),Vector2(1814,726),Vector2(1920,740),
	Vector2(2070,778),Vector2(2131,777),Vector2(2111,716),Vector2(2112,680),
	Vector2(2148,629),Vector2(2152,608),Vector2(2115,579),Vector2(2054,554),
	Vector2(1944,524),Vector2(1878,496),Vector2(1835,455),Vector2(1833,431)
])

var _last_feet := Vector2.INF

func show_glimpse(center: Vector2, amount: float) -> void:
	# Only lift the visual veil. Input range and exploration stay at the player.
	_fog.set_shader_parameter(&"glimpse", Vector3(center.x, center.y, amount))

static func metres_at(feet: Vector2, realm: int) -> float:
	if realm >= METRES.size(): return INF
	if realm >= CORE_REALM: return METRES[realm]
	if Geometry2D.is_point_in_polygon(feet, shore): return METRES[CORE_REALM]
	var nearest := OUTER_DISTANCE * OUTER_DISTANCE
	var previous := shore[-1]
	for corner: Vector2 in shore:
		var p := Geometry2D.get_closest_point_to_segment(feet,previous,corner)
		nearest = minf(nearest, feet.distance_squared_to(p))
		previous = corner
	var outer := smoothstep(FULL_DISTANCE, OUTER_DISTANCE, sqrt(nearest))
	return lerpf(METRES[CORE_REALM], METRES[realm], outer)

func _configure_lights(_background) -> void:
	# This cavern has no luminous crystals. The pool changes the radius instead.
	_fog.set_shader_parameter(&"facet_count", 0)

func _update_radius() -> void:
	_last_feet = _travel.map_position
	_set_metres(metres_at(_last_feet, _realm))

func _update_shape(delta: float) -> void:
	if _travel.map_position != _last_feet:
		_update_radius()
	super._update_shape(delta)
