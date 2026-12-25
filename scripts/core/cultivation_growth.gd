class_name CultivationGrowth
extends RefCounted

const MAX_EXPERIENCE := 100_000_000_000
const PATH := "res://data/cultivation_growth.json"
const BREAKTHROUGH_RULES_PATH := "res://data/breakthrough_rules.json"
const ELEMENTS := ["metal", "wood", "water", "fire", "earth", "wind", "thunder"]
const RESOURCE_KEYS := ["hp", "stamina", "spirit"]
static var _rules: Dictionary = {}
static var _breakthrough_rules: Dictionary = {}

static func rules() -> Dictionary:
	if _rules.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary: _rules = parsed
	return _rules

static func _first_qi_rule() -> Dictionary:
	if _breakthrough_rules.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BREAKTHROUGH_RULES_PATH))
		if parsed is Dictionary: _breakthrough_rules = parsed
	var first_qi: Variant = _breakthrough_rules.get("first_qi")
	return first_qi if first_qi is Dictionary else {}

static func _realm_definition(realm: int) -> Dictionary:
	var realms: Variant = rules().get("realms")
	if not realms is Array or realm < 0 or realm >= realms.size(): return {}
	var entry: Variant = realms[realm]
	return entry if entry is Dictionary else {}

static func cents(value: float) -> int:
	return floori(maxf(0, value) * 100.0 + 0.50000001)

static func quantize(value: float) -> float:
	return cents(value) / 100.0

static func display(value: float) -> String:
	var tenths := int((cents(value) + 5) / 10)
	return "%d.%d" % [tenths / 10, tenths % 10]

static func initial(realm: int) -> Dictionary:
	var initial_roots: Variant = rules().get("initial_roots", ELEMENTS)
	var roots: Array = initial_roots.duplicate() if initial_roots is Array else ELEMENTS.duplicate()
	return {"version":1, "realm":realm, "layer":1, "progress":0, "roots":roots, "resources":{}, "day_usec":0, "budget":0, "day_paid":false, "breakthrough_serial":0}

static func valid(raw: Variant) -> bool:
	if not raw is Dictionary: return false
	if raw.is_empty(): return true
	for key in ["realm", "layer", "progress", "day_usec", "budget", "breakthrough_serial"]:
		if not raw.has(key) or not WorldCalendar.integer_between(raw[key],0,100000000000): return false
	if raw.get("version") != 1 or raw.realm > 5 or raw.layer < 1 or raw.layer > 10 or raw.day_usec >= 60000000: return false
	if raw.realm==0 and raw.layer!=1: return false
	if raw.has("breakthrough_attempt") and not valid_breakthrough_attempt(raw): return false
	if not WorldCalendar.integer_between(raw.get("experience",0),0,MAX_EXPERIENCE): return false
	if not raw.get("day_paid") is bool or not raw.get("resources") is Dictionary or not raw.get("roots") is Array: return false
	var seen := {}
	for element: Variant in raw.roots:
		if not element is String or element not in ELEMENTS or seen.has(element): return false
		seen[element] = true
	for key: Variant in raw.resources:
		if key not in RESOURCE_KEYS or not WorldCalendar.integer_between(raw.resources[key],0,1000000000): return false
	return int(raw.progress) <= target(raw)

static func valid_breakthrough_attempt(growth: Dictionary) -> bool:
	var attempt: Variant = growth.breakthrough_attempt
	if not attempt is Dictionary: return false
	# JSON numbers are floats; Array membership distinguishes 1.0 from 1.
	# Validate integral versions without accepting fractional or string values.
	if attempt.get("id")!="base.breakthrough.first_qi" or not WorldCalendar.integer_between(attempt.get("version"),1,2): return false
	if attempt.get("phase") not in ["running","paused","failed","succeeded"]: return false
	var rule := _first_qi_rule()
	if rule.is_empty(): return false
	var legacy: bool=attempt.version==1
	var limit := int(rule.max_days)*(60 if legacy else int(rule.day_seconds))*1000000
	if not WorldCalendar.integer_between(attempt.get("elapsed_usec"),0,limit): return false
	var required := cents(100.0 if legacy else float(rule.target))
	if not WorldCalendar.integer_between(attempt.get("progress"),0,required): return false
	if attempt.has("result") and not valid_breakthrough_result(attempt,required): return false
	var history: Variant=attempt.get("recent_gains",[])
	if not history is Array or history.size()>required: return false
	var last_time := 0
	var earned := 0
	for entry: Variant in history:
		if not entry is Dictionary: return false
		if not WorldCalendar.integer_between(entry.get("at_usec"),last_time,int(attempt.elapsed_usec)): return false
		if not WorldCalendar.integer_between(entry.get("amount"),1,required): return false
		last_time=int(entry.at_usec)
		earned+=int(entry.amount)
		if earned>required: return false
	if attempt.phase=="succeeded": return int(growth.realm)>=1 and int(attempt.progress)==required
	if int(growth.realm)!=0: return false
	if attempt.phase=="failed":
		# A timeout resets progress. Only its receipt knows the pre-reset total.
		if attempt.has("result") and earned>int(attempt.result.progress): return false
		return int(attempt.elapsed_usec)==limit and int(attempt.progress)==0
	# Version 1 discards its old window and adopts the higher target on load.
	if not legacy and (int(attempt.progress)>=required or earned>int(attempt.progress)): return false
	return int(attempt.elapsed_usec)<limit

