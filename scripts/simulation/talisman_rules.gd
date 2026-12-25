class_name TalismanRules
extends RefCounted
## Data-driven actions, actor-owned timers/effects and per-event paper consumption.
const KINDS := ["damage_bonus", "damage_reduction", "avoid_attack", "stamina_reduction", "spirit_reduction"]
const INSTANT := ["damage", "damage_with_status", "damage_then_reduce_armor", "reduce_armor", "cleanse_layers", "apply_status", "apply_statuses", "provide_armor"]
const SUSTAINED := ["sustained_buff", "sustained_accuracy", "status_pulses", "sustained_critical_chance", "sustained_armor_gain"]
const PASSIVE := ["passive_barrier_on_break", "passive_refund_on_miss", "passive_resource_after_heal", "passive_burn_on_hit", "passive_stamina_on_hp_hit"]
var _simulation: WeakRef
var sim: BattleSimulation:
	get: return _simulation.get_ref() as BattleSimulation if _simulation != null else null
var shared_ready: Dictionary = {}
var actions: Dictionary = {}
var serial := 0
var dispatching := false

func _init(battle: BattleSimulation) -> void:
	_simulation = weakref(battle)

static func subtype(item: ItemData) -> String:
	return item.combat.get("talisman_type", "") if item != null else ""

static func valid_effect(e: Dictionary) -> bool:
	if e.get("trigger") != "on_activate" or e.get("effect") != "talisman_action": return false
	var op: String = e.get("op", "")
	if op not in INSTANT + SUSTAINED + PASSIVE: return false
	for field in ["amount", "layers", "armor_loss", "duration", "interval", "count", "charges", "value", "ratio", "per_event_cap", "per_card_cap", "stamina", "spirit", "cap_numerator", "cap_denominator"]:
		if e.has(field) and not ContentRegistry._positive_number(e[field]): return false
	if e.has("status") and T01Definition.status_element(e.status).is_empty(): return false
	if e.has("statuses"):
		if not e.statuses is Dictionary or e.statuses.is_empty(): return false
		for status: Variant in e.statuses:
			if not status is String or T01Definition.status_element(status).is_empty() or not ContentRegistry._positive_integer(e.statuses[status]): return false
	match op:
		"damage", "damage_with_status", "damage_then_reduce_armor":
			return e.has("amount") and e.get("attack_type") in EffectSystem.ARMOR_MULTIPLIERS and e.get("accuracy") == .95 and e.get("ordinary_critical") == false and (op != "damage_with_status" or e.has("status") and e.has("layers") and e.get("gate") == "hit_not_blocked") and (op != "damage_then_reduce_armor" or e.has("armor_loss") and e.get("gate") == "actual_armor_damage")
		"reduce_armor": return e.has("amount") and e.get("require_no_shields") == true and e.get("counts_as_attack") == false
		"provide_armor": return e.has("amount") and e.get("cap") == "current_armor_capacity"
		"apply_status": return e.has("amount") and e.has("status") and e.get("target") in ["enemy", "self"]
		"apply_statuses", "cleanse_layers": return e.has("statuses")
		"sustained_buff": return e.get("kind") in KINDS and (e.has("charges") and e.has("duration") if e.kind == "avoid_attack" else e.has("duration") and e.has("value") and e.value < 1)
		"sustained_accuracy", "sustained_critical_chance": return e.has("duration") and e.has("value") and e.value <= 1 and e.get("scope") in ["autonomous_weapons", "autonomous_crit_eligible_weapons"]
		"sustained_armor_gain": return e.has("duration") and e.has("ratio") and e.has("per_event_cap") and e.get("scope") == "equipment_armor_gain"
		"status_pulses": return e.has("duration") and e.has("interval") and ContentRegistry._positive_integer(e.get("count")) and e.has("status") and ContentRegistry._positive_integer(e.get("amount")) and e.get("first_delay") == 0 and (e.count - 1) * e.interval < e.duration
		"passive_barrier_on_break": return e.has("amount") and e.get("event") == "ordinary_barrier_broken" and e.get("cap") == "barrier_capacity"
		"passive_refund_on_miss": return e.get("ratio") == 1 and e.has("per_card_cap") and e.get("event") == "weapon_action_fully_missed" and e.get("cap") == "unrefunded_actual_payment"
		"passive_resource_after_heal": return e.has("stamina") and e.has("spirit") and e.get("cap_numerator") == 2 and e.get("cap_denominator") == 3 and e.get("event") == "direct_item_heal_positive"
		"passive_burn_on_hit": return e.get("status") == "灼烧" and ContentRegistry._positive_integer(e.get("amount")) and e.get("event") == "weapon_hit_preexisting_burn"
		"passive_stamina_on_hp_hit": return e.has("amount") and e.get("cap_numerator") == 2 and e.get("cap_denominator") == 3 and e.get("event") == "weapon_action_hp_damage_positive"
	return false

