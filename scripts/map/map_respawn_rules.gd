class_name MapRespawnRules
extends RefCounted

const VERSION := 1
const PATH := "res://data/world/respawn_rules.json"
static var _gathering_days := -1
static var _encounter_days := -1

static func encounter_days() -> int:
	if _encounter_days < 0:
		var rules: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		var days: Variant = rules.get("encounter_days") if rules is Dictionary else null
		_encounter_days = int(days) if WorldCalendar.integer_between(days, 1, WorldCalendar.MAX_DAY) else 0
	return _encounter_days

# A deadline is not a playable date. Keep all old dates valid, but allow only
# the actual remaining respawn window to extend beyond the last calendar day.
static func valid_encounter_deadline(value: Variant, today: int) -> bool:
	return WorldCalendar.integer_between(value, 0, maxi(WorldCalendar.MAX_DAY, today + encounter_days()))

static func gathering_days() -> int:
	if _gathering_days < 0:
		var rules: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_gathering_days = int(rules.get("gathering_days",0)) if rules is Dictionary else 0
	return _gathering_days

# Inputs have already passed save validation. Upgrade waiting deadlines once;
# do not close an already available node, or guess an unrecorded death date.
static func migrate(saved_version: Variant, today: int, encounters: Dictionary, chests: Dictionary) -> Dictionary:
	if not WorldCalendar.integer_between(saved_version,0,VERSION): return {"error":"刷新规则存档版本无效。"}
	var result := {"error":"","encounters":encounters.duplicate(true),"chests":chests.duplicate(true)}
	if int(saved_version)==VERSION: return result
	var rules: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not rules is Dictionary or rules.get("version")!=VERSION or not rules.get("legacy_encounter_days") is Dictionary or not rules.get("chest_reward_ids") is Array: return {"error":"刷新规则配置无效。"}
	if not ContentRegistry._positive_integer(rules.get("encounter_days")) or not ContentRegistry._positive_integer(rules.get("chest_days")): return {"error":"刷新周期无效。"}
	for id: String in result.encounters:
		if not rules.legacy_encounter_days.has(id) or int(result.encounters[id])<=today: continue
		var ready := int(result.encounters[id])-int(rules.legacy_encounter_days[id])+int(rules.encounter_days)
		if not valid_encounter_deadline(ready, today): return {"error":"怪物重生日期超出历法范围。"}
		result.encounters[id] = ready
	for id: String in result.chests:
		if id not in rules.chest_reward_ids: continue
		var wait: Dictionary = result.chests[id]
		var ready := int(wait.get("ready_day",today+int(wait.remaining_days)))
		if ready<=today: continue
		ready += int(rules.chest_days)-int(wait.delay_days)
		if not WorldCalendar.integer_between(ready,0,WorldCalendar.MAX_DAY): return {"error":"宝箱重开日期超出历法范围。"}
		wait.ready_day = ready
		wait.delay_days = int(rules.chest_days)
		wait.remaining_days = maxi(0,ready-today)
	return result