static func valid_breakthrough_result(attempt: Dictionary, required: int) -> bool:
	if attempt.phase not in ["succeeded","failed"]: return false
	var result: Variant=attempt.result
	if not result is Dictionary: return false
	if not WorldCalendar.integer_between(result.get("target"),required,required): return false
	if not WorldCalendar.integer_between(result.get("progress"),0,required): return false
	var chance: Variant=result.get("chance")
	if not (chance is int or chance is float) or not is_finite(float(chance)) or chance<0 or chance>1: return false
	var gains: Variant=result.get("gains")
	if not gains is Dictionary: return false
	for key: String in ["hp","stamina","spirit","cultivation_efficiency_percent"]:
		if not WorldCalendar.integer_between(gains.get(key),0,1000000000): return false
		if attempt.phase=="failed" and gains[key]!=0: return false
	return int(result.progress)==required if attempt.phase=="succeeded" else int(result.progress)<required

# Older v2 settlement rounded both halves of a midnight split independently.
# Repair only that one-tick signature on a parsed file. restore() still checks the entire candidate.
static func repair_saved_deadline(growth: Variant) -> bool:
	if not growth is Dictionary: return false
	var attempt: Variant=growth.get("breakthrough_attempt")
	if not attempt is Dictionary or attempt.get("id")!="base.breakthrough.first_qi" or attempt.get("version")!=2: return false
	if attempt.get("phase") not in ["failed","succeeded"] or not attempt.get("result") is Dictionary: return false
	var rule := _first_qi_rule()
	if rule.is_empty(): return false
	var limit := int(rule.max_days)*int(rule.day_seconds)*1000000
	if not WorldCalendar.integer_between(attempt.get("elapsed_usec"),limit+1,limit+1): return false
	var history: Variant=attempt.get("recent_gains",[])
	if not history is Array: return false
	if not history.is_empty() and history.back() is Dictionary and WorldCalendar.integer_between(history.back().get("at_usec"),limit+1,limit+1):
		history.back().at_usec=limit
	attempt.elapsed_usec=limit
	return true

static func migrate_breakthrough_attempt(growth: Dictionary) -> void:
	var attempt: Dictionary=growth.get("breakthrough_attempt",{})
	if attempt.is_empty(): return
	# Called only after validation. JSON decodes even integral numbers as floats.
	for key: String in ["version","elapsed_usec","progress"]: attempt[key]=int(attempt[key])
	for entry: Dictionary in attempt.get("recent_gains",[]):
		entry.at_usec=int(entry.at_usec)
		entry.amount=int(entry.amount)
	if attempt.has("result"):
		var result: Dictionary=attempt.result
		result.progress=int(result.progress)
		result.target=int(result.target)
		result.chance=float(result.chance)
		for key: String in ["hp","stamina","spirit","cultivation_efficiency_percent"]:
			result.gains[key]=int(result.gains[key])
	if attempt.version!=1 or attempt.phase not in ["running","paused"]: return
	var rule := _first_qi_rule()
	if rule.is_empty(): return
	# Preserve elapsed days and earned points, not the old seconds-per-day rate.
	attempt.elapsed_usec=floori(float(attempt.elapsed_usec)*float(rule.day_seconds)/60.0)
	attempt.version=2
	# Old 60-second samples must not masquerade as income earned in 10 seconds.
	attempt.recent_gains=[]

static func rank_id(growth: Dictionary) -> String:
	var definition := _realm_definition(int(growth.get("realm", -1)))
	return "" if definition.is_empty() else "base.cultivation." + str(definition.id)

# Derive the total from the current stage so loading a save never reapplies bonuses.
static func status_capacity(realm: int, layer: int) -> int:
	if realm <= 0 or _realm_definition(realm).is_empty(): return 0
	var total := (realm - 1) * 10 + clampi(layer, 1, 10)
	for entered in range(1, realm + 1):
		total += int(_realm_definition(entered).status_capacity_breakthrough_bonus)
	return total

# Layers 1–3, 4–6, 7–9 and 10 are the four phases of a cultivated realm.
static func phase_index(layer: int) -> int:
	return floori((clampi(layer, 1, 10) - 1) / 3.0)