static func active(effect: Dictionary, at: int) -> bool:
	if not effect.get("talisman", false): return false
	var has_charges := effect.has("charges")
	var until := int(effect.get("until", 0))
	if has_charges and until > 0: return int(effect.get("charges", 0)) > 0 and until > at
	if has_charges: return int(effect.get("charges", 0)) > 0
	return until > at

static func bonus(member: PartyMemberState, kind: String, at: int) -> float:
	if member == null: return 0.0
	var value := 0.0
	for effect: Dictionary in member.temporary_effects.values():
		if active(effect, at) and effect.get("kind") == kind: value += float(effect.get("value", 0))
	return value

static func direct(source: Dictionary) -> bool:
	return source.get("kind", "active") in ["active", "counter", "followup", "derived"] and not source.get("periodic", false)

func remaining(member: PartyMemberState, item: ItemData, at: int) -> int:
	if member == null or item == null: return 0
	return maxi(0, int(shared_ready.get(member.id, 0)) - at) if subtype(item) == "instant" else 0

func sustained_limit(member: PartyMemberState, at: int) -> int:
	if member == null: return 0
	var limit := 1
	for effect: Dictionary in member.temporary_effects.values():
		if int(effect.get("until", 0)) > at: limit += int(effect.get("talisman_slot_bonus", 0))
	return maxi(0, limit)

# A shared interval may end during an injury that hasn't even started yet.
# Only the draw check can look past the surcharge. Actual uses pay the live fee.
func has_future_use(member: PartyMemberState, item: ItemData, at: int) -> bool:
	var ready := at + remaining(member, item, at)
	if can_use(member, item, ready): return true
	if subtype(item) != "instant" or sim.t01.active_injury(member, ready) == 0: return false
	var injury: Dictionary = member.combat_statuses["重伤"]
	var decay := maxi(int(injury.next), int(injury.start) + 1_000_000)
	return _can_use(member, item, maxi(ready, decay), false)

func can_use(member: PartyMemberState, item: ItemData, at: int) -> bool:
	return _can_use(member, item, at, true)

func _can_use(member: PartyMemberState, item: ItemData, at: int, include_injury: bool) -> bool:
	if sim == null or sim is CultivationTraining or sim.state.phase != GameState.Phase.BATTLE or member == null or item == null or member.hp <= 0: return false
	if subtype(item) == "passive" or int(member.cultivation.get("order", 0)) < 1 or not member.can_use_item(item): return false
	var fee := sim.t01.costs(member, item, at, 1.0, Vector2.ZERO, include_injury)
	if not sim.t01.can_pay(member, fee) or remaining(member,item,at) > 0: return false
	if subtype(item) == "sustained":
		var count := 0
		for effect: Dictionary in member.temporary_effects.values():
			if not active(effect,at): continue
			if effect.family == item.id: return false
			count += 1
		return count < sustained_limit(member, at)
	if item.effects.is_empty(): return false
	var e: Dictionary = item.effects[0]
	var target: PartyMemberState = sim.state.target_for(0 if member in sim.state.teams[0] else 1)
	match e.op:
		"provide_armor": return member.armor < member.maximum("armor")
		"cleanse_layers":
			for status: String in e.statuses:
				if sim.t01.layers(member,status) > 0: return true
			return false
		"apply_status": return status_room(member if e.target == "self" else target, member, e.status)
		"apply_statuses":
			for status: String in e.statuses:
				if status_room(target, member, status): return true
			return false
		"reduce_armor": return target != null and target.hp > 0 and target.armor > 0 and target.barrier <= 0 and not sim.cultivation.has_special(target)
	return target != null and target.hp > 0

