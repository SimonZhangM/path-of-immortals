extends RefCounted
## Character-scoped, data-driven achievement ledger. No UI or clock dependencies.
const PATH := "res://data/achievements/catalog.json"
const COUNTERS := ["kills", "flawless_kills", "herbs", "minerals", "training_usec", "playtime_ms", "alchemy_pills"]
const SETS := ["enemy_kinds", "enhanced_kinds", "strong_enemies", "dungeons", "volumes", "quick_ape", "brewed_kinds", "aid_months"]
const ROCK_APE := "base.enemy.yanbilingyuan"
const APE_FRUIT := "base.organ.yanbilingyuan_shanlingguo"
const FRUIT_DROP := "base.material.yanbilingyuan_shanlingguo"
const BONUSES := ["hp_flat", "stamina_flat", "spirit_flat", "resource_bp", "cultivation_bp", "experience_bp", "damage_bp", "crit_bp", "evasion_bp", "alchemy_bp", "hp_regen_bp", "stamina_regen_bp", "spirit_regen_bp"]
const LEDGER_VERSION := 2
# Frozen v1 omission list. Future additions must not reinterpret old receipts.
const V1_MISSING_ENEMIES := [
	"base.enemy.jinsuilinghuang", "base.enemy.xianlinglingdiao",
	"base.enemy.libeilingxie", "base.enemy.shouheweng",
	"base.enemy.yineqiaojia", "base.enemy.taiyilinge",
	"base.enemy.zhaoyinglingbang", "base.enemy.tieeyanhuan",
]
const LIMIT := 9000000000000000
static var _data: Dictionary = {}

static func _read_catalog() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return parsed if parsed is Dictionary else {}

static func catalog() -> Dictionary:
	if _data.is_empty(): _data = _read_catalog()
	return _data

static func refresh_for_registry(registry: ContentRegistry) -> String:
	# A battle reloads enemy files even when its parent map is still running.
	# Publish the matching catalog only after it passes every registry check.
	var fresh := _read_catalog()
	var error := registry_error(registry, fresh)
	if error.is_empty(): _data = fresh
	return error

static func enemy_species(enemy_id: String) -> String:
	return catalog().enemy_rules.get(enemy_id, {}).get("species", enemy_id)

static func integer(v: Variant, maximum := LIMIT) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and v >= 0 and v <= maximum and float(v) == floorf(float(v))

static func validation_error(data: Dictionary = catalog()) -> String:
	if data.get("version") != 1 or not data.get("entries") is Array: return "成就目录格式无效。"
	var ids := {}
	for row: Variant in data.entries:
		if not row is Dictionary or not row.get("id") is String or not row.id.begins_with("base.achievement.") or ids.has(row.id): return "成就ID无效或重复。"
		ids[row.id] = true
		if not row.get("title") is String or row.title.is_empty() or row.get("category") not in ["修行","功法","战斗","百业","游历","人物","传奇"]: return "成就标题或分类无效。"
		if not row.get("preview",false) is bool: return "成就预览标记无效。"
		if row.get("preview",false) and (not row.get("preview_hint") is String or row.preview_hint.is_empty()): return "成就预览说明缺失。"
		if row.get("metric") not in COUNTERS + SETS + ["realm","depth","mastery","trial","river","prologue"] or not row.get("tiers") is Array or row.tiers.is_empty(): return "成就统计条件无效。"
		var previous := 0
		for tier: Variant in row.tiers:
			if not tier is Dictionary or not tier.get("id") is String or not tier.id.begins_with(row.id+".") or ids.has(tier.id): return "成就分档ID无效或重复。"
			ids[tier.id] = true
			if not integer(tier.get("target")) or tier.target <= previous or not tier.get("available") is bool or not tier.get("reward") is Dictionary or tier.reward.is_empty(): return "成就分档条件无效。"
			previous = int(tier.target)
			for key: Variant in tier.reward:
				if key not in BONUSES or not integer(tier.reward[key],100000) or tier.reward[key] <= 0: return "成就奖励无效。"
	if not data.get("book_ids") is Array or data.book_ids.is_empty() or not data.get("enemy_rules") is Dictionary: return "成就统计目录缺失。"
	var books := {}
	for id: Variant in data.book_ids:
		if not id is String or not id.begins_with("base.cultivation_book.") or books.has(id): return "成就功法目录无效。"
		books[id]=true
	for id: Variant in data.enemy_rules:
		if not id is String or not data.enemy_rules[id] is Dictionary: return "成就敌人目录无效。"
		var rule: Dictionary=data.enemy_rules[id]
		if not rule.get("counts") is bool or not rule.get("can_attack") is bool or not rule.get("species") is String or rule.species.is_empty(): return "成就敌人统计规则无效。"
	return ""

