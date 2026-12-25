extends RefCounted
## Story-domain catalog and completion receipts. Independent of widgets and wall time.
const DATA := "res://data/maps/tudimiao_chronicles.json"
static var _catalog: Array = []
static var _starting_age := -1

static func catalog() -> Array:
	if _catalog.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if parsed is Array: _catalog = parsed
	return _catalog

static func _starting_age_value() -> int:
	if _starting_age < 0:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))
		_starting_age = int(parsed.get("age", 0)) if parsed is Dictionary else 0
	return _starting_age

static func entries(quests: Dictionary, narrative: Dictionary, granted_rewards: Dictionary = {}, calendar: Dictionary = {}) -> Array:
	var result: Array = []
	for record: Dictionary in catalog():
		if not _eligible(record, quests, narrative): continue
		var entry := record.duplicate(true)
		entry.summary = _summary(record, granted_rewards)
		var receipt: Dictionary = narrative.get("chronicles", {}).get(record.id, {})
		if _plausible_age(receipt, calendar):
			entry.completed_age = int(receipt.age)
			entry.completed_day = int(receipt.completed_day)
		result.append(entry)
	return result

# Keep legacy dates read-only. Without a calendar the absolute day still bounds age.
static func _plausible_age(receipt: Dictionary, calendar: Dictionary) -> bool:
	if receipt.is_empty(): return false
	var elapsed := int(receipt.completed_day) - int(calendar.get("start_day", 0))
	var initial := _starting_age_value()
	return elapsed >= 0 and initial <= int(receipt.age) and int(receipt.age) <= initial + elapsed / WorldCalendar.DAYS_PER_YEAR

static func _summary(record: Dictionary, granted_rewards: Dictionary) -> String:
	var gifts: Variant = record.get("summary_with_gifts")
	if not gifts is Dictionary: return record.summary
	var receipts: Variant = gifts.get("requires_receipts", [])
	var text: Variant = gifts.get("text")
	if not receipts is Array or receipts.is_empty() or not granted_rewards.has_all(receipts):
		return record.summary
	var book: Dictionary = RiverQuest.data.scenes.gift_book.reward
	var board: Dictionary = RiverQuest.data.scenes.gift_board.reward
	var guide: Dictionary = HomecomingQuest.data.scenes.guidance.reward
	var rewards := {book.id: book, board.id: board, guide.id: guide}
	for id in receipts:
		if not rewards.has(id) or not MapLoadoutState.receipt_matches(granted_rewards[id], rewards[id]):
			return record.summary
	return text if text is String and not text.strip_edges().is_empty() else record.summary

static func _eligible(record: Dictionary, quests: Dictionary, narrative: Dictionary) -> bool:
	if record.get("requires", []).is_empty(): return false
	for condition: Dictionary in record.requires:
		if not _matches(condition, quests, narrative): return false
	return true

static func _matches(condition: Dictionary, quests: Dictionary, narrative: Dictionary) -> bool:
	if condition.source == "flag":
		return narrative.get("flags", {}).get(condition.id, false) == true
	var state: Dictionary
	match condition.source:
		"quest": state = quests.get(condition.id, {})
		"npc": state = narrative.get("npcs", {}).get(condition.id, {})
		_: return false
	for step: String in condition.get("done", []):
		if step not in state.get("done", []): return false
	return not condition.get("done", []).is_empty()

static func record_new(before_quests: Dictionary, before_narrative: Dictionary, quests: Dictionary, narrative: Dictionary, calendar: Dictionary) -> void:
	# Called only on a transaction candidate, never on load or when reading the page.
	for record: Dictionary in catalog():
		if narrative.get("chronicles", {}).has(record.id): continue
		if _eligible(record, before_quests, before_narrative) or not _eligible(record, quests, narrative): continue
		var age: int = _starting_age_value() + int(calendar.get("elapsed_days", 0)) / WorldCalendar.DAYS_PER_YEAR
		var current_day := WorldCalendar.current_day(calendar) if calendar.has("start_day") else int(calendar.get("elapsed_days", 0))
		if not narrative.has("chronicles"): narrative.chronicles = {}
		narrative.chronicles[record.id] = {"completed_day": current_day, "age": age}

static func valid_receipts(value: Variant, calendar: Dictionary = {}) -> bool:
	if not value is Dictionary: return false
	var ids: Array = []
	for record: Dictionary in catalog(): ids.append(record.id)
	for id: Variant in value:
		if id not in ids or not value[id] is Dictionary: return false
		var receipt: Dictionary = value[id]
		if not WorldCalendar.integer_between(receipt.get("completed_day"), 0, WorldCalendar.MAX_DAY): return false
		if not WorldCalendar.integer_between(receipt.get("age"), 0, WorldCalendar.MAX_DAY): return false
		if not calendar.is_empty():
			var start_day := int(calendar.get("start_day", 0))
			var current_day := WorldCalendar.current_day(calendar) if calendar.has("start_day") else int(calendar.get("elapsed_days", 0))
			if receipt.completed_day < start_day or receipt.completed_day > current_day: return false
	return true
