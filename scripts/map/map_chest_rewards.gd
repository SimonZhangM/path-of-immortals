class_name MapChestRewards
extends RefCounted

# Data-driven pools; calendar deadlines and rewards share one atomic save.
const RULES_PATH := "res://data/maps/chest_pools.json"
const LEGACY_GROUPS := [["weapon", "armor"], ["pill", "artifact"]]
const PILL_POOL := "base.chest_pool.consumables"
static var _rules: Dictionary = {}

static func load_rules() -> String:
	if not _rules.is_empty(): return ""
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))
	if not raw is Dictionary or raw.get("version") != 2 or raw.get("allowed_qualities") != ["下品", "凡品", "良品"] or not raw.get("pools") is Array or raw.pools.is_empty():
		return "宝箱池配置无效。"
	if not raw.get("spirit_stone_ranges") is Dictionary: return "宝箱灵石范围未配置。"
	for quality: String in raw.allowed_qualities:
		var limits: Variant = raw.spirit_stone_ranges.get(quality)
		if not limits is Array or limits.size()!=2: return "宝箱灵石范围无效。"
		if not WorldCalendar.integer_between(limits[0],1,10000) or not WorldCalendar.integer_between(limits[1],int(limits[0]),10000): return "宝箱灵石范围无效。"
	var ids := {}
	var total_weight := 0
	for pool: Variant in raw.pools:
		if not pool is Dictionary or not pool.get("id") is String or not pool.id.begins_with("base.chest_pool.") or ids.has(pool.id) or not ContentRegistry._nonnegative_integer(pool.get("weight")):
			return "宝箱池标识或权重无效。"
		if not pool.get("slots") is Array or pool.slots.size() != 2: return "宝箱池必须配置两栏。"
		for slot: Variant in pool.slots:
			if not slot is Array or slot.is_empty(): return "宝箱栏类别不能为空。"
			for category: Variant in slot:
				if category not in ["weapon", "armor", "pill", "throwable", "artifact"]: return "宝箱栏类别无效。"
		ids[pool.id] = true
		total_weight += int(pool.weight)
	if total_weight <= 0: return "宝箱随机池总权重必须大于零。"
	if not raw.get("minimum_realm_orders",{}) is Dictionary: return "宝箱物品境界限制无效。"
	for id: Variant in raw.get("minimum_realm_orders",{}):
		if not id is String or not id.begins_with("base.") or not ContentRegistry._nonnegative_integer(raw.minimum_realm_orders[id]): return "宝箱物品境界限制无效。"
	if not raw.get("realm_quality_steps") is Array or raw.realm_quality_steps.is_empty(): return "宝箱境界品级配置无效。"
	var previous_order := -1
	for step: Variant in raw.realm_quality_steps:
		if not step is Dictionary or not ContentRegistry._nonnegative_integer(step.get("min_realm_order")) or int(step.min_realm_order) <= previous_order or step.get("quality") not in raw.allowed_qualities:
			return "宝箱境界品级配置无效。"
		if previous_order == -1 and int(step.min_realm_order) != 0: return "宝箱境界品级须从凡人开始。"
		previous_order = int(step.min_realm_order)
	_rules = raw
	return ""

static func reward_quality(state: MapLoadoutState, event: Dictionary) -> String:
	if event.get("quality_mode", "fixed") != "player_realm": return str(event.get("quality", ""))
	if not load_rules().is_empty(): return ""
	var order := int(state.registry.get_cultivation(state.cultivation_rank_id).get("order", -1))
	var quality := ""
	for step: Dictionary in _rules.realm_quality_steps:
		if order >= int(step.min_realm_order): quality = step.quality
	return quality

static func pool_definition(id: String) -> Dictionary:
	if not load_rules().is_empty(): return {}
	for pool: Dictionary in _rules.pools:
		if pool.id == id: return pool
	return {}

static func pool_for_roll(roll: int) -> Dictionary:
	if not load_rules().is_empty() or roll < 0: return {}
	for pool: Dictionary in _rules.pools:
		if roll < int(pool.weight): return pool
		roll -= int(pool.weight)
	return {}

static func _fits_first_slot(event: Dictionary, record: Dictionary) -> bool:
	if not event.has("first_slot_cells"): return true
	return int(record.get("footprint_columns", 0)) * int(record.get("footprint_rows", 0)) == event.first_slot_cells