static func registry_error(registry: ContentRegistry, data: Dictionary = catalog()) -> String:
	var error := validation_error(data)
	if not error.is_empty(): return error
	for id: String in data.book_ids:
		if not registry.library.books.has(id): return "成就引用未知功法："+id
	for id: String in data.enemy_rules:
		if not registry.has_enemy(id): return "成就引用未知敌人："+id
	for id: String in registry.enemy_ids():
		if not data.enemy_rules.has(id): return "敌人缺少成就统计规则："+id
	return ""

static func initial() -> Dictionary:
	var result := {"version":LEDGER_VERSION,"counters":{},"sets":{},"unlocked":{},"advanced":{},"receipts":{},"experience_remainder":0,"cultivation_remainder":0,"recovery_usec":0,"recovery_fraction":{"hp":0,"stamina":0,"spirit":0},"trial_best_usec":0}
	for key: String in COUNTERS: result.counters[key] = 0
	for key: String in SETS: result.sets[key] = {}
	return result

static func valid(raw: Variant) -> bool:
	if not raw is Dictionary: return false
	if raw.is_empty(): return true
	if raw.get("version") != 1 and raw.get("version") != LEDGER_VERSION: return false
	for key: Variant in raw:
		if key not in initial(): return false
	for key in ["counters","sets","unlocked","receipts","recovery_fraction"]:
		if not raw.get(key) is Dictionary: return false
	for key: Variant in raw.counters:
		if key not in COUNTERS or not integer(raw.counters[key]): return false
	for key: Variant in raw.sets:
		if key not in SETS or not raw.sets[key] is Dictionary: return false
		for id: Variant in raw.sets[key]:
			if not id is String or id.is_empty() or raw.sets[key][id] != true: return false
	var known := {}
	for row: Dictionary in catalog().get("entries",[]):
		for tier: Dictionary in row.tiers: known[tier.id] = true
	for id: Variant in raw.unlocked:
		if not known.has(id) or not raw.unlocked[id] is Dictionary: return false
		var receipt: Dictionary = raw.unlocked[id]
		if not integer(receipt.get("day"),WorldCalendar.MAX_DAY) or not receipt.get("legacy") is bool: return false
	if not raw.get("advanced", {}) is Dictionary: return false
	for id: Variant in raw.get("advanced", {}):
		if not raw.unlocked.has(id) or raw.advanced[id] != true: return false
	for id: Variant in raw.receipts:
		if not id is String or id.is_empty() or raw.receipts[id] != true: return false
	for key in ["experience_remainder","recovery_usec","trial_best_usec"]:
		if not integer(raw.get(key)): return false
	if raw.experience_remainder >= 10000 or raw.recovery_usec >= 1000000: return false
	if not integer(raw.get("cultivation_remainder",0),9999): return false
	for key: Variant in raw.recovery_fraction:
		if key not in ["hp","stamina","spirit"] or not integer(raw.recovery_fraction[key],9999): return false
	return true

static func normalized(raw: Dictionary, battle_rewards: Dictionary) -> Dictionary:
	var result := initial()
	if raw.is_empty(): return result
	for key: String in raw: result[key] = raw[key].duplicate(true) if raw[key] is Dictionary else raw[key]
	for key: String in COUNTERS: result.counters[key] = int(result.counters.get(key,0))
	for key: String in SETS:
		if not result.sets.has(key): result.sets[key] = {}
	for key in ["version","experience_remainder","cultivation_remainder","recovery_usec","trial_best_usec"]: result[key] = int(result[key])
	for key: String in result.recovery_fraction: result.recovery_fraction[key] = int(result.recovery_fraction[key])
	for key in ["hp","stamina","spirit"]:
		if not result.recovery_fraction.has(key): result.recovery_fraction[key] = 0
	for receipt: Dictionary in result.unlocked.values(): receipt.day = int(receipt.day)
	if result.version == 1:
		# Both ledgers have been validated. Neither records HP loss or a claim.
		for battle_id: String in battle_rewards:
			var enemy_id: String = battle_rewards[battle_id].enemy_id
			if enemy_id in V1_MISSING_ENEMIES and result.receipts.get("battle:" + battle_id, false):
				result.counters.kills = mini(LIMIT, result.counters.kills + 1)
				result.sets.enemy_kinds[enemy_species(enemy_id)] = true
		result.version = LEDGER_VERSION
	return result

