class_name CultivationKnowledge
extends RefCounted
signal changed

# A completed stage and its paid spell or branch are separate records.
var learned: Dictionary = {}
var practice: Dictionary = {}
var primary_book_id := ""
var error := ""

func is_admitted(book_id: String) -> bool:
	return learned.get(book_id, {}).get("admitted", false) or level(book_id) > 0 or practice_value(book_id) > 0

func admitted_books(library: CultivationLibrary) -> Dictionary:
	var result := {}
	if library == null: return result
	for id: String in learned.keys() + practice.keys():
		if library.books.has(id) and is_admitted(id): result[id] = 1
	return result

func admit(library: CultivationLibrary, book_id: String) -> bool:
	if not acquire(library, book_id): return false
	if not is_admitted(book_id):
		learned[book_id].admitted = true
		changed.emit()
	return true

func practice_value(book_id: String) -> float:
	return float(practice.get(book_id, 0.0))

# Stay below the point where float spacing exceeds one hundredth, before
# converting a saved value to integer hundredths.
static func valid_practice(amount: Variant) -> bool:
	return (amount is int or amount is float) and is_finite(float(amount)) and amount >= 0 and amount < (1 << 45)

# A designated training site supplies an explicit award. Rates and level
# thresholds are intentionally unset; accumulating progress never grants levels.
func add_site_practice(library: CultivationLibrary, book_id: String, amount: float, site: Dictionary) -> bool:
	if library == null or not library.books.has(book_id): return _reject("未知功法：" + book_id)
	if site.get("type") != "cultivation" or not str(site.get("id", "")).begins_with("base.map_event."): return _reject("只能在指定修炼场所累计修炼度")
	if not is_admitted(book_id): return _reject("功法尚未入门")
	if not is_finite(amount) or amount <= 0 or not valid_practice(practice_value(book_id) + amount): return _reject("修炼度无效")
	practice[book_id] = practice_value(book_id) + amount
	error = ""
	return true

func learned_spells(library: CultivationLibrary) -> Array[String]:
	var result: Array[String] = []
	if library == null: return result
	for spell: Dictionary in library.spells.values():
		if knows_spell(spell): result.append(spell.id)
	return result

func knows_spell(spell: Dictionary) -> bool:
	if not spell.has("book_id") or not spell.has("learned_at_book_level"): return false
	return has_spell_rank(str(spell.book_id), int(spell.learned_at_book_level))

func has_spell_rank(book_id: String, stage: int) -> bool:
	return stage in learned.get(book_id, {}).get("spell_ranks", [])

func learn_spell(library: CultivationLibrary, book_id: String, stage: int) -> bool:
	if library == null or not library.books.has(book_id): return _reject("未知功法：" + book_id)
	if stage not in [1,3,5,7] or stage > level(book_id) or int(library.books[book_id].max_level) != 8:
		return _reject("尚未完成对应法术的修炼")
	if has_spell_rank(book_id, stage): return _reject("该法术已领悟")
	if not learned[book_id].has("spell_ranks") or not learned[book_id].spell_ranks is Array:
		learned[book_id].spell_ranks = []
	learned[book_id].spell_ranks.append(stage)
	error = ""
	changed.emit()
	return true

func level(book_id: String) -> int:
	return int(learned.get(book_id, {}).get("level", 0))

func branch(book_id: String, stage: int) -> String:
	return str(learned.get(book_id, {}).get("branches", {}).get(str(stage), ""))

func acquire(library: CultivationLibrary, book_id: String) -> bool:
	error = ""
	if library == null or not library.books.has(book_id): return _reject("未知功法：" + book_id)
	if not learned.has(book_id): learned[book_id] = {"level":0, "branches":{}}
	if library.books[book_id].max_level == 8 and not learned[book_id].has("spell_ranks"):
		learned[book_id].spell_ranks = []
	return true

# Explicit grants for previews and legacy fixtures include the spell. Normal
# practice only completes a stage, leaving its reward for manual learning.
func record_achievement(library: CultivationLibrary, book_id: String, stage: int, realm: int) -> bool:
	if not complete_stage(library, book_id, stage, realm): return false
	if library.books[book_id].max_level == 8 and stage % 2 == 1:
		return learn_spell(library, book_id, stage)
	return true

func complete_stage(library: CultivationLibrary, book_id: String, stage: int, realm: int) -> bool:
	error = ""
	if library == null or not library.books.has(book_id): return _reject("未知功法：" + book_id)
	var book: Dictionary = library.books[book_id]
	if stage != level(book_id) + 1 or stage > int(book.max_level): return _reject("功法必须逐重达到，不能跳重或降重")
	var required := ceili(stage / 2.0) if book.max_level == 8 else stage
	if realm < required: return _reject("当前境界不能达到这一重")
	acquire(library, book_id)
	learned[book_id].level = stage
	changed.emit()
	return true