static func candidates(state: MapLoadoutState, event: Dictionary, pool: Dictionary) -> Array:
	var result: Array = []
	var quality := reward_quality(state, event)
	for categories: Array in pool.slots:
		var ids: Array[String] = []
		for id: String in state.records:
			var record: Dictionary = state.records[id]
			if record.quality != quality or record.category not in categories or not item_allowed(state,id): continue
			if result.is_empty() and not _fits_first_slot(event, record): continue
			ids.append(id)
		ids.sort()
		result.append(ids)
	return result

static func item_allowed(state: MapLoadoutState, id: String) -> bool:
	if not load_rules().is_empty() or not state.ordinary_acquisition_allowed(id): return false
	var minimum: int = int(_rules.get("minimum_realm_orders",{}).get(id,0))
	if minimum==0: return true
	return int(state.registry.get_cultivation(state.cultivation_rank_id).get("order",-1))>=minimum

static func pool_config_error(event: Dictionary) -> String:
	if event.has("pool_id") and (not event.pool_id is String or pool_definition(event.pool_id).is_empty()): return "宝箱指定奖池无效。"
	if event.has("first_slot_cells") and not ContentRegistry._positive_integer(event.first_slot_cells):
		return "宝箱首栏占格数无效。"
	if event.has("pool_until_realm_order") and (not event.has("pool_id") or not ContentRegistry._positive_integer(event.pool_until_realm_order)):
		return "宝箱指定奖池的境界上限无效。"
	return ""

static func _fixed_pool_id(state: MapLoadoutState, event: Dictionary) -> String:
	if event.has("pool_until_realm_order"):
		var realm := int(state.registry.get_cultivation(state.cultivation_rank_id).order)
		if realm >= int(event.pool_until_realm_order): return ""
	return event.get("pool_id","")

static func _pool_allowed(fixed_id: String, pool: Dictionary) -> bool:
	# Zero-weight pools are explicit location choices, never random-pool candidates.
	return pool.id==fixed_id if not fixed_id.is_empty() else int(pool.weight)>0

static func configuration_error(state: MapLoadoutState, event: Dictionary) -> String:
	var error := load_rules()
	if not error.is_empty(): return error
	if event.get("quality_mode", "fixed") not in ["fixed", "player_realm"]: return "宝箱品级模式无效。"
	if reward_quality(state,event) not in _rules.allowed_qualities: return "宝箱品级超出当前开放范围。"
	error = pool_config_error(event)
	if not error.is_empty(): return error
	var fixed_id := _fixed_pool_id(state,event)
	for id: String in _rules.get("minimum_realm_orders",{}):
		if not state.records.has(id): return "宝箱物品境界限制引用了未知物品："+id
	for pool: Dictionary in _rules.pools:
		if not _pool_allowed(fixed_id,pool): continue
		var slots := candidates(state,event,pool)
		# Only one fine pill is published. Defer this pair check to the draw so maps still load.
		if pool.id == PILL_POOL and reward_quality(state,event) == "良品" and slots[0].size() == 1 and slots[0] == slots[1]:
			continue
		if slots[0].is_empty() or slots[1].is_empty() or (slots[0].size()==1 and slots[1]==slots[0]):
			return "宝箱池不足两件不同物品：" + pool.id
	return ""

static func current_event(state: MapLoadoutState, event: Dictionary) -> Dictionary:
	var result := event.duplicate(true)
	result.quality = reward_quality(state,event)
	if result.has("pool_until_realm_order") and _fixed_pool_id(state,event).is_empty():
		result.erase("pool_id")
		result.erase("pool_until_realm_order")
	var base_id: String = event.get("source_reward_id",event.reward_id)
	var cooldown: Dictionary = state.chest_cooldowns.get(base_id,{})
	var cycle := int(cooldown.get("cycle",1))
	if not cooldown.is_empty() and WorldCalendar.current_day(state.calendar)>=int(cooldown.ready_day): cycle += 1
	result.source_reward_id = base_id
	result.chest_cycle = cycle
	result.reward_id = base_id if cycle==1 else base_id+".cycle.%d" % cycle
	return result

static func items(state: MapLoadoutState, event: Dictionary) -> Array:
	var offer: Variant = state.chest_offers.get(event.reward_id, [])
	return offer.duplicate() if offer is Array else offer.get("items", []).duplicate()