static func restore_activity_history(state, saved_sets: Dictionary, owned: Dictionary) -> void:
	if not saved_sets.has("brewed_kinds"):
		for unit_id: String in owned:
			if unit_id.begins_with("alchemy.") and state.records[owned[unit_id]].category == "pill":
				add_kind(state, "brewed_kinds", owned[unit_id])
	if not saved_sets.has("aid_months"):
		for id: String in state.granted_rewards:
			if id.begins_with("base.map_reward.tudimiao.") and id.get_slice_count(".") == 5:
				var month := id.get_slice(".", 3)
				if month.is_valid_int(): add_kind(state, "aid_months", month)
	if not saved_sets.has("quick_ape"):
		for receipt: Dictionary in state.battle_rewards.values():
			if FRUIT_DROP in receipt.drops and enemy_species(receipt.enemy_id) == ROCK_APE:
				add_kind(state, "quick_ape", ROCK_APE)
				break

static func metric(state, row: Dictionary) -> int:
	var ledger: Dictionary = state.achievements
	if row.metric in COUNTERS: return int(ledger.counters.get(row.metric,0))
	if row.metric in SETS: return ledger.sets.get(row.metric,{}).size()
	if row.metric == "realm": return int(state.growth.get("realm",0))
	if row.metric == "trial":
		# Old story saves recorded an excellent result without a precise timer.
		# Use that authoritative fact for eligibility without inventing a best time.
		var excellent: bool = state.narrative.get("flags",{}).get("base.story.qinglanchujie.trial_excellent",false)
		var passed: bool = "trial_battle" in state.quests.get("quest.prologue.qinglanchujie",{}).get("done",[])
		return int((ledger.trial_best_usec > 0 and ledger.trial_best_usec <= 45000000) or (excellent and passed))
	if row.metric == "river": return int("closing" in state.quests.get("quest.prologue.hewanfengxian",{}).get("done",[]))
	if row.metric == "prologue": return int(state.narrative.get("flags",{}).get("base.story.prologue.completed",false))
	var by_element := {}
	var mastered := 0
	for book_id: String in catalog().book_ids:
		var book: Dictionary = state.registry.library.books.get(book_id,{})
		if book.is_empty(): continue
		var level: int = state.knowledge.level(book.id)
		by_element[book.element] = int(by_element.get(book.element,0)) + level
		if level == int(book.max_level): mastered += 1
	if row.metric == "mastery": return mastered
	var deepest := 0
	for value: int in by_element.values(): deepest = maxi(deepest,value)
	return deepest

static func reconcile(state, playtime_ms := -1, _legacy := false) -> bool:
	if state.achievements.is_empty(): state.achievements = initial()
	var ledger: Dictionary = state.achievements
	var changed := false
	if integer(playtime_ms) and playtime_ms > int(ledger.counters.playtime_ms):
		ledger.counters.playtime_ms = playtime_ms
		changed = true
	return changed

static func claim(state, tier_id: String) -> String:
	if state.achievements.get("unlocked", {}).has(tier_id): return "该成就已达成。"
	for row: Dictionary in catalog().entries:
		for tier: Dictionary in row.tiers:
			if tier.id != tier_id: continue
			if not tier.available: return "该成就尚未开放。"
			# A completed card stays current until the player explicitly advances it.
			for earlier: Dictionary in row.tiers:
				if earlier.id == tier_id: break
				if earlier.available and not state.achievements.advanced.has(earlier.id):
					return "请先领取并切换上一档成就。"
			if metric(state, row) < int(tier.target): return "尚未达到成就条件。"
			state.achievements.unlocked[tier_id] = {"day": WorldCalendar.current_day(state.calendar), "legacy": false}
			return ""
	return "未知成就。"

## Advancing only changes the displayed tier; rewards and counters stay untouched.
static func current_tier(row: Dictionary) -> Dictionary:
	for tier: Dictionary in row.tiers:
		if not tier.get("advanced", false): return tier
	return row.tiers.back() if not row.tiers.is_empty() else {}

