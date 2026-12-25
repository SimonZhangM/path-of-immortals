extends RefCounted
## Only equipped bodies contribute intrinsic, enhancement-resolved weighted scores.
## Registry provides prices; settlement never reads files, clocks or UI state.

static func select(entries: Array, registry: ContentRegistry, excluded_id := "") -> String:
	var ordered := entries.duplicate()
	ordered.sort_custom(func(a: Dictionary,b: Dictionary):
		return a.cell.y < b.cell.y if a.cell.y != b.cell.y else a.cell.x < b.cell.x)
	var groups := {}
	for entry: Dictionary in ordered:
		if entry.instance_id == excluded_id: continue
		var item := registry.item_for_entry(entry)
		if item.category != "armor" or item.armor_slot not in ["身甲","衣甲"] or item.armor_type.is_empty(): continue
		var kind := item.armor_type
		var weight := item.grid_size.x * item.grid_size.y * 2
		if not groups.has(kind): groups[kind] = [0,0,0.0,0,0]
		var score: Array = groups[kind]
		score[0] += item.quality_level * weight
		score[1] += weight
		score[2] += recovery_per_second(item) * weight
		score[3] += (item.barrier_capacity if kind == "灵甲" else item.armor_capacity) * weight
		score[4] += registry.item_base_price(item.id) * weight
	var winner := ""
	for kind: String in groups:
		# Dictionary insertion follows the row scan; a complete tie retains first.
		if winner.is_empty() or greater(groups[kind],groups[winner]): winner = kind
	return winner

static func recovery_per_second(item: ItemData) -> float:
	if item.cooldown_usec <= 0: return 0.0
	var effect_name := "barrier" if item.armor_type == "灵甲" else "restore_armor"
	var amount := 0.0
	for effect: Dictionary in item.effects:
		if effect.get("trigger","") != "on_activate" or effect.get("effect","") != effect_name: continue
		if effect.get("target","self") != "self" or effect.get("gate","always") != "always": continue
		amount += float(effect.get("value",0))
	return amount * 1000000.0 / item.cooldown_usec

static func greater(candidate: Array, incumbent: Array) -> bool:
	for i in candidate.size():
		# Only the summed rates need a tolerance for equivalent rational values.
		if i == 2 and absf(float(candidate[i])-float(incumbent[i])) <= 0.000000001: continue
		if candidate[i] != incumbent[i]: return candidate[i] > incumbent[i]
	return false
