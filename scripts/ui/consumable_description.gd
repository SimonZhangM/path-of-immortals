extends RefCounted
## One current-data formatter for pills and thrown consumables.
const RESOURCES := {"hp":"气血", "stamina":"体力", "spirit":"灵力"}
const ELEMENTS := {"none":"无", "metal":"金", "wood":"木", "water":"水", "fire":"火", "earth":"土", "wind":"风", "thunder":"雷"}

static func describe(item: ItemData) -> String:
	var lines: Array[String] = []
	var notes: Array[String] = []
	for e: Dictionary in item.effects:
		var amount := EffectSystem.number_text(float(e.get("value",0)))
		match e.effect:
			"damage": lines.append("攻击：对敌方造成%s点%s属性%s伤害。" % [amount,ELEMENTS.get(item.element.trim_prefix("base.element."),"无"),e.damage_type])
			"apply_status":
				var target: String = "自身" if e.target == "self" else "敌方"
				var gate: String = {"always":"触发时", "hit":"命中且未被完整抵挡后", "hp_damage":"实际伤及气血后"}[e.gate]
				lines.append("%s：%s对%s施加%s层%s。" % ["增益" if T01Definition.is_buff(e.status) else "减益",gate,target,amount,e.status])
			"restore_instant": lines.append("回复：立即回复%s点%s。" % [amount,RESOURCES[e.resource]])
			"restore_ticks": lines.append("回复：使用后每%s秒回复%s点%s，共%d次，合计%s点；首次在第%s秒。" % [EffectSystem.number_text(e.interval),amount,RESOURCES[e.resource],e.ticks,EffectSystem.number_text(e.value*e.ticks),EffectSystem.number_text(e.interval)])
			"cleanse_status": lines.append("净化：清除自身最多%s层%s。" % [amount,e.status])
			"cleanse_toxin": lines.append("净化：清除当前毒蚀，%s秒内免除毒蚀效果。" % EffectSystem.number_text(e.duration))
			"resistance": lines.append("增益：受到的%s属性直接伤害减少%s%%，持续%s秒；不减少持续跳伤。" % [ELEMENTS[e.element.trim_prefix("base.element.")],EffectSystem.number_text(e.value*100),EffectSystem.number_text(e.duration)])
	var rule: Dictionary = item.combat.get("equipment_rules",{})
	if rule.get("op") == "attack_bonus" and rule.get("condition") == "target_status": notes.append("发动前敌方有%s时，本次伤害提高%s%%。" % [rule.status,EffectSystem.number_text(rule.ratio*100)])
	if rule.get("op") == "hit_reduce_armor": notes.append("本次实际扣除护甲后，再削减%s点当前护甲，不降低护甲上限。" % EffectSystem.number_text(rule.power))
	lines.append("消耗：每次触发消耗1份丹药。" if item.category=="pill" else "消耗：每次触发消耗1件暗器，不消耗体力或灵力。")
	if item.category == "throwable": notes.append("基础命中90%，不进行普通暴击判定。")
	if item.combat.has("activation_threshold"):
		var threshold: Dictionary = item.combat.activation_threshold
		notes.append("%s不高于%s上限的%d/%d时才发动；否则保持就绪。" % [RESOURCES[threshold.resource],RESOURCES[threshold.resource],threshold.numerator,threshold.denominator])
	if item.combat.has("requires_status"): notes.append("自身有%s时才可使用。" % item.combat.requires_status)
	if int(item.combat.get("required_use_realm_order",0)) == 1: notes.append("炼气起可用。")
	if item.combat.get("default_manual",false): notes.append("默认手动使用，可主动开启自动。")
	if not notes.is_empty(): lines.append("特性："+" ".join(notes))
	lines.append("使用：同款最多上阵一叠，每叠最多10份。")
	lines.append("冷却：%s秒；%s" % [EffectSystem.number_text(item.cooldown_usec/1000000.0),"首份开战就绪，满足使用条件后才消耗并进入冷却。" if item.category=="pill" else "首轮也需等待完整冷却。"])
	return "\n".join(lines)
