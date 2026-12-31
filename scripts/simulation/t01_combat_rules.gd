class_name T01CombatRules
extends RefCounted
const Attribution = preload("res://scripts/simulation/battle_attribution.gd")

# Shared T01 settlement. Owns no nodes, wall clock or UI state. Every clock is
# scheduled through BattleSimulation's stable microsecond queue.
const COUNTERS := {"metal": ["wood", "wind"], "wood": ["wind", "water"], "water": ["fire", "earth"], "fire": ["metal", "wood"], "earth": ["thunder", "fire"], "wind": ["earth", "thunder"], "thunder": ["water", "metal"]}
const COUNTER_MIN_RANK := 1
const COUNTER_ARMOR_STEP := 0.1
const COUNTER_HP_STEP := 0.2
var _simulation: WeakRef
var sim: BattleSimulation:
	get:
		return _simulation.get_ref()
var rng := RandomNumberGenerator.new()
var forced_rolls: Array[float] = []
var _serial := 0
var _tokens: Dictionary = {}
var defer_thunder := 0

class ActionFee:
	var cost := Vector2.ZERO
	var hp_cost := 0.0
	var participants: Dictionary = {}
	var participant_scale := 0.0
	var participant_total := Vector2.ZERO
	var injury_source: PartyMemberState

func _init(battle: BattleSimulation) -> void:
	_simulation = weakref(battle)
	rng.seed = battle.random_seed

static func q(value: float) -> float:
	return floorf(maxf(0, value) * 10.0 + 0.50000001) / 10.0

static func resource_q(member: PartyMemberState, value: float) -> float:
	return CultivationGrowth.quantize(value) if member.definition.get("training_precision",false) else q(value)

static func can_pay(member: PartyMemberState, fee: Vector2) -> bool:
	# A quoted decimal such as 6.3 picks up float32 error in a Vector2.
	return member.stamina >= resource_q(member, fee.x) and member.spirit >= resource_q(member, fee.y)

func roll() -> float:
	return forced_rolls.pop_front() if not forced_rolls.is_empty() else rng.randf()

static func rank(member: PartyMemberState) -> int:
	return int(member.cultivation.get("order", member.definition.get("combat_rank", 0)))

static func layers(member: PartyMemberState, status: String) -> int:
	var total := 0
	for batch: Dictionary in member.combat_statuses.get(status, {}).get("batches", []):
		total += int(batch.count)
	return total

static func capacity(member: PartyMemberState, status: String = "", excluded_id := "") -> int:
	# Enemies have rank or explicit capacity, while player snapshots carry a layer.
	var base: int
	if member.definition.has("status_capacity"):
		base = int(member.definition.status_capacity)
	elif member.definition.has("cultivation_layer"):
		base = CultivationGrowth.status_capacity(rank(member), int(member.definition.cultivation_layer))
	else:
		base = rank(member) * 10
	for source: Dictionary in item_capacity_sources(member, status, excluded_id): base += source.value
	return base + (member.board.status_capacity_bonus(status) if member.board != null else 0)

static func item_capacity_sources(member: PartyMemberState, status: String, excluded_id := "") -> Array:
	var result: Array = []
	for entry: Dictionary in member.inventory.get_instances():
		if entry.instance_id == excluded_id: continue
		var item := member._registry.item_for_entry(entry)
		var value: int = item.combat.get("status_capacity_bonuses", {}).get(status, 0)
		if value > 0: result.append({"name": item.display_name, "value": value})
	return result

func clamp_status_capacities(member: PartyMemberState, excluded_id := "") -> void:
	# A replacement is already in the inventory. Trim only this owner's
	# buffs and the debuffs it supplied, without crediting a cleanse or cost.
	for target: PartyMemberState in [member, sim.cultivation.source_for(member)]:
		for status: String in target.combat_statuses.keys():
			if T01Definition.is_buff(status) != (target == member): continue
			if target != member and target.combat_statuses[status].source_id != member.id: continue
			var excess := layers(target, status) - capacity(member, status, excluded_id)
			if excess > 0: consume(target, status, excess, false)

static func barrier_capacity(member: PartyMemberState, excluded_id := "") -> float:
	# An explicit base replaces the realm allowance. Equipment still contributes normally.
	var base := float(member.definition.get("innate_barrier_capacity", (rank(member) + 1) * 10))
	var total := base + EquipmentMechanics.passive(member, "barrier_capacity", excluded_id)
	if excluded_id.is_empty() and member._barrier_equipment_revision == member.inventory.revision:
		return total + member._barrier_equipment_capacity
	var equipment := 0.0
	for entry: Dictionary in member.inventory.get_instances():
		if entry.instance_id != excluded_id:
			equipment += member._registry.item_for_entry(entry).barrier_capacity
	equipment += inventory_link_bonus(member.inventory, member._registry, excluded_id).barrier_capacity
	if excluded_id.is_empty():
		member._barrier_equipment_revision = member.inventory.revision
		member._barrier_equipment_capacity = equipment
	return total + equipment

static func resonance_cap(member: PartyMemberState) -> int:
	return maxi(0, rank(member) - 2) * 10

func emit(kind: String, at: int, values: Dictionary = {}) -> void:
	sim.enqueue_event(values.merged({"kind": kind, "at_usec": at}, true))
	sim.state.revision += 1

func record_source(owner: PartyMemberState, details: Dictionary = {}) -> Dictionary:
	var source := details.duplicate(true)
	source.merge({"owner_id": owner.id, "owner_name": owner.definition.name, "side": 0 if owner == sim.state.teams[0][0] else 1}, not source.has("trait_id"))
	if source.has("instance_id") and not source.has("replay_sources"): source.replay_sources = Attribution.sources(source)
	return source

func consume(member: PartyMemberState, status: String, amount: int, record := true) -> void:
	if not member.combat_statuses.has(status):
		return
	var pool: Dictionary = member.combat_statuses[status]
	var previous := layers(member, status)
	while amount > 0 and not pool.batches.is_empty():
		var batch: Dictionary = pool.batches[0]
		var used := mini(amount, int(batch.count))
		batch.count -= used
		amount -= used
		if batch.count == 0:
			pool.batches.pop_front()
	if pool.batches.is_empty():
		member.combat_statuses.erase(status)
		_tokens.erase(member.id + status)
	var scope: Dictionary = sim.record_trace.current()
	if record and not scope.is_empty() and previous > layers(member, status):
		emit("status_consumed", scope.record_at, {"target_id": member.id, "target_name": member.definition.name, "status": status, "value": previous - layers(member, status)})

func half_consume(member: PartyMemberState, status: String) -> void:
	var source := member if T01Definition.is_buff(status) else sim.cultivation.status_source(member,status)
	var choices := {"坚韧":["earth","余韧"],"疲惫":["earth","疲势难消"],"轻灵":["wind","留影"],"失衡":["wind","留隙"]}
	var divisor := 3 if choices.has(status) and sim.cultivation.spec(source,choices[status][0],1,choices[status][1]) else 2
	consume(member,status,maxi(1,layers(member,status)/divisor))

# Only book effects use the caster's roots. Equipment can grant the same statuses.
func apply_technique_status(member: PartyMemberState, status: String, amount: int, source: PartyMemberState, at: int, thunder_chunk := false, frost_attack := -1, feedback_source: Dictionary = {}) -> bool:
	return apply_status(member, status, amount, source, at, thunder_chunk, frost_attack, feedback_source, source.technique_scale(T01Definition.status_element(status)))

func apply_status(member: PartyMemberState, status: String, amount: int, source: PartyMemberState, at: int, thunder_chunk := false, frost_attack := -1, feedback_source: Dictionary = {}, scale := 1.0) -> bool:
	var scope: Dictionary = sim.record_trace.current()
	var prepared: bool = feedback_source.get("record_mode", "") == "prepared" and feedback_source.get("record_group_id", 0) != scope.get("record_group_id", 0)
	var separate: bool = prepared or scope.is_empty() or scope.get("owner_id", "") != source.id
	if prepared: sim.record_trace.resume(feedback_source)
	elif separate: sim.record_trace.begin(record_source(source, feedback_source.merged({"label": status})), at, "reaction")
	var serial_before := _serial
	var applied := _apply_status(member, status, amount, source, at, thunder_chunk, frost_attack, feedback_source, scale)
	if applied and T01Definition.is_buff(status) and member.combat_statuses.get("驱散", {}).get("expires", 0) > at:
		# Consumption removes the oldest batches first. A newer surviving batch
		# means this grant actually left a dispellable layer, even after conversion.
		var buff: Dictionary = member.combat_statuses.get(status, {})
		if not buff.is_empty() and buff.batches.back().serial > serial_before:
			if status == "雷蕴" and defer_thunder > 0:
				buff.wake_dispel_after_conversion = true
			else:
				_wake_held_dispel(member, at)
	if separate: sim.record_trace.end()
	return applied

func _apply_status(member: PartyMemberState, status: String, amount: int, source: PartyMemberState, at: int, thunder_chunk: bool, frost_attack: int, feedback_source: Dictionary, scale := 1.0) -> bool:
	var element := T01Definition.status_element(status)
	if element.is_empty():
		push_error("Unknown T01 status: " + status)
		sim.configuration_error = "未知状态：" + status
		sim.clock.paused = true
		emit("effect_error", at, {"message": sim.configuration_error})
		return false
	if member == null:
		return false
	if status == "雷蕴" and amount > 1 and not thunder_chunk:
		# Scale the whole grant once before splitting at shield thresholds.
		amount = roundi(amount * scale)
		var applied := false
		while amount > 0:
			var space := capacity(member, status) - layers(member, status)
			if space <= 0:
				if not applied: emit("status_failed", at, record_source(source, {"target_id": member.id, "target_name": member.definition.name, "status": status, "reason": "已达层数上限"}))
				break
			var chunk := mini(amount, mini(space, maxi(1, 10 - layers(member, status))))
			# All chunks share the enclosing application and its wake decision.
			applied = _apply_status(member, status, chunk, source, at, true, frost_attack, feedback_source) or applied
			amount -= chunk
		return applied
	if member.hp <= 0 or amount <= 0:
		return false
	# A pool expiring now can neither accept a refresh nor cancel an incoming buff.
	for timed_status in ["流血", "灼烧", "驱散"]:
		_expire_if_due(member, timed_status, at)
	var previous_layers := layers(member, status)
	var previous_expiry: int = member.combat_statuses.get(status, {}).get("expires", 0)
	var status_event := record_source(source, feedback_source)
	status_event.merge({"target_id": member.id, "target_name": member.definition.name, "status": status, "layers_before": previous_layers}, true)
	if status == "毒蚀" and at < member.toxin_immune_until_usec:
		status_event.reason = "免疫"
		emit("status_failed", at, status_event)
		return false
	var original_amount := roundi(amount * scale)
	if status=="寒霜" and layers(member,status)==0 and sim.cultivation.spec(source,"water",1,"初霜"): amount+=1
	if status=="连环" and layers(member,status)==0 and sim.cultivation.spec(source,"thunder",1,"连势"): amount+=2
	if status=="缠绕" and layers(member,status)>0 and sim.cultivation.spec(source,"wood",1,"盘根"): amount+=1
	amount = roundi(amount * scale)
	var accepted := mini(amount, maxi(0, capacity(member if T01Definition.is_buff(status) else source, status) - layers(member, status)))
	if accepted <= 0:
		status_event.reason = "已达层数上限"
		emit("status_failed", at, status_event)
		return false
	var remaining := accepted
	var opponents: Array = []
	var ties := {}
	for opposite: String in T01Definition.STATUS_GROUPS[element]:
		if T01Definition.is_buff(opposite) == T01Definition.is_buff(status):
			continue
		for batch: Dictionary in member.combat_statuses.get(opposite, {}).get("batches", []):
			var group_key := opposite + str(batch.at)
			if not ties.has(group_key): ties[group_key] = roll()
			opponents.append({"status": opposite, "at": batch.at, "serial": batch.serial, "tie": ties[group_key], "count": batch.count})
	opponents.sort_custom(func(a: Dictionary, b: Dictionary): return a.at < b.at if a.at != b.at else a.tie < b.tie)
	for opposing: Dictionary in opponents:
		var count := mini(remaining, int(opposing.count))
		consume(member, opposing.status, count)
		remaining -= count
		if remaining == 0:
			break
	if remaining > 0:
		var fresh := not member.combat_statuses.has(status)
		if fresh:
			var delay := sim.cultivation.initial_delay(source,status)
			member.combat_statuses[status] = {"record_pool_id": _serial + 1, "batches": [], "start": at + delay, "next": at + delay, "expires": 0, "source_id": source.id}
		var pool: Dictionary = member.combat_statuses[status]
		status_event.record_pool_id = pool.get("record_pool_id", 0)
		_serial += 1
		pool.batches.append({"at": at, "serial": _serial, "count": remaining, "source": source.id, "origin": sim.record_trace.capture(record_source(source, feedback_source))})
		if status == "寒霜" and frost_attack >= 0 and amount > original_amount:
			pool.batches[-1].frost_attack = frost_attack
			pool.batches[-1].fresh_bonus = mini(remaining,maxi(0,accepted-original_amount))
		pool.source_id = source.id
		pool.feedback_source = sim.record_trace.capture(record_source(source, feedback_source))
		if status=="流血" and not fresh and sim.cultivation.spec(source,"metal",1,"血沸"): direct_hp(member,remaining,source,at,status,sim.cultivation.status_strength(source,status)-1.0)
		if status=="灼烧" and not fresh and sim.cultivation.spec(source,"fire",1,"复燃"): pool.revival_until=at+5_000_000
		if status == "流血":
			pool.expires = at + 4_000_000
		elif status == "灼烧":
			refresh_burn(pool, at)
		elif status == "破甲":
			pool.next = at + 10_000_000
		elif status == "驱散":
			# Core 1.77: fresh pools wait1s (疾散:0s); stored remainder wakes1s.
			if not fresh and int(pool.expires) > 0:
				pool.next = at + 1_000_000
				pool.expires = 0
		if status == "雷蕴":
			convert_thunder(member, at)
		schedule_status(member, status)
	status_event.merge({"value": accepted, "replay_added_layers":remaining, "layers": layers(member, status), "expires": member.combat_statuses.get(status, {}).get("expires", 0), "previous_expiry": previous_expiry}, true)
	emit("status_applied", at, status_event)
	return true

