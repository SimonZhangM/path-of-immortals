class_name CultivationCombat
extends RefCounted
const Attribution = preload("res://scripts/simulation/battle_attribution.gd")
const FOLLOWUP_STEP_USEC := 110_000

var _simulation: WeakRef
var sim: BattleSimulation:
	get: return _simulation.get_ref()
var rules: T01CombatRules:
	get: return sim.t01
var counters: Dictionary = {}
var pending_delays: Dictionary = {}
# Triggered targeting is per battle and independent of the spell's automatic cast switch.
var wind_manual := false
var wind_choice: Dictionary = {}
var pending_impacts := 0
var thunder_pending: Dictionary = {}
var thunder_free_at: Dictionary = {}

func _init(battle: BattleSimulation) -> void:
	_simulation = weakref(battle)

func spec(member: PartyMemberState, element: String, stage: int, choice: String) -> bool:
	return member.knowledge.branch("base.cultivation_book.%s_03" % element, stage) == choice

func general(member: PartyMemberState, element: String, stage: int, choice: String) -> bool:
	var book := "base.cultivation_book.%s_02" % element
	return member.knowledge.branch(book, stage) == choice

func data(member: PartyMemberState, item: ItemData) -> Dictionary:
	return sim._registry.library.resolved(member, item.id) if item.category == "spell" else {}

func bonus(member: PartyMemberState, element: String, stage: int, choice: String, value: float) -> float:
	return value if spec(member, element, stage, choice) else 0.0

func count(member: PartyMemberState, key: String) -> int:
	var name := member.id + ":" + key
	counters[name] = int(counters.get(name, 0)) + 1
	return counters[name]

func source_for(member: PartyMemberState) -> PartyMemberState:
	return sim.state.teams[1][0] if member == sim.state.teams[0][0] else sim.state.teams[0][0]

func status_source(member: PartyMemberState, status: String) -> PartyMemberState:
	var id: String = member.combat_statuses.get(status, {}).get("source_id", member.id)
	for team: Array in sim.state.teams:
		if team[0].id == id: return team[0]
	return member

func ordered(member: PartyMemberState) -> Array:
	var entries := member.inventory.get_instances()
	entries.sort_custom(func(a: Dictionary, b: Dictionary): return a.cell.y < b.cell.y if a.cell.y != b.cell.y else a.cell.x < b.cell.x)
	return entries

func weapons(member: PartyMemberState, at: int, future := false) -> Array:
	var result: Array = []
	for entry: Dictionary in ordered(member):
		if not sim._definitions.has(entry.instance_id) or sim._definitions[entry.instance_id].category != "weapon": continue
		if future or not sim.timeline.blocked(entry.instance_id, at, true): result.append(entry.instance_id)
	return result

func weapon_attack(item: ItemData) -> Dictionary:
	for e: Dictionary in item.effects:
		if e.effect == "damage":
			var result := e.duplicate(true)
			result.damage_type = e.get("damage_type","钝击")
			return result
	return {}

func strongest(ids: Array) -> String:
	var best := ""
	var value := -1.0
	for id: String in ids:
		var amount := float(weapon_attack(sim._definitions[id]).get("value", 0))
		if amount > value: best = id; value = amount
	return best

func cd_target(owner: PartyMemberState, caster: String, params: Dictionary, at: int, selection := "") -> String:
	var enemy := params.has("delay_cd")
	var target := source_for(owner) if enemy else owner
	if not selection.is_empty() and sim._owners.get(selection) != target: return ""
	var candidates := ordered(target) if selection.is_empty() else [target.inventory.get_instance(selection)]
	for entry: Dictionary in candidates:
		if entry.is_empty(): continue
		var id: String = entry.instance_id
		if id == caster or not sim.timeline.timers.has(id) or sim.timeline.full_cd(id) <= 0 or sim.timeline.blocked(id, at): continue
		var item: ItemData = sim._definitions[id]
		if item.combat.get("reject_external_cd",false) or sim.timeline.remaining_at(id,at,true)>0: continue
		if not enemy:
			var p := data(target, item)
			if p.has("advance_cd") or p.get("opcode") == "change_cd": continue
			if sim.timeline.remaining_at(id,at) <= 0: continue
			if params.get("opcode") == "dodge" and "穿刺" not in item.tags: continue
			if params.get("name") == "清风涤尘" and not (item.category == "weapon" and "穿刺" in item.tags or item.category == "spell" and item.element == "base.element.wind"): continue
		return id
	return ""

func can_cast(id: String, at: int) -> bool:
	var owner: PartyMemberState = sim._owners[id]
	var p := data(owner, sim._definitions[id])
	if p.is_empty(): return false
	if p.opcode == "change_cd":
		var timer: Dictionary = sim.timeline.timers[id]
		var selected: String = timer.selection if timer.auto or timer.request else ""
		return not cd_target(owner, id, p, at, selected).is_empty()
	if p.opcode == "weapon_barrier": return not weapons(owner, at).is_empty()
	if p.opcode in ["command_weapon", "weapon_union"]:
		var fee := _participant_quote(owner, id, at, true)
		if fee.participants.is_empty(): return false
		return rules.can_pay(owner, rules.costs(owner, sim._definitions[id], at) + fee.participant_total)
	return true

func activation_source(id: String, at: int, cost: Vector2) -> Dictionary:
	var member: PartyMemberState = sim._owners[id]
	var item: ItemData = sim._definitions[id]
	sim.state.item_runtime[id].activation_count += 1
	var src := {"kind": "active", "item_id": item.id, "instance_id": id, "owner_id": member.id, "owner_name": member.definition.name, "side": sim.state.item_runtime[id].side, "category": item.category, "label": item.display_name, "stamina_cost": cost.x, "spirit_cost": cost.y, "spell": data(member, item)}
	src.entry = member.inventory.get_instance(id).duplicate(true)
	src = sim.record_trace.capture(src)
	var event := src.duplicate(true)
	event.entry = member.inventory.get_instance(id)
	if event.spell.opcode == "tax_cast": event.target_id = source_for(member).id
	rules.emit("item_activated", at, event)
	return src

func cast(id: String, at: int) -> void:
	sim.record_trace.begin(rules.record_source(sim._owners[id], rules.item_source(id)), at)
	_cast(id, at)
	sim.record_trace.end()

