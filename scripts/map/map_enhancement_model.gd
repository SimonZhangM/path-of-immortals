extends RefCounted
## Read-only equipment selection and authored enhancement previews.
## No prices or gameplay multipliers are inferred from the UI.

var recipes: Dictionary = {}
var cooldown_reductions: Array = []
var costs_by_quality: Dictionary = {}
const BLACKSMITH_CATEGORIES := ["weapon", "armor", "throwable"]
const SECT_CATEGORIES := ["artifact", "talisman"]

static func categories_for(service: String) -> Array:
	match service:
		"blacksmith": return BLACKSMITH_CATEGORIES
		"sect": return SECT_CATEGORIES
	return []

func _init() -> void:
	var raw: Dictionary = EquipmentEnhancement.config()
	if raw is Dictionary and raw.get("recipes") is Dictionary:
		recipes = raw.recipes
		cooldown_reductions = raw.get("cooldown_reductions_by_level", [])
		costs_by_quality = raw.get("costs_by_quality", {})

static func stage_name(level: int) -> String:
	return ["未强化", "强化一次", "强化二次"][clampi(level, 0, 2)]

static func group_key(record: Dictionary) -> String:
	match record.get("category", ""):
		"weapon": return "weapon/" + str(record.get("damage_type", ""))
		"armor":
			var slot: Variant = record.get("subcategory", "")
			return "armor/" + slot if slot in T01Definition.SLOTS else ""
		"artifact": return "artifact/" + str(record.get("artifact_role", ""))
		"throwable": return "throwable/" + str(record.get("damage_type", ""))
	return ""

static func matches(main: Dictionary, auxiliary: Dictionary) -> bool:
	var key := group_key(main)
	return not key.is_empty() and not key.ends_with("/") and key == group_key(auxiliary) and main.get("quality") == auxiliary.get("quality") and int(main.get("enhancement_level", 0)) == int(auxiliary.get("enhancement_level", 0))

static func bag_units(state: MapLoadoutState, auxiliary := false, service := "blacksmith") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if state == null or state.inventory == null or state.inventory.locked or state.storage == null: return result
	for entry: Dictionary in state.storage.entries():
		var base: Dictionary = state.records.get(entry.item_id, {})
		if base.get("category", "") not in categories_for(service): continue
		if base.get("category") == "key" or (auxiliary and base.get("key_item", false)): continue
		if auxiliary and base.get("favorite", false): continue
		for unit: Dictionary in entry.units:
			var record := base.duplicate(true)
			record.unit_id = unit.id
			# Stages belong to individual owned units, never to the base catalog.
			record.enhancement_level = int(unit.get("enhancement_level", base.get("enhancement_level", 0)))
			# Keep max-stage units visible as completed results; execution rejects them.
			result.append(record)
	result.sort_custom(func(a: Dictionary, b: Dictionary):
		if a.id == b.id: return a.unit_id < b.unit_id
		return a.id < b.id)
	return result

static func count_material(state: MapLoadoutState, item_id: String) -> int:
	var count := 0
	if state == null or state.storage == null: return count
	for entry: Dictionary in state.storage.entries():
		if entry.item_id == item_id: count += entry.units.size()
	return count

static func is_batch(record: Dictionary) -> bool:
	return record.get("category") == "talisman"

static func required_auxiliaries(main: Dictionary) -> int:
	if is_batch(main): return 0
	return clampi(2 - int(main.get("enhancement_level", 0)), 0, 2)

static func matching_auxiliaries(state: MapLoadoutState, main: Dictionary, service: String) -> Array[Dictionary]:
	if main.is_empty() or required_auxiliaries(main) == 0: return []
	return bag_units(state, true, service).filter(func(row): return row.unit_id != main.unit_id and matches(main, row))