func status_room(target: PartyMemberState, owner: PartyMemberState, status: String) -> bool:
	return target != null and target.hp > 0 and sim.t01.layers(target,status) < sim.t01.capacity(target if T01Definition.is_buff(status) else owner,status) and not (status == "毒蚀" and target.toxin_immune_until_usec > sim.state.time_usec)

func activate(member: PartyMemberState, item: ItemData, effect: Dictionary, at: int, source: Dictionary) -> void:
	if sim == null or member == null or item == null: return
	if subtype(item) == "sustained":
		var record := effect.duplicate(true)
		# Keep the active buff's effect only, regardless of where the cost line appears.
		record.effect_description = item.combat.get("description","").split("\n类型：")[0].split("\n消耗：")[0]
		record.enhancement_level = int(item.combat.get("enhancement_level",0))
		record.merge({"talisman":true, "name":item.display_name, "family":item.id, "kind":effect.get("kind",effect.op), "until":at+roundi(float(effect.get("duration",0))*1e6) if effect.has("duration") else 0, "replay_sources":BattleAttribution.sources(source)},true)
		serial += 1
		record.token = serial
		sim.t01.grant_temporary_buff(member, item.id, record, at)
		if record.until > at: sim.queue.schedule(record.until,"t01_wake",{},-2)
		if effect.op == "status_pulses":
			sim.t01.apply_status(member,effect.status,effect.amount,member,at,false,-1,source)
			for index in range(1,int(effect.count)):
				sim.queue.schedule(at+roundi(index*effect.interval*1e6),"talisman_pulse",{"member":member,"item_id":item.id,"token":record.token,"source":source.duplicate(true)},-2)
		sim.t01.emit("temporary_buff",at,{"target_id":member.id,"target_name":member.definition.name,"label":item.display_name,"duration":effect.get("duration",0),"talisman_effect":effect, "value":effect.get("value",0)})
		return
	shared_ready[member.id] = at + 2_000_000
	sim.queue.schedule(at+2_000_000,"t01_wake",{},-2)
	var target: PartyMemberState = sim.state.target_for(0 if member in sim.state.teams[0] else 1)
	match effect.op:
		"damage", "damage_with_status", "damage_then_reduce_armor":
			if target == null: return
			var result := sim.t01.attack_item(member,target,item,{"value":effect.amount,"damage_type":effect.attack_type},at,source)
			if effect.op == "damage_with_status" and result.hit and not result.get("talisman_blocked",false): sim.t01.apply_status(target,effect.status,effect.layers,member,at,false,-1,source)
			if effect.op == "damage_then_reduce_armor" and result.armor_loss > 0: reduce_armor(target,effect.armor_loss,at,source)
		"reduce_armor":
			if target != null: reduce_armor(target,effect.amount,at,source)
		"provide_armor": sim.t01.restore(member,"armor",effect.amount,at,-1,source)
		"cleanse_layers":
			for status: String in effect.statuses:
				var removed := mini(sim.t01.layers(member,status),int(effect.statuses[status]))
				sim.t01.consume(member,status,removed,false)
				if removed > 0: sim.t01.emit("status_removed",at,source.merged({"target_id":member.id,"target_name":member.definition.name,"status":status,"value":removed,"removal":"净化"}))
		"apply_status":
			var dst: PartyMemberState = member if effect.target == "self" else target
			if dst != null: sim.t01.apply_status(dst,effect.status,effect.amount,member,at,false,-1,source)
		"apply_statuses":
			if target != null:
				for status: String in effect.statuses: sim.t01.apply_status(target,status,effect.statuses[status],member,at,false,-1,source)