static func spirit_stones(state: MapLoadoutState, event: Dictionary) -> int:
	var offer: Variant = state.chest_offers.get(event.reward_id,{})
	return int(offer.get("spirit_stones",0)) if offer is Dictionary else 0

static func receipt_records(state: MapLoadoutState, event: Dictionary, index: int) -> Array:
	var selected := items(state,event)
	if index<0 or index>=selected.size(): return []
	var item: Dictionary = state.records[selected[index]].duplicate(true)
	item.quantity = 1
	var coins := MapGatheringRewards.record_for(state.records,MapGatheringRewards.SPIRIT_STONE_ID).duplicate(true)
	coins.quantity = spirit_stones(state,event)
	return [item,coins]

static func validate_offers(raw: Variant, records: Dictionary, allow_legacy: bool = true) -> bool:
	if not raw is Dictionary or not load_rules().is_empty(): return false
	for id: Variant in raw:
		if not id is String or not id.begins_with("base.map_reward."): return false
		var offer: Variant = raw[id]
		var selected: Variant
		var groups: Array
		if allow_legacy and offer is Array:
			# Old pairs remain readable; unclaimed ones migrate only on successful open.
			selected = offer
			groups = LEGACY_GROUPS
		elif offer is Dictionary and (offer.get("version")==2 or offer.get("version")==3) and offer.get("pool_id") is String:
			var pool := pool_definition(offer.pool_id)
			if pool.is_empty(): return false
			groups = pool.slots
			# Old mixed offers load, but ensure_offer must replace throwable slots before claiming.
			if allow_legacy and pool.id == PILL_POOL:
				groups = [["pill", "throwable"], ["pill", "throwable"]]
			selected = offer.get("items")
		else: return false
		if not selected is Array or selected.size()!=2 or selected[0]==selected[1]: return false
		for index in 2:
			if not selected[index] is String or not records.has(selected[index]): return false
			var record: Dictionary = records[selected[index]]
			if record.category not in groups[index] or record.quality not in _rules.allowed_qualities: return false
		if records[selected[0]].quality != records[selected[1]].quality: return false
		if offer is Dictionary and offer.version==3:
			if offer.get("quality")!=records[selected[0]].quality: return false
			var limits: Array = _rules.spirit_stone_ranges[offer.quality]
			if not WorldCalendar.integer_between(offer.get("spirit_stones"),int(limits[0]),int(limits[1])): return false
	return true

static func validate_cooldowns(raw: Variant, grants: Variant) -> bool:
	if not raw is Dictionary or not grants is Dictionary: return false
	for id: Variant in raw:
		if not id is String or not id.begins_with("base.map_reward.") or not grants.has(id): return false
		var record: Variant = raw[id]
		if not record is Dictionary or not ContentRegistry._positive_integer(record.get("delay_days")) or not ContentRegistry._nonnegative_integer(record.get("remaining_days")):
			return false
		if record.remaining_days > record.delay_days: return false
		if record.has("ready_day") and not WorldCalendar.integer_between(record.ready_day,0,WorldCalendar.MAX_DAY): return false
		if record.has("cycle") and (not ContentRegistry._positive_integer(record.cycle) or (record.cycle>1 and not grants.has(id+".cycle.%d" % int(record.cycle)))): return false
	return true

static func normalized_offers(raw: Dictionary) -> Dictionary:
	var result := raw.duplicate(true)
	for offer: Variant in result.values():
		if not offer is Dictionary: continue
		offer.version = int(offer.version)
		if offer.version==3: offer.spirit_stones = int(offer.spirit_stones)
	return result

static func _current_offer(state: MapLoadoutState, event: Dictionary) -> bool:
	var offer: Variant = state.chest_offers.get(event.reward_id)
	if not offer is Dictionary or offer.get("version")!=3 or not validate_offers({event.reward_id:offer},state.records,false): return false
	if not _pool_allowed(_fixed_pool_id(state,event),pool_definition(offer.pool_id)): return false
	var first: Dictionary = state.records[offer.items[0]]
	return first.quality==reward_quality(state,event) and _fits_first_slot(event,first) and offer.items.all(func(id): return item_allowed(state,id))

static func _candidate(state: MapLoadoutState) -> Dictionary:
	return MapLoadoutStore.candidate(state)

