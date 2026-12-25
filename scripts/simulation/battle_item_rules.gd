class_name BattleItemRules
extends RefCounted

# Per-unit battle history survives removal/reinsertion. No wall-clock polling.
var _simulation: WeakRef
var sim: BattleSimulation:
	get: return _simulation.get_ref()
var units: Dictionary = {}
var armor_responses: Array[String] = []
var physical_responses: Array[String] = []

func _init(battle: BattleSimulation) -> void:
	_simulation = weakref(battle)

func attach(id: String) -> void:
	var entry: Dictionary = sim._owners[id].inventory.get_instance(id)
	var key: String = entry.units[0].id
	if units.has(key):
		units[key].id = id
		units[key].item = sim._definitions[id]
		units[key].owner = sim._owners[id]
		return
	units[key] = {"id": id, "owner": sim._owners[id], "item": sim._definitions[id], "uses": 0, "triggered": false}
	if sim._definitions[id].combat.has("low_hp_armor"): armor_responses.append(key)
	if sim._definitions[id].combat.has("low_hp_physical_buff"): physical_responses.append(key)

func unit(id: String) -> Dictionary:
	if not sim._owners.has(id): return {}
	var entry: Dictionary = sim._owners[id].inventory.get_instance(id)
	return units.get(entry.units[0].id, {}) if not entry.is_empty() else {}

func available(id: String) -> bool:
	var record := unit(id)
	if record.is_empty(): return false
	var limit := int(record.item.combat.get("battle_use_limit", 0))
	return limit == 0 or record.uses < limit

static func restore_ceiling(member: PartyMemberState, effect: Dictionary) -> float:
	var maximum := float(member.maximum(effect.resource))
	if effect.effect == "restore_capped":
		return floorf(maximum * effect.cap_numerator / effect.cap_denominator)
	return maximum

static func conditions_met(member: PartyMemberState, item: ItemData) -> bool:
	if item.combat.has("requires_status") and T01CombatRules.layers(member,item.combat.requires_status) <= 0: return false
	var condition: Dictionary = item.combat.get("activation_threshold", {})
	if not condition.is_empty() and member.get(condition.resource) * condition.denominator > member.maximum(condition.resource) * condition.numerator: return false
	return not item.combat.get("requires_missing_armor", false) or member.armor < member.maximum("armor")

func activated(id: String) -> void:
	var record := unit(id)
	if not record.is_empty(): record.uses += 1

# Same control rate as the organ, independent of active CD resets and manual mode.
# Keep the work on the physical unit so taking it off and back cannot refresh it.
func sync_periodic(id: String, at: int, rate: float, reset: bool) -> void:
	var entry: Dictionary = sim._owners[id].inventory.get_instance(id)
	if entry.is_empty(): return
	var key: String = entry.units[0].id
	var record: Dictionary = units[key]
	if not record.has("period"):
		var interval := roundi(record.item.combat.periodic_restore.interval * 1_000_000)
		if interval <= 0: return
		record.period = interval
		record.left = float(interval)
	elif reset:
		record.left = float(record.period)
	elif record.rate == rate:
		return
	else:
		record.left = maxf(0.0, float(record.left) - maxi(0, at - int(record.at)) * float(record.rate))
	_schedule_periodic(key, record, at, rate)

func _schedule_periodic(key: String, record: Dictionary, at: int, rate: float) -> void:
	record.at = at
	record.rate = rate
	record.next = -1
	if rate <= 0: return
	# A freeze exactly at expiry can leave zero work. Only the first tick
	# after thaw may be due immediately. Every repeat has a positive period.
	record.next = at + ceili(float(record.left) / rate)
	sim.queue.schedule(record.next, "item_periodic", {"key":key}, 2)

func periodic_tick(key: String, at: int) -> bool:
	var record: Dictionary = units[key]
	var owner: PartyMemberState = record.owner
	# A rate change invalidates the old deadline. A live tick consumes it once.
	if record.next != at or owner.hp <= 0: return false
	var periodic: Dictionary = record.item.combat.periodic_restore
	if unit(record.id) == record and not sim.timeline.blocked(record.id, at, true):
		sim.record_trace.begin(sim.t01.record_source(owner, sim.t01.item_source(record.id)), at, "periodic")
		sim.t01.emit("replay_trigger", at, {"target_id":owner.id})
		for resource: String in periodic.resources:
			sim.t01.restore(owner, resource, periodic.resources[resource], at, -1.0, sim.t01.item_source(record.id).merged({"periodic":true}))
		sim.record_trace.end()
	record.left = float(record.period)
	_schedule_periodic(key, record, at, record.rate)
	return true

