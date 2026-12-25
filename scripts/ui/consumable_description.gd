extends RefCounted
## One current-data formatter for pills and thrown consumables.
const RESOURCES := {"hp":"气血", "stamina":"体力", "spirit":"灵力"}
const ELEMENTS := {"none":"无", "metal":"金", "wood":"木", "water":"水", "fire":"火", "earth":"土", "wind":"风", "thunder":"雷"}

static func describe(item: ItemData) -> String:
	if item == null: return ""
	var lines: Array[String] = []
	var notes: Array[String] = []
	var status_groups := {}
	for e: Dictionary in item.effects:
		var amount := EffectSystem.number_text(float(e.get("value",0)))
		match e.get("effect",""):
			"damage": lines.append("攻击：对敌方造成%s点%s属性%s伤害。" % [amount,ELEMENTS.get(item.element.trim_prefix("base.element."),"无"),str(e.get("damage_type",""))])
			"apply_status":
				var target: String = "自身" if e.get("target","") == "self" else "敌方"
				var gate: String = {"always":"触发时", "hit":"命中且未被完整抵挡后", "hp_damage":"实际伤及气血后"}.get(e.get("gate",""),"触发时")
				var status := str(e.get("status",""))
				var label := "增益" if T01Definition.is_buff(status) else "减益"
				if item.category == "throwable":
					if e.get("gate") == "hit": gate = "命中后"
					if e.get("gate") == "hp_damage": gate = "伤及气血后"
					var prefix := "%s：%s对%s施加" % [label, gate, target]
					if not status_groups.has(prefix): status_groups[prefix] = []
					status_groups[prefix].append("%s层%s" % [amount, status])
				else:
					lines.append("%s：%s对%s施加%s层%s。" % [label,gate,target,amount,status])
			"restore_instant": lines.append("回复：立即回复%s点%s。" % [amount,RESOURCES.get(e.get("resource",""),"")])
			"restore_ticks":
				var interval := float(e.get("interval",0))
				var ticks := int(e.get("ticks",0))
				var val := float(e.get("value",0))
				lines.append("回复：使用后每%s秒回复%s点%s，共%d次，合计%s点；首次在第%s秒。" % [EffectSystem.number_text(interval),amount,RESOURCES.get(e.get("resource",""),""),ticks,EffectSystem.number_text(val*ticks),EffectSystem.number_text(interval)])
			"cleanse_status": lines.append("净化：清除自身最多%s层%s。" % [amount,str(e.get("status",""))])
			"cleanse_toxin": lines.append("净化：清除当前毒蚀，%s秒内免除毒蚀效果。" % EffectSystem.number_text(float(e.get("duration",0))))
			"resistance": lines.append("增益：受到的%s属性直接伤害减少%s%%，持续%s秒；不减少持续跳伤。" % [ELEMENTS.get(str(e.get("element","")).trim_prefix("base.element."),"无"),EffectSystem.number_text(float(e.get("value",0))*100),EffectSystem.number_text(float(e.get("duration",0)))])
	for prefix: String in status_groups:
		lines.append(prefix + "和".join(status_groups[prefix]) + "。")
	var rule: Dictionary = item.combat.get("equipment_rules",{})
	if rule.get("op") == "attack_bonus" and rule.get("condition") == "target_status": notes.append("攻击前敌方已有%s时，本次伤害提高%s%%。" % [str(rule.get("status","")),EffectSystem.number_text(float(rule.get("ratio",0))*100)])
	if rule.get("op") == "hit_reduce_armor": notes.append("若本次攻击扣除了护甲，额外削减%s点当前护甲。" % EffectSystem.number_text(float(rule.get("power",0))))
	if item.combat.has("activation_threshold"):
		var threshold: Dictionary = item.combat.activation_threshold
		var res_label := str(RESOURCES.get(threshold.get("resource",""),""))
		notes.append("%s不高于%s上限的%d/%d时才发动；否则保持就绪。" % [res_label,res_label,int(threshold.get("numerator",0)),int(threshold.get("denominator",1))])
	if item.combat.has("requires_status"): notes.append("自身有%s时才可使用。" % str(item.combat.requires_status))
	if item.category == "pill" and int(item.combat.get("required_use_realm_order",0)) == 1: notes.append("炼气起可用。")
	if item.combat.get("default_manual",false): notes.append("默认手动使用，可主动开启自动。")
	if not notes.is_empty(): lines.append("特性："+" ".join(notes))
	var seconds := EffectSystem.number_text(item.cooldown_usec/1000000.0)
	if item.category == "pill":
		lines.append("使用：同款最多上阵一叠，每叠最多10份。")
		lines.append("消耗：每次触发消耗1份丹药。")
		lines.append("冷却：%s秒；首份开战就绪，满足使用条件后才消耗并进入冷却。" % seconds)
	else:
		lines.append("消耗：每次触发消耗1件暗器。")
		lines.append("冷却：%s秒。" % seconds)
	return "\n".join(lines)