static func batch_units(state: MapLoadoutState, record: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if state == null or state.storage == null: return result
	for entry: Dictionary in state.storage.entries():
		if entry.item_id != record.get("id"): continue
		for unit: Dictionary in entry.units:
			if int(unit.get("enhancement_level",0)) == int(record.get("enhancement_level",0)): result.append(unit.id)
	result.sort()
	var selected: String = record.get("unit_id", "")
	if selected in result:
		result.erase(selected)
		result.push_front(selected)
	return result

static func grouped_candidates(rows: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var groups := {}
	for record: Dictionary in rows:
		if not is_batch(record): result.append(record); continue
		var key := str(record.id)+"/"+str(record.enhancement_level)
		if groups.has(key): groups[key].batch_owned += 1
		else:
			var copy := record.duplicate(true)
			copy.batch_owned = 1
			groups[key] = copy
			result.append(copy)
	return result

static func attributes(record: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if float(record.get("base_damage", 0)) > 0:
		rows.append({"key":"base_damage", "label":"基础伤害", "value":record.base_damage, "unit":""})
	if float(record.get("armor_capacity", 0)) > 0:
		rows.append({"key":"armor_capacity", "label":"护甲上限", "value":record.armor_capacity, "unit":""})
	if float(record.get("barrier_capacity", 0)) > 0:
		rows.append({"key":"barrier_capacity", "label":"灵盾上限", "value":record.barrier_capacity, "unit":""})
	var resources := {"hp":"气血恢复", "stamina":"体力恢复", "spirit":"灵力恢复"}
	var effects: Array = record.get("effects", [])
	for i in effects.size():
		var effect: Dictionary = effects[i]
		var kind: String = effect.get("effect", "")
		var label := ""
		var suffix := ""
		match kind:
			"damage":
				if not rows.any(func(row): return row.key == "base_damage"): label = "伤害"
			"restore_capped", "restore": label = resources.get(effect.get("resource", ""), "资源恢复")
			"restore_armor": label = "护甲恢复"
			"barrier": label = "灵盾"
			"apply_status":
				label = str(effect.get("status", "状态"))
				suffix = "层"
		if not label.is_empty() and (effect.get("value") is float or effect.get("value") is int):
			rows.append({"key":"effects.%d.value" % i, "label":label, "value":effect.value, "unit":suffix})
	if rows.is_empty():
		rows.append({"key":"functional_effect", "label":"功能效果", "value":null, "unit":""})
	return rows

static func number(value: Variant, suffix := "") -> String:
	if value == null: return "—"
	return (str(int(value)) if is_equal_approx(float(value), roundf(float(value))) else ("%.2f" % float(value)).trim_suffix("0").trim_suffix("0").trim_suffix(".")) + suffix

func cooldown_at(record: Dictionary, level: int) -> Variant:
	var base := float(record.get("cooldown", 0))
	if base <= 0: return 0.0 # Passive effects never gain a periodic activation.
	var recipe: Dictionary = recipes.get(record.get("id", ""), {})
	if recipe.get("custom_cooldown", false) and level > 0:
		if level > recipe.stages.size(): return null
		return recipe.stages[level-1].attributes.get("cooldown")
	if level < 0 or level >= cooldown_reductions.size(): return null
	var reduction: Variant = cooldown_reductions[level]
	if not (reduction is float or reduction is int) or reduction < 0: return null
	var value := snappedf(base - float(reduction), 0.001)
	# An authored short-CD exception needs review, never invent a minimum interval.
	return value if value > 0 else null

func preview(record: Dictionary, selected_material := "") -> Dictionary:
	var result := {"rows":[], "material_id":"", "material_count":null, "fee":null, "confirmed":false}
	if record.is_empty(): return result
	var level := int(record.get("enhancement_level", 0))
	var recipe: Dictionary = recipes.get(record.get("id", ""), {})
	var stages: Array = recipe.get("stages", [])
	var next: Dictionary = stages[level] if level >= 0 and level < stages.size() else {}
	var current: Dictionary = stages[level-1] if level > 0 and level <= stages.size() else {}
	for attribute: Dictionary in recipe.get("display_attributes", []):
		var before: Variant = current.get("attributes", {}).get(attribute.key, attribute.base)
		var after: Variant = next.get("attributes", {}).get(attribute.key)
		var percent: bool = attribute.get("percent",false)
		var unit: String = "%" if percent else str(attribute.get("unit",""))
		result.rows.append({"key":attribute.key, "label":attribute.label, "before":number(float(before)*100 if percent and before != null else before, unit), "after":number(float(after)*100 if percent and after != null else after, unit) if after != null else ("已满阶" if level == 2 else "待定")})
	var has_cooldown_preview: bool = not recipe.is_empty() and (next.get("confirmed", false) or (level >= 2 and current.get("confirmed", false)))
	if has_cooldown_preview and float(record.get("cooldown", 0)) > 0:
		result.rows.append({"key":"cooldown", "label":"冷却", "before":number(cooldown_at(record, level), "秒"), "after":number(cooldown_at(record, level+1), "秒") if level < 2 else "已满阶"})
	var options: Array = recipe.get("material_options", []).filter(func(option): return not option.has("stage") or int(option.stage)==level)
	if selected_material.is_empty() and not options.is_empty(): selected_material = options[0].material_id
	for option: Dictionary in options:
		if option.material_id == selected_material:
			result.material_id = selected_material
			result.material_count = option.count_each_stage
	result.fee = next.get("fee")
	if level >= 2:
		result.material_id = ""
		result.material_count = null
	result.confirmed = next.get("confirmed", false) and not result.material_id.is_empty()
	return result

func material_candidates(state: MapLoadoutState, record: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if state == null or record.is_empty() or int(record.get("enhancement_level", 0)) >= 2: return rows
	for option: Dictionary in recipes.get(record.get("id", ""), {}).get("material_options", []):
		if option.has("stage") and int(option.stage) != int(record.get("enhancement_level",0)): continue
		var material: Dictionary = state.records.get(option.material_id, {}).duplicate(true)
		if material.is_empty(): continue
		material.unit_id = option.material_id
		material.material_count = option.count_each_stage
		material.owned_count = count_material(state, option.material_id)
		rows.append(material)
	return rows