func _cast(id: String, at: int) -> void:
	var owner: PartyMemberState = sim._owners[id]
	var item: ItemData = sim._definitions[id]
	var p := data(owner, item)
	var chosen := ""
	if p.opcode == "change_cd":
		var selection: String = sim.timeline.timers[id].selection
		if sim.timeline.item_choices.has(id) and selection.is_empty(): return
		chosen = cd_target(owner, id, p, at, selection)
		if chosen.is_empty(): return
	var fee := rules.pay_activation(id, at)
	var src := activation_source(id, at, fee.cost)
	# Participants pay now, even if the battle ends before contact.
	if not fee.participants.is_empty():
		rules.emit("replay_participants", at, {"items": fee.participants.keys()})
		for weapon: String in fee.participants:
			var cost: Vector2 = fee.participants[weapon]
			rules.emit("resource_cost", at, {
				"stamina_cost": rules.resource_q(owner, cost.x),
				"spirit_cost": rules.resource_q(owner, cost.y),
				"replay_sources": Attribution.sources(rules.item_source(weapon)),
			})
	var precharged := ""
	var target := source_for(owner)
	match p.opcode:
		"attack":
			if p.has("advance_cd") and not sim.timeline.timers[id].auto:
				src.cooldown_target = sim.timeline.timers[id].selection
			var track: Dictionary = sim._registry.library.spell_timelines.get(item.id, {})
			if track.get("impact_usec", 0) == 0:
				spell_attack(owner, target, item, p, src, at)
			else:
				rules.launch_attack(owner,target,item,src)
				var due := at + int(track.impact_usec)
				pending_impacts += 1
				sim.set_spell_deadline(src.record_action_id, due)
				sim.queue.schedule(due, "spell_arrival", {"owner": owner, "target": target, "item": item, "source": src})
				rules.emit("spell_launch", at, {"target_id": target.id, "entry": src.entry})
		"status": statuses(owner, target, p, {"hit": true}, at, src)
		"heal":
			var healing: float = p.heal * (1 + float(p.get("heal_pct", 0)) + healing_bonus(owner, "wood"))
			rules.restore(owner, "hp", healing * owner.technique_scale(p.element), at, -1.0, src)
			statuses(owner, target, p, {"hit": true}, at, src)
		"sword_screen":
			if not owner.thunder_shields.is_empty():
				rules.paralyze_until(target, at, at + owner.thunder_shields.size() * 1_000_000)
				rules.discard_special(owner,"thunder_shield",at)
			rules.discard_special(owner,"sword_screen",at)
			var shield := rules.q(p.shield * owner.technique_scale(p.element))
			owner.sword_screen = {"value": shield, "counter": float(p.get("counter", 0)), "absorption": float(p.absorption), "replay_sources": Attribution.sources(src)}
			rules.emit("shield_created", at, {"target_id": owner.id, "target_name": owner.definition.name, "resource": "sword_screen", "value": shield})
		"enchant":
			owner.weapon_enchantment = p.duplicate(true)
			owner.weapon_enchantment.replay_sources=Attribution.sources(src)
			rules.emit("temporary_buff", at, {"target_id": owner.id, "target_name": owner.definition.name, "label": "武器附魔", "value": p.get("ratio", 0)})
		"weapon_barrier", "command_weapon":
			precharged = _launch_weapon_spell(owner, src, fee, at)
		"weapon_union":
			var ids := fee.participants.keys()
			var main := strongest(ids)
			var parts: Array = []
			for weapon: String in ids:
				var def: ItemData = sim._definitions[weapon]
				var ratio := float(p.main_ratio if weapon == main else p.other_ratio)
				var body := EquipmentMechanics.damage_parts(def, weapon_attack(def))
				BattleSimulation.Infusion.apply_part(body, sim.infusion.snapshot(weapon))
				for part: Dictionary in body:
					part.base *= ratio
					part.main = weapon == main
					parts.append(part)
			src.category = "weapon"
			src.components = parts
			src.damage_pct = p.get("weapon_pct", 0)
			var payload := {"source":src, "owner":owner, "target":target, "main":sim._definitions[main]}
			var track: Dictionary = sim._registry.library.spell_timelines.get(item.id, {})
			if sim is CultivationTraining or track.is_empty():
				_resolve_union(payload, at)
			else:
				# Snapshot exactly the weapon instances whose costs and contributions were committed.
				var entries: Array = []
				for weapon: String in ids:
					entries.append(owner.inventory.get_instance(weapon).duplicate(true))
				payload.weapons = entries
				payload.slot_at = at + int(track.slot_usec)
				payload.strike_at = at + int(track.impact_usec)
				var shared: Dictionary = sim._registry.library.spell_timelines[track.weaponSequence]
				_queue_weapon_phase(payload, at + int(shared.impact_usec))
				rules.emit("union_flight", at, {"entry":src.entry, "weapon_entries":entries})
		"change_cd":
			var recipient: PartyMemberState = sim._owners[chosen]
			var entry := recipient.inventory.get_instance(chosen).duplicate(true)
			if sim.timeline.change_cd(chosen, roundi((p.delay_cd if p.has("delay_cd") else -p.advance_cd) * 1_000_000), at):
				rules.emit("spell_impact", at, {"target_id": recipient.id, "target_entry": entry, "enemy_item": recipient != owner})
		_:
			push_error("Prepared spell cannot be directly cast: " + p.opcode)
	sim.equipment.completed(id, at, fee.cost, precharged)
	sim.timeline.restart(id, at)

func _launch_weapon_spell(owner: PartyMemberState, src: Dictionary, fee: T01CombatRules.ActionFee, at: int) -> String:
	var command: bool = src.spell.opcode == "command_weapon"
	var weapon: String = fee.participants.keys()[0] if command else strongest(weapons(owner, at))
	var payload := {"owner": owner, "target": owner, "source": src, "weapon": weapon,
		"weapon_entry": owner.inventory.get_instance(weapon).duplicate(true)}
	if command:
		payload.cost = fee.participants[weapon]
	else:
		payload.amount = float(weapon_attack(sim._definitions[weapon]).value) * src.spell.ratio
	var track: Dictionary = sim._registry.library.spell_timelines.get(src.item_id, {})
	# Non-combat cultivation settles the entire paid action in its original turn.
	if sim is CultivationTraining or track.is_empty():
		if command:
			# Only the selected weapon needs its spell charge before synchronous contact.
			sim.equipment.charge_for_spell(weapon, at)
			_command_weapon(payload, at)
			return weapon
		_weapon_barrier(payload)
		return ""
	if command:
		payload.finish_at = at + int(track.command_usec)
		sim.timeline.timers[weapon].command_id = src.record_action_id
	_queue_weapon_phase(payload, at + int(track.impact_usec))
	rules.emit("spell_launch", at, {"target_id": owner.id, "entry": src.entry, "weapon_entry": payload.weapon_entry})
	return ""

func _queue_weapon_phase(payload: Dictionary, due: int) -> void:
	pending_impacts += 1
	sim.set_spell_deadline(payload.source.record_action_id, due)
	sim.queue.schedule(due, "spell_arrival", payload)

func _union_phase(payload: Dictionary, at: int) -> void:
	if at < payload.slot_at:
		rules.emit("union_converge", at, {"weapon_entries":payload.weapons})
		_queue_weapon_phase(payload, payload.slot_at)
	elif at < payload.strike_at:
		rules.emit("spell_launch", at, {"entry":payload.source.entry, "target_id":payload.target.id, "weapon_entries":payload.weapons})
		_queue_weapon_phase(payload, payload.strike_at)
	elif _resolve_union(payload, at):
		rules.emit("spell_impact", at, {"target_id":payload.target.id})

func _resolve_union(payload: Dictionary, at: int) -> bool:
	var owner: PartyMemberState = payload.owner
	var target: PartyMemberState = payload.target
	var main: ItemData = payload.main
	var result := rules.attack_item(owner, target, main, weapon_attack(main), at, payload.source)
	return result.hit

func _weapon_barrier(payload: Dictionary) -> void:
	var src: Dictionary = payload.source
	add_barrier(payload.owner, payload.amount * payload.owner.technique_scale(src.spell.element), src.item_id)
	if src.spell.get("return_edge", false): payload.owner.return_edge = src.item_id

func _command_weapon(payload: Dictionary, at: int) -> void:
	var weapon: String = payload.weapon
	var remaining := sim.timeline.remaining(weapon)
	if remaining > 0: sim.timeline.change_cd(weapon, -remaining, at)
	rules.activate_commanded_weapon(weapon, at, payload.cost, payload.source)

func _weapon_contact(payload: Dictionary, at: int) -> void:
	var owner: PartyMemberState = payload.owner
	var timer: Dictionary = sim.timeline.timers.get(payload.weapon, {})
	if payload.has("finish_at"):
		if timer.get("command_id") != payload.source.record_action_id: return
		if at >= payload.finish_at:
			# A newly applied root/freeze must not let the paid attack bypass control.
			if sim.timeline.blocked(payload.weapon, at) or owner.paralyzed_until > at:
				# Normal timeline wakes also cover early cleanses.
				timer.waiting_command = payload
				pending_impacts += 1
				return
			timer.erase("command_id")
			_command_weapon(payload, at)
			return
		_queue_weapon_phase(payload, payload.finish_at)
	else:
		_weapon_barrier(payload)
	rules.emit("spell_impact", at, {"target_id": owner.id, "weapon_entry": payload.weapon_entry})

func arrive(payload: Dictionary, at: int) -> void:
	pending_impacts -= 1
	var src: Dictionary = payload.source
	sim.set_spell_deadline(src.record_action_id, -1)
	if payload.owner.hp <= 0 or payload.target.hp <= 0: return
	# Log status spent at impact on the same row as the attack result.
	src.record_at = at
	sim.record_trace.resume(src)
	if src.get("record_mode") == "followup":
		_followup_attack(payload.owner, payload.target, payload.item, payload.first, at, payload.params, true)
	elif payload.has("weapons"):
		_union_phase(payload, at)
	elif payload.has("weapon"):
		_weapon_contact(payload, at)
	elif src.get("record_mode") == "counter":
		_counter_attack(payload.owner, payload.target, src.spell.damage, src.spell.element, src.spell, at)
	else:
		spell_attack(payload.owner, payload.target, payload.item, src.spell, src, at)
	sim.record_trace.end()

func spell_attack(owner: PartyMemberState, target: PartyMemberState, item: ItemData, p: Dictionary, src: Dictionary, at: int) -> Dictionary:
	src.spell = p
	var result := rules.attack_item(owner, target, item, {"value": p.damage, "damage_type": "法术型"}, at, src)
	if result.hit:
		statuses(owner, target, p, result, at, src)
		if sim._registry.library.spell_timelines.has(item.id):
			rules.emit("spell_impact", at, {"target_id": target.id})
	return result

