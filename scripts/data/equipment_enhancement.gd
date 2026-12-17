class_name EquipmentEnhancement
extends RefCounted
## Pure, data-driven per-unit resolution. Base IDs and shared definitions never change.
const PATH := "res://data/equipment/enhancement_recipes.json"
static var _config: Dictionary = {}

static func config() -> Dictionary:
	if _config.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if raw is Dictionary: _config = raw
	return _config

static func recipe(id: String) -> Dictionary:
	return config().get("recipes", {}).get(id, {})

static func level(entry: Dictionary) -> int:
	if entry.has("enhancement_level"): return int(entry.enhancement_level)
	var units: Array = entry.get("units", [])
	return int(units[0].get("enhancement_level", 0)) if not units.is_empty() and units[0] is Dictionary else 0

static func available(id: String, stage: int) -> bool:
	var stages: Array = recipe(id).get("stages", [])
	return stage > 0 and stage <= stages.size() and stages[stage-1].get("confirmed", false)

static func record(base: Dictionary, stage: int) -> Dictionary:
	var result := base.duplicate(true)
	if not available(str(base.get("id", "")), stage):
		result.enhancement_level = 0
		return result
	result.enhancement_level = stage
	var authored: Dictionary = recipe(str(base.get("id", ""))).stages[stage-1].get("attributes", {})
	for key: String in authored:
		var parts := key.split(".")
		if parts.size() == 3 and parts[0] == "effects" and parts[1].is_valid_int():
			var idx := int(parts[1])
			var effects: Array = result.get("effects", [])
			if idx >= 0 and idx < effects.size() and effects[idx] is Dictionary:
				effects[idx][parts[2]] = authored[key]
		elif parts.size() == 4 and parts[0] == "effects" and parts[2] == "statuses" and parts[1].is_valid_int():
			var idx := int(parts[1])
			var effects: Array = result.get("effects", [])
			if idx >= 0 and idx < effects.size() and effects[idx] is Dictionary and effects[idx].get("statuses") is Dictionary:
				effects[idx].statuses[parts[3]] = authored[key]
		elif parts.size()==2 and parts[0]=="equipment_rules":
			if result.get("equipment_rules") is Dictionary:
				result.equipment_rules[parts[1]] = authored[key]
		else: result[key] = authored[key]
	if result.has("quest_until_realm"):
		result.description = result.quest_description if result.get("key_item", false) else result.unlocked_description
	return result

static func item(base: ItemData, stage: int) -> ItemData:
	if base == null or stage == 0 or not available(base.id, stage): return base
	if base.enhanced_versions.has(stage): return base.enhanced_versions[stage]
	var raw := base.raw_data.duplicate(true)
	var effective := record(base.combat, stage)
	raw.combat = effective
	raw.cooldown = effective.get("cooldown", raw.cooldown)
	raw.stamina_cost = effective.get("base_stamina_cost", raw.get("stamina_cost", 0))
	raw.spirit_cost = effective.get("spirit_cost", raw.get("spirit_cost", 0))
	raw.armor_capacity = effective.get("armor_capacity", raw.get("armor_capacity", 0))
	raw.barrier_capacity = effective.get("barrier_capacity", raw.get("barrier_capacity", 0))
	raw.effects = effective.get("effects", raw.effects)
	base.enhanced_versions[stage] = ItemData.new(raw)
	return base.enhanced_versions[stage]

static func validation_error(records: Dictionary) -> String:
	for id: String in config().get("recipes", {}):
		if not records.has(id) or records[id].get("category") not in ["weapon", "armor", "artifact", "talisman"]: return "强化配方引用未知装备：" + id
		var definition := recipe(id)
		var talisman: bool = records[id].get("category") == "talisman"
		if talisman and (definition.get("mode") != "consumable_batch" or definition.get("max_batch_size") != 20): return "符箓批量强化配置无效：" + id
		if definition.get("quality") != records[id].quality or not definition.get("stages") is Array or definition.stages.size() != 2: return "强化配方品阶或阶段无效：" + id
		var material_ids := {}
		for option: Dictionary in definition.get("material_options", []):
			if not records.has(option.get("material_id")) or material_ids.has(option.material_id) or not ContentRegistry._positive_integer(option.get("count_each_stage")): return "强化材料配置无效：" + id
			if records[option.material_id].category not in ["plant", "beast", "mineral"]: return "强化工艺材料类型无效：" + id
			if talisman and (not ContentRegistry._nonnegative_integer(option.get("stage")) or option.stage > 1): return "符箓材料阶段无效：" + id
			material_ids[option.material_id] = true
		if material_ids.is_empty(): return "强化配方缺少材料：" + id
		for index in 2:
			var stage: Dictionary = definition.stages[index]
			if not stage.get("confirmed") is bool or not ContentRegistry._nonnegative_integer(stage.get("fee")) or not stage.get("attributes") is Dictionary: return "强化费用或属性配置无效：" + id
			if talisman and not definition.material_options.any(func(option): return option.stage == index and option.material_id == stage.get("material_id") and option.count_each_stage == stage.get("material_count")): return "符箓阶段材料不匹配：" + id
			for key: String in stage.attributes:
				var value: Variant = stage.attributes[key]
				if value == null and not stage.confirmed: continue
				if key in ["description", "quest_description", "unlocked_description"]:
					if not value is String: return "强化说明无效：" + id
					continue
				if not (value is int or value is float) or not is_finite(value) or value < 0: return "强化属性值无效：" + id
				var parts := key.split(".")
				if parts.size() in [3, 4] and parts[0] == "effects":
					if not parts[1].is_valid_int() or int(parts[1]) < 0 or int(parts[1]) >= records[id].effects.size(): return "强化效果路径无效：" + id
					var effect: Dictionary = records[id].effects[int(parts[1])]
					if talisman:
						if parts.size() == 4:
							if parts[2] != "statuses" or not effect.get("statuses",{}).has(parts[3]) or not ContentRegistry._positive_integer(value): return "强化状态路径无效：" + id
						elif parts[2] not in ["amount", "value", "ratio", "per_event_cap", "per_card_cap", "stamina", "spirit", "duration", "charges"] or not effect.has(parts[2]): return "未支持的符箓强化字段：" + key
					elif parts.size() != 3 or parts[2] != "value": return "强化效果路径无效：" + id
				elif parts.size()==2 and parts[0]=="equipment_rules":
					if not records[id].get("equipment_rules",{}).has(parts[1]) or records[id].equipment_rules[parts[1]] is bool: return "强化能力路径无效："+id
				elif key not in ["base_damage", "armor_capacity", "barrier_capacity", "armor_gain", "base_stamina_cost", "spirit_cost", "cooldown"]: return "未支持的强化属性：" + key
			if not stage.confirmed: continue
			var effective := record(records[id], index+1)
			if talisman and (effective.get("cooldown",0) != 0 or effective.get("spirit_cost",0) != records[id].get("spirit_cost",0)): return "符箓强化不得改变冷却或灵耗：" + id
			var capability_error := EquipmentMechanics.validation_error(effective)
			if not capability_error.is_empty(): return capability_error
			if float(records[id].get("cooldown", 0)) > 0 and float(effective.cooldown) <= 0: return "强化冷却必须大于零：" + id
			for effect: Dictionary in effective.effects:
				if not EffectSystem.validate_definition(effect): return "强化效果定义无效：" + id
	return ""
