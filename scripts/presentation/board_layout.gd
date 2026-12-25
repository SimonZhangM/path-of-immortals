class_name BoardLayout
extends RefCounted

var id: String
var display_name: String
var texture_path: String
var pending_art: bool
var source_size: Vector2
var x_lines: Array
var y_lines: Array
var resource_bonuses: Dictionary
var buff_bonuses: Dictionary
var status_capacity_bonuses: Dictionary
var faction: String
var required_cultivation: String
var display_scale: float
# Only player board records opt in. Enemy grids have no equipment grade.
var quality_level := 0
var max_item_level := 0
var higher_cell_limit := 0
var grid_size: Vector2i:
	get:
		return Vector2i(x_lines.size() - 1, y_lines.size() - 1)

func _init(raw: Dictionary) -> void:
	id = raw["id"]
	display_name = raw.get("name", "行囊")
	texture_path = raw.get("texture", "")
	pending_art = raw.get("pending_art", false)
	source_size = Vector2(raw["source_size"][0], raw["source_size"][1])
	x_lines = raw["x_lines"].duplicate()
	y_lines = raw["y_lines"].duplicate()
	resource_bonuses = raw.get("resource_bonuses", {}).duplicate(true)
	buff_bonuses = raw.get("buff_bonuses", {}).duplicate(true)
	status_capacity_bonuses = raw.get("status_capacity_bonuses", {}).duplicate(true)
	faction = raw.get("faction", "")
	required_cultivation = raw.get("required_cultivation", "")
	display_scale = float(raw.get("display_scale", 1.0))

func configure_quality(record: Dictionary, rules: Dictionary) -> bool:
	var ratio: Variant = rules.get("higher_cell_ratio")
	if not (ratio is float or ratio is int) or not is_finite(ratio) or ratio < 0 or ratio > 1: return false
	if not ContentRegistry._nonnegative_integer(rules.get("max_grade_steps")): return false
	var grade := MapItemQuality.level(str(record.get("quality", "")))
	var special: Variant = record.get("equipment_limits", {})
	if grade == 0 or not special is Dictionary: return false
	for key in special:
		if key not in ["max_quality", "higher_cells"]: return false
	var ceiling := mini(grade + int(rules.max_grade_steps), MapItemQuality.QUALITIES.size())
	if special.has("max_quality"): ceiling = MapItemQuality.level(str(special.max_quality))
	var cells := grid_size.x * grid_size.y
	var quota: Variant = special.get("higher_cells", floori(cells * float(ratio)))
	if ceiling < grade or not ContentRegistry._nonnegative_integer(quota) or quota > cells: return false
	quality_level = grade
	max_item_level = ceiling
	higher_cell_limit = int(quota) if ceiling > grade else 0
	return true

func quality_description() -> String:
	if quality_level == 0: return ""
	var highest: String = MapItemQuality.QUALITIES[max_item_level - 1]
	if max_item_level == quality_level: return "阵盘限制：最高可用%s。" % highest
	var limited := highest if max_item_level == quality_level + 1 else "越级物品"
	return "阵盘限制：最高可用%s，%s最多占%d格。" % [highest, limited, higher_cell_limit]

func resource_bonus(resource: String) -> int:
	return int(resource_bonuses.get(resource, 0))

func status_capacity_bonus(status: String) -> int:
	return int(status_capacity_bonuses.get(status, 0))

static func validate(raw: Dictionary) -> bool:
	if not raw.get("pending_art", false) is bool: return false
	var capacities: Variant = raw.get("status_capacity_bonuses", {})
	if not capacities is Dictionary: return false
	for status in capacities:
		if not status is String or T01Definition.status_element(status).is_empty() or not ContentRegistry._nonnegative_integer(capacities[status]):
			return false
	if not ContentRegistry._positive_number(raw.get("display_scale", 1.0)): return false
	for key in ["faction", "required_cultivation"]:
		if not raw.get(key, "") is String: return false
	if not preload("res://scripts/map/map_buff_bonuses.gd").valid(raw.get("buff_bonuses", {})):
		return false
	var bonuses: Variant = raw.get("resource_bonuses", {})
	if not bonuses is Dictionary:
		return false
	for key in bonuses:
		if key not in ["hp", "stamina", "spirit"] or not ContentRegistry._nonnegative_integer(bonuses[key]):
			return false
	var dimensions: Variant = raw.get("source_size")
	if not dimensions is Array or dimensions.size() != 2:
		return false
	for value in dimensions:
		if not ContentRegistry._positive_integer(value):
			return false
	if not raw.get("texture", "") is String:
		return false
	for axis in 2:
		var lines: Variant = raw.get("x_lines" if axis == 0 else "y_lines")
		if not lines is Array or lines.size() < 2:
			return false
		var previous := -1.0
		for value in lines:
			if not ContentRegistry._nonnegative_integer(value) or float(value) <= previous or float(value) > float(dimensions[axis]):
				return false
			previous = float(value)
	return true

static func plain() -> BoardLayout:
	return BoardLayout.new({"id": "base.board.plain", "source_size": [1000, 1000], "x_lines": [16, 258, 500, 742, 984], "y_lines": [16, 258, 500, 742, 984]})

func scale_for(view_size: Vector2) -> float:
	return minf(view_size.x / source_size.x, view_size.y / source_size.y) * display_scale

func art_rect(view_size: Vector2) -> Rect2:
	var dimensions := source_size * scale_for(view_size)
	return Rect2((view_size - dimensions) * 0.5, dimensions)

func source_to_view(point: Vector2, view_size: Vector2) -> Vector2:
	return art_rect(view_size).position + point * scale_for(view_size)

func footprint_rect(cell: Vector2i, dimensions: Vector2i, view_size: Vector2) -> Rect2:
	var begin := Vector2(_line(x_lines, cell.x), _line(y_lines, cell.y))
	var end := Vector2(_line(x_lines, cell.x + dimensions.x), _line(y_lines, cell.y + dimensions.y))
	return Rect2(source_to_view(begin, view_size), (end - begin) * scale_for(view_size))

func cell_at(point: Vector2, view_size: Vector2) -> Vector2i:
	var factor := scale_for(view_size)
	if factor <= 0:
		return Vector2i(-100, -100)
	var source := (point - art_rect(view_size).position) / factor
	var x := _interval(x_lines, source.x)
	var y := _interval(y_lines, source.y)
	return Vector2i(x, y) if x >= 0 and y >= 0 else Vector2i(-100, -100)

func _interval(lines: Array, value: float) -> int:
	for index in lines.size() - 1:
		if value >= float(lines[index]) and value < float(lines[index + 1]):
			return index
	return -1

func _line(lines: Array, index: int) -> float:
	if index < 0:
		return float(lines[0]) + index * (float(lines[1]) - float(lines[0]))
	var last := lines.size() - 1
	if index > last:
		return float(lines[last]) + (index - last) * (float(lines[last]) - float(lines[last - 1]))
	return float(lines[index])
