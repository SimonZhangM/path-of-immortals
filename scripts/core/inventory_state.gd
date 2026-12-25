class_name InventoryState
extends RefCounted

# Standalone legacy fixtures use four cells; live actors pass their board dimensions.
const EQUIPPABLE_CATEGORIES := ["weapon", "armor", "artifact", "pill", "talisman", "throwable", "spell", "item"]
var grid_size: Vector2i
var locked: bool = false
var revision: int = 0
var _registry: ContentRegistry
var _instances: Dictionary = {}
var _board_level := 0
var max_item_level := 0
var higher_cell_limit := 0

func _init(registry: ContentRegistry, dimensions: Vector2i = Vector2i(4, 4)) -> void:
	_registry = registry
	grid_size = dimensions

# Resolve modifiers on an individual inventory, never on the shared board definition.
static func for_board(registry: ContentRegistry, board: BoardLayout, extra_grades := 0, extra_cells := 0) -> InventoryState:
	var bag := InventoryState.new(registry, board.grid_size)
	if board.quality_level > 0:
		bag._board_level = board.quality_level
		bag.max_item_level = clampi(board.max_item_level + extra_grades, board.quality_level, MapItemQuality.QUALITIES.size())
		bag.higher_cell_limit = clampi(board.higher_cell_limit + extra_cells, 0, bag.grid_size.x * bag.grid_size.y)
	return bag

func higher_cells_used(ignore_id := "") -> int:
	var used := 0
	if _board_level == 0: return used
	for id: String in _instances:
		if id == ignore_id: continue
		var item := _registry.get_item(_instances[id].item_id)
		if item.quality_level > _board_level:
			used += item.grid_size.x * item.grid_size.y
	return used

func quality_error(item: ItemData, ignore_id := "") -> String:
	if _board_level == 0 or item.quality_level <= _board_level: return ""
	if item.quality_level > max_item_level:
		return "当前阵盘最高可用%s。" % MapItemQuality.QUALITIES[max_item_level - 1]
	var used := higher_cells_used(ignore_id)
	if used + item.grid_size.x * item.grid_size.y > higher_cell_limit:
		var grade: String = item.quality if max_item_level == _board_level + 1 else "越级物品"
		return "%s最多占%d格，剩余%d格。" % [grade, higher_cell_limit, higher_cell_limit - used]
	return ""

func quality_summary() -> String:
	if _board_level == 0: return ""
	var highest: String = MapItemQuality.QUALITIES[max_item_level - 1]
	var result := "最高品级：%s。" % highest
	if max_item_level > _board_level:
		var label := highest if max_item_level == _board_level + 1 else "越级"
		result += "\n%s占格：%d/%d。" % [label, higher_cells_used(), higher_cell_limit]
	return result

# Map and battle use the same retention order as serialized formations.
func refit(board: BoardLayout) -> Dictionary:
	var target := InventoryState.for_board(_registry, board)
	var overflow: Array[Dictionary] = []
	var entries := get_instances()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.cell.x < b.cell.x if a.cell.y == b.cell.y else a.cell.y < b.cell.y)
	for entry: Dictionary in entries:
		if target.put(entry, entry.cell).is_empty():
			overflow.append(entry)
	return {"inventory": target, "overflow": overflow}

func add_item(instance_id: String, item_id: String, cell: Vector2i, vertical_book := false) -> bool:
	if not can_add_item(instance_id, item_id, cell, vertical_book):
		return false
	var item := _registry.get_item(item_id)
	_instances[instance_id] = {"instance_id": instance_id, "item_id": item_id, "cell": cell, "units": [{"id": instance_id, "uses_left": item.uses_per_unit}]}
	if vertical_book: _instances[instance_id].vertical_book = true
	revision += 1
	return true

func can_add_item(instance_id: String, item_id: String, cell: Vector2i, vertical_book := false) -> bool:
	if locked or instance_id.is_empty() or _instances.has(instance_id):
		return false
	var item := _registry.get_item(item_id)
	if item == null: return false
	if vertical_book and (item.category != "book" or item.grid_size != Vector2i(2,1)): return false
	var dimensions := Vector2i(1,2) if vertical_book else item.grid_size
	return _fits(cell, dimensions, "") and equipment_allowed(item)

func get_instances() -> Array:
	return _instances.values().duplicate(true)