func reduce_armor(target: PartyMemberState, amount: float, at: int, source: Dictionary) -> void:
	if sim == null or target == null: return
	var actual := minf(amount,target.armor)
	target.armor = sim.t01.q(target.armor-actual)
	var reduction := source.merged({"target_id": target.id, "target_name": target.definition.name, "value": actual})
	reduction.armor_depleted = actual > 0 and target.armor <= 0
	sim.t01.emit("armor_reduced", at, reduction)

func pulse(payload: Dictionary, at: int) -> void:
	if sim == null: return
	var member: PartyMemberState = payload.get("member")
	if member == null: return
	var effect: Dictionary = member.temporary_effects.get(payload.get("item_id",""),{})
	if member.hp <= 0 or not active(effect,at) or effect.get("token") != payload.get("token"): return
	sim.t01.apply_status(member,effect.status,effect.amount,member,at,false,-1,payload.get("source",{}))

func block(target: PartyMemberState, at: int) -> bool:
	if sim == null or target == null: return false
	for id: String in target.temporary_effects:
		var effect: Dictionary = target.temporary_effects[id]
		if active(effect,at) and effect.get("kind","") == "avoid_attack":
			effect.charges = int(effect.get("charges",0)) - 1
			sim.t01.emit("miss",at,{"target_id":target.id,"target_name":target.definition.name,"reason":"避锋符抵挡","talisman_blocked":true})
			if effect.charges <= 0: target.temporary_effects.erase(id)
			return true
	return false

func damage_modifier(owner: PartyMemberState, target: PartyMemberState, source: Dictionary, at: int) -> float:
	return bonus(owner,"damage_bonus",at)-bonus(target,"damage_reduction",at) if direct(source) else 0.0

func armor_gain(member: PartyMemberState, amount: float, source: Dictionary, at: int) -> float:
	if sim == null or member == null: return amount
	var item: ItemData = sim._registry.get_item(source.get("item_id",""))
	if item == null or item.category not in ["armor", "artifact"]: return amount
	for effect: Dictionary in member.temporary_effects.values():
		if active(effect,at) and effect.get("op") == "sustained_armor_gain": amount += minf(amount*effect.ratio,effect.per_event_cap)
	return amount

func begin_weapon(owner: PartyMemberState, item: ItemData, target: PartyMemberState, source: Dictionary) -> void:
	if sim == null or item == null or item.category != "weapon": return
	serial += 1
	source.talisman_action = serial
	actions[serial] = {"left":int(item.combat.get("multi_hit",{}).get("count",1)),"hit":false,"blocked":false,"hp":0.0,"burn":target != null and sim.t01.layers(target,"灼烧") > 0,"refund":float(source.get("stamina_cost",0)),"source":source.duplicate(true)}

func after_attack(owner: PartyMemberState, target: PartyMemberState, source: Dictionary, result: Dictionary, at: int, shield_broken: bool) -> void:
	if sim == null or owner == null or target == null: return
	# A counter can end the duel inside this attack, before the victory event.
	if shield_broken and owner.hp > 0 and target.hp > 0 and result.hit and source.get("kind","active") == "active":
		dispatch(target,"ordinary_barrier_broken",at,{})
	var token: int = source.get("talisman_action",-1)
	if not actions.has(token): return
	var action: Dictionary = actions[token]
	action.hit = action.hit or result.hit
	action.blocked = action.blocked or result.get("talisman_blocked",false)
	action.hp += result.hp_loss
	action.left -= 1
	if action.left > 0: return
	actions.erase(token)
	if not action.hit and not action.blocked: dispatch(owner,"weapon_action_fully_missed",at,action)
	if action.hp > 0: dispatch(owner,"weapon_action_hp_damage_positive",at,action)
	if action.hit and action.burn: dispatch(owner,"weapon_hit_preexisting_burn",at,action.merged({"target":target}))