func statuses(owner: PartyMemberState, target: PartyMemberState, p: Dictionary, result: Dictionary, at: int, feedback: Dictionary = {}) -> void:
	for entry: Dictionary in p.get("statuses", []):
		if entry.status == "寒霜" and p.damage > 0: continue
		var recipient := owner if entry.target == "self" else target
		if entry.gate == "always" or entry.gate == "hit" and result.hit or entry.gate == "hp_damage" and result.get("primary_hp_loss", 0) > 0 or entry.gate == "armor_damage" and result.get("armor_loss", 0) > 0:
			var accepted := rules.apply_technique_status(recipient, entry.status, entry.count, owner, at, false, -1, feedback)
			if not accepted: continue
			if recipient.combat_statuses.has(entry.status):
				var pool: Dictionary = recipient.combat_statuses[entry.status]
				if entry.status == "枯脉" and p.has("wither_resource"):
					if not pool.has("participants"): pool.participants = {}
					pool.participants[owner.id + ":" + p.wither_resource] = p.wither_resource
				if entry.status == "驱散" and p.has("dispel_bonus"): pool.batches[-1].dispel_bonus = p.dispel_bonus
			# A successful application may spend all its layers cancelling lightness.
			if entry.status == "驱散" and p.has("advance_cd"):
				advance_wind(owner, feedback.get("instance_id", ""), p, at, feedback.get("cooldown_target", ""))

func instance(member: PartyMemberState, item_id: String) -> String:
	for id: String in sim._definitions:
		if sim._owners[id] == member and sim._definitions[id].id == item_id: return id
	return ""

func has_reserve(member: PartyMemberState, opcode: String) -> bool:
	match opcode:
		"guard_critical": return not member.mountain_guard.is_empty()
		"force_critical": return not member.mountain_strike.is_empty()
	return false

func prepared(member: PartyMemberState, opcode: String, at: int) -> String:
	if sim.state.is_finished() or member.hp <= 0 or member.paralyzed_until > at: return ""
	if has_reserve(member, opcode): return ""
	for entry: Dictionary in ordered(member):
		var id: String = entry.instance_id
		if not sim.timeline.timers.has(id) or sim._definitions[id].combat.get("opcode") != opcode: continue
		var t: Dictionary = sim.timeline.timers[id]
		sim.timeline.settle(id, at)
		if t.get("triggering",false) or not t.enabled or t.entry > 0 or t.cd > 0 or sim.timeline.blocked(id, at): continue
		var cost := rules.costs(member, sim._definitions[id], at)
		if rules.can_pay(member, cost): return id
	return ""

func store_reserve(member: PartyMemberState, opcode: String, at: int) -> void:
	if sim is CultivationTraining or opcode not in ["guard_critical", "force_critical"]: return
	var id := prepared(member, opcode, at)
	if not id.is_empty(): trigger(id, at)

func trigger(id: String, at: int) -> Dictionary:
	var p := data(sim._owners[id], sim._definitions[id])
	sim.timeline.timers[id].triggering = true
	var allowed := tax_attempt(id, at)
	sim.timeline.timers[id].triggering = false
	if not allowed: return {}
	sim.record_trace.begin(rules.record_source(sim._owners[id], rules.item_source(id)), at, "prepared")
	p.record_source = activation_source(id, at, rules.pay_activation(id, at).cost)
	if p.opcode == "guard_critical":
		# Store the paid cast, including its attribution for 蓄岳. No second payment on hit.
		sim._owners[id].mountain_guard = p
	elif p.opcode == "force_critical":
		sim._owners[id].mountain_strike = p
	var description: String = {"dodge": "闪避本次攻击", "force_critical": "破岳", "guard_critical": "守岳", "followup": "触发武器追击"}.get(p.opcode, "")
	if not description.is_empty(): rules.emit("temporary_buff", at, {"target_id": sim._owners[id].id, "target_name": sim._owners[id].definition.name, "label": description})
	sim.record_trace.end()
	sim.timeline.restart(id, at)
	return p

func add_barrier(member: PartyMemberState, value: float, source: String) -> float:
	var capacity := rules.barrier_capacity(member)
	var actual := rules.q(minf(value, maxf(0, capacity - member.barrier)))
	member.barrier = rules.q(member.barrier + actual)
	if actual > 0:
		member.barrier_sources.append({"source": source, "value": actual, "replay_sources": Attribution.sources(sim.record_trace.current())})
		var at := int(sim.record_trace.current().get("record_at", sim.state.time_usec))
		if member.barrier >= capacity: rules.stop_full_barrier_items(member, at)
		rules.emit("barrier_changed", at, {"target_id": member.id, "target_name": member.definition.name, "resource": "barrier", "value": actual, "after": member.barrier})
	return actual

func spend_barrier(member: PartyMemberState, amount: float, source := "", absorbed := false, at := 0) -> float:
	amount = minf(amount,member.barrier)
	var remaining := amount
	# Existing ordinary barriers loaded without attribution remain spendable, but
	# can never be borrowed by the weapon-barrier branch.
	var batches := member.barrier_sources.duplicate()
	if source.is_empty():
		var tracked := 0.0
		for batch: Dictionary in batches: tracked += batch.value
		var untracked_used := minf(remaining, maxf(0, member.barrier - tracked))
		if absorbed: rules.shield_absorbed(member, untracked_used, {}, "barrier", at)
		remaining = maxf(0, remaining - untracked_used)
		# Core 1.22: damage consumes all other origins before weapon conversion.
		batches = batches.filter(func(b: Dictionary): return b.source != "base.spell.metal_07") + batches.filter(func(b: Dictionary): return b.source == "base.spell.metal_07")
	for batch: Dictionary in batches:
		if not source.is_empty() and batch.source != source: continue
		var used := minf(remaining, batch.value)
		if absorbed: rules.shield_absorbed(member,used,batch,"barrier",at)
		batch.value = rules.q(batch.value - used)
		remaining = rules.q(remaining - used)
		if remaining <= 0: break
	member.barrier_sources = member.barrier_sources.filter(func(b: Dictionary): return b.value > 0)
	var spent := amount if source.is_empty() else amount - remaining
	member.barrier = rules.q(member.barrier - spent)
	return spent

func barrier_from(member: PartyMemberState, source: String) -> float:
	var total := 0.0
	for b: Dictionary in member.barrier_sources:
		if b.source == source: total += b.value
	return total

func healing_bonus(member: PartyMemberState, element: String) -> float:
	var other := source_for(member)
	var value := 0.0
	if general(member, element, 1, "木息" if element == "wood" else "流息"): value += .1
	if element == "wood" and general(member, element, 5, "生杀并济") and rules.layers(member, "生机") > 0 and (rules.layers(other, "毒蚀") > 0 or rules.layers(other, "缠绕") > 0): value += .1
	if element == "water" and general(member, element, 5, "玄水两仪") and rules.layers(member, "润脉") > 0 and (rules.layers(other, "枯脉") > 0 or rules.layers(other, "寒霜") > 0): value += .1
	return value

func injury_strength(member: PartyMemberState) -> float:
	var source := status_source(member, "重伤")
	return 1 + bonus(source, "earth", 2, "沉伤", .2) + bonus(source, "earth", 4, "伤元", .3)

func resonance(owner: PartyMemberState, target: PartyMemberState, element: String) -> float:
	var group: Array = T01Definition.STATUS_GROUPS[element]
	var cap := rules.resonance_cap(owner)
	var own := rules.layers(owner, group[0]) + (owner.thunder_shields.size() * 10 if element == "thunder" else 0)
	var internal := .015 if general(owner, element, 3, "内鸣") else .01
	var external := .0125 if general(owner, element, 3, "外鸣") else .01
	return mini(cap, own) * internal + (mini(cap, rules.layers(target, group[1])) + mini(cap, rules.layers(target, group[2]))) * external

