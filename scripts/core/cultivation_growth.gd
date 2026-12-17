class_name CultivationGrowth
extends RefCounted

const PATH := "res://data/cultivation_growth.json"
const ELEMENTS := ["metal", "wood", "water", "fire", "earth", "wind", "thunder"]
const RESOURCE_KEYS := ["hp", "stamina", "spirit"]
static var _rules: Dictionary = {}

static func rules() -> Dictionary:
	if _rules.is_empty(): _rules = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _rules

static func cents(value: float) -> int:
	return floori(maxf(0, value) * 100.0 + 0.50000001)

static func quantize(value: float) -> float:
	return cents(value) / 100.0

static func display(value: float) -> String:
	var tenths := int((cents(value) + 5) / 10)
	return "%d.%d" % [tenths / 10, tenths % 10]

static func initial(realm: int) -> Dictionary:
	return {"version":1, "realm":realm, "layer":1, "progress":0, "roots":rules().initial_roots.duplicate(), "resources":{}, "day_usec":0, "budget":0, "day_paid":false, "breakthrough_serial":0}

static func valid(raw: Variant) -> bool:
	if not raw is Dictionary: return false
	if raw.is_empty(): return true
	for key in ["realm", "layer", "progress", "day_usec", "budget", "breakthrough_serial"]:
		if not raw.has(key) or not WorldCalendar.integer_between(raw[key],0,100000000000): return false
	if raw.get("version") != 1 or raw.realm > 5 or raw.layer < 1 or raw.layer > 10 or raw.day_usec >= 60000000: return false
	if raw.realm==0 and raw.layer!=1: return false
	if raw.has("breakthrough_attempt") and not valid_breakthrough_attempt(raw): return false
	if not WorldCalendar.integer_between(raw.get("experience",0),0,100000000000): return false
	if not raw.get("day_paid") is bool or not raw.get("resources") is Dictionary or not raw.get("roots") is Array: return false
	var seen := {}
	for element: Variant in raw.roots:
		if element not in ELEMENTS or seen.has(element): return false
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
	var rule: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/breakthrough_rules.json")).first_qi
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
	if attempt.phase=="failed": return int(attempt.elapsed_usec)==limit and int(attempt.progress)==0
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
	var rule: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/breakthrough_rules.json")).first_qi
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
	if attempt.is_empty() or attempt.version!=1 or attempt.phase not in ["running","paused"]: return
	var rule: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/breakthrough_rules.json")).first_qi
	# Preserve elapsed days and earned points, not the old seconds-per-day rate.
	attempt.elapsed_usec=floori(float(attempt.elapsed_usec)*float(rule.day_seconds)/60.0)
	attempt.version=2
	# Old 60-second samples must not masquerade as income earned in 10 seconds.
	attempt.recent_gains=[]

static func rank_id(growth: Dictionary) -> String:
	return "base.cultivation." + str(rules().realms[int(growth.realm)].id)

# Layers 1–3, 4–6, 7–9 and 10 are the four phases of a cultivated realm.
static func phase_index(layer: int) -> int:
	return floori((clampi(layer, 1, 10) - 1) / 3.0)

# Explicit modifier boundary for future verified pill/effect contributions.
# Values are fractions (0.20 adds twenty percentage points), not multipliers.
static func breakthrough_chance(growth: Dictionary, bonus: float = 0.0) -> float:
	if int(growth.realm)==0: return 1.0
	return clampf(float(rules().realms[int(growth.realm)].chance)+bonus,0.0,1.0)

static func maxima(growth: Dictionary) -> Dictionary:
	var definition: Dictionary = rules().realms[int(growth.realm)]
	var result := {}
	for i in 3: result[RESOURCE_KEYS[i]] = int(definition.base[i]) + (int(growth.layer)-1)*int(definition.step[i])
	return result

static func target(growth: Dictionary) -> int:
	var realm := int(growth.realm)
	var layer := int(growth.layer)
	var definition: Dictionary = rules().realms[realm]
	if realm == 0 or layer == 10: return cents(float(definition.breakthrough))
	return cents(float(definition.upgrade) * float(rules().step_weights[layer-1]))

