extends RefCounted
## Monthly equipment shelves and material purchases, using the game calendar.

const MATERIAL_CATEGORIES := ["plant", "beast", "mineral", "exotic"]

static func month(calendar: Dictionary) -> int:
	return int(WorldCalendar.current_day(calendar) / 30)

static func valid(saved: Variant, records: Dictionary) -> bool:
	if not saved is Dictionary: return false
	var material_limit := int(JSON.parse_string(FileAccess.get_file_as_string(MapShop.RULES_PATH)).monthly_material_quantity)
	for shop_id: Variant in saved:
		if not shop_id is String or not shop_id.begins_with("base.shop."): return false
		var entry: Variant = saved[shop_id]
		if not entry is Dictionary or not WorldCalendar.integer_between(entry.get("month"), 0, WorldCalendar.MAX_DAY): return false
		if not entry.get("items") is Array or not entry.get("sold") is Array: return false
		var seen := {}
		for id: Variant in entry.items:
			if not id is String or not records.has(id) or seen.has(id): return false
			seen[id] = true
		var sold := {}
		for id: Variant in entry.sold:
			if not id is String or not seen.has(id) or sold.has(id): return false
			sold[id] = true
		var purchases: Variant = entry.get("material_purchases", {})
		if not purchases is Dictionary: return false
		for id: Variant in purchases:
			if not id is String or not records.has(id) or records[id].category not in MATERIAL_CATEGORIES: return false
			if not WorldCalendar.integer_between(purchases[id], 0, material_limit): return false
	return true

static func generate(definition: Dictionary, records: Dictionary, rank: int, calendar: Dictionary, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var result := {"month": month(calendar), "items": [], "sold": [], "material_purchases": {}}
	var policy: Dictionary = definition.get("monthly_stock", {})
	if policy.is_empty(): return result
	var quotas: Array = policy.mortal_quotas if rank == 0 else policy.cultivator_quotas
	var selected: Array = []
	for category: String in policy.categories:
		for offset in 3:
			var quality_index := rank + offset - 1
			var pool: Array = []
			for row: Dictionary in definition.products:
				if row.category != category: continue
				if MapItemQuality.QUALITIES.find(records[row.item_id].quality) == quality_index: pool.append(row.item_id)
			# Sort before the seeded shuffle, so catalog ordering is irrelevant.
			pool.sort()
			for i in range(pool.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var temporary: String = pool[i]
				pool[i] = pool[j]
				pool[j] = temporary
			selected.append_array(pool.slice(0, mini(int(quotas[offset]), pool.size())))
	result.items = selected
	return result