func damage_bonus(owner: PartyMemberState, target: PartyMemberState, element: String, attack_type: String, source: Dictionary, active: bool) -> float:
	var value := float(source.get("damage_pct", 0))
	var p: Dictionary = source.get("spell", {})
	if source.get("primary", false): value += float(p.get("damage_pct", 0))
	if active:
		var first := {"metal":"锐金", "wood":"木锋", "water":"水锋", "fire":"烈火", "earth":"坤击", "wind":"风锋", "thunder":"霆威"}
		if not source.get("flame_packet",false) and element in first and general(owner, element, 1, first[element]): value += .1
		if element == "none" and source.get("category") == "weapon":
			if general(owner, "metal", 1, "兵心"): value += .1
			if attack_type == "钝击" and general(owner, "earth", 1, "重兵"): value += .1
		if element == "wood" and general(owner, element, 5, "生杀并济") and rules.layers(owner, "生机") > 0 and (rules.layers(target, "毒蚀") > 0 or rules.layers(target, "缠绕") > 0): value += .1
		if element == "water" and general(owner, element, 5, "玄水两仪"):
			if source.get("water_balance_before", rules.layers(owner, "润脉") > 0 and (rules.layers(target, "枯脉") > 0 or rules.layers(target, "寒霜") > 0)): value += .1
		if element == "fire" and general(owner, element, 1, "蓄炎") and source.get("flame", 0) > 0: value += .1
	if element == "thunder" and target.definition.get("race", "") in ["ghost", "demon", "monster", "鬼", "鬼物", "妖", "妖族", "魔", "魔族"]:
		value += .2 + (float(p.get("race_bonus", 0)) if source.get("primary", false) else 0.0)
	if source.get("kind", "active") in ["active", "counter", "followup"] and owner.temporary_effects.get("weakness", {}).get("until", 0) > sim.state.time_usec: value -= .2
	return value

func hit_chance(owner: PartyMemberState, target: PartyMemberState, base: float, element: String, at: int, active := true) -> float:
	var imbalance := status_source(target, "失衡")
	var attack := rules.layers(target,"失衡") * (.01+bonus(imbalance,"wind",2,"破衡",.004)+bonus(imbalance,"wind",4,"失势",.006))
	var evade := rules.layers(target,"轻灵") * (.01+bonus(target,"wind",2,"轻身",.004)+bonus(target,"wind",4,"无影",.006))
	if general(target,"wind",1,"灵行"): evade += .1
	if active and element == "base.element.wind" and general(owner,"wind",1,"风锋"): attack += .1
	if owner.temporary_effects.get("wind_accuracy",{}).get("until",0)>at: attack += .1
	attack += float(owner.definition.get("food_modifiers",{}).get("accuracy",0))
	evade += float(target.definition.get("food_modifiers",{}).get("evasion",0))
	evade += EquipmentMechanics.passive(target,"evasion")
	evade += float(target.definition.get("achievement_bonuses",{}).get("evasion_bp",0))/10000.0
	return clampf(base + attack - evade,0,1)

func dodged(member: PartyMemberState, attacker: PartyMemberState, at: int) -> void:
	if spec(member,"wind",3,"避实成隙"): rules.apply_technique_status(attacker,"失衡",2,member,at)
	if spec(member,"wind",5,"乘风留影"):
		rules.grant_temporary_buff(member, "wind_accuracy", {"until": at + 10_000_000}, at)

func trigger_frost(owner: PartyMemberState, target: PartyMemberState, at: int, extra: float) -> void:
	sim.record_trace.begin(rules.record_source(owner,Attribution.status_context(target,"寒霜")),at,"reaction")
	var n := count(owner,"frost")
	var retained := spec(owner,"water",2,"凝霜") and n % 5 == 0
	if not retained and spec(owner,"water",5,"寒潮留霜"): retained = rules.roll() < .2
	if not retained: rules.consume(target,"寒霜",1)
	rules.freeze(target,roundi((.5+bonus(owner,"water",4,"玄霜",.5)+extra)*1_000_000),at)
	if spec(owner,"water",3,"霜回活水"): rules.apply_technique_status(owner,"润脉",1,owner,at)
	sim.record_trace.end()

func missing_resources(member: PartyMemberState) -> float:
	var n := 0
	var value := 0.0
	for r in ["stamina","spirit"]:
		if member.maximum(r)>0:
			n += 1
			value += 1 - float(member.get(r))/member.maximum(r)
	return value / n if n>0 else 0.0

func has_special(member: PartyMemberState) -> bool:
	return not member.thunder_shields.is_empty() or not member.sword_screen.is_empty()

func absorption(member: PartyMemberState) -> float:
	if not member.sword_screen.is_empty(): return member.sword_screen.absorption
	if not member.thunder_shields.is_empty(): return .8 if spec(member,"thunder",4,"雷罡凝实") else .6
	return .3

func armor_counter(defender: PartyMemberState, attacker: PartyMemberState, loss: float, at: int) -> void:
	# One contribution per completed attack, even when several damage components hit armor.
	for entry: Dictionary in ordered(defender):
		var id: String = entry.instance_id
		if not sim.timeline.timers.has(id) or not sim.timeline.timers[id].enabled: continue
		var item: ItemData = sim._definitions[id]
		if item.combat.get("opcode") != "armor_counter": continue
		defender.stored_armor_loss = minf(item.combat.armor_store_cap, rules.q(defender.stored_armor_loss + loss))
		if attacker.hp <= 0: return
		var ready := prepared(defender, "armor_counter", at)
		if ready.is_empty(): return
		var p := trigger(ready, at)
		if p.is_empty(): return
		var stored := defender.stored_armor_loss
		defender.stored_armor_loss = 0.0
		if p.has("armor_per_layer"):
			var layers := floori(stored / p.armor_per_layer)
			if layers == 0: p.statuses = []
			else:
				for effect: Dictionary in p.statuses: effect.count *= layers
		counter_attack(defender, attacker, p.damage + stored * p.ratio, p.element, p, at)
		return

func counter_attack(owner: PartyMemberState, target: PartyMemberState, value: float, element: String, p: Dictionary, at: int) -> void:
	if owner.hp<=0 or target.hp<=0: return
	var source := rules.record_source(owner, {"label": p.get("name", "返剑"), "item_id": p.get("id", "")})
	if p.has("record_source"):
		source = p.record_source.duplicate(true)
		source.record_mode = "counter"
		sim.record_trace.resume(source)
	else: sim.record_trace.begin(source, at, "counter")
	var track: Dictionary = sim._registry.library.spell_timelines.get(p.get("id", ""), {})
	if track.get("impact_usec", 0) > 0:
		# Freeze damage and status counts before the next charge cycle can start.
		source.spell.damage = value
		if p.has("statuses"): source.spell.statuses = p.statuses.duplicate(true)
		var due := at + int(track.impact_usec)
		pending_impacts += 1
		sim.set_spell_deadline(source.record_action_id, due)
		sim.queue.schedule(due, "spell_arrival", {"owner": owner, "target": target, "source": source})
		rules.emit("spell_launch", at, {"target_id": target.id, "entry": source.entry})
	else:
		_counter_attack(owner, target, value, element, p, at)
	sim.record_trace.end()

func _counter_attack(owner: PartyMemberState, target: PartyMemberState, value: float, element: String, p: Dictionary, at: int) -> void:
	rules.emit("attack_started", at, {"target_id": target.id, "target_name": target.definition.name})
	if rules.roll() >= hit_chance(owner,target,.95,"base.element."+element,at,false):
		rules.half_consume(target,"轻灵")
		dodged(target,owner,at)
		rules.emit("miss", at, {"target_id": target.id, "target_name": target.definition.name})
		return
	var add := float(p.get("damage_pct",0))
	if element=="thunder" and general(owner,"thunder",1,"雷罡"): add+=.2
	var result := rules.damage(owner,target,value * owner.technique_scale(element),"法术型","base.element."+element,at,{"kind":"counter","direct_elemental":true,"label":p.get("name","返剑"),"damage_pct":add},false,{"special":has_special(target)})
	if result.get("talisman_blocked",false): return
	result.hit=true
	statuses(owner,target,p,result,at)
	if sim._registry.library.spell_timelines.has(p.get("id", "")):
		rules.emit("spell_impact", at, {"target_id": target.id})

func shield_broken(defender: PartyMemberState, attacker: PartyMemberState, context: Dictionary, at: int, screen: Dictionary = {}, origins: Array = []) -> void:
	sim.record_trace.begin(rules.record_source(defender, {"label": "剑幕·破裂" if not screen.is_empty() else "雷盾·破裂", "replay_sources":screen.get("replay_sources",origins)}), at, "reaction")
	_shield_broken(defender, attacker, context, at, screen)
	sim.record_trace.end()