func healed(owner: PartyMemberState, at: int, source: Dictionary) -> void:
	if sim == null or owner == null: return
	if source.get("periodic",false) or source.get("owner_id",owner.id) != owner.id or not source.has("item_id"): return
	dispatch(owner,"direct_item_heal_positive",at,{})

func dispatch(owner: PartyMemberState, event: String, at: int, details: Dictionary) -> void:
	if dispatching or sim == null or sim is CultivationTraining or sim.state.phase != GameState.Phase.BATTLE or owner == null or owner.hp <= 0 or int(owner.cultivation.get("order",0)) < 1: return
	# Snapshot once. Each stack may spend one paper; later stacks recheck benefit.
	var candidates: Array = []
	for entry: Dictionary in sim.cultivation.ordered(owner):
		var id: String = entry.instance_id
		if not sim._definitions.has(id): continue
		var item: ItemData = sim._definitions[id]
		if item.category == "talisman" and subtype(item) == "passive" and not item.effects.is_empty() and item.effects[0].get("event","") == event: candidates.append(id)
	dispatching = true
	for id: String in candidates:
		if owner.hp <= 0 or not sim.timeline.timers.has(id) or sim.timeline.blocked(id,at) or owner.paralyzed_until > at: continue
		var item: ItemData = sim._definitions[id]
		var e: Dictionary = item.effects[0]
		var target: PartyMemberState = details.get("target")
		var cap_num := float(e.get("cap_numerator",2))
		var cap_den := maxf(1.0,float(e.get("cap_denominator",3)))
		var stamina_cap := floorf(owner.maximum("stamina")*cap_num/cap_den)
		var spirit_cap := floorf(owner.maximum("spirit")*cap_num/cap_den)
		var value := 0.0
		match e.op:
			"passive_barrier_on_break": value = minf(e.amount,sim.t01.barrier_capacity(owner)-owner.barrier)
			"passive_refund_on_miss": value = minf(e.per_card_cap,minf(details.get("refund",0),owner.maximum("stamina")-owner.stamina))
			"passive_stamina_on_hp_hit": value = minf(e.amount,stamina_cap-owner.stamina)
			"passive_resource_after_heal": value = maxf(0,minf(e.stamina,stamina_cap-owner.stamina))+maxf(0,minf(e.spirit,spirit_cap-owner.spirit))
			"passive_burn_on_hit": value = 1.0 if status_room(target,owner,e.status) else 0.0
		if value <= 0: continue
		var source := sim.t01.item_source(id).merged({"kind":"passive","category":"talisman","stamina_cost":0,"spirit_cost":0})
		sim.record_trace.begin(sim.t01.record_source(owner,source),at,"equipment_event")
		if sim.state.item_runtime.has(id): sim.state.item_runtime[id].activation_count += 1
		sim.item_rules.activated(id)
		sim.t01.emit("item_activated",at,source)
		match e.op:
			"passive_barrier_on_break": sim.cultivation.add_barrier(owner,value,item.id)
			"passive_refund_on_miss": details.refund -= sim.t01.restore(owner,"stamina",value,at,-1,source)
			"passive_stamina_on_hp_hit": sim.t01.restore(owner,"stamina",value,at,stamina_cap,source)
			"passive_resource_after_heal":
				sim.t01.restore(owner,"stamina",e.stamina,at,stamina_cap,source)
				sim.t01.restore(owner,"spirit",e.spirit,at,spirit_cap,source)
			"passive_burn_on_hit": sim.t01.apply_status(target,e.status,e.amount,owner,at,false,-1,source)
		var consumed := owner.inventory.use_consumable(id)
		sim.t01.emit("pill_used",at,source.merged({"owner_name":owner.definition.name,"consumed":consumed}))
		if consumed: sim.equipment.dispatch(owner,"talisman",at,{})
		if owner.inventory.get_instance(id).is_empty(): sim.detach(id)
		elif consumed: sim.item_rules.attach(id)
		sim.record_trace.end()
	dispatching = false