# Explicit modifier boundary for future verified pill/effect contributions.
# Values are fractions (0.20 adds twenty percentage points), not multipliers.
static func breakthrough_chance(growth: Dictionary, bonus: float = 0.0) -> float:
	var realm := int(growth.get("realm", -1))
	if realm==0: return 1.0
	var definition := _realm_definition(realm)
	if definition.is_empty(): return 0.0
	return clampf(float(definition.chance)+bonus,0.0,1.0)

static func maxima(growth: Dictionary) -> Dictionary:
	var definition := _realm_definition(int(growth.get("realm", -1)))
	if definition.is_empty(): return {"hp": 0, "stamina": 0, "spirit": 0}
	var layer := clampi(int(growth.get("layer", 1)), 1, 10)
	var result := {}
	for i in 3: result[RESOURCE_KEYS[i]] = int(definition.base[i]) + (layer-1)*int(definition.step[i])
	return result

static func target(growth: Dictionary) -> int:
	var realm := int(growth.get("realm", -1))
	var layer := int(growth.get("layer", 0))
	var definition := _realm_definition(realm)
	if definition.is_empty(): return 0
	if realm == 0 or layer == 10: return cents(float(definition.breakthrough))
	var weights: Variant = rules().get("step_weights")
	if not weights is Array or layer < 1 or layer > weights.size(): return 0
	return cents(float(definition.upgrade) * float(weights[layer-1]))

# Read-only progress from this realm's first layer to its tenth layer.
# Breakthrough preparation is a separate slot, not another small-layer segment.
static func realm_progress(growth: Dictionary) -> Dictionary:
	var realm := int(growth.get("realm", -1))
	if _realm_definition(realm).is_empty():
		return {"current": 0, "required": 0, "thresholds": []}
	if realm == 0:
		var required := target(growth)
		return {"current": clampi(int(growth.get("progress", 0)), 0, required), "required": required, "thresholds": []}
	var current := 0
	var required := 0
	var thresholds: Array[int] = []
	var layer := int(growth.get("layer", 1))
	for step in range(1, 10):
		var amount := target({"realm": realm, "layer": step})
		required += amount
		if step < layer: current += amount
		if step == layer: current += clampi(int(growth.get("progress", 0)), 0, amount)
		if step < 9: thresholds.append(required)
	return {"current": current, "required": required, "thresholds": thresholds}

# Clip before addition so a full ledger cannot block a victory or a quest.
static func experience_credit(growth: Dictionary, amount: int) -> int:
	var current := int(growth.get("experience", 0))
	if amount <= 0 or current < 0 or current >= MAX_EXPERIENCE: return 0
	return mini(amount, MAX_EXPERIENCE - current)

static func award_experience(growth: Dictionary, amount: int) -> int:
	var credited := experience_credit(growth, amount)
	if credited > 0: growth.experience = int(growth.get("experience", 0)) + credited
	return credited

# Both breakthrough flows commit this transition with their successful attempt.
static func advance_realm(growth: Dictionary) -> void:
	var next_realm := int(growth.get("realm", -1)) + 1
	var definition := _realm_definition(next_realm)
	if definition.is_empty(): return
	growth.realm = next_realm
	growth.layer = 1
	growth.progress = 0
	award_experience(growth, int(definition.get("entry_experience", 0)))

# Returns the amount actually credited, including steps crossed this command.
static func award(growth: Dictionary, amount: int) -> int:
	var budget := maxi(0, amount)
	if budget == 0 or _realm_definition(int(growth.get("realm", -1))).is_empty(): return 0
	var left := budget
	var before := maxima(growth)
	while left > 0 and target(growth) > 0:
		var accepted := mini(left, maxi(0, target(growth) - int(growth.get("progress", 0))))
		growth.progress = int(growth.get("progress", 0)) + accepted
		left -= accepted
		if int(growth.progress) < target(growth) or int(growth.realm) == 0 or int(growth.layer) == 10: break
		growth.layer = int(growth.layer)+1
		growth.progress = 0
		award_experience(growth, int(_realm_definition(int(growth.realm)).get("layer_experience", 0)))
	var after := maxima(growth)
	var resources: Variant = growth.get("resources")
	if resources is Dictionary:
		for key: String in resources:
			if after.has(key) and before.has(key):
				resources[key] = int(resources[key]) + (int(after[key])-int(before[key]))*100
	return budget-left

const INVALID_LEARNING_COST := "学习费用配置异常，暂时无法学习。"

static func _valid_learning_fees(fees: Variant, maximum: int) -> bool:
	if not fees is Array or fees.size() != 4: return false
	for fee: Variant in fees:
		# Each spell and its half-price upgrade must both have whole, positive fees.
		if not WorldCalendar.integer_between(fee, 2, maximum) or int(fee) % 2 != 0: return false
	return true