# A detached trial uses the same placement, replacement and stack rules as a live edit.
func placement_copy() -> InventoryState:
	var copy := InventoryState.new(_registry, grid_size)
	copy._instances = _instances.duplicate(true)
	copy._board_level = _board_level
	copy.max_item_level = max_item_level
	copy.higher_cell_limit = higher_cell_limit
	copy.locked = locked
	copy.revision = revision
	return copy

func get_instance(instance_id: String) -> Dictionary:
	return _instances.get(instance_id, {}).duplicate(true)

func instance_size(instance_id: String) -> Vector2i:
	var entry: Dictionary = _instances.get(instance_id,{})
	if entry.is_empty(): return Vector2i.ZERO
	return Vector2i(1,2) if entry.get("vertical_book",false) else _registry.get_item(entry.item_id).grid_size

func item_at(cell: Vector2i) -> String:
	for instance_id in _instances:
		var instance: Dictionary = _instances[instance_id]
		if Rect2i(instance["cell"], instance_size(instance_id)).has_point(cell):
			return instance_id
	return ""

func can_move(instance_id: String, cell: Vector2i) -> bool:
	if locked or not _instances.has(instance_id):
		return false
	return _fits(cell, instance_size(instance_id), instance_id) or not swap_target(instance_id, cell).is_empty()

# Board-to-board exchange requires the entire destination footprint to match.
# Updating only cells preserves both units and their simulation clocks.
func swap_target(instance_id: String, cell: Vector2i) -> String:
	if locked or not _instances.has(instance_id): return ""
	var target := Rect2i(cell, instance_size(instance_id))
	for other: String in _instances:
		if other != instance_id and target == Rect2i(_instances[other].cell, instance_size(other)):
			return other
	return ""

func move_item(instance_id: String, cell: Vector2i) -> bool:
	if not can_move(instance_id, cell):
		return false
	if _instances[instance_id]["cell"] != cell:
		var other := swap_target(instance_id, cell)
		if not other.is_empty():
			_instances[other].cell = _instances[instance_id].cell
		_instances[instance_id]["cell"] = cell
		revision += 1
	return true

func occupied_cells() -> int:
	var count := 0
	for instance in _instances.values():
		var dimensions := _registry.get_item(instance["item_id"]).grid_size
		count += dimensions.x * dimensions.y
	return count

func matching_stack(item_id: String, enhancement_level: int = 0) -> String:
	var item := _registry.get_item(item_id)
	# Talismans may occupy separate stacks; their same-family lock is character-owned.
	if item == null or item.category == "talisman" or not item.is_consumable():
		return ""
	for id in _instances:
		if _instances[id]["item_id"] == item_id and EquipmentEnhancement.level(_instances[id]) == enhancement_level:
			return id
	return ""

func available_cells(item_id: String) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var item := _registry.get_item(item_id)
	if item != null and not locked and equipment_allowed(item):
		for y in grid_size.y:
			for x in grid_size.x:
				if _fits(Vector2i(x, y), item.grid_size, ""):
					result.append(Vector2i(x, y))
	return result

func put(entry: Dictionary, cell: Vector2i) -> String:
	if locked or entry.is_empty():
		return ""
	var units: Variant = entry.get("units")
	if not units is Array or units.is_empty():
		return ""
	var item_id := str(entry.get("item_id", ""))
	var item := _registry.get_item(item_id)
	if item == null:
		return ""
	var matching := matching_stack(item_id, EquipmentEnhancement.level(entry))
	if item.rule_version == 1 and item.is_consumable():
		var current: int = 0 if matching.is_empty() else _instances[matching].units.size()
		if current + units.size() > 10:
			return ""
	if not matching.is_empty():
		_instances[matching]["units"].append_array(units.duplicate(true))
		revision += 1
		return matching
	var entry_id := str(entry.get("instance_id", ""))
	if not add_item(entry_id, item_id, cell, entry.get("vertical_book", false)):
		return ""
	_instances[entry_id]["units"] = units.duplicate(true)
	return entry_id