static func refresh_burn(pool: Dictionary, at: int) -> void:
	# Before the first tick the ten-second duration has not started yet.
	pool.expires = maxi(pool.expires, maxi(pool.start, at) + 10_000_000)

func grant_temporary_buff(member: PartyMemberState, id: String, effect: Dictionary, at: int) -> void:
	member.temporary_effects[id] = effect
	if dispellable_effect(id, effect, at): _wake_held_dispel(member, at)

static func dispellable_effect(id: String, effect: Dictionary, at: int) -> bool:
	return id != "weakness" and effect.get("until", 0) > at

func clear_status_timers() -> void:
	_tokens.clear()

func _wake_held_dispel(member: PartyMemberState, at: int) -> void:
	var dispel: Dictionary = member.combat_statuses.get("驱散", {})
	if int(dispel.get("expires", 0)) <= at: return
	dispel.next = at + 1_000_000
	dispel.expires = 0
	schedule_status(member, "驱散")

func schedule_status(member: PartyMemberState, status: String) -> void:
	if status not in ["生机", "毒蚀", "润脉", "枯脉", "流血", "灼烧", "重伤", "破甲", "驱散"] or not member.combat_statuses.has(status):
		return
	var pool: Dictionary = member.combat_statuses[status]
	var due: int = pool.next
	if int(pool.expires) > 0:
		due = mini(due, int(pool.expires))
	var key := member.id + status
	if _tokens.get(key) == due:
		return
	_tokens[key] = due
	sim.queue.schedule(due, "t01_status", {"member": member, "status": status, "due": due}, -2)

func _expire_if_due(member: PartyMemberState, status: String, at: int) -> bool:
	var expiry: int = member.combat_statuses.get(status, {}).get("expires", 0)
	if expiry <= 0 or at < expiry: return false
	emit("status_expired", at, {"record_pool_id": member.combat_statuses[status].get("record_pool_id", 0), "target_id": member.id, "target_name": member.definition.name, "status": status})
	consume(member, status, layers(member, status))
	return true

func tick_status(payload: Dictionary, at: int) -> void:
	var member: PartyMemberState = payload.member
	var status: String = payload.status
	var key := member.id + status
	if _tokens.get(key) != at or not member.combat_statuses.has(status) or member.hp <= 0:
		return
	_tokens.erase(key)
	if _expire_if_due(member, status, at): return
	var pool: Dictionary = member.combat_statuses[status]
	var n := layers(member, status)
	var source: PartyMemberState = sim.state.teams[0][0] if sim.state.teams[0][0].id == pool.source_id else sim.state.teams[1][0]
	var attribution := record_source(source, Attribution.status_context(member, status))
	attribution.label = status
	sim.record_trace.begin(attribution, at, "dot")
	pool.next = at + 1_000_000
	sim.cultivation.status_tick(member,status,pool,n,source,at)
	sim.record_trace.end()
	schedule_status(member, status)
	sim.state.revision += 1

func convert_thunder(member: PartyMemberState, at: int) -> void:
	if defer_thunder>0: return
	var maximums := [1, 1, 2, 2, 3, 4]
	var values := [10, 20, 40, 60, 80, 100]
	while layers(member, "雷蕴") >= 10 and member.thunder_shields.size() < maximums[rank(member)]:
		var origins := Attribution.pool(member, "雷蕴", 10)
		consume(member, "雷蕴", 10)
		discard_special(member, "sword_screen", at)
		var multiplier := 1+sim.cultivation.bonus(member,"thunder",2,"凝罡",.1)+sim.cultivation.bonus(member,"thunder",4,"雷罡凝实",.2)
		if sim.cultivation.general(member,"thunder",1,"雷罡"): multiplier+=.1
		member.thunder_shields.append(q(values[rank(member)]*multiplier))
		member.thunder_shield_origins.append({"replay_sources": origins})
		emit("shield_created", at, record_source(member, {"target_id": member.id, "target_name": member.definition.name, "value": member.thunder_shields[-1], "resource": "thunder_shield", "replay_sources": origins}))
	# A fully converted pool was erased along with its pending wake.
	var thunder: Dictionary = member.combat_statuses.get("雷蕴", {})
	if thunder.erase("wake_dispel_after_conversion"):
		_wake_held_dispel(member, at)

func active_injury(member: PartyMemberState, at: int) -> int:
	return layers(member, "重伤") if at >= int(member.combat_statuses.get("重伤", {}).get("start", 9223372036854775807)) else 0

func shield_absorbed(member: PartyMemberState, value: float, origin: Dictionary, resource: String, at: int) -> void:
	if value <= 0: return
	var event := record_source(member, {"replay_sources": origin.get("replay_sources", []), "resource": resource, "value": value})
	emit("replay_shield_absorbed", at, event)

func thunder_origin(member: PartyMemberState) -> Dictionary:
	return member.thunder_shield_origins[0] if not member.thunder_shield_origins.is_empty() else {}

func pop_thunder_origin(member: PartyMemberState) -> Dictionary:
	return member.thunder_shield_origins.pop_front() if not member.thunder_shield_origins.is_empty() else {}

func discard_special(member: PartyMemberState, resource: String, at: int) -> void:
	if resource == "sword_screen":
		if not member.sword_screen.is_empty():
			emit("replay_shield_discarded", at, record_source(member, {"value":member.sword_screen.value,"replay_sources":member.sword_screen.get("replay_sources",[])}))
		member.sword_screen.clear()
	else:
		for index in member.thunder_shields.size():
			var origin: Dictionary = member.thunder_shield_origins[index] if index < member.thunder_shield_origins.size() else {}
			emit("replay_shield_discarded", at, record_source(member, {"value":member.thunder_shields[index],"replay_sources":origin.get("replay_sources",[])}))
		member.thunder_shields.clear()
		member.thunder_shield_origins.clear()

func restore(member: PartyMemberState, resource: String, value: float, at: int, ceiling := -1.0, attribution: Dictionary = {}) -> float:
	if member.hp <= 0:
		return 0
	var requested := value
	if resource == "armor":
		value = sim.talismans.armor_gain(member,value,attribution,at)
		var source := sim.cultivation.status_source(member,"破甲")
		if sim.cultivation.spec(source,"fire",5,"熔甲难复"): value*=maxf(0,1-(layers(member,"破甲")/10)*.1)
	if resource == "hp":
		var prevented := minf(value,active_injury(member,at)*sim.cultivation.injury_strength(member))
		value=maxf(0,value-prevented)
		var source := sim.cultivation.status_source(member,"重伤")
		if prevented>0:
			sim.cultivation.injury_event(source,at)
			if sim.cultivation.spec(source,"earth",5,"伤势反噬"): damage(source,member,prevented*.5,"法术型","base.element.earth",at,{"kind":"derived","label":"伤势反噬"},false,{"special":sim.cultivation.has_special(member)})
		if member.hp<=0: return 0
	var limit := float(member.maximum(resource)) if ceiling < 0 else minf(ceiling, member.maximum(resource))
	var before := float(member.get(resource))
	var actual := resource_q(member,minf(value, maxf(0, limit - float(member.get(resource)))))
	member.set(resource, resource_q(member,float(member.get(resource)) + actual))
	var feedback := attribution.duplicate(true)
	if actual == 0:
		feedback.resource_before = before
		feedback.restore_limit = limit
		if before >= limit:
			feedback.restore_reason = "item_cap" if ceiling >= 0 and limit < member.maximum(resource) else "resource_full"
		elif requested > 0 and value <= 0:
			feedback.restore_reason = "injury" if resource == "hp" else "reduced"
	emit_restore(member, resource, actual, at, feedback)
	if resource=="hp" and actual>0:
		sim.equipment.dispatch(member,"heal",at,{"amount":actual,"periodic":attribution.get("periodic",false)})
		sim.talismans.healed(member,at,attribution)
	return actual

# Presentation attribution is captured at activation, including consumed item cells.
func item_source(id: String) -> Dictionary:
	var owner: PartyMemberState = sim._owners[id]
	return {"owner_id": owner.id, "side": sim.state.item_runtime[id].side, "item_id": sim._definitions[id].id, "instance_id": id, "entry": owner.inventory.get_instance(id).duplicate(true)}

func emit_restore(member: PartyMemberState, resource: String, actual: float, at: int, source: Dictionary = {}) -> void:
	var event := source.duplicate(true)
	event.merge({"target_id": member.id, "target_name": member.definition.name, "resource": resource, "value": actual}, true)
	emit("restore", at, event)

func costs(member: PartyMemberState, item: ItemData, at: int, fee_multiplier := 1.0, surcharge := Vector2.ZERO, include_injury := true) -> Vector2:
	var weapons := 0
	for entry: Dictionary in member.inventory.get_instances():
		if sim._registry.item_for_entry(entry).category == "weapon":
			weapons += 1
	var multiplier: float = 1.0 + maxi(0, weapons - 1) * 0.25
	var injury := active_injury(member, at) * sim.cultivation.injury_strength(member) if include_injury else 0.0
	var fee_scale := 1 + float(sim.cultivation.data(member, item).get("cost_pct", 0))
	var stamina_scale := 1.0-TalismanRules.bonus(member,"stamina_reduction",at) if not sim is CultivationTraining else 1.0
	var spirit_scale := 1.0-TalismanRules.bonus(member,"spirit_reduction",at) if not sim is CultivationTraining else 1.0
	return Vector2(resource_q(member,((item.stamina_cost * multiplier + injury)*fee_multiplier+surcharge.x)*maxf(0,stamina_scale)) if item.stamina_cost > 0 else 0, resource_q(member,((item.spirit_cost * fee_scale + injury)*fee_multiplier+surcharge.y)*maxf(0,spirit_scale)) if item.spirit_cost > 0 else 0)

func quote_fee(id: String, at: int, surcharge := Vector2.ZERO, fee: ActionFee = null) -> ActionFee:
	var owner: PartyMemberState = sim._owners[id]
	var item: ItemData = sim._definitions[id]
	if fee == null: fee = ActionFee.new()
	fee.cost = costs(owner, item, at, 1.0, surcharge)
	fee.hp_cost = float(item.combat.get("hp_cost", 0))
	if active_injury(owner, at) > 0:
		var uninjured := costs(owner, item, at, 1.0, surcharge, false)
		if fee.cost.x > uninjured.x or fee.cost.y > uninjured.y:
			fee.injury_source = sim.cultivation.status_source(owner, "重伤")
	return fee

