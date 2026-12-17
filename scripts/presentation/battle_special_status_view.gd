extends RefCounted
## Read-only projection of existing authority; never turns a log event into a buff.
const DEFINITIONS_PATH := "res://data/ui/battle_special_statuses.json"
static var _definitions: Dictionary = {}

static func definitions() -> Dictionary:
	if _definitions.is_empty():
		for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(DEFINITIONS_PATH)):
			_definitions[entry.name] = entry
	return _definitions

static func snapshot(member: PartyMemberState, simulation: BattleSimulation) -> Dictionary:
	var result := {}
	if member == null or member.hp <= 0: return result
	var now: int = simulation.state.time_usec if simulation != null else 0
	for effect: Dictionary in member.temporary_effects.values():
		if not TalismanRules.active(effect,now): continue
		var charges := int(effect.get("charges",0))
		result[effect.name] = {"until":effect.until,"badge":str(charges) if charges>0 else str(ceili((effect.until-now)/1000000.0)),"current":"剩余%d次"%charges if charges>0 else "生效中","sources":[member.id],"description":effect.get("effect_description",""),"enhancement_level":effect.get("enhancement_level",0)}
	for word: String in ["免疫", "麻痹", "冻结"]:
		var until: int = {"免疫": member.toxin_immune_until_usec, "麻痹": member.paralyzed_until, "冻结": member.frozen_until}[word]
		if until > now:
			result[word] = {"until": until, "badge": "", "current": "毒蚀免疫生效中" if word == "免疫" else "生效中", "sources": []}
	if simulation != null and simulation.timeline != null:
		var tax := simulation.timeline.pending_tax(member)
		if not tax.is_empty():
			var pct := EffectSystem.number_text(float(tax.spell.surcharge) * 100.0)
			result["镇脉"] = {"until":0, "badge":"", "current":"待触发 · 基础费用＋%s%%，附加%d层重伤" % [pct, int(tax.spell.injury)], "sources":[tax.source]}
		for control: Dictionary in simulation.timeline.controls.values():
			if control.member != member or int(control.until) <= now: continue
			var word: String = {"freeze": "冻结", "root": "定身"}.get(control.kind, "")
			if word.is_empty(): continue
			var previous: Dictionary = result.get(word, {"until": 0, "badge": "", "current": "生效中", "sources": []})
			previous.until = maxi(int(previous.until), int(control.until))
			if control.get("source", "") not in previous.sources: previous.sources.append(control.get("source", ""))
			result[word] = previous
	if member.stored_armor_loss > 0:
		var stored := EffectSystem.number_text(member.stored_armor_loss)
		result["蓄震"] = {"until":0, "badge":stored, "current":"累计损甲 " + stored, "sources":[member.id]}
	if not member.mountain_guard.is_empty():
		var reduction := EffectSystem.number_text(float(member.mountain_guard.reduction) * 100.0)
		result["守岳"] = {"until":0, "badge":"", "current":"待用 · 普通命中减伤 " + reduction + "%", "sources":[member.id]}
	if not member.mountain_strike.is_empty():
		result["破岳"] = {"until":0, "badge":"", "current":"待用 · 下次武器命中必暴", "sources":[member.id]}
	if not member.weapon_enchantment.is_empty():
		var ratio := EffectSystem.number_text(float(member.weapon_enchantment.ratio) * 100.0)
		result["附灵"] = {"until": 0, "badge": "", "current": "待用 · 附伤 " + ratio + "%", "sources": [member.id]}
	if member.sword_screen.get("value", 0.0) > 0:
		var value := EffectSystem.number_text(member.sword_screen.value)
		result["剑幕"] = {"until": 0, "badge": value, "current": "盾量 " + value, "sources": [member.id]}
		return result
	var shields: Array[String] = []
	var total := 0.0
	var sources: Array[String] = []
	for index in member.thunder_shields.size():
		if member.thunder_shields[index] <= 0: continue
		total += member.thunder_shields[index]
		shields.append(EffectSystem.number_text(member.thunder_shields[index]))
		if index < member.thunder_shield_origins.size():
			for origin: Dictionary in member.thunder_shield_origins[index].get("replay_sources", []):
				var id: String = origin.get("owner_id", "")
				if not id.is_empty() and id not in sources: sources.append(id)
	if not shields.is_empty():
		var value := EffectSystem.number_text(total)
		var current := "%d层 · 盾量 %s" % [shields.size(), value]
		if shields.size() > 1: current += "\n各层 " + " / ".join(shields)
		result["雷盾"] = {"until": 0, "badge": value, "current": current, "sources": sources}
	return result
