extends RefCounted

const KEYS := ["armor", "shield", "counter", "vitality", "moisture", "flame", "tenacity", "agility", "thunder"]

static func valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for key in value:
		var amount: Variant = value[key]
		if key not in KEYS or not (amount is int or amount is float) or not is_finite(float(amount)) or amount < 0:
			return false
	return true

static func sum_sources(rank: Dictionary, board_bonuses: Dictionary, equipped: Array) -> Dictionary:
	var totals := {}
	for key in KEYS:
		totals[key] = 0.0
	_add(totals, rank.get("buff_bonuses", {}))
	_add(totals, board_bonuses)
	# Match the combat rule for duplicate reserve items. Read the enhanced
	# capacity, never the amount granted by the opening or timed effect.
	var reserve_armor := {}
	var passive_shield := {}
	for record: Dictionary in equipped:
		_add(totals, record.get("buff_bonuses", {}))
		var rule: Dictionary = record.get("equipment_rules", {})
		var armor := float(record.get("armor_capacity", 0))
		if rule.get("op") == "reserve":
			reserve_armor[record.id] = maxf(reserve_armor.get(record.id, 0.0), armor)
		else:
			totals.armor += armor
		totals.shield += float(record.get("barrier_capacity", 0))
		if rule.get("op") in ["passive", "reserve"] and rule.has("barrier_capacity"):
			passive_shield[record.id] = maxf(passive_shield.get(record.id, 0.0), rule.barrier_capacity)
	for value: float in reserve_armor.values(): totals.armor += value
	for value: float in passive_shield.values(): totals.shield += value
	return totals

static func _add(totals: Dictionary, source: Dictionary) -> void:
	for key in KEYS:
		totals[key] += float(source.get(key, 0))
