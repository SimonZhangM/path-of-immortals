extends RefCounted
## Data-driven monthly exchanges. Existing reward receipts persist month and choice.
const RECEIPT_ERROR := "本月谢礼记录不符，不能重复交付。请核对存档。"
static var entries: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/tudimiao_mutual_aid.json"))

static func month(state: MapLoadoutState) -> int:
	return WorldCalendar.current_day(state.calendar) / 30

static func receipt_id(entry: Dictionary, batch: int) -> String:
	return "base.map_reward.tudimiao.%d.%s" % [batch, entry.id.get_slice(".", 2)]

static func available_units(state: MapLoadoutState, item_id: String) -> Array[String]:
	var result: Array[String] = []
	if state.is_key_item(item_id): return result
	for stack: Dictionary in state.storage.entries():
		if stack.item_id == item_id:
			for unit: Dictionary in stack.units: result.append(unit.id)
	result.sort()
	return result

static func view(state: MapLoadoutState, index: int, choice: int) -> Dictionary:
	var entry: Dictionary = entries[index].duplicate(true)
	var receipt: Dictionary = state.granted_rewards.get(receipt_id(entry, month(state)), {})
	entry.completed = not receipt.is_empty()
	entry.choice = -1 if entry.completed else choice
	entry.eligible = not entry.completed and choice >= 0 and choice < entry.rewards.size() and not state.inventory.locked
	entry.month = month(state)
	for row: Dictionary in entry.requirements:
		row.record = state.records[row.item_id]
		row.owned = available_units(state, row.item_id).size()
		row.satisfied = row.owned >= int(row.quantity)
		entry.eligible = entry.eligible and row.satisfied
	for i in entry.rewards.size():
		var row: Dictionary = entry.rewards[i]
		row.record = state.records[row.item_id]
		if entry.completed and MapLoadoutState.receipt_matches(receipt, row): entry.choice = i
	entry.receipt_conflict = entry.completed and entry.choice < 0
	return entry

static func deliver(state: MapLoadoutState, path: String, index: int, choice: int, batch: int) -> Dictionary:
	if index < 0 or index >= entries.size(): return {"error": "互济条目无效。"}
	if batch != month(state): return {"error": "已到新月份，请重新选择谢礼。"}
	var entry := view(state, index, choice)
	if entry.receipt_conflict: return {"error": RECEIPT_ERROR}
	if not entry.eligible: return {"error": "请备齐物资并选择一份谢礼；本月已交付的不能重复领取。"}
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return {"error": prepared.error}
	var next: MapLoadoutState = prepared.state
	next.storage_capacity_rules = state.storage_capacity_rules.duplicate(true)
	var snapshot := next.snapshot()
	var changes: Array[Dictionary] = []
	for row: Dictionary in entry.requirements:
		var units := available_units(next, row.item_id)
		for i in int(row.quantity):
			snapshot.owned_units.erase(units[i])
			snapshot.unit_enhancements.erase(units[i])
		var record: Dictionary = row.record.duplicate(true)
		record.quantity = -int(row.quantity)
		changes.append(record)
	var error := next.restore(snapshot)
	if not error.is_empty(): return {"error": error}
	var reward: Dictionary = entry.rewards[choice]
	error = next.add_reward({"id": receipt_id(entry, batch), "item_id": reward.item_id, "quantity": reward.quantity})
	if not error.is_empty(): return {"error": error}
	MapLoadoutState.Achievements.add_kind(next, "aid_months", str(batch))
	error = MapLoadoutStore.save(next, path)
	if not error.is_empty(): return {"error": error}
	error = state.restore(next.snapshot())
	if not error.is_empty(): return {"error": error}
	preload("res://scripts/entry/save_checkpoints.gd").after_action(next, path, "tudimiao_mutual_aid")
	var received: Dictionary = reward.record.duplicate(true)
	received.quantity = int(reward.quantity)
	changes.append(received)
	return {"error": "", "changes": changes}