static func advance_tier(state, tier_id: String) -> String:
	for row: Dictionary in view(state).entries:
		var current := current_tier(row)
		if current.get("id", "") != tier_id: continue
		if not current.completed: return "请先领取当前档成就奖励。"
		if row.tiers.find(current) >= row.tiers.size() - 1: return "当前系列暂无下一档。"
		state.achievements.advanced[tier_id] = true
		return ""
	return "该档位不是当前显示的成就。"

static func has_inactive_receipts(ledger: Dictionary) -> bool:
	for row: Dictionary in catalog().entries:
		for tier: Dictionary in row.tiers:
			if not tier.available and ledger.unlocked.has(tier.id): return true
	return false

static func bonuses(ledger: Dictionary) -> Dictionary:
	var result := {}
	for key: String in BONUSES: result[key] = 0
	for row: Dictionary in catalog().entries:
		for tier: Dictionary in row.tiers:
			if not tier.available or not ledger.get("unlocked",{}).has(tier.id): continue
			for key: String in tier.reward: result[key] += int(tier.reward[key])
	return result

static func maxima(growth: Dictionary, ledger: Dictionary) -> Dictionary:
	var result := CultivationGrowth.maxima(growth)
	var bonus := bonuses(ledger)
	for key: String in result:
		result[key] = roundi(int(result[key])*(1.0+int(bonus.resource_bp)/10000.0)+int(bonus[key+"_flat"]))
	if int(growth.realm) == 0: result.spirit = 0
	return result

static func add(state, key: String, amount: int, receipt := "") -> bool:
	if key not in COUNTERS or amount <= 0: return false
	if state.achievements.is_empty(): state.achievements = initial()
	var ledger: Dictionary = state.achievements
	if not receipt.is_empty():
		if ledger.receipts.has(receipt): return false
		ledger.receipts[receipt] = true
	ledger.counters[key] = mini(LIMIT,int(ledger.counters[key])+amount)
	return true

static func add_kind(state, key: String, id: String) -> void:
	if key not in SETS or id.is_empty(): return
	if state.achievements.is_empty(): state.achievements = initial()
	state.achievements.sets[key][id] = true

static func experience(state, base: int, half_reward := false) -> int:
	if base <= 0: return 0
	var ledger: Dictionary = state.achievements
	# Halve this award only. Carry odd half-points without scaling prior credit.
	var reward := base * (10000+int(bonuses(ledger).experience_bp))
	if half_reward: reward = reward / 2
	var total := reward + int(ledger.experience_remainder)
	ledger.experience_remainder = total % 10000
	return total / 10000

static func cultivation(state, base_cents: int) -> int:
	if base_cents<=0: return 0
	var ledger: Dictionary=state.achievements
	# Apply same-kind lodging/achievement modifiers together, carrying sub-cent gains.
	var total: int=base_cents*(10000+state.cultivation_bonus_percent()*100)+int(ledger.cultivation_remainder)
	ledger.cultivation_remainder=total%10000
	return total/10000

static func alchemy_extra_chance(ledger: Dictionary, base: float) -> float:
	return clampf(base + int(bonuses(ledger).alchemy_bp)/10000.0,0.0,1.0)

static func record_alchemy(state, count: int, receipt: String, product_id := "") -> bool:
	if receipt.is_empty() or not add(state, "alchemy_pills", count, "alchemy:"+receipt): return false
	add_kind(state, "brewed_kinds", product_id)
	return true

static func record_ape_victory(state, enemy: PartyMemberState) -> void:
	if enemy_species(enemy.definition.id) == ROCK_APE and not enemy.completed_hp_recoveries.has(APE_FRUIT):
		add_kind(state, "quick_ape", ROCK_APE)