func _deduct_fee(id: String, cost: Vector2, at: int, participant_scale := 0.0) -> void:
	var owner: PartyMemberState = sim._owners[id]
	owner.stamina = resource_q(owner, owner.stamina - cost.x)
	owner.spirit = resource_q(owner, owner.spirit - cost.y)
	sim._record_resource_payment(owner, id, cost, at, participant_scale)

func commit_fee(id: String, fee: ActionFee, at: int) -> void:
	_deduct_fee(id, fee.cost, at)
	for weapon: String in fee.participants:
		_deduct_fee(weapon, fee.participants[weapon], at, fee.participant_scale)
	if fee.injury_source != null: sim.cultivation.injury_event(fee.injury_source, at)

func pay_activation(id: String, at: int) -> ActionFee:
	var runtime: Dictionary = sim.state.item_runtime[id]
	var fee: ActionFee = runtime.get("fee_override")
	if fee != null:
		runtime.erase("fee_override")
	else:
		fee = quote_fee(id, at, Vector2.ZERO, sim.cultivation.quote_participants(id, at))
	var extra := sim.equipment.training_extra(id, fee.cost + fee.participant_total, at)
	runtime.training_extra = extra
	fee.cost += extra
	commit_fee(id, fee, at)
	return fee

func configuration_issue() -> String:
	var player: PartyMemberState = sim.state.teams[0][0]
	if player.armor_choice_required: return "甲型最高权重并列且不含身甲类型，请从候选中指定：" + "／".join(player.armor_candidates)
	return ""

func can_activate(member: PartyMemberState, item: ItemData, at: int) -> bool:
	if item.category == "talisman": return sim.talismans.can_use(member,item,at)
	if item.category == "spell":
		var id := sim.cultivation.instance(member, item.id)
		if id.is_empty() or not sim.cultivation.can_cast(id, at): return false
	var cost := costs(member, item, at)
	if member.hp <= 0 or not can_pay(member, cost):
		return false
	if not BattleItemRules.conditions_met(member, item): return false
	if item.combat.get("barrier_full_stop", false) and member.barrier >= barrier_capacity(member):
		return false
	if not item.is_consumable() or item.category == "throwable":
		return true
	if member.temporary_effects.get(item.id, {}).get("until", 0) > at:
		return false
	for e: Dictionary in item.effects_for("on_activate"):
		match e.effect:
			"cleanse_status":
				if layers(member,e.status)>0: return true
			"restore_ticks", "restore_instant":
				if member.get(e.resource) < member.maximum(e.resource):
					return true
			"apply_status":
				if layers(member, e.status) < capacity(member, e.status):
					return true
			"resistance":
				return true
			"cleanse_toxin":
				return layers(member, "毒蚀") > 0 or at >= member.toxin_immune_until_usec
	return false

func delay_cooldowns(target: PartyMemberState, effect: Dictionary, at: int, source: Dictionary = {}) -> Array:
	var candidates: Array = []
	if target == null or target.hp <= 0: return candidates
	# One stable board-order snapshot: later changes cannot alter this selection.
	for entry: Dictionary in sim.cultivation.ordered(target):
		var id: String = entry.instance_id
		if not sim.timeline.timers.has(id) or sim.timeline.full_cd(id) <= 0 or sim.timeline.blocked(id, at): continue
		var item: ItemData = sim._definitions[id]
		if item.combat.get("reject_external_cd",false): continue
		if item.category in ["spell", "book"]: continue
		if effect.item_scope == "attack_items" and not item.effects_for("on_activate").any(func(e: Dictionary): return e.effect == "damage"): continue
		sim.timeline.settle(id, at)
		var timer: Dictionary = sim.timeline.timers[id]
		var speed: float = sim.timeline.speed(id, at)
		if timer.entry > 0 or speed <= 0: continue
		if effect.get("rotating_only", false) and (timer.cd <= 0 or timer.has("command_id")): continue
		candidates.append({"id": id, "due": ceili(float(timer.cd) / speed)})
	if effect.selection == "earliest_ready_one" and not candidates.is_empty():
		var earliest: Dictionary = candidates[0]
		for candidate: Dictionary in candidates:
			if candidate.due < earliest.due: earliest = candidate
		candidates = [earliest]
	var changed: Array = []
	for candidate: Dictionary in candidates:
		if sim.timeline.change_cd(candidate.id, roundi(effect.seconds * 1_000_000), at):
			changed.append(candidate.id)
	return changed

func activate(id: String, at: int) -> void:
	sim.record_trace.begin(record_source(sim._owners[id], item_source(id)), at)
	var fee := pay_activation(id, at)
	_activate(id, at, fee.cost, {}, fee.hp_cost)
	sim.record_trace.end()

func activate_commanded_weapon(id: String, at: int, paid_cost: Vector2, caster: Dictionary) -> void:
	# The spell has already paid both fees atomically. Use the weapon's own
	# action scope and restart its timer once, invalidating the old deadline.
	sim.timeline.timers[id].request = false
	sim.record_trace.begin(record_source(sim._owners[id], item_source(id)), at)
	_activate(id, at, paid_cost, caster)
	sim.record_trace.end()

func _activate(id: String, at: int, cost: Vector2, caster: Dictionary = {}, hp_cost := -1.0) -> void:
	var runtime: Dictionary = sim.state.item_runtime[id]
	var owner: PartyMemberState = sim._owners[id]
	var item: ItemData = sim._definitions[id]
	var side: int = runtime.side
	runtime.activation_count += 1
	sim.item_rules.activated(id)
	var source := {"item_id": item.id, "instance_id": id, "owner_id": owner.id, "owner_name": owner.definition.name, "side": side, "stamina_cost": cost.x, "spirit_cost": cost.y, "kind": "active", "category": item.category}
	var activation := source.duplicate()
	source.entry = owner.inventory.get_instance(id).duplicate(true)
	source = sim.record_trace.capture(source)
	activation.entry = source.entry
	if item.combat.get("clapper_cue", false):
		activation.heavy_clapper = sim.item_rules.unit(id).get("counter", 0) == 2
	if not caster.is_empty():
		activation.commanded_by = caster.instance_id
		# Only the rotation starts here. The spell already emitted the weapon payment.
		activation.stamina_cost = 0.0
		activation.spirit_cost = 0.0
		source.command_element = caster.spell.element
		source.damage_pct = caster.spell.get("weapon_pct", 0)
		# Keep damage attribution on the spell. The weapon owns its fee and rotation.
		source.replay_sources = Attribution.sources(caster)
	# Commit the optional fee before the first hit can change either side's armor.
	var combo: Dictionary = item.combat.get("multi_hit", {})
	if combo.has("armor_cost"):
		if owner.armor >= combo.armor_cost:
			owner.armor = q(owner.armor - combo.armor_cost)
			activation.armor_cost = combo.armor_cost
		else:
			combo = {}
	emit("item_activated", at, activation)
	sim.equipment.begin_action(id,at,hp_cost)
	var target := sim.state.target_for(side)
	var attack: Dictionary = {}
	for e: Dictionary in item.effects_for("on_activate"):
		if e.effect == "damage":
			attack = e.duplicate(true)
			attack.damage_type = e.get("damage_type","钝击")
	var hit := false
	var hp_loss := 0.0
	var attack_blocked := false
	if not attack.is_empty() and target != null:
		# One pending enhancement per concrete target item, consumed on an actual
		# attack attempt (including a miss), never on an unaffordable cycle.
		attack.value += float(owner.pending_item_attacks.get(item.id, 0))
		if float(owner.pending_item_attacks.get(item.id, 0)) > 0: source.record_statuses = ["攻击强化"]
		var prime: Dictionary = owner.pending_attack_origins.get(item.id, {})
		if prime.has("until"):
			if at < prime.until: attack.attachment = prime
		elif not prime.is_empty():
			source.replay_flat_support = prime.duplicate(true)
		owner.pending_item_attacks.erase(item.id)
		owner.pending_attack_origins.erase(item.id)
		sim.equipment.modify_attack(id,attack,source,target,at)
		var link := sim.infusion.snapshot(id)
		if not link.is_empty(): source.infusion = link
		sim.talismans.begin_weapon(owner,item,target,source)
		if not sim.equipment.delay_attack(id,attack,source,target,at):
			var result := attack_item(owner, target, item, attack, at, source)
			hit = result.hit
			hp_loss = result.hp_loss
			attack_blocked = result.get("talisman_blocked",false)
		if combo.has("followup_value"): attack.value = combo.followup_value
		for strike in range(1, int(combo.get("count", 1))):
			var due := at + roundi(strike * combo.interval * 1_000_000)
			# Show only committed follow-ups, including after a miss. A new CD is independent.
			if item.combat.has("followup_label"): runtime.followup_due_usec = due
			# The final element belongs to this queued strike, independent of earlier hit rolls.
			var followup := attack.duplicate(true)
			if strike == int(combo.count) - 1 and combo.has("final_element"):
				followup.hit_element = combo.final_element
			sim.schedule_followup(due, {"owner": owner, "target": target, "item": item, "first_hit": hit, "attack": followup, "source": source.duplicate(true)})
	var restore_token := -1
	for e: Dictionary in item.effects_for("on_activate"):
		match e.effect:
			"talisman_action": sim.talismans.activate(owner,item,e,at,source)
			"delay_cooldown":
				if e.get("gate") == "hit" and not hit: continue
				if not delay_cooldowns(target, e, at, source).is_empty():
					sim.item_rules.after_delay(owner, item, at)
			"prime_item_attack":
				if e.get("gate") == "hit" and not hit: continue
				var origin := {"value": e.value, "replay_sources": Attribution.sources(source)}
				if e.has("attached_element"):
					origin.element = e.attached_element
					origin.until = at + roundi(e.duration * 1_000_000)
					owner.pending_item_attacks.erase(e.target_item)
				else:
					owner.pending_item_attacks[e.target_item] = e.value
				owner.pending_attack_origins[e.target_item] = origin
				emit("attack_primed", at, {"target_id": owner.id, "target_name": owner.definition.name, "primed_item_id": e.target_item, "value": e.value})
			"damage": pass
			"apply_status":
				if attack_blocked and e.target != "self": continue
				if e.status == "寒霜" and not attack.is_empty():
					continue # Applied before the hit's freeze trigger in attack_item.
				if e.gate == "always" or e.gate == "hit" and hit or e.gate == "hp_damage" and hp_loss > 0:
					apply_status(owner if e.target == "self" else target, e.status, e.value, owner, at, false, -1, source)
			"restore_capped":
				restore(owner, e.resource, e.value, at, BattleItemRules.restore_ceiling(owner, e), source)
			"cleanse_status":
				var removed := mini(layers(owner,e.status),int(e.value))
				consume(owner,e.status,removed,false)
				if removed>0: emit("status_removed",at,{"target_id":owner.id,"target_name":owner.definition.name,"status":e.status,"value":removed,"removal":"净化"})
			"restore_instant": restore(owner, e.resource, sim.equipment.restore_value(id,e.value,at), at, -1.0, source)
			"restore_armor":
				var bonus := link_bonus(owner)
				restore(owner, "armor", armor_restore_value(id, e.value, at), at, -1.0, source)
				var stamina_bonus: int = bonus.stamina_recovery.get(id, 0)
				if stamina_bonus > 0: restore(owner, "stamina", stamina_bonus, at, -1.0, source)
			"restore_ticks":
				if restore_token < 0:
					_serial += 1
					restore_token = _serial
					grant_temporary_buff(owner, item.id, {"until": maxi(int(owner.temporary_effects.get(item.id, {}).get("until", 0)), at + roundi(e.interval * e.ticks * 1_000_000)), "token": restore_token}, at)
				for tick in range(1, int(e.ticks) + 1):
					sim.queue.schedule(at + roundi(tick * float(e.interval) * 1_000_000), "t01_restore", {"member": owner, "resource": e.resource, "value": e.value, "item_id": item.id, "token": restore_token, "final_hp_tick": e.resource == "hp" and tick == int(e.ticks), "source": source.merged({"periodic":true})}, -3)
					sim._pending_restores += 1
			"cleanse_toxin":
				var removed := layers(owner, "毒蚀")
				consume(owner, "毒蚀", layers(owner, "毒蚀"), false)
				owner.toxin_immune_until_usec = at + roundi(e.duration * 1_000_000)
				grant_temporary_buff(owner, "toxin_immunity", {"until": owner.toxin_immune_until_usec}, at)
				if removed > 0: emit("status_removed", at, {"target_id": owner.id, "target_name": owner.definition.name, "status": "毒蚀", "value": removed, "removal": "净化"})
				emit("temporary_buff", at, {"target_id": owner.id, "target_name": owner.definition.name, "label": "毒蚀免疫", "duration": e.duration})
			"barrier":
				sim.cultivation.add_barrier(owner, barrier_restore_value(id, e.value, at), item.id)
			"resistance":
				grant_temporary_buff(owner, item.id, {"until": at + roundi(e.duration * 1_000_000), "element": e.element, "reduction": e.value, "replay_sources":Attribution.sources(source)}, at)
				sim.queue.schedule(at + roundi(e.duration * 1_000_000), "t01_wake", {}, -2)
				emit("temporary_buff", at, {"target_id": owner.id, "target_name": owner.definition.name, "label": "元素伤害减免", "value": e.value, "duration": e.duration})
			_: assert(false, "Unimplemented effect %s on %s" % [e.effect, item.id])
	# A linked body grants its periodic status once per activation, even at full armor.
	var linked_statuses: Dictionary = link_bonus(owner).periodic_status.get(id, {})
	for status: String in linked_statuses:
		apply_status(owner, status, linked_statuses[status], owner, at, false, -1, source)
	if item.is_consumable():
		var consumed := owner.inventory.use_consumable(id)
		emit("pill_used", at, {"owner_name": owner.definition.name, "item_id": item.id, "consumed": consumed})
		if consumed: sim.equipment.dispatch(owner,"pill" if item.category=="pill" else "talisman" if item.category=="talisman" else "other",at,{})
		if owner.inventory.get_instance(id).is_empty():
			sim.detach(id)
			return
		if consumed: sim.item_rules.attach(id)
	runtime.ready_at_usec = at + item.cooldown_usec
	sim.equipment.completed(id,at,cost)
	sim.timeline.restart(id, at)

