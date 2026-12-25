extends RefCounted
## Short, transient board readout. Never treat a positional forecast as a combat proc.
const Bonuses = preload("res://scripts/map/map_buff_bonuses.gd")
const SIDE := {"up":"上方", "down":"下方", "left":"左侧", "right":"右侧"}

static func blocked(bag: InventoryState, item: ItemData, entry: Dictionary, cell: Vector2i, from_board: bool) -> String:
	if bag.locked: return "当前阵盘无法调整"
	var area := Rect2i(cell, item.grid_size)
	if not Rect2i(Vector2i.ZERO, bag.grid_size).encloses(area): return "超出阵盘边界"
	var other := ""
	for row: Dictionary in bag.get_instances():
		if row.instance_id == entry.instance_id: continue
		if area.intersects(Rect2i(row.cell, bag.instance_size(row.instance_id))):
			if not other.is_empty(): return "不能同时替换多件物品"
			other = row.instance_id
	if from_board: return "盘内交换需完整重合，且占格相同"
	var reason := bag.quality_error(item, other)
	if not reason.is_empty(): return reason
	if item.is_consumable():
		var stack := bag.matching_stack(item.id, EquipmentEnhancement.level(entry))
		var units := 0 if stack.is_empty() else int(bag.get_instance(stack).units.size())
		if units + entry.units.size() > 10: return "每叠最多放置 10 件"
	if not other.is_empty() and bag.returnable_count(other) < bag.get_instance(other).units.size():
		return "已开启的丹药无法换下"
	if item.armor_slot == "头具": return "只能装备一件头具"
	return "此处无法放置该物品"

static func _totals(snapshot: Dictionary) -> Dictionary:
	var records := []
	for row: Dictionary in snapshot.rows.values():
		var item: ItemData = row.item
		records.append({"id":item.id, "armor_capacity":item.armor_capacity, "barrier_capacity":item.barrier_capacity, "equipment_rules":row.rule})
	var result := Bonuses.sum_sources({}, {}, records)
	result.armor += snapshot.bonus.capacity
	result.shield += snapshot.bonus.barrier_capacity
	return result

static func _change(label: String, old: float, value: float, suffix := "") -> String:
	var current := EffectSystem.number_text(value) + suffix
	if is_equal_approx(old, value): return label + " " + current
	return label + " " + EffectSystem.number_text(old) + suffix + " → " + current

static func _capacity(before: Dictionary, now: Dictionary) -> String:
	var a := _totals(before)
	var b := _totals(now)
	var parts := PackedStringArray()
	for key: String in ["armor", "shield"]:
		if a[key] == b[key]: continue
		var bonus := "capacity" if key == "armor" else "barrier_capacity"
		var delta := int(now.bonus[bonus] - before.bonus[bonus])
		var line := _change("护甲上限" if key == "armor" else "灵盾上限", a[key], b[key])
		if delta != 0 and b[key] - a[key] != delta:
			line += "（联动%+d）" % delta
		parts.append(line)
	return " · ".join(parts)

static func _amount(row: Dictionary) -> float:
	if row.is_empty(): return 0
	var item: ItemData = row.item
	var factor := mini(row.count, row.limit)
	match row.kind:
		"edge", "adjacent_artifacts": return row.rule.ratio * 100 * factor
		"target_accuracy": return row.rule.power * 100 * factor
		"corner", "above_armor", "adjacent_element":
			for effect: Dictionary in item.effects:
				if effect.effect in ["restore_armor", "restore_instant", "barrier"]:
					return float(effect.value) + row.rule.power * factor
	return 0