static func ensure_offer(state: MapLoadoutState, event: Dictionary, path: String, rng: RandomNumberGenerator) -> String:
	if not MapEventRegistry.is_unlocked(state,event): return "当前无法开启此宝箱。"
	if current_event(state,event).reward_id != event.reward_id: return "宝箱轮次已变化，请重新打开。"
	if state.has_reward(event.reward_id): return "此宝箱已收取，尚待重新开启。"
	var error := configuration_error(state,event)
	if not error.is_empty(): return error
	if _current_offer(state,event): return ""
	var total := 0
	for pool: Dictionary in _rules.pools: total += int(pool.weight)
	var fixed_id := _fixed_pool_id(state,event)
	var pool := pool_definition(fixed_id) if not fixed_id.is_empty() else pool_for_roll(rng.randi_range(0,total-1))
	var previous: Variant = state.chest_offers.get(event.reward_id,{})
	var retained: Array = []
	if previous is Dictionary and (previous.get("version")==2 or previous.get("version")==3) and validate_offers({event.reward_id:previous},state.records) and _pool_allowed(fixed_id,pool_definition(previous.pool_id)):
		pool = pool_definition(previous.pool_id)
		retained = previous.items
	var slots := candidates(state,event,pool)
	if pool.id == PILL_POOL and slots[0].size() == 1 and slots[0] == slots[1]:
		return "良品丹药暂不足两种，宝箱尚未收取。"
	var choices: Array[String] = []
	choices.resize(2)
	# Reserve valid old choices before filling gaps, so a replacement cannot steal
	# the other slot's retained item when both slots use the same category.
	for index in 2:
		if retained.size()==2 and retained[index] in slots[index]: choices[index]=retained[index]
	for index in 2:
		if not choices[index].is_empty(): continue
		var available: Array = slots[index].filter(func(id): return id not in choices)
		if available.is_empty(): return "宝箱池不足两件不同物品："+pool.id
		choices[index]=available[rng.randi_range(0,available.size()-1)]
	var prepared := _candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var candidate: MapLoadoutState = prepared.state
	var quality := reward_quality(state,event)
	var limits: Array = _rules.spirit_stone_ranges[quality]
	var coins := rng.randi_range(int(limits[0]),int(limits[1]))
	if previous is Dictionary and previous.get("version")==3 and previous.get("quality")==quality:
		coins = int(previous.spirit_stones)
	candidate.chest_offers[event.reward_id] = {"version":3,"pool_id":pool.id,"items":choices,"quality":quality,"spirit_stones":coins}
	error = MapLoadoutStore.save(candidate,path)
	if not error.is_empty(): return error
	return state.restore(candidate.snapshot())

static func claim(state: MapLoadoutState, event: Dictionary, index: int, path: String) -> String:
	if not MapEventRegistry.is_unlocked(state,event): return "当前无法收取此宝箱。"
	if current_event(state,event).reward_id != event.reward_id: return "宝箱轮次已变化，请重新打开。"
	if state.has_reward(event.reward_id): return "此宝箱已经领取。"
	if index < 0 or index >= 2 or not _current_offer(state,event): return "请先选择一件有效物品。"
	var delay: int = int(event.get("respawn_days",40))
	if delay <= 0: return "宝箱重新开启天数无效。"
	var prepared := state.reward_candidate({"id":event.reward_id,"item_id":items(state,event)[index],"quantity":1})
	if not prepared.error.is_empty(): return prepared.error
	var candidate: MapLoadoutState = prepared.state
	var currency_error := candidate.add_reward({"id":event.reward_id+".spirit_stones","item_id":MapGatheringRewards.SPIRIT_STONE_ID,"quantity":spirit_stones(state,event)})
	if not currency_error.is_empty(): return currency_error
	var ready_day := WorldCalendar.current_day(candidate.calendar)+delay
	if ready_day>WorldCalendar.MAX_DAY: return "宝箱日期超出历法范围。"
	var base_id: String = event.get("source_reward_id",event.reward_id)
	candidate.chest_cooldowns[base_id] = {"delay_days":delay,"remaining_days":delay,"ready_day":ready_day,"cycle":int(event.get("chest_cycle",1))}
	var error := MapLoadoutStore.save(candidate,path)
	if not error.is_empty(): return error
	error = state.restore(candidate.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state, path, "chest_claim")
	return error
