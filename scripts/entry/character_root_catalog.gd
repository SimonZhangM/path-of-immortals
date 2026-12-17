extends RefCounted
## Content lookup and session-local random draw; no scene/save dependencies.
const CONFIG := "res://data/character_root_descriptions.json"
static var _initialized := false
static var _cached_configurations: Array = []
static var _cached_records: Array = []
var configurations: Array = []
var records: Array = []
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	if not _initialized:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		if parsed is Dictionary:
			_cached_records = parsed.get("records", [])
			var elements: Array = parsed.get("elements", [])
			for count in range(1, 6): _build_combinations(elements, count, 0, [])
		_initialized = true
	records = _cached_records.duplicate()
	configurations = _cached_configurations.duplicate()
	var entropy := Crypto.new().generate_random_bytes(8)
	if entropy.size() == 8: _rng.seed = entropy.decode_s64(0)
	else: _rng.randomize()

static func _build_combinations(elements: Array, count: int, start: int, selected: Array) -> void:
	if selected.size() == count:
		_cached_configurations.append(selected.duplicate())
		return
	for index in range(start, elements.size()):
		selected.append(elements[index])
		_build_combinations(elements, count, index + 1, selected)
		selected.pop_back()

func describe(elements: Array, variant: int = 0) -> Dictionary:
	var candidates: Array = []
	for record: Dictionary in records:
		if int(record.count) != elements.size(): continue
		if elements.size() <= 3:
			if record.elements.size() != elements.size(): continue
			var matches := true
			for id in record.elements:
				if not elements.has(id): matches = false
			if not matches: continue
		candidates.append(record)
	if candidates.is_empty(): return {}
	var result: Dictionary = candidates[posmod(variant, candidates.size())].duplicate(true)
	result["elements"] = elements.duplicate()
	return result

func draw() -> Dictionary:
	if records.is_empty(): return {}
	# One ticket per prose entry: 7/21/35/5/5 out of 73, as confirmed by the user.
	var result: Dictionary = records[_rng.randi_range(0, records.size() - 1)].duplicate(true)
	if int(result.count) >= 4:
		var candidates: Array = []
		for elements: Array in configurations:
			if elements.size() == int(result.count): candidates.append(elements)
		if not candidates.is_empty():
			result["elements"] = candidates[_rng.randi_range(0, candidates.size() - 1)].duplicate()
	return result
