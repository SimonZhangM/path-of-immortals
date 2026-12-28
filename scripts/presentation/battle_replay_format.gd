class_name BattleReplayFormat
extends RefCounted
const ICON_SIDE := 23.0 * 1.1
const COOLDOWNS := ["cooldown_shortened", "cooldown_delayed"]
const METRICS := {
	"cooldown_shortened":[9,"缩短冷却"], "cooldown_delayed":[9,"延后冷却"],
	"armor_reduced":[5,"削减护甲"], "status_removed":[8,"主动解除"],
	"damage_total":[1,"造成伤害"],"hp_restored":[2,"恢复气血"],"stamina_restored":[3,"恢复体力"],"stamina_spent":[18,"消耗体力"],
	"spirit_restored":[4,"恢复灵力"],"spirit_spent":[19,"消耗灵力"],"hp_spent":[17,"消耗气血"],"armor_granted":[5,"提供护甲"],"shield_generated":[6,"生成护盾"],
	"buff_apply":[7,"施加增益"],"debuff_apply":[8,"施加减益"],"rotation":[9,"转轮次数"],"damage_assist":[10,"增伤贡献"],
	"damage_mitigated":[11,"减伤贡献"],"shield_absorbed":[12,"护盾承伤"],"trigger":[13,"参与触发"]}
static var _icons: Dictionary = {}

static func icon(metric: String) -> Texture2D:
	var id: int = METRICS.get(metric,[13,""])[0]
	# Reserved artwork leaves its slot empty until imported; never substitute recovery art.
	if not _icons.has(id):
		var path := "res://assets/UI-battle-icon-%02d.webp" % id
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]