func _shield_broken(defender: PartyMemberState, attacker: PartyMemberState, context: Dictionary, at: int, screen: Dictionary = {}, origins: Array = []) -> void:
	if not screen.is_empty():
		if float(screen.get("counter",0))>0: counter_attack(defender,attacker,screen.counter,"metal",{},at)
		return
	var duration := 2_000_000 if general(defender,"thunder",1,"雷罡") else 1_000_000
	rules.paralyze_until(attacker, at, at + duration)
	# Conversion waits until the whole incoming attack has finished.
	rules.defer_thunder+=1
	if spec(defender,"thunder",1,"回蕴"): rules.apply_technique_status(defender,"雷蕴",3,defender,at,true)
	rules.defer_thunder-=1
	if spec(defender,"thunder",3,"盾破留印"): rules.apply_technique_status(attacker,"雷印",2,defender,at)
	if not context.get("shield_counter_done",false):
		context.shield_counter_done=true
		if spec(defender,"thunder",5,"雷罡反震"):
			counter_attack(defender,attacker,float(context.get("shield_total",0))*.5,"thunder",{"name":"雷罡反震"},at)
		var id := prepared(defender,"thunder_counter",at)
		if not id.is_empty() and attacker.hp>0:
			var p := trigger(id,at)
			if not p.is_empty(): counter_attack(defender,attacker,p.damage,"thunder",p,at)

func after_primary(owner: PartyMemberState, target: PartyMemberState, item: ItemData, p: Dictionary, before: Dictionary, result: Dictionary, source: Dictionary, at: int, context: Dictionary) -> float:
	if owner.hp<=0: return 0.0
	# Count only armor actually lost to this attack's burst, never unrelated status ticks.
	var burst_armor_loss := 0.0
	if target.hp>0 and p.has("burst_status") and int(before[p.burst_status])>0 and (not p.get("burst_armor_only",false) or result.post_shield>0):
		var value: float = before[p.burst_status] * p.burst_ratio * owner.technique_scale(item.element)
		if p.get("burst_armor_only",false):
			var adjusted := rules.adjusted_damage(owner,target,value,"法术型",item.element,at,{"kind":"derived","damage_pct":p.get("burst_pct",0)},false)
			burst_armor_loss = rules.q(minf(target.armor,adjusted))
			target.armor=rules.q(target.armor-burst_armor_loss)
			if burst_armor_loss > 0:
				rules.emit("armor_only", at, {"value": burst_armor_loss, "target_id": target.id,
					"target_name": target.definition.name, "label": "熔爆", "armor_depleted": target.armor <= 0})
		else:
			var burst := rules.damage(owner,target,value,"法术型",item.element,at,{"kind":"derived","label":p.name,"damage_pct":p.get("burst_pct",0)},false,context)
			burst_armor_loss = burst.get("armor_loss", 0.0)
	if result.fire_primary_damaged_armor and before["破甲"] > 0 and spec(owner, "fire", 1, "熔痕") and target.combat_statuses.has("破甲"):
		var previous: int = target.combat_statuses["破甲"].next
		target.combat_statuses["破甲"].next=at+10_000_000
		_record_refresh(target, "破甲", previous, at + 10_000_000, at)
		rules.schedule_status(target,"破甲")
	if p.has("drain_spirit"):
		var drained := minf(target.spirit,p.drain_spirit)
		target.spirit=rules.resource_q(target,target.spirit-drained)
		if drained > 0: rules.emit("resource_drained", at, {"target_id": target.id, "target_name": target.definition.name, "resource": "spirit", "value": drained})
		if p.has("drain_return"): rules.restore(owner,"spirit",drained * p.drain_return * owner.technique_scale(item.element) * (1.0 + healing_bonus(owner, "water")),at,-1.0,source)
	# Like 回澜 below, this conversion already uses the reduced actual loss.
	if p.has("life_per_hp") and result.primary_hp_loss > 0:
		rules.apply_status(owner, "生机", maxi(1, roundi(result.primary_hp_loss * p.life_per_hp)), owner, at)
	if p.has("poison_entangle") and before["毒蚀"]>0: rules.apply_technique_status(target,"缠绕",p.poison_entangle,owner,at)
	if target.hp > 0 and p.has("root"):
		sim.timeline.apply_control(target, "root", "weapons", roundi(p.root * 1_000_000), owner.id, at, item.id)
	if p.get("refresh_fire",false):
		for status in ["灼烧","破甲"]:
			if target.combat_statuses.has(status):
				var pool: Dictionary = target.combat_statuses[status]
				var previous: int = pool.expires if status == "灼烧" else pool.next
				if status == "灼烧": rules.refresh_burn(pool, at)
				else: pool.next = at + 10_000_000
				_record_refresh(target, status, previous, pool.expires if status == "灼烧" else pool.next, at)
				rules.schedule_status(target,status)
	if p.has("paralysis_extension") and source.get("pre_paralyzed",false):
		rules.paralyze_until(target, at, target.paralyzed_until + roundi(p.paralysis_extension * 1_000_000))
	if p.get("return_resources",false):
		var missing: float = source.get("missing_ratio", 0.0)
		var portion: float = result.primary_effective * missing / (1.0 + missing) * (1.0 + healing_bonus(owner, "water"))
		var a := float(owner.spirit)/owner.maximum("spirit") if owner.maximum("spirit")>0 else 0.0
		var b := float(owner.stamina)/owner.maximum("stamina") if owner.maximum("stamina")>0 else 0.0
		var share := b/(a+b) if a+b>0 else .5
		rules.restore(owner,"spirit",portion*share,at,-1.0,source)
		rules.restore(owner,"stamina",portion*(1-share),at,-1.0,source)
	if result.hp_loss>0 and before["流血"]>0 and spec(owner,"metal",5,"血势不绝"): rules.apply_technique_status(target,"流血",1,owner,at)
	if item.element=="base.element.thunder" and result.effective>0: lightning(owner,target,item.id,p,at)
	return burst_armor_loss

func _record_refresh(target: PartyMemberState, status: String, previous: int, until: int, at: int) -> void:
	if until <= previous: return
	rules.emit("status_applied", at, {"target_id": target.id, "target_name": target.definition.name, "status": status, "layers_before": rules.layers(target, status), "layers": rules.layers(target, status), "value": 0, "previous_expiry": previous, "expires": until})

# Each target has a FIFO of eligible reactions. Reserve only the opportunity:
# the real pool remains visible until contact, and may still be dispelled.
func lightning(owner: PartyMemberState, target: PartyMemberState, item_id: String, p: Dictionary, at: int) -> void:
	if owner.hp <= 0 or target.hp <= 0: return
	var total_marks := rules.layers(target, "雷印")
	var total_links := rules.layers(target, "连环")
	if total_marks < 10 and total_links == 0: return
	var marks := total_marks
	var links := total_links
	var line: Array = thunder_pending.get_or_add(target.id, [])
	var ordinal := int(counters.get(owner.id + ":chain", 0))
	var no_cost := spec(owner, "thunder", 5, "连霆不绝")
	for pending: Dictionary in line:
		if pending.effect == CultivationLibrary.THUNDER_STRIKE:
			if _has_thunder_layers(pending, total_marks - marks): marks -= 10
		else:
			if not _has_thunder_layers(pending, total_links - links): continue
			ordinal += 1
			if not no_cost or ordinal % 5 != 0: links -= 1
	var strikes := 2 if marks >= 20 and spec(owner, "thunder", 5, "双霆引印") else int(marks >= 10)
	var extra: bool = p.get("extra_chain", false)
	var effects := []
	for i in strikes:
		effects.append(CultivationLibrary.THUNDER_STRIKE)
	var chains := int(strikes == 0) + int(extra)
	for i in chains:
		if links <= 0: break
		effects.append(CultivationLibrary.THUNDER_CHAIN)
		ordinal += 1
		if not no_cost or ordinal % 5 != 0: links -= 1
	if effects.is_empty(): return

	var parent := sim.record_trace.current().duplicate(true)
	var track: Dictionary = sim._registry.library.spell_timelines.get(item_id, {})
	var due := maxi(at + int(track.get("duration_usec", 0)), thunder_free_at.get(target.id, 0))
	var group := {"new_links": 0}
	for i in effects.size():
		var effect: String = effects[i]
		var status := "雷印" if effect == CultivationLibrary.THUNDER_STRIKE else "连环"
		var pool: Dictionary = target.combat_statuses[status]
		var job := {"owner":owner, "target":target, "p":p, "parent":parent, "effect":effect,
			"status":status, "last_serial":pool.batches.back().serial, "extra":extra and i >= strikes and (strikes > 0 or i == 1),
			"group":group, "last":i == effects.size() - 1}
		line.append(job)
		pending_impacts += 1
		sim.queue.schedule(due, "thunder_launch", {"target":target.id})
		if line.size() == 1: sim.set_spell_deadline("thunder:" + target.id, due)
		job.launch = due
		due += int(sim._registry.library.derived_timelines[effect].duration_usec)
	thunder_free_at[target.id] = due