# Only paid projectiles reserve their outgoing stacks early. Hit, defenses and
# on-contact branches still read the target when the projectile lands.
func launch_attack(owner: PartyMemberState, target: PartyMemberState, item: ItemData, source: Dictionary) -> void:
	var snapshot := {"flame":layers(owner,"附炎"), "resonance":{}, "supports":{}}
	var elements := [String(source.get("infusion", {}).get("element", item.element)).trim_prefix("base.element.")]
	if snapshot.flame > 0:
		snapshot.origins = Attribution.pool(owner,"附炎")
		if "fire" not in elements: elements.append("fire")
	for element: String in elements:
		if not T01Definition.STATUS_GROUPS.has(element): continue
		snapshot.resonance[element] = sim.cultivation.resonance(owner,target,element)
		snapshot.supports[element] = _resonance_sources(owner,target,element)
	source.launch_snapshot = snapshot
	if snapshot.flame > 0: consume(owner,"附炎",snapshot.flame,false)

func _resonance_sources(owner: PartyMemberState, target: PartyMemberState, element: String) -> Array:
	var result := []
	if resonance_cap(owner) == 0: return result
	var group: Array = T01Definition.STATUS_GROUPS[element]
	for status: String in group:
		var subject := owner if status == group[0] else target
		if layers(subject,status)>0:
			result.append({"label":status,"replay_sources":Attribution.pool(subject,status)})
		elif status=="雷蕴" and not owner.thunder_shields.is_empty():
			result.append({"label":status})
	return result

func attack_item(owner: PartyMemberState, target: PartyMemberState, item: ItemData, attack: Dictionary, at: int, source: Dictionary) -> Dictionary:
	var shield_before := target.barrier
	source.unarmored_before=target.armor<=0
	source = record_source(owner, source)
	sim.record_trace.begin_attack(source, at)
	emit("attack_started", at, {"target_id": target.id, "target_name": target.definition.name})
	var had_guard := not target.mountain_guard.is_empty()
	var had_strike := not owner.mountain_strike.is_empty()
	var weapon: bool = source.get("category",item.category) == "weapon" and source.get("spell",{}).get("opcode") != "weapon_union"
	var result := _attack_item(owner, target, item, attack, at, source, weapon)
	var shield_broken := shield_before > 0 and target.barrier <= 0
	if not result.get("talisman_blocked",false): sim.equipment.after_attack(owner,target,item,source,result,at,shield_before,result.get("critical",false))
	if result.hit and not weapon:
		sim.equipment.respond_to_hit(owner,target,source,result,at)
	sim.talismans.after_attack(owner,target,source,result,at,shield_broken)
	sim.record_trace.end()
	if shield_broken: sim.equipment.fill_empty_barrier(target,at)
	if had_guard and target.mountain_guard.is_empty() and target.hp > 0 and owner.hp > 0:
		# A ready second cast protects the next attack, never another part of this one.
		sim.cultivation.store_reserve(target, "guard_critical", at)
	if had_strike and owner.mountain_strike.is_empty() and owner.hp > 0 and target.hp > 0:
		sim.cultivation.store_reserve(owner, "force_critical", at)
	return result

