class_name SharedStorage
extends RefCounted

var revision: int = 0
var _entries: Dictionary = {}

func entries() -> Array:
	return _entries.values().duplicate(true)

func get_entry(id: String) -> Dictionary:
	return _entries.get(id, {}).duplicate(true)

func quantities_by_item() -> Dictionary:
	var counts := {}
	for entry: Dictionary in _entries.values():
		counts[entry.item_id] = int(counts.get(entry.item_id, 0)) + entry.units.size()
	return counts

func put(entry: Dictionary, first_in_stack := false) -> void:
	if entry.is_empty():
		return
	var raw_units: Variant = entry.get("units")
	var item_id := str(entry.get("item_id", ""))
	if item_id.is_empty() or not raw_units is Array or raw_units.is_empty():
		return
	var copy := entry.duplicate(true)
	copy.erase("cell")
	# Each returned bottle keeps its stable identity when merged.
	for id in _entries:
		if _entries[id]["item_id"] == copy["item_id"] and EquipmentEnhancement.level(_entries[id]) == EquipmentEnhancement.level(copy):
			if first_in_stack:
				_entries[id].units = copy.units + _entries[id].units
			else:
				_entries[id].units.append_array(copy.units)
			revision += 1
			return
	var key := _unique_key(str(copy.units[0].get("id", copy.get("instance_id", ""))))
	copy["instance_id"] = key
	_entries[key] = copy
	revision += 1

func peek_one(id: String) -> Dictionary:
	var entry := get_entry(id)
	if entry.is_empty() or not entry.get("units") is Array or entry["units"].is_empty():
		return {}
	var unit: Dictionary = entry["units"][0]
	entry["units"] = [unit]
	entry["instance_id"] = unit["id"]
	return entry

func take_one(id: String) -> Dictionary:
	return take_units(id, 1)

func peek_units(id: String, count: int) -> Dictionary:
	var entry := get_entry(id)
	if entry.is_empty() or not entry.get("units") is Array or count < 1 or count > entry.units.size():
		return {}
	entry.units = entry.units.slice(0, count)
	entry.instance_id = entry.units[0].id
	return entry

func take_units(id: String, count: int) -> Dictionary:
	var entry := peek_units(id, count)
	if not entry.is_empty():
		var remaining: Array = _entries[id]["units"].slice(count)
		if remaining.is_empty():
			_entries.erase(id)
		else:
			_entries[id]["units"] = remaining
		revision += 1
	return entry

func _unique_key(preferred: String) -> String:
	var base := preferred if not preferred.is_empty() else "storage_entry"
	if not _entries.has(base):
		return base
	var suffix := 2
	while _entries.has("%s#%d" % [base, suffix]):
		suffix += 1
	return "%s#%d" % [base, suffix]