static func combat_learning_cost(stage: int) -> Dictionary:
	if stage < 1 or stage > 8: return {}
	var exp_table: Variant = rules().get("combat_learning_experience")
	var stone_table: Variant = rules().get("combat_learning_stones")
	if not _valid_learning_fees(exp_table, MAX_EXPERIENCE) or not _valid_learning_fees(stone_table, MapLoadoutState.JSON_SAFE_STONES):
		return {}
	var index := (stage - 1) >> 1
	var shift := 1 if stage % 2 == 0 else 0
	return {"experience": int(exp_table[index]) >> shift, "stones": int(stone_table[index]) >> shift}

static func book_target(library: CultivationLibrary, knowledge: CultivationKnowledge, book_id: String) -> int:
	if library == null or knowledge == null or not library.books.has(book_id): return 0
	var book: Dictionary = library.books[book_id]
	var stage := knowledge.level(book_id)
	if stage < 0 or stage >= int(book.max_level): return 0
	var costs: Variant = rules().get("book_costs_%d" % int(book.max_level))
	if not costs is Array or stage >= costs.size(): return 0
	return cents(float(costs[stage]))

static func has_root(roots: Array, element: String) -> bool:
	return element.trim_prefix("base.element.") in roots

static func book_error(growth: Dictionary, library: CultivationLibrary, knowledge: CultivationKnowledge, book_id: String) -> String:
	if library == null or knowledge == null or not library.books.has(book_id): return "未知功法"
	if not knowledge.is_admitted(book_id): return "尚未领悟，请在储物袋中右键点击功法书"
	var book: Dictionary = library.books[book_id]
	var next := knowledge.level(book_id)+1
	if next > int(book.max_level): return "功法已圆满"
	var required := ceili(next/2.0) if int(book.max_level)==8 else next
	return "尚未达到下一重境界" if int(growth.get("realm", 0))<required else ""

# Some old ledgers stored practice beyond the current rank. Settle it only
# after restoring the original paid ranks. Keep any realm-locked remainder.
static func settle_practice(library: CultivationLibrary, knowledge: CultivationKnowledge, realm: int) -> void:
	for id: String in knowledge.practice:
		if knowledge.practice_value(id) > 0:
			_settle_book(library, knowledge, id, realm)

static func _settle_book(library: CultivationLibrary, knowledge: CultivationKnowledge, id: String, realm: int) -> void:
	var accumulated := cents(knowledge.practice_value(id))
	var required := book_target(library, knowledge, id)
	if accumulated < required: return
	# Surplus can cover later ranks but never more than this whole book.
	var maximum := int(library.books[id].max_level)
	var costs: Array = rules().get("book_costs_%d" % maximum, [])
	var remaining := 0
	for index in range(knowledge.level(id), costs.size()):
		remaining += cents(costs[index])
	if accumulated > remaining and costs.size() == maximum:
		accumulated = remaining
		knowledge.practice[id] = accumulated / 100.0
	while required > 0 and accumulated >= required:
		if not book_error({"realm": realm}, library, knowledge, id).is_empty(): return
		accumulated -= required
		knowledge.practice[id] = accumulated / 100.0
		if not knowledge.complete_stage(library, id, knowledge.level(id) + 1, realm):
			knowledge.practice[id] = (accumulated + required) / 100.0
			return
		required = book_target(library, knowledge, id)

static func award_book(growth: Dictionary, library: CultivationLibrary, knowledge: CultivationKnowledge, book_id: String, amount: int) -> int:
	var budget := maxi(0, amount)
	if budget == 0 or library == null or knowledge == null: return 0
	if not library.books.has(book_id) or not CultivationKnowledge.valid_practice(knowledge.practice.get(book_id, 0)): return 0
	if knowledge.practice_value(book_id) > 0:
		_settle_book(library, knowledge, book_id, int(growth.get("realm", 0)))
	var left := budget
	var leveled := false
	while left > 0 and book_error(growth,library,knowledge,book_id).is_empty():
		var required := book_target(library,knowledge,book_id)
		if required <= 0: break
		var current := cents(knowledge.practice_value(book_id))
		var accepted := mini(left,maxi(0,required-current))
		left -= accepted
		current += accepted
		knowledge.practice[book_id] = current/100.0
		if current < required: break
		var previous_practice: float = knowledge.practice[book_id]
		knowledge.practice[book_id] = 0.0
		if not knowledge.complete_stage(library,book_id,knowledge.level(book_id)+1,int(growth.get("realm", 0))):
			knowledge.practice[book_id] = previous_practice
			break
		leveled = true
	if budget != left and (not leveled or knowledge.practice_value(book_id) > 0.0):
		knowledge.changed.emit()
	return budget-left