func _attack_item(owner: PartyMemberState, target: PartyMemberState, item: ItemData, attack: Dictionary, at: int, source: Dictionary, weapon: bool) -> Dictionary:
	var art := sim.cultivation
	var p: Dictionary = source.get("spell", {})
	var launch: Dictionary = source.get("launch_snapshot",{})
	source.erase("launch_snapshot")
	var resonance: Dictionary = launch.get("resonance",{})
	var before := {}
	source.pre_paralyzed = target.paralyzed_until > at
	source.missing_ratio = minf(1, art.missing_resources(target) * float(p.get("missing_scale", 1)))
	for element: String in T01Definition.STATUS_GROUPS:
		if launch.is_empty(): resonance[element] = art.resonance(owner, target, element)
		for status: String in T01Definition.STATUS_GROUPS[element]: before[status] = layers(target, status)
	source.resonance = resonance
	# Frost can be added and spent before damage, but 玄水两仪 uses the pre-hit state.
	source.water_balance_before = layers(owner, "润脉") > 0 and (before["枯脉"] > 0 or before["寒霜"] > 0)
	source.entangle = layers(target, "缠绕")
	source.category = item.category if not source.has("category") else source.category
	# 百兵归元 uses the weapons' own damage, without activating a weapon or its procs.
	var union: bool = p.get("opcode") == "weapon_union"
	var flame: int = layers(owner,"附炎") if launch.is_empty() else launch.flame
	if union: flame = 0
	var flame_origins: Array = []
	source.flame = flame
	if not launch.is_empty(): source.resonance_sources = launch.supports
	if flame > 0:
		_record_status(source, "附炎")
		if launch.is_empty():
			flame_origins = Attribution.pool(owner,"附炎")
			if not source.has("resonance_sources"): source.resonance_sources = {}
			source.resonance_sources.fire = _resonance_sources(owner,target,"fire")
			consume(owner, "附炎", flame, false)
		else:
			flame_origins = launch.origins
		# A miss with 余焰 has a second, self-targeted refund row.
		emit("status_consumed",at,{"target_id":owner.id,"target_name":owner.definition.name,
			"attack_target_id":target.id,"status":"附炎","value":flame})
	var enchant: Dictionary = {}
	var returned_edge := 0.0
	if weapon:
		if not owner.return_edge.is_empty():
			returned_edge=q(art.barrier_from(owner,owner.return_edge)*.5)
			art.spend_barrier(owner,returned_edge,owner.return_edge)
			owner.return_edge=""
		if not owner.weapon_enchantment.is_empty():
			enchant=owner.weapon_enchantment.duplicate(true)
			owner.weapon_enchantment.clear()
	var item_accuracy := 0.0
	if weapon and source.get("kind")=="active" and source.get("item_id")==item.id and not source.has("spell") and sim._definitions.has(source.get("instance_id","")):
		item_accuracy=sim.equipment.accuracy(source.instance_id,at)+TalismanRules.bonus(owner,"sustained_accuracy",at)
	item_accuracy += float(source.get("followup_accuracy", 0))
	var link: Dictionary = source.get("infusion", {})
	var intrinsic_element: String = attack.get("hit_element", item.element)
	var attack_element: String = link.get("element", intrinsic_element) if link.get("part", 0) == 0 else intrinsic_element
	var chance := art.hit_chance(owner, target, float(item.combat.get("hit_chance", .95 if item.category == "spell" else .9)) + float(p.get("hit_bonus", 0))+item_accuracy, attack_element, at)
	var dodge_id := art.prepared(target, "dodge", at)
	var dodge := art.trigger(dodge_id, at) if not dodge_id.is_empty() else {}
	if not dodge.is_empty() or roll() >= chance:
		if not dodge.is_empty():
			sim.record_trace.resume(dodge.record_source)
			if dodge.has("agility"): apply_technique_status(target, "轻灵", dodge.agility, target, at)
			if dodge.has("advance_cd"):
				art.advance_wind(target, dodge_id, dodge, at)
			sim.record_trace.end()
		else: half_consume(target, "轻灵")
		if flame > 0 and art.spec(owner, "fire", 1, "余焰"): apply_technique_status(owner, "附炎", roundi(flame * .5), owner, at, false, -1, {"replay_sources":flame_origins})
		art.dodged(target, owner, at)
		var missed := {"target_id": target.id, "target_name": target.definition.name, "owner_name": owner.definition.name, "reason": "闪避" if not dodge.is_empty() else "未命中"}
		if not dodge.is_empty(): missed.dodge_spell_id = dodge.record_source.item_id
		emit("miss", at, missed)
		return {"hit": false, "hp_loss": 0.0, "armor_loss": 0.0, "effective": 0.0}
	if sim.talismans.block(target,at):
		return {"hit":false,"hp_loss":0.0,"armor_loss":0.0,"effective":0.0,"talisman_blocked":true}
	defer_thunder += 1
	if flame > 0 and art.spec(owner, "fire", 5, "火种不灭"): apply_technique_status(owner, "附炎", roundi(flame * .5), owner, at, false, -1, {"replay_sources":flame_origins})
	var critical := false
	var critical_scale := 1.5
	var reduction := 0.0
	# A paid strike stays stored through a miss, dodge or talisman block.
	var forced: Dictionary = {}
	if weapon and source.get("kind","active") == "active" and not source.get("periodic",false) and not owner.mountain_strike.is_empty():
		forced = owner.mountain_strike
		owner.mountain_strike = {}
		source.forced = forced
	var guard: Dictionary = {}
	var used_fatigue := 0
	var can_crit: bool = weapon or (not union and item.combat.get("physical_attack", false))
	# Only landed direct attacks reach here. Periodic and derived damage use damage() directly.
	if not target.mountain_guard.is_empty() and source.get("kind", "active") == "active" and not source.get("periodic", false):
		guard = target.mountain_guard
		target.mountain_guard = {}
		reduction = guard.reduction
	if can_crit:
		var fatigue_owner := art.status_source(target,"疲惫")
		var talisman_critical := TalismanRules.bonus(owner,"sustained_critical_chance",at) if weapon and source.get("kind") == "active" and not source.has("spell") else 0.0
		var achievement_critical := float(owner.definition.get("achievement_bonuses",{}).get("crit_bp",0))/10000.0 if weapon else 0.0
		var unresisted := .05+achievement_critical+talisman_critical+layers(target,"疲惫")*(.01+art.bonus(fatigue_owner,"earth",2,"困乏",.004)+art.bonus(fatigue_owner,"earth",4,"疲极",.006))
		var r := 0.0 if not forced.is_empty() else roll()
		var would_critical := not forced.is_empty() or r<clampf(unresisted,0,1)
		if would_critical and not guard.is_empty():
			reduction = 0.0
		if guard.is_empty():
			if not forced.is_empty():
				critical=true
				if attack.damage_type=="钝击": critical_scale=forced.blunt_critical
			else:
				var tenacity := layers(target,"坚韧")*(.01+art.bonus(target,"earth",2,"固岳",.004)+art.bonus(target,"earth",4,"岳体",.006))
				critical=r<clampf(unresisted-tenacity,0,1)
				if critical:
					used_fatigue=layers(target,"疲惫")
					half_consume(target,"疲惫")
					used_fatigue-=layers(target,"疲惫")
				elif would_critical:
					half_consume(target,"坚韧")
					if art.spec(target,"earth",3,"岳势反镇"): apply_technique_status(owner,"疲惫",1,target,at)
					if art.spec(target,"earth",5,"山岳不倾"): reduction=.2
	_serial += 1
	if critical and used_fatigue > 0: _record_status(source, "疲惫")
	if not union:
		var frost_attack := _serial
		for e: Dictionary in item.effects_for("on_activate"):
			if e.effect == "apply_status" and e.status == "寒霜": apply_status(target, e.status, e.value, owner, at, false, frost_attack)
		for e: Dictionary in p.get("statuses", []):
			if e.status == "寒霜": apply_technique_status(target, e.status, e.count, owner, at, false, frost_attack)
		var eligible_frost := layers(target,"寒霜")
		for batch: Dictionary in target.combat_statuses.get("寒霜",{}).get("batches",[]):
			if batch.get("frost_attack",-1) == frost_attack: eligible_frost -= mini(batch.count,batch.fresh_bonus)
		if (attack_element == "base.element.water" or link.get("element") == "base.element.water") and eligible_frost > 0:
			art.trigger_frost(owner, target, at, float(p.get("freeze_extra", 0)) if before["寒霜"] > 0 else 0.0)
	var parts: Array = source.get("components", [])
	# A commanded weapon or union belongs to the casting school, regardless of
	# weapon element. Attached damage and ordinary attacks have separate origins.
	var school: String = p.get("element", source.get("command_element", ""))
	var scale := owner.technique_scale(school) if not school.is_empty() else 1.0
	if parts.is_empty() or returned_edge > 0:
		parts = EquipmentMechanics.damage_parts(item, attack, returned_edge)
	if not link.is_empty(): BattleSimulation.Infusion.apply_part(parts, link)
	var weapon_parts: Array = []
	var components: Array = []
	for part: Dictionary in parts:
		var src := source.duplicate(true)
		src.primary = true
		src.damage_pct = float(src.get("damage_pct", 0)) - reduction
		if weapon and art.spec(owner, "metal", 5, "锋痕入骨"): src.damage_pct += before["锋痕"] * .01
		if not forced.is_empty() and part.type == "钝击": src.damage_pct += forced.blunt_pct
		if p.has("damage_layers"):
			var n := 0
			for status: String in p.damage_layers: n += before[status]
			src.damage_pct += minf(p.layer_cap, n * p.layer_ratio)
		if p.has("missing_scale"):
			var missing := art.missing_resources(target)
			src.damage_pct += minf(1, missing * float(p.missing_scale))
		var adjusted := adjusted_damage(owner, target, part.base, part.type, part.element, at, src, not union, scale * (critical_scale if critical else 1.0))
		if weapon:
			weapon_parts.append({"value":adjusted, "type":part.type, "element":part.element})
		src.adjusted = true
		src.critical = critical
		components.append({"value": adjusted, "type": part.type, "element": part.element, "source": src})
		if not enchant.is_empty() and part.main:
			var extra := source.duplicate(true)
			extra.erase("spell")
			extra.replay_sources=enchant.get("replay_sources",[])
			extra.replay_damage_kind="damage_status"
			extra.replay_status="兵刃附魔"
			extra.direct_elemental = false
			extra.erase("replay_flat_support")
			extra.damage_pct = -reduction
			extra.adjusted = true
			var raw_extra := source.duplicate(true)
			raw_extra.erase("spell")
			raw_extra.erase("replay_flat_support")
			raw_extra.damage_pct = -reduction
			var enchant_value := adjusted_damage(owner, target, part.original * enchant.ratio * owner.technique_scale("metal"), "法术型", "base.element.metal", at, raw_extra, true)
			extra.replay_supports=raw_extra.get("replay_supports",[])
			components.append({"value":enchant_value,"type":"法术型","element":"base.element.metal","source":extra})
	# Share the hit and shield phase, but never the physical critical multiplier.
	if attack.has("attachment"):
		var attached: Dictionary = attack.attachment
		var extra := source.duplicate(true)
		extra.damage_pct = -reduction
		extra.replay_sources = attached.replay_sources
		var value := adjusted_damage(owner, target, attached.value, "法术型", attached.element, at, extra, true)
		extra.adjusted = true
		components.append({"value": value, "type": "法术型", "element": attached.element, "source": extra})
	if flame > 0:
		var flame_source := source.duplicate(true)
		flame_source.erase("spell")
		flame_source.erase("replay_flat_support")
		flame_source.replay_sources=flame_origins
		flame_source.replay_damage_kind="damage_status"
		flame_source.replay_status="附炎"
		flame_source.direct_elemental = false
		flame_source.flame_packet = true
		flame_source.damage_pct = -reduction + art.bonus(owner, "fire", 2, "蕴火", .1) + art.bonus(owner, "fire", 4, "炎势炽盛", .2)
		var value := adjusted_damage(owner, target, flame, "法术型", "base.element.fire", at, flame_source, true)
		flame_source.adjusted = true
		components.append({"value":value, "type":"法术型", "element":"base.element.fire", "source":flame_source})
	components.sort_custom(func(a: Dictionary, b: Dictionary): return a.element != "base.element.none" and b.element == "base.element.none")
	var total := 0.0
	for part: Dictionary in components: total += part.value
	var round_context := {"special": not target.thunder_shields.is_empty() or not target.sword_screen.is_empty(), "entangle_used": {}, "defer_recharge": true, "broken": 0, "shield_total": 0.0}
	var absorption := art.absorption(target)
	round_context.allowance = q(total * absorption)
	var defense_damage := float(p.get("defense_damage", 0)) * scale
	if defense_damage > 0:
		# Its own absorption quota keeps the original hit and its attachments unchanged.
		# Allocate all shields together so that shield-break reactions still resolve once.
		var defense_source := source.merged({"defense_only": true, "label": item.display_name + "·盾甲追加"}, true)
		components.append({"value": defense_damage, "type": attack.damage_type, "element": intrinsic_element,
			"shield_allowance": q(defense_damage * absorption), "source": defense_source})
	var losses := settle_components(owner, target, components, round_context, at, true)
	var direct_hp_loss: float = losses.hp_loss
	var armor_loss: float = losses.armor_loss
	var effective: float = losses.effective
	var post_shield: float = losses.post_shield
	# Physical organs only qualify for these two metal reactions. In particular
	# neither crit eligibility nor the weapon's follow-up or fee rules change.
	var direct: bool = source.get("kind") == "active" and not union and not source.get("periodic",false)
	var physical_organ: bool = direct and "器官" in item.tags and attack.damage_type in ["斩击","穿刺","钝击"]
	var triggers_marks: bool = weapon or physical_organ or (direct and T01Definition.is_physical_throwable(item.category, attack.damage_type))
	if triggers_marks and owner.hp > 0 and target.hp > 0 and before["锋痕"] > 0:
		var marks: int = before["锋痕"]
		var retained := roundi(marks * .25) if art.spec(owner, "metal", 1, "留痕") else 0
		var mark_sources := Attribution.pool(target,"锋痕")
		consume(target, "锋痕", marks - retained)
		var mark_result := damage(owner, target, marks, "法术型", "base.element.metal", at, {"kind":"derived", "label":"锋痕", "replay_sources":mark_sources, "damage_pct":art.bonus(owner,"metal",2,"刻痕",.1)+art.bonus(owner,"metal",4,"深痕",.2)}, false, round_context)
		if mark_result.get("hp_loss",0) > 0 and art.spec(owner,"metal",3,"锋痕见血"): apply_technique_status(target,"流血",1,owner,at,false,-1,{"replay_sources":mark_sources})
	var burst_armor_loss := 0.0
	if not union:
		burst_armor_loss = art.after_primary(owner, target, item, p, before, losses, source, at, round_context)
		if p.get("burst_armor_only",false): effective = q(effective + burst_armor_loss)
	var can_reflect: bool = (weapon and post_shield > 0) or (physical_organ and losses.primary_passed_shield)
	if target.hp > 0 and owner.hp > 0 and can_reflect and layers(target,"反锋") > 0:
		var n := layers(target,"反锋")
		var counter_sources := Attribution.pool(target,"反锋")
		consume(target,"反锋",n - (roundi(n * .25) if art.spec(target,"metal",1,"回锋") else 0))
		var counter := damage(target,owner,n,"法术型","base.element.metal",at,{"kind":"counter","label":"反锋","replay_sources":counter_sources,"damage_pct":art.bonus(target,"metal",2,"蕴锋",.1)+art.bonus(target,"metal",4,"化锋",.2)},false,{"special":art.has_special(owner)})
		if counter.get("hp_loss",0)>0 and art.spec(target,"metal",3,"反锋生痕"): apply_technique_status(owner,"锋痕",1,target,at,false,-1,{"replay_sources":counter_sources})
		if weapon and art.spec(target,"metal",5,"反锋镇兵") and sim.timeline.timers.has(source.get("instance_id","")): sim.state.item_runtime[source.instance_id].next_cd_extra = 1_000_000
	if target.hp > 0 and armor_loss + burst_armor_loss > 0 and target != owner:
		art.armor_counter(target, owner, armor_loss + burst_armor_loss, at)
	if target.hp > 0 and guard.has("tenacity"): apply_technique_status(target,"坚韧",guard.tenacity,target,at,false,-1,guard.record_source)
	if weapon and critical and forced.is_empty() and before["疲惫"] > 0:
		if art.spec(owner,"earth",3,"乏极成伤"): apply_technique_status(target,"重伤",1,owner,at)
		if art.spec(owner,"earth",5,"疲势崩裂") and target.hp>0: damage(owner,target,used_fatigue*2,"法术型","base.element.earth",at,{"kind":"derived","label":"疲势崩裂"},false,{"special":art.has_special(target)})
	if weapon and not forced.is_empty() and forced.has("injury") and effective > 0: apply_technique_status(target,"重伤",forced.injury,owner,at,false,-1,forced.record_source)
	if weapon and enchant.has("bleed") and direct_hp_loss > 0: apply_technique_status(target,"流血",enchant.bleed,owner,at,false,-1,{"replay_sources":enchant.get("replay_sources",[])})
	var result := {"hit":true,"hp_loss":direct_hp_loss,"primary_hp_loss":losses.primary_hp_loss,"armor_loss":armor_loss,"effective":effective,"post_shield":post_shield,"critical":critical}
	if weapon:
		# Counters precede the roll/payment. Keep recharge and shield-break
		# listeners after the immediate chase, even if only the chase breaks it.
		sim.equipment.respond_to_hit(owner,target,source,result,at)
		if owner.hp > 0 and target.hp > 0: art.followup(owner,target,item,weapon_parts,at)
	if target.hp > 0 and effective > 0: on_attacked(target,at)
	defer_thunder -= 1
	if target.hp > 0: convert_thunder(target,at)
	if owner.hp > 0: convert_thunder(owner,at)
	return result