func equipment_allowed(item: ItemData, ignore_id: String = "") -> bool:
	if item == null or not item.key_equipment_allowed(): return false
	if item.category not in EQUIPPABLE_CATEGORIES: return false
	if not quality_error(item, ignore_id).is_empty(): return false
	if item.rule_version != 1:
		return true
	for entry: Dictionary in _instances.values():
		if entry.instance_id == ignore_id:
			continue
		var other := _registry.get_item(entry.item_id)
		if (item.is_consumable() and item.category != "talisman" or item.category in ["spell", "book"]) and other.id == item.id:
			return false
		if item.category == "armor" and item.armor_slot == "头具" and other.armor_slot == item.armor_slot:
			return false
	return true

# Storage-to-board replacement counts distinct items, not occupied cells.
# A partially opened stack cannot be displaced because it cannot fully return.
func replacement_target(entry: Dictionary, cell: Vector2i) -> String:
	if locked or entry.is_empty():
		return ""
	var entry_id := str(entry.get("instance_id", ""))
	var units: Variant = entry.get("units")
	if entry_id.is_empty() or _instances.has(entry_id) or not units is Array or units.is_empty():
		return ""
	var item := _registry.get_item(str(entry.get("item_id", "")))
	if item == null or not matching_stack(item.id, EquipmentEnhancement.level(entry)).is_empty():
		return ""
	var dimensions := Vector2i(1, 2) if entry.get("vertical_book", false) else item.grid_size
	var target := Rect2i(cell, dimensions)
	if not Rect2i(Vector2i.ZERO, grid_size).encloses(target):
		return ""
	var displaced := ""
	for id: String in _instances:
		if target.intersects(Rect2i(_instances[id].cell, instance_size(id))):
			if not displaced.is_empty():
				return ""
			displaced = id
	if displaced.is_empty() or returnable_count(displaced) != _instances[displaced].units.size() or not equipment_allowed(item, displaced):
		return ""
	if item.rule_version == 1 and item.is_consumable() and units.size() > 10:
		return ""
	return displaced

func replace_item(entry: Dictionary, cell: Vector2i) -> Dictionary:
	var id := replacement_target(entry, cell)
	if id.is_empty():
		return {}
	var displaced := get_instance(id)
	var incoming := entry.duplicate(true)
	incoming.cell = cell
	_instances.erase(id)
	_instances[incoming.instance_id] = incoming
	revision += 1
	return displaced

func take(id: String) -> Dictionary:
	if locked or not _instances.has(id):
		return {}
	var entry := get_instance(id)
	_instances.erase(id)
	revision += 1
	return entry

func returnable_count(id: String) -> int:
	var entry := get_instance(id)
	if entry.is_empty():
		return 0
	var item := _registry.get_item(entry["item_id"])
	if item == null:
		return 0
	var count := 0
	for unit in entry["units"]:
		if not item.is_consumable() or int(unit["uses_left"]) == item.uses_per_unit:
			count += 1
	return count

func take_returnable(id: String, single: bool = false) -> Dictionary:
	if locked or returnable_count(id) == 0:
		return {}
	var item := _registry.get_item(_instances[id]["item_id"])
	var units: Array = _instances[id]["units"]
	var returned: Array = []
	# Take from the tail so the current bottle and stack identity stay in place.
	for index in range(units.size() - 1, -1, -1):
		if not item.is_consumable() or int(units[index]["uses_left"]) == item.uses_per_unit:
			returned.push_front(units[index])
			units.remove_at(index)
			if single:
				break
	if units.is_empty():
		_instances.erase(id)
	revision += 1
	return {"instance_id": returned[0]["id"], "item_id": item.id, "units": returned}

# Simulation-only mutation, independent of UI editing locks.
func use_consumable(id: String) -> bool:
	if not _instances.has(id):
		return false
	var units: Array = _instances[id]["units"]
	if units.is_empty() or int(units[0].get("uses_left", 0)) <= 0:
		return false
	units[0]["uses_left"] = int(units[0]["uses_left"]) - 1
	var consumed: bool = int(units[0]["uses_left"]) <= 0
	if consumed:
		units.pop_front()
	if units.is_empty():
		_instances.erase(id)
	revision += 1
	return consumed

func _fits(cell: Vector2i, dimensions: Vector2i, ignore_id: String) -> bool:
	var target := Rect2i(cell, dimensions)
	if not Rect2i(Vector2i.ZERO, grid_size).encloses(target):
		return false
	for instance_id in _instances:
		if instance_id == ignore_id:
			continue
		var instance: Dictionary = _instances[instance_id]
		if target.intersects(Rect2i(instance["cell"], instance_size(instance_id))):
			return false
	return true
