class_name T01Definition
extends RefCounted

const Materials = preload("res://scripts/data/item_materials.gd")

const STATUS_GROUPS := {
	"metal": ["反锋", "锋痕", "流血"], "wood": ["生机", "毒蚀", "缠绕"],
	"water": ["润脉", "枯脉", "寒霜"], "fire": ["附炎", "灼烧", "破甲"],
	"earth": ["坚韧", "疲惫", "重伤"], "wind": ["轻灵", "失衡", "驱散"],
	"thunder": ["雷蕴", "雷印", "连环"]
}
const SLOTS := Materials.ARMOR_SLOTS

static func item_record(record: Dictionary) -> Dictionary:
	var raw := {
		"id": record.id, "name": record.name, "type": record.category, "category": record.category,
		"quality": record.quality, "tags": [record.get("subcategory", ""), record.get("damage_type", "")],
		"material_tags": record.get("material_tags", []).duplicate(),
		"size": [record.footprint_columns, record.footprint_rows], "icon": record.icon,
		"cooldown": record.cooldown, "stamina_cost": record.get("base_stamina_cost", 0),
		"spirit_cost": record.get("spirit_cost", 0), "element": record.element,
		"effects": record.effects.duplicate(true), "uses_per_unit": record.get("uses_per_unit", 0),
		"armor_capacity": record.get("armor_capacity", 0),
		"barrier_capacity": record.get("barrier_capacity", 0),
		"armor_slot": record.subcategory if record.category == "armor" else "",
		"rule_version": 1, "combat": record.duplicate(true)
	}
	if raw.armor_slot in ["身甲", "衣甲"]:
		raw.armor_type = Materials.armor_type(raw.material_tags, record.get("armor_type", ""))
	return raw

static func is_physical_throwable(category: String, damage_type: String) -> bool:
	return category == "throwable" and damage_type in ["斩击", "穿刺", "钝击"]

static func status_element(status: String) -> String:
	for element: String in STATUS_GROUPS:
		if status in STATUS_GROUPS[element]:
			return element
	return ""

static func is_buff(status: String) -> bool:
	var element := status_element(status)
	return not element.is_empty() and STATUS_GROUPS[element][0] == status