# A mixed weapon and its follow-up each get one shield allocation, then
# resolve each component in order against the armor still present.
func settle_components(owner: PartyMemberState, target: PartyMemberState, components: Array, round_context: Dictionary, at: int, active: bool) -> Dictionary:
	var hp_before := target.hp
	var armor_before := target.armor
	allocate_attack_shields(owner,target,components,round_context,at)
	round_context.guard = _guard_for_attack(owner,target,components,at,active)
	round_context.multiple_parts = components.size() > 1
	# Shield damage is already committed even when the counter kills the attacker.
	var effective: float = round_context.shield_total if owner.hp <= 0 else 0.0
	var post_shield := 0.0
	# Spell-only conversions exclude independent packets (e.g. 附炎).
	var primary_hp_loss := 0.0
	var primary_effective := 0.0
	var primary_passed_shield := false
	var fire_primary_damaged_armor := false
	for part: Dictionary in components:
		if owner.hp <= 0: break
		if part.source.get("defense_only", false):
			if part.shield_loss <= 0 and (target.hp <= 0 or target.armor <= 0): continue
		elif target.hp <= 0: continue
		round_context.allocated_shield = part.shield_loss
		var result := damage(owner, target, part.value, part.type, part.element, at, part.source, active, round_context)
		effective += result.get("effective", 0)
		post_shield += result.get("post_shield", 0)
		if part.source.get("primary", false):
			primary_hp_loss += result.get("hp_loss", 0.0)
			primary_effective += result.get("effective", 0.0)
			if result.get("post_shield", 0) > 0: primary_passed_shield = true
			if part.element == "base.element.fire" and result.get("armor_loss", 0) > 0:
				fire_primary_damaged_armor = true
	var hp_loss := maxf(0, hp_before - target.hp)
	var armor_loss := maxf(0, armor_before - target.armor)
	if hp_loss > 0: sim.item_rules.after_hp_loss(target, at)
	round_context.erase("guard")
	round_context.erase("multiple_parts")
	round_context.erase("allocated_shield")
	round_context.erase("allowance")
	return {"hp_loss": hp_loss, "armor_loss": armor_loss, "effective": effective, "post_shield": post_shield,
		"primary_hp_loss": q(primary_hp_loss), "primary_effective": q(primary_effective),
		"primary_passed_shield": primary_passed_shield, "fire_primary_damaged_armor": fire_primary_damaged_armor}

# Consume the complete quota before notifying any broken layer. A single
# counter uses all shield loss, including a partial hit on the next layer.
func _absorb_thunder(target: PartyMemberState, available: float, at: int, broken_origins: Array) -> float:
	var absorbed := 0.0
	while available > 0 and not target.thunder_shields.is_empty():
		var used := q(minf(available,target.thunder_shields[0]))
		shield_absorbed(target,used,thunder_origin(target),"thunder_shield",at)
		target.thunder_shields[0] = q(target.thunder_shields[0]-used)
		available = q(available-used)
		absorbed += used
		if target.thunder_shields[0] <= 0:
			target.thunder_shields.pop_front()
			broken_origins.append(pop_thunder_origin(target))
	return q(absorbed)

# An attack shares one shield phase across its attribute/physical components.
# Deduct the complete actual shield loss before reacting; a lethal shield counter
# then cancels every still-unsettled armor/HP component of that same attack.
func allocate_attack_shields(owner: PartyMemberState, target: PartyMemberState, parts: Array, context: Dictionary, at: int) -> void:
	context.shield_resource = "sword_screen" if not target.sword_screen.is_empty() else ("thunder_shield" if not target.thunder_shields.is_empty() else "barrier")
	var allowance: float = context.allowance
	var broken_origins: Array = []
	var screen: Dictionary = {}
	var barrier_before := target.barrier
	var total := 0.0
	for part: Dictionary in parts:
		if part.has("shield_allowance"):
			allowance = part.shield_allowance
		var available := q(minf(part.value,allowance))
		var absorbed := 0.0
		if context.special and not target.sword_screen.is_empty():
			absorbed = q(minf(target.sword_screen.value,available))
			shield_absorbed(target,absorbed,target.sword_screen,"sword_screen",at)
			target.sword_screen.value = q(target.sword_screen.value-absorbed)
			if target.sword_screen.value <= 0:
				screen = target.sword_screen.duplicate(true)
				target.sword_screen.clear()
		elif context.special:
			absorbed = _absorb_thunder(target,available,at,broken_origins)
		elif target.barrier > 0:
			absorbed = q(minf(target.barrier,available))
			sim.cultivation.spend_barrier(target,absorbed,"",true,at)
		allowance = q(allowance-absorbed)
		part.shield_loss = absorbed
		total += absorbed
	context.shield_total = q(total)
	if not broken_origins.is_empty() or not screen.is_empty() or barrier_before > 0 and target.barrier <= 0:
		emit("shield_broken", at, {"target_id": target.id, "target_name": target.definition.name, "resource": context.shield_resource})
	if not screen.is_empty(): sim.cultivation.shield_broken(target,owner,context,at,screen)
	for origin: Dictionary in broken_origins:
		sim.cultivation.shield_broken(target,owner,context,at,{},origin.get("replay_sources",[]))
	if target.barrier < barrier_before: wake_barrier_items(target,at)
	if owner.hp <= 0 and total > 0:
		emit("shield_interrupted",at,{"target_id":target.id,"target_name":target.definition.name,"value":total,"resource":context.shield_resource})

# Attack first, defense second. The portrait uses the same direction as damage.
static func element_relation(attack: String, defense: String) -> int:
	if not COUNTERS.has(attack) or not COUNTERS.has(defense): return 0
	if defense in COUNTERS[attack]: return 1
	if attack in COUNTERS[defense]: return -1
	return 0

# A status payout can share an elemental hit's shield allowance without
# inheriting its matchup. Equipment and spell reactions opt in at the source.
func _element_matchup(owner: PartyMemberState, target: PartyMemberState, element: String, source: Dictionary) -> int:
	if not COUNTERS.has(element) or source.get("defense_only", false) or source.get("periodic", false):
		return 0
	if not source.get("direct_elemental", source.get("kind", "active") in ["active", "followup"]):
		return 0
	if rank(owner) < COUNTER_MIN_RANK or rank(target) < COUNTER_MIN_RANK: return 0
	return element_relation(element, target.defense_element.trim_prefix("base.element."))

func _counter_bonus(owner: PartyMemberState, target: PartyMemberState, element: String, source: Dictionary) -> float:
	var bonus := 0.1 if sim.cultivation.general(owner,element,2,"乘克") else 0.0
	if source.get("primary",false):
		bonus += float(source.get("spell",{}).get("counter_bonus",0))
	var defense := target.defense_element.trim_prefix("base.element.")
	if target.body_element == target.defense_element and sim.cultivation.general(target,defense,2,"逆克"):
		bonus -= 0.1
	return bonus

func adjusted_damage(owner: PartyMemberState, target: PartyMemberState, base: float, attack_type: String, element_id: String, at: int, source: Dictionary, active: bool, critical := 1.0) -> float:
	assert(attack_type in EffectSystem.ARMOR_MULTIPLIERS, "Unknown attack type " + attack_type)
	var supports: Array = []
	if source.has("replay_flat_support"):
		supports.append(source.replay_flat_support.merged({"label":"攻击强化","flat":true}))
	var multiplier := EffectSystem.armor_multiplier(attack_type, target.armor_type)
	multiplier += float(owner.definition.get("achievement_bonuses",{}).get("damage_bp",0))/10000.0
	var element := element_id.trim_prefix("base.element.")
	if active and T01Definition.STATUS_GROUPS.has(element):
		var resonance: Dictionary = source.get("resonance",{})
		multiplier += resonance[element] if resonance.has(element) else sim.cultivation.resonance(owner,target,element)
		var origins: Dictionary = source.get("resonance_sources",{})
		var contributors: Array = origins[element] if origins.has(element) else _resonance_sources(owner,target,element)
		for contribution: Dictionary in contributors:
			_record_status(source,contribution.label)
			if contribution.has("replay_sources"): supports.append(contribution)
		if element in ["fire", "thunder"] and layers(target, "缠绕") > 0:
			_record_status(source, "缠绕")
			var binder := sim.cultivation.status_source(target,"缠绕")
			multiplier += int(source.get("entangle", layers(target, "缠绕"))) * .02 * (1+sim.cultivation.bonus(binder,"wood",2,"紧缚",.2)+sim.cultivation.bonus(binder,"wood",4,"盘根愈固",.3))
			supports.append({"label":"缠绕","replay_sources":Attribution.pool(target,"缠绕")})
	if source.get("kind", "active") in ["active", "counter", "followup"]:
		for effect: Dictionary in target.temporary_effects.values():
			if effect.get("element") == element_id and int(effect.until) > at:
				multiplier -= float(effect.reduction)
				supports.append({"label":"元素伤害减免","value":-float(effect.reduction),"replay_sources":effect.get("replay_sources",[])})
	multiplier += sim.cultivation.damage_bonus(owner,target,element,attack_type,source,active)
	multiplier += sim.equipment.incoming(target,attack_type,source)
	multiplier += sim.talismans.damage_modifier(owner,target,source,at)
	if attack_type in ["斩击", "穿刺", "钝击"]:
		for effect: Dictionary in owner.temporary_effects.values():
			if int(effect.get("until", 0)) > at:
				multiplier += float(effect.get("physical_bonus", 0))
				if float(effect.get("physical_bonus", 0)) > 0: _record_status(source, "物理攻击提高")
				if float(effect.get("physical_bonus",0))>0: supports.append({"label":"物理攻击提高","value":float(effect.physical_bonus),"replay_sources":effect.get("replay_sources",[])})
	# Bookkeeping only: a single additive support has an exact counterfactual.
	# Overlapping/chance-based interactions retain participation, not invented totals.
	if not source.get("adjusted",false):
		if supports.size()==1 and supports[0].has("value"):
			var support: Dictionary = supports[0]
			var without := maxf(0,base-float(support.value))*multiplier if support.get("flat",false) else base*(multiplier-float(support.value))
			support.without = q(maxf(0,without)*critical)
			support.metric = "damage_assist" if float(support.value)>0 else "damage_mitigated"
		source.replay_supports = supports
	return q(base if source.get("adjusted", false) else maxf(0, base * multiplier) * critical)

# The replay's single-support comparison must pass through the same layers as
# the real hit. Neither an absent armor pool nor the bypass share gets scaled.
static func _post_shield_losses(amount: float, armor: float, hp: float, armor_rate: float, hp_rate: float, bypass := 0.0) -> Dictionary:
	var absorbed := 0.0
	var to_hp := amount
	if armor > 0 and hp > 0:
		var incoming := q((amount - bypass) * armor_rate)
		absorbed = q(minf(armor, incoming))
		# Convert actual armor loss back to unscaled damage. A fully absorbed
		# rounded hit leaves only the bypass, never a rounding remainder.
		to_hp = bypass if absorbed >= incoming else maxf(bypass, amount - absorbed / armor_rate)
	return {"armor":absorbed, "hp":q(minf(hp, to_hp * hp_rate)), "incoming":q(to_hp * hp_rate)}

# Compute the same post-shield factors for a mixed attack preview and its real hits.
func _damage_rates(owner: PartyMemberState, target: PartyMemberState, remaining: float, element: String, source: Dictionary, allow_reactions: bool) -> Dictionary:
	var p: Dictionary = source.get("spell",{})
	var defense_only := bool(source.get("defense_only",false))
	var bypass := q(remaining * minf(1, layers(target, "破甲") * (.01+sim.cultivation.bonus(owner,"fire",2,"初熔",.005)+sim.cultivation.bonus(owner,"fire",4,"深熔",.005)))) if allow_reactions and element == "fire" else 0.0
	# Shields have already spent their unmodified allowance. A bypass goes
	# straight to HP, and an empty armor pool never applies the armor factor.
	var matchup := _element_matchup(owner, target, element, source)
	var bonus := _counter_bonus(owner,target,element,source) if matchup > 0 else 0.0
	var armor_rate := 1.0 + matchup * COUNTER_ARMOR_STEP + bonus
	var hp_bonus := matchup * COUNTER_HP_STEP + bonus
	# The published branch key armor_bonus multiplies only damage reaching HP.
	if source.get("primary", false):
		hp_bonus += float(p.get("armor_bonus", 0))
	var hp_rate := 0.0 if defense_only else 1.0 + hp_bonus
	if source.get("label")=="灼烧" and sim.cultivation.spec(owner,"fire",5,"灼骨"): hp_rate *= 1.5
	return {"armor":armor_rate,"hp":hp_rate,"bypass":bypass}

# A charge belongs to one attack. Include every direct component in its threshold,
# then share the absorption budget across those components and discard any surplus.
func _guard_for_attack(owner: PartyMemberState, target: PartyMemberState, parts: Array, at: int, active: bool) -> Dictionary:
	var id := sim.equipment.ready_reserve(target,"guard_hp",at)
	if id.is_empty() or owner==target or owner.hp<=0: return {}
	var rule := EquipmentMechanics.config(sim._definitions[id])
	var armor := target.armor
	var hp := target.hp
	for part: Dictionary in parts:
		var src: Dictionary = part.source
		var amount := q(part.value-part.shield_loss)
		var reactions: bool = active and src.get("spell",{}).get("opcode")!="weapon_union"
		var rates := _damage_rates(owner,target,amount,part.element.trim_prefix("base.element."),src,reactions)
		var losses := _post_shield_losses(amount,armor,hp,rates.armor,rates.hp,rates.bypass)
		armor=q(armor-losses.armor)
		if src.get("primary",false):
			armor=q(armor-minf(armor,losses.armor*src.get("spell",{}).get("armor_only",0)))
		if not TalismanRules.direct(src): continue
		hp=q(hp-losses.hp)
		if hp<target.hp and hp<=target.maximum("hp")*rule.threshold:
			return {"id":id,"left":rule.power}
	return {}