func wake(at: int, damaged: PartyMemberState = null) -> void:
	if physical_responses.is_empty() and armor_responses.is_empty(): return
	if not sim.state.has_survivor(0) or not sim.state.has_survivor(1): return
	for key: String in physical_responses:
		var record: Dictionary = units[key]
		if damaged != null and record.owner != damaged: continue
		if record.triggered or not sim._owners.has(record.id) or unit(record.id) != record: continue
		if sim.timeline.blocked(record.id, at, true): continue
		var passive: Dictionary = record.item.combat.get("low_hp_physical_buff", {})
		var owner: PartyMemberState = record.owner
		if passive.is_empty() or owner.hp <= 0 or owner.hp * passive.denominator > owner.maximum("hp") * passive.numerator: continue
		record.triggered = true
		var origin := sim.t01.record_source(owner, sim.t01.item_source(record.id))
		sim.t01.grant_temporary_buff(owner, record.item.id, {"until": at + roundi(passive.duration * 1_000_000), "physical_bonus": passive.bonus, "replay_sources":BattleAttribution.sources(origin)}, at)
		sim.record_trace.begin(origin, at, "passive")
		sim.t01.emit("item_passive", at, origin.merged({"target_id": owner.id, "target_name": owner.definition.name, "label": "物理攻击提高", "value": passive.bonus, "duration": passive.duration}))
		sim.record_trace.end()

	# Armor requires a qualifying loss, never just a low starting HP value.
	# A blocked response is rechecked on wake, without queuing individual hits.
	for key: String in armor_responses:
		var record: Dictionary = units[key]
		var owner: PartyMemberState = record.owner
		if record.triggered or (owner != damaged and not record.get("pending_guard", false)): continue
		if owner.hp <= 0 or unit(record.id) != record: continue
		var guard: Dictionary = record.item.combat.low_hp_armor
		if sim.timeline.blocked(record.id, at, true):
			if owner == damaged and owner.hp * guard.denominator <= owner.maximum("hp") * guard.numerator:
				record.pending_guard = true
			continue
		record.erase("pending_guard")
		if owner.hp * guard.denominator > owner.maximum("hp") * guard.numerator: continue
		record.triggered = true
		var origin := sim.t01.record_source(owner, sim.t01.item_source(record.id))
		sim.record_trace.begin(origin, at, "passive")
		sim.t01.restore(owner, "armor", guard.value, at, -1.0, origin)
		sim.record_trace.end()

# Resolve only after all damage components. Full armor still spends the response.
func after_hp_loss(owner: PartyMemberState, at: int) -> void:
	if owner.hp > 0: wake(at, owner)

func has_future_recovery() -> bool:
	for record: Dictionary in units.values():
		if record.owner.hp > 0 and sim._owners.has(record.id) and record.item.combat.has("periodic_restore"): return true
	return false

func followup(payload: Dictionary, at: int) -> void:
	if payload.owner.hp <= 0 or payload.target.hp <= 0: return
	var source: Dictionary = payload.source.duplicate(true)
	var owner: PartyMemberState = payload.owner
	var item: ItemData = payload.item
	if payload.get("first_hit", false):
		var accuracy := linked_rule(owner, item, "combo_accuracy", at)
		if not accuracy.is_empty(): source.followup_accuracy = accuracy.rule.bonus
	var result := sim.t01.attack_item(owner, payload.target, item, payload.attack, at, source)
	if not payload.get("first_hit", false) or not result.hit or owner.hp <= 0 or payload.target.hp <= 0: return
	var advance := linked_rule(owner, item, "combo_advance", at)
	if advance.is_empty(): return
	for entry: Dictionary in sim.cultivation.ordered(owner):
		var id: String = entry.instance_id
		if sim._definitions[id].id != advance.rule.target or not sim.equipment.active(id, at): continue
		var record := unit(id)
		if record.get("combo_advanced", false) or sim.timeline.speed(id, at) <= 0: return
		sim.timeline.settle(id, at)
		if sim.timeline.timers[id].cd <= 0: return
		sim.record_trace.begin(sim.t01.record_source(owner, sim.t01.item_source(advance.id)), at, "passive")
		if sim.timeline.change_cd(id, -roundi(advance.rule.seconds * 1_000_000), at):
			record.combo_advanced = true
		sim.record_trace.end()
		return

# Resolve a passive only on its triggering event, in stable board order.
func linked_rule(owner: PartyMemberState, item: ItemData, key: String, at: int) -> Dictionary:
	for entry: Dictionary in sim.cultivation.ordered(owner):
		var id: String = entry.instance_id
		var rule: Dictionary = sim._definitions[id].combat.get(key, {})
		if rule.get("source") == item.id and sim.equipment.active(id, at):
			return {"id": id, "rule": rule}
	return {}

func after_delay(owner: PartyMemberState, item: ItemData, at: int) -> void:
	var link := linked_rule(owner, item, "delay_agility", at)
	if link.is_empty(): return
	if link.rule.has("requires"):
		var ready := false
		for entry: Dictionary in sim.cultivation.ordered(owner):
			if entry.item_id == link.rule.requires and sim.equipment.active(entry.instance_id, at):
				ready = true
				break
		if not ready: return
	var count := mini(link.rule.amount, int(link.rule.cap) - T01CombatRules.layers(owner, "轻灵"))
	if count > 0:
		sim.t01.apply_status(owner, "轻灵", count, owner, at, false, -1, sim.t01.item_source(link.id))