static func number(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else ("%.1f" % value)

static func seconds(value: float) -> String:
	return ("%.6f" % value).rstrip("0").rstrip(".") + "秒"

static func formatted(metric: String, value: float) -> String:
	if metric in COOLDOWNS: return ("+" if metric == "cooldown_delayed" else "−") + seconds(value)
	if metric == "armor_reduced": return "−" + number(value)
	return number(absf(value))

static func talisman_op(item: ItemData) -> String:
	for effect: Dictionary in item.effects:
		if effect.effect == "talisman_action": return effect.op
	return ""

static func equipment(item: ItemData) -> Dictionary:
	return item.combat.get("equipment_rules", {})

static func reduces_armor(item: ItemData) -> bool:
	return equipment(item).get("op") == "hit_reduce_armor" or talisman_op(item) in ["reduce_armor", "damage_then_reduce_armor"]

static func cooldown_key(item: ItemData, metrics: Dictionary) -> String:
	# A targeted spell uses the direction that actually landed this battle.
	if item.combat.get("opcode") != "change_cd" or (metrics.get("cooldown_delayed", 0) > 0 and metrics.get("cooldown_shortened", 0) <= 0):
		return "cooldown_delayed"
	return "cooldown_shortened"

static func profile(item: ItemData) -> String:
	# Classify from content, never from this battle's largest result.
	var override: String = item.combat.get("replay_profile", "")
	if override in ["attack","recovery","shield","armor","buff","debuff"]: return override
	var opcode: String = item.combat.get("opcode", "")
	var rule := equipment(item)
	match rule.get("op"):
		"cleanse": return "cleanse"
		"reserve": return "shield" if rule.action == "barrier" else "mitigation"
		"passive": return "passive"
		"listener":
			match rule.action:
				"counter", "derived_attack": return "attack"
				"armor": return "armor"
				"barrier": return "shield"
				"stamina": return "recovery"
	match talisman_op(item):
		"damage", "damage_with_status", "damage_then_reduce_armor": return "attack"
		"reduce_armor": return "reduction"
		"provide_armor": return "armor"
		"cleanse_layers": return "cleanse"
		"passive_barrier_on_break": return "shield"
		"passive_resource_after_heal", "passive_refund_on_miss", "passive_stamina_on_hp_hit": return "recovery"
		"passive_burn_on_hit", "apply_statuses": return "debuff"
		"apply_status":
			for effect: Dictionary in item.effects:
				if effect.effect == "talisman_action": return "buff" if effect.target == "self" else "debuff"
	if opcode == "change_cd": return "cooldown"
	if item.category == "weapon" or opcode in ["attack","command_weapon","weapon_union","followup","armor_counter"] or item.effects.any(func(e): return e.effect == "damage"): return "attack"
	if item.effects.any(func(e): return e.effect == "delay_cooldown"): return "cooldown"
	if opcode == "heal" or item.combat.has("periodic_restore") or item.effects.any(func(e): return e.effect in ["restore_capped","restore_instant","restore_ticks"]): return "recovery"
	if opcode in ["sword_screen","weapon_barrier"] or item.effects.any(func(e): return e.effect == "barrier"): return "shield"
	if item.effects.any(func(e): return e.effect == "restore_armor") or item.armor_capacity > 0: return "armor"
	if item.effects.any(func(e): return e.effect == "cleanse_toxin"): return "cleanse"
	var statuses: Array = item.combat.get("statuses", [])
	for effect: Dictionary in item.effects:
		if effect.effect == "apply_status": statuses = statuses + [effect]
	if statuses.any(func(e): return e.get("status","") in ["毒蚀","流血","灼烧","锋痕","反锋","雷印","连环"]): return "attack"
	if statuses.any(func(e): return e.get("status","") in ["生机","润脉"]): return "recovery"
	if statuses.any(func(e): return not T01Definition.is_buff(e.get("status",""))): return "debuff"
	return "buff"

static func rotates(item: ItemData) -> bool:
	var rule := equipment(item)
	if item.category == "talisman": return not talisman_op(item).begins_with("passive_")
	return item.cooldown_usec > 0 and (item.category == "spell" or not item.effects_for("on_activate").is_empty()
		or rule.get("op") in ["reserve", "cleanse"] or rule.get("prepared", false))

static func lines(item: ItemData, row: Dictionary, mode := "all") -> Array:
	var m: Dictionary = row.get("metrics", {})
	var keys: Array = []
	var kind := profile(item)
	if mode == "damage":
		if kind == "attack" or m.get("damage_total",0)>0: keys.append("damage_total")
		if m.get("damage_assist",0)>0: keys.append("damage_assist")
	elif mode == "recovery" or mode == "all" and kind == "recovery":
		for key in ["hp_restored","stamina_restored","spirit_restored"]:
			if m.get(key,0)>0: keys.append(key)
		if mode == "all" and m.get("hp_spent", 0) > 0: keys.append("hp_spent")
	elif mode == "defense":
		for key in ["armor_granted","shield_generated","damage_mitigated"]:
			if m.get(key,0)>0: keys.append(key)
	elif mode == "trigger":
		for key in ["cooldown_shortened","cooldown_delayed","status_removed","buff_apply","debuff_apply","trigger"]:
			if m.get(key,0)>0: keys.append(key)
	else:
		var primary: String = {
			"cleanse":"status_removed", "reduction":"armor_reduced", "mitigation":"damage_mitigated",
			"attack":"damage_total", "armor":"armor_granted", "shield":"shield_generated",
			"buff":"buff_apply", "debuff":"debuff_apply", "passive":"damage_mitigated"
		}.get(kind, "")
		if kind == "cooldown": primary = cooldown_key(item, m)
		if kind == "buff" and m.has("damage_assist"): primary="damage_assist"
		if kind == "buff" and m.has("damage_mitigated"): primary="damage_mitigated"
		if kind in ["attack","armor","shield","reduction"] or m.get(primary,0)>0: keys.append(primary)
		if kind == "attack" and m.get("armor_reduced",0) > 0: keys.append("armor_reduced")
		if kind == "cooldown" and m.get("cooldown_delayed",0)>0 and primary != "cooldown_delayed": keys.append("cooldown_delayed")
		var cost := "spirit_spent" if item.spirit_cost > 0 else "stamina_spent"
		if m.get(cost,0)<=0: cost="stamina_spent" if cost=="spirit_spent" else "spirit_spent"
		if m.get(cost,0)>0: keys.append(cost)
		elif kind in ["armor","shield"]:
			var other := "shield_generated" if kind=="armor" else "armor_granted"
			if m.get(other,0)>0: keys.append(other)
		if m.get("trigger",0)>0: keys.append("trigger")
	var limit := 4 if kind=="recovery" else 3
	var rotating := rotates(item)
	keys = keys.slice(0,limit-1 if rotating else limit)
	if rotating: keys.append("rotation")
	return _entries(keys, m)

static func companion_lines(skills: Array[Dictionary], m: Dictionary, mode := "all") -> Array:
	var keys := []
	if mode in ["all", "damage"] and skills.any(func(skill): return skill.effect == "damage"):
		keys.append("damage_total")
	if mode in ["all", "recovery"] and m.get("hp_restored", 0) > 0: keys.append("hp_restored")
	if mode in ["all", "defense"] and m.get("armor_granted", 0) > 0: keys.append("armor_granted")
	if mode == "all":
		for cost in ["stamina_spent", "spirit_spent"]:
			if m.get(cost, 0) > 0: keys.append(cost)
	if skills.any(func(skill): return skill.kind == "active"): keys.append("rotation")
	return _entries(keys, m)

static func _entries(keys: Array, m: Dictionary) -> Array:
	var result: Array = []
	for key: String in keys: result.append({"key":key,"value":float(m.get(key,0)),"text":formatted(key,float(m.get(key,0)))})
	return result