func _guard_loss(target: PartyMemberState, incoming: float, at: int, guard: Dictionary) -> float:
	if incoming<=0 or guard.get("left",0)<=0: return incoming
	var id: String = guard.id
	if not guard.has("spent"):
		sim.equipment.spend_reserve(id,at)
		guard.spent=true
	var absorbed := minf(guard.left,incoming)
	guard.left=q(guard.left-absorbed)
	emit("replay_assist",at,{"metric":"damage_mitigated","value":absorbed,"target_id":target.id,
		"label":sim._definitions[id].display_name,"replay_sources":Attribution.sources(item_source(id))})
	return q(incoming-absorbed)

func record_supports(source: Dictionary, target: PartyMemberState, at: int, actual: float, armor: float, hp: float, armor_rate: float, hp_rate: float, exact: bool, multiple_parts: bool) -> void:
	for support: Dictionary in source.get("replay_supports",[]):
		var quantified: bool = exact and support.has("without")
		var losses := _post_shield_losses(support.without, armor, hp, armor_rate, hp_rate) if quantified else {}
		# A reduction can keep a ready mirror from triggering. A single
		# component is still exact when neither case reaches the threshold.
		if quantified and support.metric == "damage_mitigated" and TalismanRules.direct(source):
			var id := sim.equipment.ready_reserve(target,"guard_hp",at)
			if not id.is_empty():
				var rule := EquipmentMechanics.config(sim._definitions[id])
				quantified = not multiple_parts and (losses.hp == 0 or q(hp-losses.hp) > target.maximum("hp")*rule.threshold)
		var event := {"target_id":target.id,"label":support.label,"replay_sources":support.get("replay_sources",[]),"quantified":quantified}
		emit("replay_support",at,event)
		if quantified:
			var other := float(losses.armor) + float(losses.hp)
			var value := maxf(0,actual-other) if support.metric=="damage_assist" else maxf(0,other-actual)
			emit("replay_assist",at,event.merged({"metric":support.metric,"value":value}))

func _record_status(source: Dictionary, status: String) -> void:
	if not source.has("record_statuses"): source.record_statuses = []
	if status not in source.record_statuses: source.record_statuses.append(status)

func damage(owner: PartyMemberState, target: PartyMemberState, base: float, attack_type: String, element_id: String, at: int, source: Dictionary, active: bool, round_context: Dictionary, critical := 1.0) -> Dictionary:
	var mode: String = source.get("kind", "active")
	var scope: Dictionary = sim.record_trace.current()
	var separate: bool = scope.is_empty() or not active and (scope.get("record_mode", "") != mode or scope.get("label", "") != source.get("label", "") or scope.get("owner_id", "") != source.get("owner_id", owner.id))
	if separate:
		sim.record_trace.begin(sim.record_trace.capture(record_source(owner, source)), at, mode)
		emit("attack_started", at, {"target_id": target.id, "target_name": target.definition.name})
	var result := _damage(owner, target, base, attack_type, element_id, at, source, active, round_context, critical)
	if result.get("hp_loss", 0) > 0 and not round_context.has("allocated_shield"):
		sim.item_rules.after_hp_loss(target, at)
	if separate: sim.record_trace.end()
	return result

func _damage(owner: PartyMemberState, target: PartyMemberState, base: float, attack_type: String, element_id: String, at: int, source: Dictionary, active: bool, round_context: Dictionary, critical := 1.0) -> Dictionary:
	var defense_only := bool(source.get("defense_only", false))
	if target.hp <= 0 and not (defense_only and round_context.get("allocated_shield", 0) > 0):
		return {}
	# Whole attacks and follow-ups already checked avoidance before shield allocation.
	if not active and not round_context.has("allocated_shield") and TalismanRules.direct(source) and sim.talismans.block(target,at):
		return {"hp_loss":0.0,"armor_loss":0.0,"effective":0.0,"post_shield":0.0,"talisman_blocked":true}
	var shield_resource: String = round_context.get("shield_resource", "sword_screen" if not target.sword_screen.is_empty() else ("thunder_shield" if not target.thunder_shields.is_empty() else "barrier"))
	var armor_before := target.armor
	var hp_before := target.hp
	var element := element_id.trim_prefix("base.element.")
	var owner_alive := owner.hp>0
	var adjusted := base if defense_only else adjusted_damage(owner, target, base, attack_type, element_id, at, source, active, critical)
	var allow_reactions: bool = active and source.get("spell", {}).get("opcode") != "weapon_union"
	if allow_reactions and element in ["fire", "thunder"] and layers(target, "缠绕") > 0 and not round_context.get("entangle_used", {}).has(element):
		var binder := sim.cultivation.status_source(target,"缠绕")
		var ordinal := sim.cultivation.count(binder,"entangle")
		if not (sim.cultivation.spec(binder,"wood",5,"盘根不绝") and ordinal % 3 == 0): consume(target, "缠绕", 1)
		if sim.cultivation.spec(binder,"wood",3,"缚毒相生"): apply_technique_status(target,"毒蚀",1,binder,at)
		if sim.cultivation.spec(binder,"wood",3,"缠生回息"): apply_technique_status(binder,"生机",1,binder,at)
		if not round_context.has("entangle_used"): round_context.entangle_used = {}
		round_context.entangle_used[element] = true
	var remaining := adjusted
	var shield_loss := 0.0
	var barrier_before := target.barrier
	if round_context.has("allocated_shield"):
		shield_loss = round_context.allocated_shield
	elif round_context.get("special", false) and not target.sword_screen.is_empty():
		shield_loss = q(minf(target.sword_screen.value,minf(adjusted,float(round_context.get("allowance",adjusted*target.sword_screen.absorption)))))
		shield_absorbed(target,shield_loss,target.sword_screen,"sword_screen",at)
		target.sword_screen.value = q(target.sword_screen.value-shield_loss)
		if target.sword_screen.value <= 0:
			var screen := target.sword_screen.duplicate()
			target.sword_screen.clear()
			emit("shield_broken", at, {"target_id": target.id, "target_name": target.definition.name, "resource": shield_resource})
			sim.cultivation.shield_broken(target,owner,round_context,at,screen)
	elif round_context.get("special", false):
		var allowance := q(minf(adjusted, float(round_context.get("allowance", adjusted * sim.cultivation.absorption(target)))))
		var broken_origins := []
		shield_loss = _absorb_thunder(target,allowance,at,broken_origins)
		round_context.shield_total = q(float(round_context.get("shield_total",0))+shield_loss)
		for origin: Dictionary in broken_origins:
			emit("shield_broken", at, {"target_id": target.id, "target_name": target.definition.name, "resource": shield_resource})
			sim.cultivation.shield_broken(target,owner,round_context,at,{},origin.get("replay_sources",[]))
	elif target.barrier > 0:
		shield_loss = q(minf(target.barrier, minf(adjusted, float(round_context.get("allowance", adjusted * 0.3)))))
		sim.cultivation.spend_barrier(target,shield_loss,"",true,at)
		if target.barrier <= 0: emit("shield_broken", at, {"target_id": target.id, "target_name": target.definition.name, "resource": shield_resource})
	if round_context.has("allowance"):
		round_context.allowance = q(round_context.allowance - shield_loss)
	remaining = q(remaining - shield_loss)
	if owner_alive and owner.hp <= 0:
		emit("shield_interrupted", at, {"target_id": target.id, "target_name": target.definition.name, "value": shield_loss, "resource": shield_resource})
		return {"effective":shield_loss,"adjusted":adjusted,"hp_loss":0.0,"post_shield":0.0}
	var post_shield := remaining
	var p: Dictionary = source.get("spell",{})
	var rates := _damage_rates(owner,target,remaining,element,source,allow_reactions)
	var bypass: float = rates.bypass
	var armor_rate: float = rates.armor
	var hp_rate: float = rates.hp
	var losses := _post_shield_losses(remaining,target.armor,target.hp,armor_rate,hp_rate,bypass)
	var armor_loss: float = losses.armor
	target.armor = q(target.armor - armor_loss)
	var extra_armor := 0.0
	if source.get("primary", false) and target.armor > 0 and p.has("armor_only"):
		extra_armor = q(minf(target.armor, armor_loss * p.armor_only))
		target.armor = q(target.armor - extra_armor)
		if extra_armor > 0:
			emit("armor_only", at, {"value":extra_armor, "target_id":target.id, "target_name":target.definition.name, "label":"裂冰"})
	var hp_loss: float = losses.hp
	var guard: Dictionary = round_context.get("guard",{})
	if hp_loss>0 and owner!=target and TalismanRules.direct(source):
		if not round_context.has("allocated_shield"):
			var id := sim.equipment.ready_reserve(target,"guard_hp",at)
			if not id.is_empty():
				var rule := EquipmentMechanics.config(sim._definitions[id])
				if q(target.hp-hp_loss)<=target.maximum("hp")*rule.threshold:
					guard={"id":id,"left":rule.power}
		# Absorb before clamping lethal damage, so overkill can still be fatal.
		if not guard.is_empty(): hp_loss=minf(target.hp,_guard_loss(target,losses.incoming,at,guard))
	target.hp = q(target.hp - hp_loss)
	if hp_loss>0 and source.get("flame_packet",false) and sim.cultivation.spec(owner,"fire",3,"炎入灼痕"): apply_technique_status(target,"灼烧",2,owner,at,false,-1,source)
	if bypass>0 and hp_loss>0 and sim.cultivation.spec(owner,"fire",3,"熔火生灼"): apply_technique_status(target,"灼烧",2,owner,at)
	var side := 0 if owner == sim.state.teams[0][0] else 1
	sim.state.damage_totals[side] += hp_loss
	var event := source.duplicate()
	event.damage_type = attack_type
	event.element = element_id
	event.shield_resource = shield_resource
	event.armor_depleted = armor_before > 0 and target.armor <= 0
	event.record_statuses = source.get("record_statuses", [])
	event.merge({"owner_name": owner.definition.name, "owner_id": owner.id, "side": side, "target_name": target.definition.name, "target_id": target.id, "value": hp_loss, "hp_after": target.hp, "armor_absorbed": armor_loss, "shield_absorbed": shield_loss, "blocked": armor_loss + shield_loss, "adjusted_damage": adjusted, "stamina_cost": source.get("stamina_cost", 0), "label": source.get("label", "" )}, true)
	if source.has("trait_id"):
		event.owner_id = source.owner_id
		event.owner_name = source.owner_name
	emit("damage", at, event)
	# A threshold and a shared absorption budget invalidate a simple
	# with/without comparison. Keep attribution, without claiming an amount.
	var exact_support: bool = guard.is_empty() and shield_loss == 0 and barrier_before == 0 and not round_context.get("special",false) and bypass == 0 and not p.has("armor_only")
	record_supports(source,target,at,hp_loss+armor_loss+shield_loss,armor_before,hp_before,armor_rate,hp_rate,exact_support,round_context.get("multiple_parts",false))
	if barrier_before > target.barrier:
		wake_barrier_items(target, at)
		if not round_context.has("allocated_shield"): sim.equipment.fill_empty_barrier(target,at)
	if adjusted > 0 and target.hp > 0 and source.get("kind", "active") == "active" and not source.has("resonance"):
		on_attacked(target, at)
	if not round_context.get("defer_recharge", false) and target.hp > 0:
		convert_thunder(target, at)
	if hp_before > 0 and target.hp == 0:
		emit("fallen", at, {"target_id": target.id, "target_name": target.definition.name})
	return {"effective": q(shield_loss + armor_loss + extra_armor + hp_loss), "adjusted": adjusted, "hp_loss": hp_loss, "post_shield": armor_loss if defense_only else post_shield, "armor_loss":armor_loss}