# Read-only progress from this realm's first layer to its tenth layer.
# Breakthrough preparation is a separate slot, not another small-layer segment.
static func realm_progress(growth: Dictionary) -> Dictionary:
	if int(growth.realm) == 0:
		var required := target(growth)
		return {"current": clampi(int(growth.progress), 0, required), "required": required, "thresholds": []}
	var current := 0
	var required := 0
	var thresholds: Array[int] = []
	var layer := int(growth.layer)
	for step in range(1, 10):
		var amount := target({"realm": growth.realm, "layer": step})
		required += amount
		if step < layer: current += amount
		if step == layer: current += clampi(int(growth.progress), 0, amount)
		if step < 9: thresholds.append(required)
	return {"current": current, "required": required, "thresholds": thresholds}

# Both breakthrough flows commit this transition with their successful attempt.
static func advance_realm(growth: Dictionary) -> void:
	growth.realm = int(growth.realm) + 1
	growth.layer = 1
	growth.progress = 0
	var reward := int(rules().realms[int(growth.realm)].get("entry_experience", 0))
	if reward > 0: growth.experience = int(growth.get("experience", 0)) + reward

# Returns the amount actually credited, including steps crossed this command.
static func award(growth: Dictionary, amount: int) -> int:
	var left := maxi(0, amount)
	var before := maxima(growth)
	while left > 0 and target(growth) > 0:
		var accepted := mini(left, target(growth) - int(growth.progress))
		growth.progress = int(growth.progress) + accepted
		left -= accepted
		if int(growth.progress) < target(growth) or int(growth.realm) == 0 or int(growth.layer) == 10: break
		growth.layer = int(growth.layer)+1
		growth.progress = 0
		var reward := int(rules().realms[int(growth.realm)].get("layer_experience", 0))
		if reward > 0: growth.experience = int(growth.get("experience", 0)) + reward
	var after := maxima(growth)
	for key: String in growth.resources:
		growth.resources[key] = int(growth.resources[key]) + (int(after[key])-int(before[key]))*100
	return amount-left

static func book_target(library: CultivationLibrary, knowledge: CultivationKnowledge, book_id: String) -> int:
	if not library.books.has(book_id): return 0
	var book: Dictionary = library.books[book_id]
	var stage := knowledge.level(book_id)
	if stage >= int(book.max_level): return 0
	return cents(float(rules()["book_costs_%d" % int(book.max_level)][stage]))

static func book_error(growth: Dictionary, library: CultivationLibrary, knowledge: CultivationKnowledge, book_id: String) -> String:
	if not library.books.has(book_id): return "未知功法"
	if not knowledge.is_admitted(book_id): return "尚未领悟，请在储物袋中右键点击功法书"
	var book: Dictionary = library.books[book_id]
	if str(book.element).trim_prefix("base.element.") not in growth.roots: return "缺少对应灵根"
	var next := knowledge.level(book_id)+1
	if next > int(book.max_level): return "功法已圆满"
	var required := ceili(next/2.0) if int(book.max_level)==8 else next
	return "尚未达到下一重境界" if int(growth.realm)<required else ""

static func award_book(growth: Dictionary, library: CultivationLibrary, knowledge: CultivationKnowledge, book_id: String, amount: int) -> int:
	var left := amount
	while left > 0 and book_error(growth,library,knowledge,book_id).is_empty():
		var required := book_target(library,knowledge,book_id)
		var current := cents(knowledge.practice_value(book_id))
		var accepted := mini(left,maxi(0,required-current))
		left -= accepted
		current += accepted
		knowledge.practice[book_id] = current/100.0
		if current < required: break
		if not knowledge.record_achievement(library,book_id,knowledge.level(book_id)+1,int(growth.realm)): break
		knowledge.practice[book_id] = 0.0
	if amount != left: knowledge.changed.emit()
	return amount-left