func _has_thunder_layers(job: Dictionary, reserved := 0) -> bool:
	# Dispelled batches cannot claim new marks on a subsequent attack.
	var needed := reserved + (10 if job.status == "雷印" else 1)
	for batch: Dictionary in job.target.combat_statuses.get(job.status, {}).get("batches", []):
		if batch.serial > job.last_serial: break
		needed -= int(batch.count)
		if needed <= 0: return true
	return false

func thunder_step(target_id: String, at: int, launch: bool) -> void:
	var line: Array = thunder_pending[target_id]
	var job: Dictionary = line.front()
	var owner: PartyMemberState = job.owner
	var target: PartyMemberState = job.target
	var key := "thunder:" + target_id
	var valid := owner.hp > 0 and target.hp > 0 and _has_thunder_layers(job)
	if launch and valid:
		var track: Dictionary = sim._registry.library.derived_timelines[job.effect]
		var contact := at + int(track.contact_usec)
		sim.record_trace.resume(job.parent)
		rules.emit("thunder_launch", at, {"target_id":target_id, "effect":job.effect})
		sim.record_trace.end()
		sim.set_spell_deadline(key, contact)
		sim.queue.schedule(contact, "thunder_contact", {"target":target_id})
		return
	line.pop_front()
	pending_impacts -= 1
	sim.set_spell_deadline(key, -1 if line.is_empty() else line.front().launch)
	if valid:
		_thunder_hit(job, at)
	elif not launch:
		# The original pool was removed between the first cel and contact.
		sim.record_trace.resume(job.parent)
		rules.emit("thunder_cancel", at, {"target_id":target_id, "launch_usec":job.launch})
		sim.record_trace.end()
	if job.last and job.group.new_links > 0 and target.hp > 0:
		sim.record_trace.resume(job.parent)
		rules.apply_technique_status(target, "连环", job.group.new_links, owner, at)
		sim.record_trace.end()

func _thunder_hit(job: Dictionary, at: int) -> void:
	var owner: PartyMemberState = job.owner
	var target: PartyMemberState = job.target
	var p: Dictionary = job.p
	var context := {"special":has_special(target)}
	var strike: bool = job.effect == CultivationLibrary.THUNDER_STRIKE
	sim.record_trace.resume(job.parent)
	var details := Attribution.status_context(target, job.status, 10 if strike else -1)
	details.label = "雷击" if strike else "连环"
	sim.record_trace.begin(sim.record_trace.capture(rules.record_source(owner,details)),at,"derived")
	if strike:
		rules.consume(target,"雷印",10)
		var highest := 0.0
		for entry: Dictionary in owner.inventory.get_instances():
			var def := sim._registry.item_for_entry(entry)
			if def.category=="spell":
				var candidate := data(owner,def)
				highest=maxf(highest,float(candidate.damage)*(1+float(candidate.get("damage_pct",0))))
			elif def.category in ["weapon","artifact"]: highest=maxf(highest,float(weapon_attack(def).get("value",0)))
		var add := bonus(owner,"thunder",2,"震印",.1)+bonus(owner,"thunder",4,"雷印震威",.2)+float(p.get("strike_bonus",0))
		rules.damage(owner,target,highest*1.5,"法术型","base.element.thunder",at,{"kind":"derived","label":"雷击","derived_effect":job.effect,"damage_pct":add},false,context)
		rules.paralyze(target,at)
		if spec(owner,"thunder",1,"留印"): rules.apply_technique_status(target,"雷印",3,owner,at)
		if spec(owner,"thunder",3,"雷击成环"): job.group.new_links += 2
	else:
		var n := rules.layers(target,"连环")
		var ordinal := count(owner,"chain")
		if not (spec(owner,"thunder",5,"连霆不绝") and ordinal%5==0): rules.consume(target,"连环",1)
		var add := bonus(owner,"thunder",2,"连霆",.1)+bonus(owner,"thunder",4,"连霆增势",.2)
		if job.extra: add+=float(p.get("chain_bonus",0))
		rules.damage(owner,target,n*2,"法术型","base.element.thunder",at,{"kind":"derived","label":"连环","derived_effect":job.effect,"damage_pct":add},false,context)
		if spec(owner,"thunder",3,"连环回蕴"): rules.apply_technique_status(owner,"雷蕴",1,owner,at)
	sim.record_trace.end()
	sim.record_trace.end()

func followup(owner: PartyMemberState, target: PartyMemberState, item: ItemData, first: Array, at: int) -> void:
	var id := prepared(owner,"followup",at)
	var guaranteed := not id.is_empty()
	var chance := .35 if general(owner,"wind",1,"灵行") else .25
	if not guaranteed and (rules.layers(target,"失衡")<=0 or rules.roll()>=chance): return
	var p := trigger(id,at) if guaranteed else {}
	if guaranteed and p.is_empty(): return
	var source := sim.record_trace.capture(rules.record_source(owner, {"item_id": item.id, "label": "追风式" if guaranteed else "失衡追击"}))
	sim.record_trace.begin(source, at, "followup")
	if guaranteed:
		# Pay once at the original contact. Roll the independent hit at the second contact.
		_queue_weapon_phase({"owner":owner, "target":target, "item":item, "first":first,
			"params":p, "source":sim.record_trace.current().duplicate(true)}, at + FOLLOWUP_STEP_USEC)
	else:
		_followup_attack(owner, target, item, first, at, p, false)
	sim.record_trace.end()

func _followup_attack(owner: PartyMemberState, target: PartyMemberState, item: ItemData, first: Array, at: int, p: Dictionary, guaranteed: bool) -> void:
	rules.emit("attack_started", at, {"target_id": target.id, "target_name": target.definition.name})
	var attack_element: String = first[0].element if not first.is_empty() else item.element
	if rules.roll()>=hit_chance(owner,target,float(item.combat.get("hit_chance",.9))+float(p.get("followup_hit",0)),attack_element,at,false):
		rules.half_consume(target,"轻灵")
		dodged(target,owner,at)
		rules.emit("miss", at, {"target_id": target.id, "target_name": target.definition.name})
		return
	var pierce := "穿刺" in item.tags
	var ratio := .5+float(p.get("followup_bonus",0))+(float(p.get("pierce_bonus",0)) if pierce else 0.0)
	if spec(owner,"wind",5,"逐影连锋"): ratio+=.5 if pierce else .25
	if not guaranteed: rules.half_consume(target,"失衡")
	else: ratio *= owner.technique_scale(p.element)
	if not sim.talismans.block(target,at):
		var source := {"kind":"followup","adjusted":true,"rapid_followup":guaranteed,"label":"追风式" if guaranteed else "失衡追击"}
		var total := 0.0
		for part: Dictionary in first:
			part.value = rules.q(part.value * ratio)
			part.source = source
			total += part.value
		var context := {"special":has_special(target), "allowance":rules.q(total * absorption(target)), "defer_recharge":true}
		rules.settle_components(owner,target,first,context,at,false)
		if target.hp > 0: rules.convert_thunder(target,at)
	if spec(owner,"wind",3,"乘隙化影"): rules.apply_technique_status(owner,"轻灵",2,owner,at)

func initial_delay(source: PartyMemberState, status: String) -> int:
	var early := {"生机":["wood","早春"],"毒蚀":["wood","潜毒"],"润脉":["water","活泉"],"枯脉":["water","潜枯"]}
	# Core 1.77: fresh pools wait one second; early branches settle at the
	# application timestamp through the same deterministic status queue.
	if early.has(status) and spec(source,early[status][0],1,early[status][1]): return 0
	if status=="重伤" and spec(source,"earth",1,"催伤"): return 0
	if status=="驱散" and spec(source,"wind",1,"疾散"): return 0
	return 1_000_000