func direct_hp(member: PartyMemberState, amount: float, source: PartyMemberState, at: int, label: String, damage_bonus := 0.0) -> void:
	var separate: bool = sim.record_trace.current().get("record_mode", "") != "dot"
	if separate: sim.record_trace.begin(record_source(source, {"label": label}), at, "derived")
	var bonus := float(source.definition.get("achievement_bonuses",{}).get("damage_bp",0))/10000.0 if source != member else 0.0
	var actual := q(minf(member.hp, amount*(1.0+damage_bonus+bonus)))
	member.hp = q(member.hp - actual)
	var side := 0 if source == sim.state.teams[0][0] else 1
	sim.state.damage_totals[side] += actual
	emit("status_damage", at, record_source(source, {"target_id": member.id, "target_name": member.definition.name, "value": actual, "status": label}))
	if actual > 0: sim.item_rules.after_hp_loss(member, at)
	if member.hp == 0:
		emit("fallen", at, {"target_id": member.id, "target_name": member.definition.name})
	if separate: sim.record_trace.end()

func paralyze(member: PartyMemberState, at: int) -> void:
	paralyze_until(member, at, at + 1_000_000)

func paralyze_until(member: PartyMemberState, at: int, expiry: int) -> void:
	var previous := member.paralyzed_until
	member.paralyzed_until = maxi(previous, expiry)
	sim.queue.schedule(member.paralyzed_until, "t01_wake", {}, -2)
	emit("control", at, {"target_id": member.id, "target_name": member.definition.name, "status": "麻痹", "until": member.paralyzed_until, "previous_expiry": previous})

func freeze(member: PartyMemberState, duration: int, at: int) -> void:
	sim.timeline.apply_control(member, "freeze", "all", duration, "frost", at)

func on_attacked(member: PartyMemberState, at: int) -> void:
	if member.frozen_until > at:
		return
	var linked_statuses: Dictionary = link_bonus(member).reactive_status
	for id: String in sim._definitions:
		if sim._owners[id] != member:
			continue
		var rt: Dictionary = sim.state.item_runtime[id]
		if sim.timeline.blocked(id, at, true) or not rt.entered or at < int(rt.get("reactive_ready", 9_000_000)):
			continue
		for e: Dictionary in sim._definitions[id].effects_for("on_attacked"):
			if e.effect == "apply_status" and apply_status(member, e.status, e.value + linked_statuses.get(id, {}).get(e.status, 0), member, at, false, -1, item_source(id)):
				emit("replay_trigger",at,item_source(id))
				rt.reactive_ready = at + roundi(e.cooldown * 1_000_000)
				sim.timeline.timers[id].reactive = float(e.cooldown)*1_000_000

func stop_full_barrier_items(member: PartyMemberState, at: int, excluded_id := "") -> void:
	if sim.state.phase != GameState.Phase.BATTLE: return
	# Another action in this same batch can already spend the full shield.
	for id: String in sim._definitions:
		if id == excluded_id or sim._owners[id] != member or not sim._definitions[id].combat.get("barrier_full_stop", false): continue
		var runtime: Dictionary = sim.state.item_runtime[id]
		if not runtime.get("barrier_stopped", false):
			runtime.barrier_stopped = true
			sim.timeline.sync(id, at)

func wake_barrier_items(member: PartyMemberState, at: int) -> void:
	for id: String in sim._definitions:
		if sim._owners[id] == member and sim.state.item_runtime[id].get("barrier_stopped", false):
			var rt: Dictionary = sim.state.item_runtime[id]
			rt.barrier_stopped = false
			rt.ready_at_usec = at + sim._definitions[id].cooldown_usec
			sim._schedule(id, rt.ready_at_usec)

func refresh_equipment(member: PartyMemberState, excluded_id: String = "") -> void:
	member._barrier_equipment_revision = -1
	member.armor_capacity_sources.clear()
	sim.equipment.reserves.erase(member)
	var intervals := {}
	member.armor_type_sources.clear()
	var armor_weights := {}
	var element_weights := {}
	var monster := sim._registry.has_enemy(member.id)
	var ordered: Array = member.inventory.get_instances()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary): return a.cell.y < b.cell.y if a.cell.y != b.cell.y else a.cell.x < b.cell.x)
	var body := ""
	member.body_element="base.element.none"
	for entry: Dictionary in ordered:
		if entry.instance_id == excluded_id: continue
		var item := sim._registry.item_for_entry(entry)
		var rule := EquipmentMechanics.config(item)
		if rule.get("op") == "reserve" or (rule.get("op") == "listener" and rule.has("icd")):
			sim.equipment.index_interval(intervals, entry.instance_id, rule)
		if rule.get("op")=="reserve":
			member.armor_capacity_sources[item.id]=maxi(member.armor_capacity_sources.get(item.id,0),item.armor_capacity)
		else:
			member.armor_capacity_sources[entry.instance_id] = item.armor_capacity
		if item.category != "armor": continue
		var weight := item.grid_size.x * item.grid_size.y * (2 if item.armor_slot in ["身甲", "衣甲"] else 1)
		if not item.armor_type.is_empty():
			armor_weights[item.armor_type] = int(armor_weights.get(item.armor_type, 0)) + weight
		if not monster:
			element_weights[item.element] = int(element_weights.get(item.element, 0)) + weight
		if item.armor_slot in ["身甲", "衣甲"]:
			body = item.armor_type
			if not monster: member.body_element = item.element
	sim.equipment.rebind_intervals(member, intervals, sim.state.time_usec)
	var selected := String(member.definition.get("innate_armor_type", "无甲"))
	var largest := 0
	if not body.is_empty():
		for armor: String in armor_weights:
			if armor_weights[armor] > largest or armor_weights[armor] == largest and armor == body:
				largest = armor_weights[armor]
				selected = armor
	member.armor_candidates.clear()
	if not body.is_empty():
		for armor: String in armor_weights:
			if armor_weights[armor] == largest: member.armor_candidates.append(armor)
	var needs_choice: bool = member == sim.state.teams[0][0] and member.armor_candidates.size() > 1 and body not in member.armor_candidates
	member.armor_choice_required = needs_choice and member.armor_choice not in member.armor_candidates
	if needs_choice and not member.armor_choice_required: selected = member.armor_choice
	if member == sim.state.teams[0][0]:
		var weighted := preload("res://scripts/simulation/armor_type_selection.gd").select(ordered,sim._registry,excluded_id)
		selected = weighted if not weighted.is_empty() else String(member.definition.get("innate_armor_type", "无甲"))
		member.armor_candidates.assign([selected])
		member.armor_choice_required = false
	member.armor_type_sources.t01 = selected
	# The enemy's innate element remains even at zero armor. Its organs only
	# supply their own offensive elements, never an implicit defensive fallback.
	member.defense_element = member.definition.get("element", "base.element.none") if monster else "base.element.none"
	largest = 0
	for element: String in element_weights:
		if element_weights[element] > largest:
			largest = element_weights[element]
			member.defense_element = element
	member.armor_capacity_sources.t01_link = link_bonus(member, excluded_id).capacity
	member.armor = minf(member.armor, member.maximum("armor"))
	var capacity := barrier_capacity(member, excluded_id)
	if member.barrier > capacity:
		sim.cultivation.spend_barrier(member, member.barrier - capacity)
	if member.barrier >= capacity:
		stop_full_barrier_items(member, sim.state.time_usec, excluded_id)
	for resource in ["hp", "stamina", "spirit"]:
		var maximum := float(member.maximum(resource))
		if resource=="spirit" and not excluded_id.is_empty(): maximum-=EquipmentMechanics.passive(member,"spirit_capacity")-EquipmentMechanics.passive(member,"spirit_capacity",excluded_id)
		member.set(resource, minf(member.get(resource), maximum))

func armor_restore_value(id: String, value: float, at: int) -> float:
	return sim.equipment.restore_value(id, value, at) + link_bonus(sim._owners[id]).recovery.get(id, 0)

func barrier_restore_value(id: String, value: float, at: int) -> float:
	return sim.equipment.restore_value(id, value, at) + link_bonus(sim._owners[id]).barrier_recovery.get(id, 0)

func link_bonus(member: PartyMemberState, excluded_id: String = "") -> Dictionary:
	return inventory_link_bonus(member.inventory, sim._registry, excluded_id)

# Shared read-only calculation for battle settlement and map loadout totals.
static func inventory_link_bonus(inventory: InventoryState, registry: ContentRegistry, excluded_id: String = "") -> Dictionary:
	var result := {"capacity": 0, "barrier_capacity": 0, "recovery": {}, "barrier_recovery": {}, "stamina_recovery": {}, "periodic_status": {}, "reactive_status": {}}
	var groups := {}
	var equipped_armor := {}
	var pair_bonuses := {}
	for entry: Dictionary in inventory.get_instances():
		if entry.instance_id == excluded_id: continue
		var item := registry.item_for_entry(entry)
		if item.category == "armor":
			equipped_armor[item.id] = true
			if item.combat.has("paired_armor_bonus"):
				pair_bonuses[entry.instance_id] = item.combat.paired_armor_bonus
		var lineage: String = item.combat.get("lineage", "")
		if lineage.is_empty(): continue
		if not groups.has(lineage): groups[lineage] = {}
		if not groups[lineage].has(item.armor_slot): groups[lineage][item.armor_slot] = []
		groups[lineage][item.armor_slot].append({"entry": entry, "item": item})
	for lineage: String in groups:
		var group: Dictionary = groups[lineage]
		if not group.has("身甲"): continue
		# One linked body per set. The same lineage can contain different sets.
		var awarded := {}
		var bodies: Array = group["身甲"]
		bodies.sort_custom(func(a: Dictionary, b: Dictionary):
			var left: Vector2i = a.entry.cell
			var right: Vector2i = b.entry.cell
			return left.y < right.y if left.y != right.y else left.x < right.x)
		for body: Dictionary in bodies:
			if awarded.has(body.item.id) or not _forms_set(body, group): continue
			awarded[body.item.id] = true
			var low: bool = body.item.quality == "下品"
			var iron := lineage == "t01.lineage.iron_armor"
			var reward: Dictionary = body.item.combat.get("link_reward", {})
			var capacity_key := "barrier_capacity" if body.item.armor_type == "灵甲" else "capacity"
			var recovery_key := "barrier_recovery" if body.item.armor_type == "灵甲" else "recovery"
			result[capacity_key] += int(reward.get("capacity", (3 if low else 4) if iron else (2 if low else 3)))
			result[recovery_key][body.entry.instance_id] = int(reward.get("recovery", 2 if iron else 1))
			if int(reward.get("stamina",0)) > 0:
				result.stamina_recovery[body.entry.instance_id] = int(reward.stamina)
			for key in ["periodic_status", "reactive_status"]:
				if reward.has(key): result[key][body.entry.instance_id] = reward[key].duplicate()
	# A paired trait belongs to its wearer. Extra copies of the required item do not multiply it.
	for id: String in pair_bonuses:
		var bonus: Dictionary = pair_bonuses[id]
		if equipped_armor.has(bonus.item_id):
			result.capacity += int(bonus.get("capacity", 0))
			var key := "barrier_recovery" if bonus.has("barrier_recovery") else "recovery"
			result[key][id] = int(result[key].get(id, 0)) + int(bonus[key])
	return result

static func link_slots(item: ItemData) -> Array:
	return ["头具", "护具·肩", "护具·臂", "护具·腿"] if int(item.combat.get("link_any_slots", 0)) > 0 else ["护具·臂", "护具·腿"]

static func _forms_set(body: Dictionary, group: Dictionary) -> bool:
	var any_slots := int(body.item.combat.get("link_any_slots", 0))
	var matched := 0
	for slot in link_slots(body.item):
		# Each distinct slot contributes at most once, regardless of duplicates.
		for part: Dictionary in group.get(slot, []):
			if part.item.quality != body.item.quality: continue
			if _link_adjacent(body, part):
				matched += 1
				break
	return matched >= (any_slots if any_slots > 0 else 2)

static func _link_adjacent(body: Dictionary, part: Dictionary) -> bool:
	var body_rect := Rect2i(body.entry.cell, body.item.grid_size)
	var part_rect := Rect2i(part.entry.cell, part.item.grid_size)
	return not EquipmentMechanics.contact_side(body_rect, part_rect).is_empty()