static func runtime_error(raw: Dictionary) -> String:
	var material_error := Materials.validation_error(raw)
	if not material_error.is_empty(): return material_error
	if raw.get("rule_version", 0) != 0 and raw.get("rule_version", 0) != 1:
		return "unsupported rule_version"
	if raw.get("rule_version", 0) == 0:
		return ""
	var combat: Variant = raw.get("combat")
	if not combat is Dictionary or not combat.get("source_location") is String:
		return "T01 combat requires a source_location"
	var equipment_error := EquipmentMechanics.validation_error(combat)
	if not equipment_error.is_empty(): return equipment_error
	for cost in [raw.get("stamina_cost", 0), raw.get("spirit_cost", 0)]:
		if not (cost is int or cost is float) or not is_finite(cost) or cost < 0:
			return "T01 costs must be finite nonnegative numbers"
	if raw.get("category") in ["pill", "throwable", "talisman"] and raw.get("uses_per_unit") != 1:
		return "T01 consumables require one use per unit"
	if raw.get("category") == "talisman":
		if int(combat.get("required_use_realm_order",0)) < 1 or not combat.get("talisman_family","") is String or str(combat.get("talisman_family","")).is_empty(): return "符箓缺少炼气门槛或同名系列"
		if raw.effects.size()!=1 or not TalismanRules.valid_effect(raw.effects[0]): return "符箓须有一个有效符效"
		var kind: String = combat.get("talisman_type", "")
		var operations: Array = {"instant":TalismanRules.INSTANT,"sustained":TalismanRules.SUSTAINED,"passive":TalismanRules.PASSIVE}.get(kind,[])
		if raw.effects[0].op not in operations or raw.cooldown != 0 or combat.get("insertion_cooldown",-1) != 0: return "符箓类型或零冷却配置无效"
		if raw.stamina_cost != 0 or (raw.spirit_cost != 0 if kind == "passive" else raw.spirit_cost <= 0): return "符箓费用无效"
	if combat.has("requires_status") and (not combat.requires_status is String or status_element(combat.requires_status).is_empty() or is_buff(combat.requires_status)):
		return "invalid required negative status"
	for flag in ["first_ready", "barrier_full_stop", "requires_missing_armor", "physical_attack", "default_manual", "entry_from_capacity"]:
		if not combat.get(flag, false) is bool:
			return "T01 flag must be boolean: " + flag
	if not combat.get("waste_on_insufficient", false) is bool:
		return "waste_on_insufficient must be boolean"
	if combat.has("status_capacity_bonuses"):
		if not combat.status_capacity_bonuses is Dictionary: return "status capacity bonuses must be an object"
		for status: Variant in combat.status_capacity_bonuses:
			if not status is String or status_element(status).is_empty() or not ContentRegistry._positive_integer(combat.status_capacity_bonuses[status]):
				return "invalid item status capacity bonus"
	if combat.has("shield_reflect"):
		var rate: Variant = combat.shield_reflect
		if raw.get("category") != "armor" or raw.get("armor_slot") != "盾" or not ContentRegistry._positive_number(rate) or rate > 1 or raw.get("cooldown", 0) <= 0:
			return "盾反弹需要正冷却和有效比例"
	if combat.get("entry_from_capacity", false):
		if raw.get("category") != "armor" or not ContentRegistry._positive_integer(raw.get("armor_capacity")) or raw.get("cooldown", 0) <= 0:
			return "按自身上限提供上阵护甲需要有周期和护甲上限的防具"
		if not raw.get("effects", []).any(func(e): return e.get("trigger") == "on_activate" and e.get("effect") == "restore_armor"):
			return "按自身上限提供上阵护甲需要周期护甲效果"
	if combat.has("paired_armor_bonus"):
		var pair: Variant = combat.paired_armor_bonus
		if raw.get("category") != "armor" or not pair is Dictionary or not pair.get("item_id") is String or pair.item_id.is_empty() or pair.item_id == raw.id:
			return "防具搭配特性需要指定另一件防具"
		var spirit: bool = pair.has("barrier_recovery")
		if spirit == pair.has("recovery"):
			return "防具搭配须指定一种周期防护资源"
		var key := "barrier_recovery" if spirit else "recovery"
		var effect := "barrier" if spirit else "restore_armor"
		if pair.has("capacity") and (spirit or not ContentRegistry._positive_integer(pair.capacity)):
			return "搭配护甲上限加成仅限普通护甲且必须为正整数"
		for field in pair:
			if field not in ["item_id", "capacity", key]: return "防具搭配特性字段无效"
		if not ContentRegistry._positive_integer(pair.get(key)) or raw.get("cooldown", 0) <= 0:
			return "搭配增加的周期回复量必须为正整数"
		if not raw.get("effects", []).any(func(e): return e.get("trigger") == "on_activate" and e.get("effect") == effect):
			return "搭配回复加成需要本件提供对应的周期防护"
	if combat.has("link_any_slots") and (not combat.has("link_reward") or not ContentRegistry._positive_integer(combat.link_any_slots) or combat.link_any_slots > 4):
		return "自由搭配联动需要身甲和有效的不同部位数"
	if combat.has("link_reward"):
		var reward: Variant = combat.link_reward
		if raw.get("category") != "armor" or raw.get("armor_slot") != "身甲" or String(combat.get("lineage", "")).is_empty() or not reward is Dictionary:
			return "link_reward requires a lineage body armor"
		for key in ["capacity", "recovery", "stamina"]:
			var amount: Variant = reward.get(key, 0)
			if not (amount is int or amount is float) or not is_finite(amount) or amount < 0 or amount != floorf(amount):
				return "link_reward must contain nonnegative integers: " + key
		for key: Variant in reward:
			if key not in ["capacity", "recovery", "stamina", "periodic_status", "reactive_status"]:
				return "unknown link_reward field"
		for key in ["periodic_status", "reactive_status"]:
			if not reward.has(key): continue
			if not reward[key] is Dictionary or reward[key].is_empty(): return "link status reward must be a nonempty object"
			for status: Variant in reward[key]:
				if not status is String or status_element(status).is_empty() or not ContentRegistry._positive_integer(reward[key][status]):
					return "invalid link status reward"
				if key == "reactive_status" and not raw.get("effects", []).any(func(e): return e.get("trigger") == "on_attacked" and e.get("effect") == "apply_status" and e.get("status") == status):
					return "reactive link reward requires matching on_attacked status"
			if key == "periodic_status" and not raw.get("effects", []).any(func(e): return e.get("trigger") == "on_activate" and e.get("effect") in ["restore_armor", "barrier"]):
				return "periodic link reward requires periodic protection"
	for key in ["resource_threshold", "activation_threshold"]:
		if not combat.has(key): continue
		var threshold: Variant = combat[key]
		if not threshold is Dictionary or threshold.get("resource") not in ["hp", "stamina", "spirit"]:
			return "invalid resource threshold"
		if not ContentRegistry._positive_integer(threshold.get("numerator")) or not ContentRegistry._positive_integer(threshold.get("denominator")) or threshold.numerator > threshold.denominator:
			return "invalid resource threshold fraction"
	if combat.has("battle_use_limit") and not ContentRegistry._positive_integer(combat.battle_use_limit): return "invalid battle use limit"
	if combat.has("resource_bonuses"):
		if not combat.resource_bonuses is Dictionary: return "invalid resource bonuses"
		for key: Variant in combat.resource_bonuses:
			if key not in ["hp", "stamina", "spirit"] or not ContentRegistry._nonnegative_integer(combat.resource_bonuses[key]): return "invalid resource bonus"
	if combat.has("periodic_restore"):
		var periodic: Variant = combat.periodic_restore
		if not periodic is Dictionary or not ContentRegistry._positive_number(periodic.get("interval")) or periodic.interval > 86400 or not periodic.get("resources") is Dictionary or periodic.resources.is_empty(): return "invalid periodic restoration"
		if roundi(periodic.interval * 1_000_000) < 1: return "periodic interval rounds to zero microseconds"
		for key: Variant in periodic.resources:
			if key not in ["hp", "stamina", "spirit"] or not ContentRegistry._positive_number(periodic.resources[key]): return "invalid periodic resource"
	for cue in ["windup_label", "followup_label"]:
		if not combat.has(cue): continue
		if not combat[cue] is String or combat[cue].strip_edges().is_empty() or combat[cue].length() > 4:
			return "attack cue requires a short label"
		if not raw.get("effects", []).any(func(e): return e is Dictionary and e.get("effect") == "damage"):
			return "attack cue requires a damage item"
		if cue == "followup_label" and not combat.has("multi_hit"):
			return "followup cue requires a multi-hit attack"
	if combat.has("prime_highlight"):
		if not combat.prime_highlight is bool or not raw.get("effects", []).any(func(e): return e is Dictionary and e.get("effect") == "damage"):
			return "prime highlight requires a damage item and a boolean"
	if combat.get("clapper_cue", false):
		var rule: Dictionary = combat.get("equipment_rules", {})
		if rule.get("op") != "attack_bonus" or rule.get("condition") != "every_n" or rule.get("count") != 3: return "clapper cue requires third strike"
	if combat.has("multi_hit"):
		var combo: Variant = combat.multi_hit
		if not combo is Dictionary or not ContentRegistry._positive_integer(combo.get("count")) or combo.count > 10 or not ContentRegistry._positive_number(combo.get("interval")) or combo.interval > 60: return "invalid multi-hit attack"
		if not raw.effects.any(func(e: Dictionary): return e.get("effect") == "damage"): return "multi-hit requires damage"
		if combo.has("final_element"):
			if combo.count < 2 or not combo.final_element is String or combo.final_element == "base.element.none":
				return "invalid final strike element"
			if combo.has("armor_cost") or combat.get("equipment_rules", {}).get("op") == "split_attack":
				return "final strike element requires an ordinary multi-hit attack"
		if combo.has("armor_cost") or combo.has("followup_value"):
			if combo.count != 2 or not ContentRegistry._positive_number(combo.get("armor_cost")) or not ContentRegistry._positive_number(combo.get("followup_value")): return "invalid armor-paid followup"
	if combat.has("low_hp_armor"):
		var guard: Variant = combat.low_hp_armor
		if not guard is Dictionary or not ContentRegistry._positive_integer(guard.get("numerator")) or not ContentRegistry._positive_integer(guard.get("denominator")) or guard.numerator > guard.denominator or not ContentRegistry._positive_number(guard.get("value")): return "invalid low-HP armor"
	for key in ["combo_accuracy", "combo_advance", "delay_agility"]:
		if not combat.has(key): continue
		var link: Variant = combat[key]
		if not link is Dictionary or not link.get("source") is String: return "invalid linked item"
		if link.has("requires") and (key != "delay_agility" or not link.requires is String or link.requires in [raw.id, link.source]): return "invalid relay"
		if key == "combo_accuracy" and (not ContentRegistry._positive_number(link.get("bonus")) or link.bonus > 1): return "invalid followup accuracy"
		if key == "combo_advance" and (not link.get("target") is String or not ContentRegistry._positive_number(link.get("seconds")) or link.seconds > 86400): return "invalid cooldown advance"
		if key == "delay_agility" and (not ContentRegistry._positive_integer(link.get("amount")) or not ContentRegistry._positive_integer(link.get("cap")) or link.amount > link.cap): return "invalid agility grant"
	if combat.has("agility_relay") and not combat.agility_relay is String: return "invalid agility relay target"
	if combat.has("low_hp_physical_buff"):
		var buff: Variant = combat.low_hp_physical_buff
		if not buff is Dictionary or not ContentRegistry._positive_integer(buff.get("numerator")) or not ContentRegistry._positive_integer(buff.get("denominator")) or buff.numerator > buff.denominator or not ContentRegistry._positive_number(buff.get("duration")) or not ContentRegistry._positive_number(buff.get("bonus")) or buff.bonus > 1: return "invalid low-HP physical buff"
	for effect: Dictionary in raw.effects:
		if effect.get("effect") not in ["damage", "apply_status", "restore_capped", "restore_ticks", "restore_instant", "restore_armor", "cleanse_toxin", "cleanse_status", "barrier", "resistance", "cast_spell", "prime_item_attack", "delay_cooldown", "talisman_action"]:
			return "T01 effect is not implemented: " + str(effect.get("effect"))
		if effect.get("effect") in ["prime_item_attack", "delay_cooldown"] and effect.get("gate") == "hit":
			if not raw.effects.any(func(e: Dictionary): return e.get("effect") == "damage"): return "hit gate requires an attack"
		if effect.get("effect") == "damage":
			var chance: Variant = combat.get("hit_chance")
			if not (chance is float or chance is int) or not is_finite(chance) or chance < 0 or chance > 1 or effect.get("damage_type") not in EffectSystem.ARMOR_MULTIPLIERS:
				return "T01 attack requires explicit hit chance and damage type"
	return ""

