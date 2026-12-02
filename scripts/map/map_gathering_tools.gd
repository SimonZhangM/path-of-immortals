extends RefCounted
## Shared selection and saved yield snapshots for herbalism and mining.

static func valid_definition(record: Dictionary) -> bool:
	if not record.has("gathering_tool"): return true
	var spec: Variant = record.gathering_tool
	if record.get("category") != "key" or not spec is Dictionary: return false
	if not spec.get("sellable", false) is bool: return false
	if spec.get("activity") not in ["herb", "mineral"]: return false
	var tier: Variant = spec.get("tier")
	if not (tier is int or tier is float) or (tier != 1 and tier != 2): return false
	return spec.get("bonus_percent") == (100 if spec.tier == 1 else 500) and spec.get("required_realm_order") == (1 if spec.tier == 1 else 3)

static func activity_for(record: Dictionary) -> String:
	if str(record.get("id", "")).begins_with("base.currency."): return ""
	return {"plant":"herb", "mineral":"mineral"}.get(record.get("category", ""), "")

static func best(state: RefCounted, material: Dictionary) -> Dictionary:
	if state == null: return {}
	var activity := activity_for(material)
	if activity.is_empty(): return {}
	var realm := int(state.registry.get_cultivation(state.cultivation_rank_id).get("order", -1))
	var selected: Dictionary = {}
	for entry: Dictionary in state.storage.entries():
		var record: Dictionary = state.records.get(entry.item_id, {})
		if not record.has("gathering_tool") or not valid_definition(record): continue
		var spec: Dictionary = record.gathering_tool
		if spec.activity != activity or realm < int(spec.required_realm_order): continue
		if not selected.is_empty() and (int(selected.tier) > int(spec.tier) or (selected.tier == spec.tier and str(selected.id) <= str(record.id))): continue
		selected = {"id":record.id, "name":record.name, "tier":int(spec.tier), "bonus_percent":int(spec.bonus_percent)}
	return selected

static func forecast(options: RefCounted, index: int, state: RefCounted, material: Dictionary, event_id := "") -> Dictionary:
	var result: Dictionary = options.forecast(index, event_id)
	if result.is_empty(): return result
	var tool := best(state, material)
	var multiplier: int = 1 + int(tool.get("bonus_percent", 0)) / 100
	result.tool = tool
	result.multiplier = multiplier * int(result.get("yield_multiplier", 1))
	for key in ["base", "extra_min", "extra_max", "total_min", "total_max"]:
		result[key] = int(result[key]) * multiplier
	return result

static func valid_offer(offer: Dictionary, base_forecast: Dictionary, records: Dictionary, material: Dictionary) -> bool:
	var has_snapshot := offer.has("tool_id") or offer.has("tool_bonus_percent") or offer.has("base_quantity")
	if not has_snapshot:
		return offer.quantity >= base_forecast.total_min and offer.quantity <= base_forecast.total_max
	if not offer.get("tool_id") is String: return false
	var record: Dictionary = records.get(offer.tool_id, {})
	if not record.has("gathering_tool") or not valid_definition(record): return false
	var spec: Dictionary = record.gathering_tool
	if spec.activity != activity_for(material) or offer.get("tool_bonus_percent") != spec.bonus_percent: return false
	var amount: Variant = offer.get("base_quantity")
	if not (amount is int or amount is float) or not is_finite(float(amount)) or float(amount) != floorf(float(amount)): return false
	if amount < base_forecast.total_min or amount > base_forecast.total_max: return false
	# Existing batches do not depend on later tool ownership or realm changes.
	return offer.quantity == int(amount) * (1 + int(spec.bonus_percent) / 100)