func status_strength(source: PartyMemberState, status: String) -> float:
	var names := {"反锋":["metal","蕴锋","化锋"],"锋痕":["metal","刻痕","深痕"],"流血":["metal","炼血","沸血"],"生机":["wood","养生","生息绵长"],"毒蚀":["wood","蚀骨","蚀骨渐深"],"润脉":["water","养脉","长养"],"枯脉":["water","蚀脉","深枯"],"灼烧":["fire","炽灼","灼火入骨"]}
	if not names.has(status): return 1
	var a: Array = names[status]
	return 1+bonus(source,a[0],2,a[1],.1)+bonus(source,a[0],4,a[2],.2)

func status_tick(member: PartyMemberState, status: String, pool: Dictionary, n: int, source: PartyMemberState, at: int) -> void:
	match status:
		"毒蚀","流血":
			if status=="毒蚀":
				var ordinal := count(source,"poison")
				if not (spec(source,"wood",5,"蚀骨难消") and ordinal%3==0): rules.consume(member,status,1)
			var before := member.hp
			rules.direct_hp(member,n,source,at,status,status_strength(source,status)-1.0)
			if status=="毒蚀" and before>member.hp and spec(source,"wood",3,"以毒养生"): rules.apply_technique_status(source,"生机",1,source,at)
			if status=="流血" and spec(source,"metal",3,"血养锋势"): rules.apply_technique_status(source,"反锋",1,source,at)
		"灼烧":
			var add := status_strength(source,status)-1
			var base := float(n) * (1.2 if pool.get("revival_until",0)>at else 1.0)
			var result := rules.damage(source,member,base,"法术型","base.element.fire",at,{"kind":"dot","label":status,"damage_pct":add},false,{"special":has_special(member)})
			if result.get("effective",0)>0 and spec(source,"fire",3,"灼势回炎") and count(source,"burn")%3==0: rules.apply_technique_status(source,"附炎",1,source,at)
		"生机":
			var value := n * (status_strength(source, status) + healing_bonus(source, "wood"))
			rules.consume(member, status, 1)
			var missing := member.maximum("hp")-member.hp
			var prevented := minf(value,rules.active_injury(member,at)*injury_strength(member))
			var feedback: Dictionary = sim.record_trace.current().duplicate(true)
			feedback.recovery_status = status
			feedback.periodic = true
			var actual := rules.restore(member,"hp",value,at,-1.0,feedback)
			if missing>0 and spec(source,"wood",5,"生生不息"): add_barrier(member,maxf(0,value-prevented-actual)*.5,"status.life")
		"润脉","枯脉": resource_tick(member,status,pool,n,source,at)
		"重伤":
			if at>int(pool.start): rules.consume(member,status,1)
		"破甲": rules.consume(member,status,1)
		"驱散": dispel_tick(member,pool,n,source,at)

func resource_tick(member: PartyMemberState, status: String, pool: Dictionary, n: int, source: PartyMemberState, at: int) -> void:
	var gain := status == "润脉"
	var strength := status_strength(source, status) + (healing_bonus(source, "water") if gain else 0.0)
	var spirit_due := n * strength
	var stamina_due := spirit_due
	if not gain:
		for resource: String in pool.get("participants", {}).values():
			if resource == "spirit": spirit_due += n * .25
			else: stamina_due += n * .25
	rules.consume(member, status, 1)

	# Keep both legs in double precision. Vector2 rounds decimal balances
	# before transfer, which can flip a half-tenth at the final quantization.
	var old_spirit := member.spirit
	var old_stamina := member.stamina
	var spirit_room := maxf(0.0, member.maximum("spirit") - old_spirit) if gain else old_spirit
	var stamina_room := maxf(0.0, member.maximum("stamina") - old_stamina) if gain else old_stamina
	var spirit_over := maxf(0.0, spirit_due - spirit_room)
	var stamina_over := maxf(0.0, stamina_due - stamina_room)
	var ratio := 1.0 if spec(source, "water", 5, "周流不息" if gain else "枯海断流") else .5
	var to_spirit := stamina_over * ratio
	var to_stamina := spirit_over * ratio
	var spirit_delta := minf(spirit_room, spirit_due + to_spirit)
	var stamina_delta := minf(stamina_room, stamina_due + to_stamina)
	var direction := 1.0 if gain else -1.0
	member.spirit = rules.resource_q(member, old_spirit + direction * spirit_delta)
	member.stamina = rules.resource_q(member, old_stamina + direction * stamina_delta)
	var spirit_change := rules.resource_q(member, absf(member.spirit - old_spirit))
	var stamina_change := rules.resource_q(member, absf(member.stamina - old_stamina))
	if gain:
		var feedback: Dictionary = sim.record_trace.current().duplicate(true)
		feedback.recovery_status = status
		rules.emit_restore(member, "spirit", spirit_change, at, feedback)
		rules.emit_restore(member, "stamina", stamina_change, at, feedback)
		if spec(source, "water", 3, "盈流成护"):
			var leftover := spirit_over + stamina_over
			if spirit_room > 0 or stamina_room > 0:
				# Only unspent transfers count here, not the transfer loss.
				leftover = maxf(0.0, to_spirit - maxf(0.0, spirit_room - spirit_due))
				leftover += maxf(0.0, to_stamina - maxf(0.0, stamina_room - stamina_due))
			add_barrier(member, leftover * .5, "status.resources")
	else:
		if spirit_change > 0: rules.emit("resource_drained", at, {"target_id": member.id, "target_name": member.definition.name, "resource": "spirit", "value": spirit_change})
		if stamina_change > 0: rules.emit("resource_drained", at, {"target_id": member.id, "target_name": member.definition.name, "resource": "stamina", "value": stamina_change})
		if spec(source, "water", 3, "枯极生寒") and (old_spirit > 0 and member.spirit == 0 or old_stamina > 0 and member.stamina == 0):
			rules.apply_technique_status(member, "寒霜", 1, source, at)
	rules.emit("status_tick",at,{"target_name":member.definition.name,"status":status,"value":n})

func dispel_tick(member: PartyMemberState, pool: Dictionary, n: int, source: PartyMemberState, at: int) -> void:
	var actual := 0
	while n>0:
		var targets := dispel_targets(member,at)
		if targets.is_empty(): break
		var batch: Dictionary = pool.batches[0]
		var bonus_chance := float(batch.get("dispel_bonus",0))+bonus(source,"wind",2,"拂尘",.1)+bonus(source,"wind",4,"涤尘",.15)
		dispel_one(member,targets,at)
		actual+=1
		rules.consume(member,"驱散",1)
		n-=1
		if bonus_chance>0 and rules.roll()<bonus_chance:
			targets=dispel_targets(member,at)
			if not targets.is_empty(): dispel_one(member,targets,at); actual+=1
	if member.combat_statuses.has("驱散"):
		pool.expires=at+5_000_000
		pool.next=pool.expires
	if actual>0 and spec(source,"wind",3,"清风乱势"): rules.apply_technique_status(member,"失衡",2,source,at)
	if spec(source,"wind",5,"风过无尘"):
		for i in actual:
			if count(source,"dispel")%5==0: pending_delays[source.id]=int(pending_delays.get(source.id,0))+1
		flush_delays(source,at)
	rules.emit("status_tick",at,{"target_name":member.definition.name,"status":"驱散","value":actual})

func dispel_targets(member: PartyMemberState, at: int) -> Array:
	var result: Array = []
	for group: Array in T01Definition.STATUS_GROUPS.values():
		if rules.layers(member,group[0])>0: result.append(group[0])
	for id: String in member.temporary_effects:
		if rules.dispellable_effect(id, member.temporary_effects[id], at): result.append(id)
	return result

func dispel_one(member: PartyMemberState, targets: Array, at: int) -> void:
	var id: String = targets[mini(targets.size()-1,int(rules.roll()*targets.size()))]
	var whole := member.temporary_effects.has(id)
	var label := id
	if whole:
		var item := sim._registry.get_item(id)
		label = member.temporary_effects[id].get("name", item.display_name if item != null else "临时增益")
		if id == "toxin_immunity": label = "毒蚀免疫"
		member.temporary_effects.erase(id)
		if id=="toxin_immunity": member.toxin_immune_until_usec=at
	else: rules.consume(member,id,1,false)
	rules.emit("status_removed", at, {"target_id": member.id, "target_name": member.definition.name, "status": label, "whole": whole, "value": 1, "removal": "驱散"})

func flush_delays(member: PartyMemberState, at: int) -> void:
	if member.frozen_until > at or not wind_choice.is_empty(): return
	while int(pending_delays.get(member.id, 0)) > 0:
		var params := {"delay_cd": 2}
		var id := cd_target(member, "", params, at)
		if id.is_empty(): return
		if _offer_wind(member, "", params, at, "风过无尘"): return
		if not _apply_delay(member, id, at): return

