extends RefCounted
## Monthly equipment, technique books and material purchases, using the game calendar.

const MATERIAL_CATEGORIES := ["plant", "beast", "mineral", "exotic"]
@warning_ignore("integer_division")
const MAX_MONTH := WorldCalendar.MAX_DAY / 30

static func month(calendar: Dictionary) -> int:
	@warning_ignore("integer_division")
	return int(WorldCalendar.current_day(calendar) / 30)

static func valid(saved: Variant, records: Dictionary) -> bool:
	if not saved is Dictionary: return false
	for shop_id: Variant in saved:
		if not shop_id is String or not shop_id.begins_with("base.shop.") or shop_id.trim_prefix("base.shop.").is_empty(): return false
		var entry: Variant = saved[shop_id]
		if not entry is Dictionary or not WorldCalendar.integer_between(entry.get("month"), 0, MAX_MONTH): return false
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
			if not WorldCalendar.integer_between(purchases[id], 0, MapShop.MAX_QUANTITY): return false
	return true

static func book_groups(policy: Variant, books: Dictionary) -> Dictionary:
	if not policy is Dictionary or not WorldCalendar.integer_between(policy.get("price"), 1, MapTradePricing.MAX_BASE_PRICE): return {}
	var groups := {}
	var seen := {}
	for key in ["odd_months", "even_months"]:
		if not policy.get(key) is Array or policy[key].size() != 14: return {}
		var slots := {}
		for id: Variant in policy[key]:
			if not id is String or not books.has(id) or seen.has(id): return {}
			var book: Dictionary = books[id]
			var slot := "%s:%d" % [book.element, int(book.max_level)]
			if slots.has(slot) or book.element not in CultivationGrowth.ELEMENTS or int(book.max_level) not in [5, 8]: return {}
			slots[slot] = true
			seen[id] = true
		groups[key] = policy[key].duplicate()
	return groups

static func books_for_month(definition: Dictionary, month_index: int) -> Array:
	# The calendar's absolute month index starts at zero in 正月.
	var key := "odd_months" if month_index % 2 == 0 else "even_months"
	return definition.get("book_groups", {}).get(key, [])

static func append_books(stock: Dictionary, definition: Dictionary, calendar: Dictionary) -> void:
	if not stock.has("items"): stock.items = []
	for id: String in books_for_month(definition, month(calendar)):
		if not stock.items.has(id): stock.items.append(id)

static func _shuffle(pool: Array, rng: RandomNumberGenerator) -> void:
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temporary: String = pool[i]
		pool[i] = pool[j]
		pool[j] = temporary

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
			if quality_index < 0 or quality_index >= MapItemQuality.QUALITIES.size(): continue
			var pool: Array = []
			for row: Dictionary in definition.products:
				if row.category != category: continue
				if MapItemQuality.QUALITIES.find(records[row.item_id].quality) == quality_index: pool.append(row.item_id)
			# Sort before the seeded shuffle, so catalog ordering is irrelevant.
			pool.sort()
			_shuffle(pool, rng)
			selected.append_array(pool.slice(0, mini(int(quotas[offset]), pool.size())))
	result.items = selected
	append_books(result, definition, calendar)
	return result