static func record_battle(state, receipt: String, enemies: Array, no_hp_loss: bool, elapsed_usec: int) -> bool:
	if receipt.is_empty(): return false
	if state.achievements.receipts.has("battle:"+receipt): return false
	state.achievements.receipts["battle:"+receipt] = true
	for enemy: Dictionary in enemies:
		if enemy.get("id","") == "base.enemy.shilianmukui":
			var old: int = int(state.achievements.trial_best_usec)
			if elapsed_usec > 0 and (old == 0 or elapsed_usec < old): state.achievements.trial_best_usec = elapsed_usec
			continue
		var rule: Dictionary = catalog().get("enemy_rules",{}).get(enemy.id,{})
		if not rule.get("counts",false): continue
		add(state,"kills",1)
		add_kind(state,"enemy_kinds",str(rule.species))
		if rule.has("boss_id"): add_kind(state,"strong_enemies",str(rule.boss_id))
		if no_hp_loss and rule.get("can_attack",false): add(state,"flawless_kills",1)
	return true

static func recover_second(state, effective_maxima: Dictionary) -> bool:
	var bonus := bonuses(state.achievements)
	var changed := false
	for key in ["hp","stamina","spirit"]:
		var rate := int(bonus[key+"_regen_bp"])
		if rate == 0: continue
		var maximum := int(effective_maxima.get(key,0))*100
		if key == "spirit" and int(state.growth.realm)==0: maximum=0
		var current := int(state.growth.resources.get(key,0))
		if current >= maximum:
			state.achievements.recovery_fraction[key]=0
			continue
		var scaled := maximum*rate+int(state.achievements.recovery_fraction[key])
		var value := mini(maximum,current+scaled/10000)
		state.achievements.recovery_fraction[key]=0 if value==maximum else scaled%10000
		state.growth.resources[key]=value
		changed = changed or value!=current
	return changed

static func effect_summary(state) -> Array:
	var result: Array=[]
	var bonus := bonuses(state.achievements)
	var base := CultivationGrowth.maxima(state.growth)
	var effective := maxima(state.growth,state.achievements)
	var names := {"hp":"气血上限","stamina":"体力上限","spirit":"灵力上限"}
	for key: String in names:
		result.append({"id":key,"label":names[key],"value":effective[key]-base[key],"unit":"",
			"flat":bonus[key+"_flat"],"base_percent":bonus.resource_bp/100.0,
			"pending":key=="spirit" and int(state.growth.realm)==0 and bonus.spirit_flat>0})
	names={"cultivation_bp":"修为获取效率","experience_bp":"历练获取效率","damage_bp":"所有攻击伤害",
		"crit_bp":"武器暴击率","evasion_bp":"闪避率","alchemy_bp":"额外出丹概率",
		"hp_regen_bp":"地图气血恢复","stamina_regen_bp":"地图体力恢复","spirit_regen_bp":"地图灵力恢复"}
	for key: String in names:
		result.append({"id":key,"label":names[key],"value":int(bonus[key])/100.0,
			"unit":"%/秒" if key.ends_with("regen_bp") else "个百分点" if key in ["crit_bp","evasion_bp","alchemy_bp"] else "%"})
	return result

static func view(state, include_future := false) -> Dictionary:
	var result := {"entries":[],"completed":0,"total":0,"bonuses":bonuses(state.achievements),"effects":effect_summary(state),"maxima":maxima(state.growth,state.achievements),"effect_count":12}
	for row: Dictionary in catalog().entries:
		var shown := row.duplicate(true)
		shown.current = metric(state,row)
		var divisor := 60000000 if row.metric=="training_usec" else 3600000 if row.metric=="playtime_ms" else 1
		shown.display_current=float(shown.current)/divisor
		shown.tiers = []
		for tier: Dictionary in row.tiers:
			if tier.available:
				result.total += 1
				if state.achievements.unlocked.has(tier.id): result.completed += 1
			if tier.available or include_future or row.get("preview",false):
				var t := tier.duplicate(true)
				t.completed = tier.available and state.achievements.unlocked.has(t.id)
				t.advanced = t.completed and state.achievements.get("advanced", {}).has(t.id)
				t.ready = tier.available and not t.completed and shown.current >= int(tier.target)
				t.tier_number = row.tiers.find(tier) + 1
				t.tier_count = row.tiers.size()
				t.progress = mini(shown.current,int(t.target))
				t.display_target=float(t.target)/divisor
				t.display_progress=float(shown.current)/divisor
				t.condition=str(tier.get("condition", row.get("condition_template","累计达到{target}" ))).replace("{target}",str(int(t.display_target)))
				t.unlocked_at=state.achievements.unlocked[t.id].duplicate(true) if t.completed else {}
				shown.tiers.append(t)
		if not shown.tiers.is_empty(): result.entries.append(shown)
	return result