func _apply_delay(member: PartyMemberState, id: String, at: int) -> bool:
	# Thaw and re-entry can redeem a saved opportunity outside the original dispel trace.
	sim.record_trace.begin(rules.record_source(member, {"label": "风过无尘"}), at, "reaction")
	var changed := sim.timeline.change_cd(id, 2_000_000, at)
	sim.record_trace.end()
	if changed: pending_delays[member.id] -= 1
	return changed

func advance_wind(member: PartyMemberState, caster: String, params: Dictionary, at: int, selected := "") -> void:
	var id := cd_target(member, caster, params, at, selected)
	if id.is_empty(): return
	if selected.is_empty() and _offer_wind(member, caster, params, at, "借势" if params.opcode == "dodge" else "乘风"): return
	sim.timeline.change_cd(id, -roundi(params.advance_cd * 1_000_000), at)

func _offer_wind(member: PartyMemberState, caster: String, params: Dictionary, at: int, label: String) -> bool:
	if not wind_manual or member != sim.state.teams[0][0] or member.hp <= 0 or source_for(member).hp <= 0: return false
	wind_choice = {"caster": caster, "params": params, "label": label, "trace": sim.record_trace.current().duplicate(true)}
	sim.clock.time_usec = at
	sim.clock.paused = true
	return true

func wind_target(selection: String) -> String:
	if wind_choice.is_empty(): return ""
	return cd_target(sim.state.teams[0][0], wind_choice.caster, wind_choice.params, sim.state.time_usec, selection)

func resolve_wind(selection: String) -> bool:
	if wind_choice.is_empty() or not sim.clock.paused or sim.state.phase != GameState.Phase.BATTLE: return false
	var id := wind_target(selection)
	if not selection.is_empty() and id.is_empty(): return false
	var at := sim.state.time_usec
	if not id.is_empty():
		if wind_choice.params.has("delay_cd"):
			if not _apply_delay(sim.state.teams[0][0], id, at): return false
		else:
			sim.record_trace.resume(wind_choice.trace)
			sim.timeline.change_cd(id, -roundi(wind_choice.params.advance_cd * 1_000_000), at)
			sim.record_trace.end()
	wind_choice = {}
	sim.clock.paused = false
	sim._wake_items(at)
	return true

static func has_base_fee(item: ItemData) -> bool:
	return item.stamina_cost > 0 or item.spirit_cost > 0 or item.combat.get("hp_cost", 0) > 0

func tax_attempt(id: String, at: int) -> bool:
	var member: PartyMemberState = sim._owners[id]
	var item: ItemData = sim._definitions[id]
	if not has_base_fee(item): return true
	var enemy := source_for(member)
	var tax := prepared(enemy,"tax_cast",at)
	if tax.is_empty(): return true
	var union: bool = data(member, item).get("opcode") == "weapon_union"
	var fee: T01CombatRules.ActionFee = null if union else quote_participants(id, at)
	var p := trigger(tax,at)
	if p.is_empty(): return true
	var extra := Vector2(item.stamina_cost,item.spirit_cost)*float(p.surcharge)
	if union: fee = quote_participants(id, at, extra)
	fee = rules.quote_fee(id, at, extra, fee)
	fee.hp_cost = rules.resource_q(member, fee.hp_cost * (1.0 + float(p.surcharge)))
	var total := fee.cost + fee.participant_total
	var enough := member.hp > fee.hp_cost and rules.can_pay(member, total) and (not union or not fee.participants.is_empty())
	# New injury is applied after the fee snapshot and cannot affect this cast.
	if enough: sim.state.item_runtime[id].fee_override = fee
	sim.record_trace.resume(p.record_source)
	rules.emit("cast_tax_applied", at, rules.item_source(id))
	rules.apply_technique_status(member,"重伤",p.injury,enemy,at)
	if not enough:
		sim.timeline.activation_failed(id,at,"cast_tax")
		sim.timeline.restart(id,at)
		rules.emit("cast_interrupted",at,{"item_id":item.id,"label":"镇脉诀","target_name":member.definition.name})
	sim.record_trace.end()
	return enough

func injury_event(source: PartyMemberState, at: int) -> void:
	if spec(source,"earth",3,"伤深养韧") and count(source,"injury")%4==0: rules.apply_technique_status(source,"坚韧",1,source,at)

func selected_weapons(owner: PartyMemberState, caster: String, at: int, future := false) -> Array:
	var selected: String = sim.timeline.timers[caster].selection
	for id: String in weapons(owner, at, future):
		if not selected.is_empty() and selected != id: continue
		var item: ItemData = sim._definitions[id]
		# The spell checks combined affordability at the discounted rate.
		if not future and item.combat.get("reject_external_cd", false) and sim.timeline.remaining_at(id, at) > 0: continue
		if sim.timeline.timers[id].has("command_id") or sim.timeline.timers[id].get("block_next", false): continue
		if not owner.can_use_item(item) or not sim.item_rules.available(id): continue
		if not BattleItemRules.conditions_met(owner, item) or not sim.equipment.can_activate(id, at): continue
		if not weapon_attack(item).is_empty(): return [id]
	return []

func quote_participants(id: String, at: int, surcharge := Vector2.ZERO) -> T01CombatRules.ActionFee:
	return _participant_quote(sim._owners[id], id, at, true, surcharge)

func has_future_weapon_cast(owner: PartyMemberState, id: String, at: int) -> bool:
	# Entry delays, control and injury expire. A spell fee alone cannot fund a strike.
	var fee := _participant_quote(owner, id, at, false, Vector2.ZERO, true)
	if fee.participants.is_empty(): return false
	# A union reserves the spell cost before accepting its first participant.
	if sim._definitions[id].combat.opcode == "weapon_union": return true
	var spell_cost := rules.costs(owner, sim._definitions[id], at, 1.0, Vector2.ZERO, false)
	if rules.can_pay(owner, spell_cost + fee.participant_total): return true
	# A costly weapon still entering the board may hide a cheaper, usable target.
	var current := _participant_quote(owner, id, at, false)
	return not current.participants.is_empty() and rules.can_pay(owner, spell_cost + current.participant_total)

func _participant_quote(owner: PartyMemberState, id: String, at: int, include_injury: bool, surcharge := Vector2.ZERO, future := false) -> T01CombatRules.ActionFee:
	var fee := T01CombatRules.ActionFee.new()
	var params := data(owner, sim._definitions[id])
	var opcode: String = params.get("opcode", "")
	if opcode not in ["command_weapon", "weapon_union"]: return fee
	var union := opcode == "weapon_union"
	fee.participant_scale = 0.5 if union else float(params.weapon_cost_scale)
	var ids := weapons(owner, at, future) if union else selected_weapons(owner, id, at, future)
	var reserved := Vector2.ZERO
	var ranked := ids.duplicate()
	var power := {}
	if union:
		# Keep the board order as an explicit tie-breaker. Godot sorts are unstable.
		reserved = rules.costs(owner, sim._definitions[id], at, 1.0, surcharge, include_injury)
		var order := {}
		for index in ids.size():
			var key: String = ids[index]
			power[key] = float(weapon_attack(sim._definitions[key]).get("value", -1))
			order[key] = index
		ranked.sort_custom(func(a, b): return order[a] < order[b] if power[a] == power[b] else power[a] > power[b])
	var injured := include_injury and rules.active_injury(owner, at) > 0
	var selected := {}
	for weapon: String in ranked:
		if union and power[weapon] < 0: continue
		var item: ItemData = sim._definitions[weapon]
		var cost := rules.costs(owner, item, at, fee.participant_scale, Vector2.ZERO, include_injury)
		var rounded := Vector2(rules.q(cost.x), rules.q(cost.y))
		if union and not rules.can_pay(owner, reserved + fee.participant_total + rounded): continue
		selected[weapon] = rounded
		fee.participant_total += rounded
		if injured and fee.injury_source == null:
			var base := rules.costs(owner, item, at, fee.participant_scale, Vector2.ZERO, false)
			if rounded.x > rules.q(base.x) + 0.00001 or rounded.y > rules.q(base.y) + 0.00001:
				fee.injury_source = status_source(owner, "重伤")
	# Preserve the existing component resolution, replay and training award order.
	for weapon: String in ids:
		if selected.has(weapon): fee.participants[weapon] = selected[weapon]
	return fee