static func valid_effect(e: Dictionary) -> bool:
	if e.get("trigger") not in ["on_activate", "on_attacked"]:
		return false
	if e.get("trigger") == "on_attacked" and (e.get("effect") != "apply_status" or not ContentRegistry._positive_number(e.get("cooldown"))):
		return false
	match e.get("effect"):
		"cleanse_status":
			return e.get("trigger") == "on_activate" and not status_element(e.get("status", "")).is_empty() and not is_buff(e.status) and ContentRegistry._positive_integer(e.get("value"))
		"talisman_action": return TalismanRules.valid_effect(e)
		"delay_cooldown":
			if e.get("gate", "always") not in ["always", "hit"] or not e.get("rotating_only", false) is bool: return false
			return e.get("trigger") == "on_activate" and e.get("target") == "enemy" and e.get("item_scope") in ["attack_items", "all_items"] and e.get("selection") in ["earliest_ready_one", "all"] and ContentRegistry._positive_number(e.get("seconds")) and e.seconds <= 86400
		"prime_item_attack":
			if e.get("gate", "always") not in ["always", "hit"]: return false
			if e.has("attached_element") or e.has("duration"):
				if not e.get("attached_element") is String or not ContentRegistry._positive_number(e.get("duration")) or e.duration > 86400: return false
			return e.get("trigger") == "on_activate" and e.get("target_item") is String and e.target_item.begins_with("base.") and e.get("target_name") is String and ContentRegistry._positive_number(e.get("value"))
		"cast_spell":
			return e.get("trigger") == "on_activate" and e.get("opcode") in CultivationLibrary.OPCODES
		"apply_status":
			return not status_element(e.get("status", "")).is_empty() and ContentRegistry._positive_integer(e.get("value")) and e.get("target") in ["self", "enemy"] and e.get("gate") in ["hit", "hp_damage", "always"]
		"barrier":
			return ContentRegistry._positive_number(e.get("value"))
		"restore_instant":
			return e.get("resource") in ["hp", "stamina", "spirit"] and ContentRegistry._positive_number(e.get("value"))
		"resistance":
			return e.get("element") in ["base.element.metal", "base.element.wood", "base.element.water", "base.element.fire", "base.element.earth"] and ContentRegistry._positive_number(e.get("value")) and e.value <= 1 and ContentRegistry._positive_number(e.get("duration"))
	return false