func choose(library: CultivationLibrary, book_id: String, stage: int, choice: String) -> bool:
	error = ""
	if library == null: return _reject("功法目录无效")
	choice = library.branch_key(book_id, choice)
	if not library.books.has(book_id) or stage > level(book_id) or stage < 1: return _reject("尚未达到该功法重数")
	if choice not in library.books[book_id].branches.get(str(stage), []): return _reject("该重没有此分支")
	if library.books[book_id].max_level == 8 and not has_spell_rank(book_id, stage - 1): return _reject("请先学习对应法术")
	var unavailable := library.branch_unavailable_reason(book_id, stage, choice)
	if not unavailable.is_empty(): return _reject(unavailable)
	var previous := branch(book_id, stage)
	if not previous.is_empty() and previous != choice: return _reject("已选分支不能直接重选；当前阶段不开放重选或重置")
	learned[book_id].branches[str(stage)] = choice
	changed.emit()
	return true

func snapshot() -> Dictionary:
	return {"version": 1, "learned": learned.duplicate(true), "practice": practice.duplicate(), "primary_book_id": primary_book_id}

func restore(data: Dictionary, library: CultivationLibrary, realm: int) -> bool:
	if library == null: return _reject("功法目录无效")
	if data.get("version") != 1 or not data.get("learned") is Dictionary: return _reject("学习存档格式无效")
	var candidate := CultivationKnowledge.new()
	if not data.get("practice", {}) is Dictionary: return _reject("修炼度存档无效")
	for id: Variant in data.get("practice", {}):
		if not id is String: return _reject("修炼度存档无效")
		var amount: Variant = data.practice[id]
		if not library.books.has(id) or not valid_practice(amount): return _reject("修炼度存档无效")
		candidate.practice[id] = float(amount)
	for id: Variant in data.learned:
		if not id is String or not library.books.has(id): return _reject("学习存档包含未知功法：" + str(id))
		var entry: Variant = data.learned[id]
		if not entry is Dictionary or not ContentRegistry._nonnegative_integer(entry.get("level")) or not entry.get("branches") is Dictionary: return _reject("学习存档条目无效")
		if entry.level > library.books[id].max_level: return _reject("学习存档功法重数越界")
		candidate.acquire(library, id)
		if not entry.get("admitted", false) is bool: return _reject("功法入门记录无效")
		if entry.get("admitted", false): candidate.learned[id].admitted = true
		for stage in range(1, int(entry.level) + 1):
			if not candidate.complete_stage(library, id, stage, realm): return _reject(candidate.error)
		if library.books[id].max_level == 8:
			# Before manual learning, every completed odd rank granted its spell.
			var ranks: Variant = entry.get("spell_ranks", range(1, int(entry.level) + 1, 2))
			if not ranks is Array: return _reject("法术学习记录无效")
			for rank: Variant in ranks:
				if not ContentRegistry._nonnegative_integer(rank) or not candidate.learn_spell(library, id, int(rank)):
					return _reject("法术学习记录无效")
		for stage: Variant in entry.branches:
			if not stage is String or not stage.is_valid_int() or str(int(stage)) != stage or not entry.branches[stage] is String: return _reject("学习分支存档无效")
			var choice: String = library.branch_key(id, entry.branches[stage])
			if int(stage) < 1 or int(stage) > int(entry.level) or choice not in library.books[id].branches.get(stage, []): return _reject("学习分支存档无效")
			# Previously selectable, inactive link branches become pending. Preserve
			# achieved stages and all working choices; loading itself writes no file.
			if not library.branch_unavailable_reason(id, int(stage), choice).is_empty(): continue
			if not candidate.choose(library, id, int(stage), choice): return _reject("学习分支存档无效")
	CultivationGrowth.settle_practice(library, candidate, realm)
	var primary: Variant = data.get("primary_book_id", "")
	if not primary is String or (not primary.is_empty() and not candidate.is_admitted(primary)): return _reject("主修功法记录无效")
	candidate.primary_book_id = primary
	adopt(candidate)
	return true

func adopt(candidate: CultivationKnowledge) -> void:
	if candidate == null: return
	primary_book_id = candidate.primary_book_id
	learned = candidate.learned.duplicate(true)
	practice = candidate.practice.duplicate()
	error = ""
	changed.emit()

func _reject(message: String) -> bool:
	error = message
	return false