static func _detail(row: Dictionary, old: Dictionary, now: Dictionary) -> String:
	var item: ItemData = row.item
	var name := item.display_name
	var target := ""
	if not row.targets.is_empty(): target = now.rows[row.targets[0]].item.display_name
	var side := String(SIDE.get(row.direction, ""))
	var amount := _amount(row)
	var previous := _amount(old)
	if old.is_empty() and row.kind in ["corner", "above_armor", "adjacent_element"]:
		previous = amount - mini(row.count, row.limit) * float(row.rule.power)
	match row.kind:
		"pair":
			if not row.active: return name + " · 需与" + row.partner_name + "同阵"
			return name + "与" + target + "同阵生效"
		"set":
			if row.active: return name + "已成套"
			if item.combat.has("link_any_slots"):
				return "%s · 已贴合 %d/%d 种部位，重复只算一次" % [name, row.count, row.limit]
			var missing := PackedStringArray()
			if not row.slots.has("护具·臂"): missing.append("护臂")
			if not row.slots.has("护具·腿"): missing.append("护腿")
			return name + " · " + "、".join(missing) + "需贴边，斜角无效"
		"corner":
			return ("角位生效" if row.active else "需放在阵盘四角") + " · " + _change("每次护甲", previous, amount)
		"edge":
			return ("已贴边" if row.active else "需贴阵盘边缘") + " · " + _change("伤害加成", previous, amount, "%")
		"above_armor", "target_accuracy", "training_support":
			var required := "防具" if row.kind == "above_armor" else "武器"
			if row.kind == "training_support": required = "耗体武器" if row.rule.target_category == "weapon" else "耗灵法术"
			var position := side + ("紧贴" + target if row.active else "需紧贴" + required)
			if row.kind == "above_armor": return position + " · " + _change("每次灵盾", previous, amount)
			if row.kind == "target_accuracy": return position + " · " + _change("命中加成", previous, amount, " 个百分点")
			var costs := PackedStringArray()
			if row.rule.power > 0: costs.append("体力" + EffectSystem.number_text(row.rule.power))
			if row.rule.secondary > 0: costs.append("灵力" + EffectSystem.number_text(row.rule.secondary))
			return position + " · 仅修炼或突破" + ("，满足条件时额外消耗" + "、".join(costs) if row.active else "")
		"adjacent_artifacts", "adjacent_element":
			var bow: bool = row.kind == "adjacent_artifacts"
			var kind := "法器" if bow else String(row.element_name) + "属性器具"
			var count := "相邻%s %d 件，最多计 %d 件" % [kind, row.count, row.limit]
			return count + " · " + (_change("出手时最高加成", previous, amount, "%") if bow else _change("预计回复气血", previous, amount))
	return ""

static func describe(before: Dictionary, now: Dictionary, related: Array, focus: String) -> String:
	var changes := PackedStringArray()
	var primary := ""
	var fallback := ""
	for prior: Dictionary in before.rows.values():
		if not prior.active: continue
		var current: Dictionary = now.rows.get(prior.id, {})
		if current.get("active", false): continue
		var name: String = prior.item.display_name
		if prior.kind == "set": changes.append(name + "拆套")
		elif prior.kind == "pair": changes.append(name + "同阵解除")
		elif current.is_empty(): changes.append(name + "联动解除")
	for row: Dictionary in related:
		var old: Dictionary = before.rows.get(row.id, {})
		var detail := _detail(row, old, now)
		if row.kind in ["set", "pair"]:
			if row.active and not old.get("active", false): changes.append(detail)
			elif row.active and primary.is_empty(): primary = detail
			elif fallback.is_empty(): fallback = detail
			continue
		if row.id != focus: detail = row.item.display_name + " · " + detail
		if row.active != old.get("active", false) or row.count != old.get("count", 0):
			if primary.is_empty(): primary = detail
		elif primary.is_empty() and row.active: primary = detail
		elif fallback.is_empty(): fallback = detail
	var capacity := _capacity(before, now) if not is_same(before, now) else ""
	if not primary.is_empty() and (changes.is_empty() or capacity.is_empty()): changes.append(primary)
	if not capacity.is_empty(): changes.append(capacity)
	if changes.is_empty(): return fallback
	return " · ".join(changes)
