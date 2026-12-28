class_name CombatTimeline
extends RefCounted

const DISRUPT_PENALTY := 0.25
const CONTROL_NAMES := {"freeze":"冻结", "root":"定身", "disable":"禁用", "silence":"沉默", "disrupt":"扰乱", "weakness":"虚弱"}

# All values are simulation microseconds of remaining work. Speed changes settle
# the old interval first; stale heap entries are rejected by timer generations.
var _simulation: WeakRef
var sim: BattleSimulation:
	get: return _simulation.get_ref()
var timers: Dictionary = {}
# Player-controlled cooldown spells, indexed when the board changes. Value is the target side.
var item_choices: Dictionary = {}
var wind_triggers: Dictionary = {}
var _tax_by_caster: Dictionary = {}
var tax_windups: Dictionary = {}
var controls: Dictionary = {}
var serial := 0
var error := ""

func _init(battle: BattleSimulation) -> void:
	_simulation = weakref(battle)

func full_cd(id: String) -> int:
	var item: ItemData = sim._definitions[id]
	var p := sim.cultivation.data(sim._owners[id], item)
	return roundi(floorf(item.cooldown_usec / 10000.0 * (1 + float(p.get("cd_pct", 0))) + .5) * 10000)

func index_tax(caster: PartyMemberState, id: String) -> void:
	_tax_by_caster[caster] = id

func attach(id: String, inserted: bool) -> void:
	var item: ItemData = sim._definitions[id]
	if item.category == "spell" and sim._owners[id] == sim.state.teams[0][0]:
		var p := sim.cultivation.data(sim._owners[id], item)
		if p.get("opcode") in ["attack", "dodge"] and p.has("advance_cd"): wind_triggers[id] = true
	if item.combat.get("opcode") == "change_cd":
		var owner: PartyMemberState = sim._owners[id]
		var hostile := sim.cultivation.data(owner,item).has("delay_cd")
		sim.state.item_runtime[id].enemy_item = hostile
		if owner == sim.state.teams[0][0] and not sim is CultivationTraining:
			item_choices[id] = hostile
	timers[id] = {"reactive": 9_000_000.0, "entry": float(sim.insertion_cooldown_usec if inserted and item.category != "talisman" else 0), "cd": float(0 if item.combat.get("first_ready", false) else full_cd(id)), "at": sim.state.time_usec, "speed": 1.0, "token": 0, "auto": true, "enabled": true, "request": false, "selection": "", "speed_modifiers": {}}
	if item.category == "talisman" or item.combat.get("default_manual",false): timers[id].auto = false
	if item.combat.has("resource_threshold"):
		timers[id].threshold_active = false
		timers[id].speed = 0.0

func forget_item(id: String) -> void:
	item_choices.erase(id)
	wind_triggers.erase(id)
	for spell: String in item_choices:
		if timers[spell].selection == id:
			timers[spell].selection = ""
			timers[spell].request = false

func valid_choice(id: String, target: String) -> bool:
	if target.is_empty() or not item_choices.has(id) or not timers.has(target): return false
	var owner: PartyMemberState = sim._owners[id]
	var params := sim.cultivation.data(owner,sim._definitions[id])
	return sim.cultivation.cd_target(owner,id,params,sim.state.time_usec,target) == target

func pending_tax(target: PartyMemberState) -> Dictionary:
	# Read the authoritative ready flag without settling any timers from the UI.
	if _tax_by_caster.is_empty() or sim.state.phase != GameState.Phase.BATTLE: return {}
	var caster := sim.cultivation.source_for(target)
	var id: String = _tax_by_caster.get(caster, "")
	if caster.hp <= 0 or sim._owners.get(id) != caster or not sim.state.item_runtime.get(id, {}).get("prepared", false): return {}
	if sim._definitions[id].combat.get("opcode") != "tax_cast": return {}
	return {"source":caster.id, "spell":sim.cultivation.data(caster, sim._definitions[id])}

func threshold_met(id: String) -> bool:
	var threshold: Dictionary = sim._definitions[id].combat.get("resource_threshold", {})
	if threshold.is_empty(): return true
	var owner: PartyMemberState = sim._owners[id]
	return float(owner.get(threshold.resource)) * threshold.denominator <= owner.maximum(threshold.resource) * threshold.numerator

func update_threshold(id: String, at: int) -> void:
	var t: Dictionary = timers[id]
	if not t.has("threshold_active"): return
	var active := threshold_met(id)
	if t.threshold_active == active: return
	settle(id, at)
	t.threshold_active = active
	t.cd = float(full_cd(id))
	sync(id, at)

func settle(id: String, at: int) -> void:
	var t: Dictionary = timers[id]
	var work := maxf(0, at - int(t.at)) * float(t.speed)
	var entry_work := minf(work, t.entry)
	t.reactive=maxf(0,float(t.reactive)-work)
	t.entry -= entry_work
	var previous_cd: float = t.cd
	t.cd = maxf(0, previous_cd - (work - entry_work))
	if previous_cd > 0 and t.cd == 0:
		t.rotation_elapsed = true
	t.at = at

func matches(id: String, scope: String) -> bool:
	var item: ItemData = sim._definitions[id]
	if scope == "weapons":
		return item.category == "weapon" or ("器官" in item.tags and item.effects.any(func(e: Dictionary):
			return e.effect == "damage" and e.get("damage_type") in ["斩击", "穿刺", "钝击"]))
	return scope == "all" or scope == id or scope == "spells" and item.category == "spell" or scope == "items" and item.category != "spell"

func blocked(id: String, at: int, listener := false) -> bool:
	if not timers.has(id): return true
	var member: PartyMemberState = sim._owners[id]
	for c: Dictionary in controls.values():
		if c.member == member and int(c.until) > at and matches(id, c.scope) and c.kind in ["freeze", "root", "disable", "silence"]:
			return true
	return listener and not sim.state.item_runtime[id].entered

func speed(id: String, at: int) -> float:
	if not timers[id].get("threshold_active", true) and timers[id].entry <= 0: return 0
	if blocked(id, at) or sim.state.item_runtime[id].get("barrier_stopped", false): return 0
	if sim._definitions[id].combat.get("reject_external_cd",false): return 1.0
	var value := 1.0
	for modifier: float in timers[id].speed_modifiers.values(): value += modifier
	for c: Dictionary in controls.values():
		if c.member == sim._owners[id] and int(c.until) > at and matches(id, c.scope) and c.kind == "disrupt": value -= DISRUPT_PENALTY
	return maxf(0, value)

func sync(id: String, at: int, reset_periodic := false) -> void:
	if not timers.has(id) or not sim._definitions.has(id): return
	settle(id, at)
	var t: Dictionary = timers[id]
	var rt: Dictionary = sim.state.item_runtime[id]
	t.speed = speed(id, at)
	if sim._definitions[id].combat.has("periodic_restore") and sim.state.phase == GameState.Phase.BATTLE:
		sim.item_rules.sync_periodic(id, at, t.speed, reset_periodic)
	serial += 1
	t.token = serial
	rt.reactive_ready=at+ceili(t.reactive/t.speed) if t.speed>0 else at+ceili(t.reactive)
	rt.next_activation_usec = 0
	if t.entry <= 0 and not blocked(id, at): rt.entered = true
	var remaining := float(t.entry) + float(t.cd)
	rt.ready_at_usec = at + ceili(remaining / t.speed) if t.speed > 0 else at + ceili(remaining)
	_update_spell_deadline(id)
	rt.frozen_until_usec = at + ceili(t.entry / t.speed) if t.speed > 0 else at + ceili(t.entry)
	if t.cd > 0: t.erase("rotation_elapsed")
	if t.get("rotation_elapsed", false):
		# A control ending now can replace the queued timer before it is popped.
		sim.queue.schedule(at, "timeline", {"id": id, "token": t.token}, -1)
	elif t.speed > 0 and remaining > 0:
		var next_work := float(t.entry) if t.entry > 0 else float(t.cd)
		var due := at + maxi(1, ceili(next_work / t.speed))
		rt.next_activation_usec = rt.ready_at_usec
		sim.queue.schedule(due, "timeline", {"id": id, "token": t.token, "entry": t.entry > 0}, -1)

func _update_spell_deadline(id: String) -> void:
	var item: ItemData = sim._definitions[id]
	var exact := sim._registry.library.spell_timelines.has(item.id)
	# A ready chase needs the original weapon hit before the next settlement batch.
	if item.category == "weapon" and sim.settlement_interval_usec > 0:
		for key: String in timers:
			if sim._owners[key] == sim._owners[id] and sim._definitions[key].combat.get("opcode") == "followup" and sim.state.item_runtime[key].get("prepared", false):
				exact = true
				break
		if not exact: sim.set_spell_deadline(id, -1)
	if exact:
		var timer: Dictionary = timers[id]
		var counting: bool = timer.speed > 0 and (timer.entry > 0 or timer.cd > 0)
		sim.set_spell_deadline(id, sim.state.item_runtime[id].ready_at_usec if (timer.auto or item_choices.has(id)) and counting else -1)

func wake(at: int) -> void:
	if sim.state.phase != GameState.Phase.BATTLE or sim.clock.paused: return
	sim._wake_items(at)

func activate_ready(at: int) -> void:
	for owner: PartyMemberState in sim.equipment.reserves: sim.equipment.fill_empty_barrier(owner,at)
	for team: Array in sim.state.teams:
		sim.cultivation.flush_delays(team[0], at)
		if sim.clock.paused: return
	var ids: Array = []
	var waiting: Array = []
	for side in 2:
		for entry: Dictionary in sim.cultivation.ordered(sim.state.teams[side][0]):
			var key: String = entry.instance_id
			if not timers.has(key): continue
			# A remembered item may restart later in this same activation pass.
			var timer: Dictionary = timers[key]
			if (item_choices.has(key) and timer.auto and not item_choices[key]
					and not timer.selection.is_empty() and remaining_at(timer.selection, at) == 0):
				waiting.append(key)
			else: ids.append(key)
	ids.append_array(waiting)
	var unfunded := {}
	if not _activate_pass(ids, at, unfunded): return
	# Revisit only waiting automatic spells, in board order. A successful cast
	# leaves the set permanently. Failed retries cannot create new resources.
	var order := unfunded.keys()
	for _pass in order.size():
		var retry := []
		for id: String in order:
			if not unfunded.has(id) or not timers.has(id): continue
			var owner: PartyMemberState = sim._owners[id]
			if owner.stamina > unfunded[id][0] or owner.spirit > unfunded[id][1]:
				retry.append(id)
				unfunded.erase(id)
		if retry.is_empty(): break
		if not _activate_pass(retry, at, unfunded): return
	# Re-evaluate only after discrete actions, including resource changes made
	# by an item later in row order. No frame-driven threshold polling.
	for id: String in ids:
		if not timers.has(id): continue
		update_threshold(id, at)
		if sim._definitions[id].category == "spell":
			var timer: Dictionary = timers[id]
			# Publish readiness after all actions at this instant have spent or restored resources.
			sim.state.item_runtime[id].manual_spell_ready = (
				(not timer.auto or (item_choices.has(id) and timer.selection.is_empty()))
				and not sim._definitions[id].combat.get("prepared", false)
				and timer.entry <= 0 and timer.cd <= 0 and not blocked(id, at)
				and sim._owners[id].paralyzed_until <= at and sim._can_activate(id)
			)
	if not _tax_by_caster.is_empty(): _refresh_tax_windups(at)

func _activate_pass(ids: Array, at: int, unfunded: Dictionary) -> bool:
	for id: String in ids:
		if not sim._definitions.has(id):
			timers.erase(id)
			continue
		settle(id, at)
		sim.state.item_runtime[id].reactive_ready=at+ceili(timers[id].reactive)
		var t: Dictionary = timers[id]
		var rt: Dictionary = sim.state.item_runtime[id]
		var item: ItemData = sim._definitions[id]
		var member: PartyMemberState = sim._owners[id]
		update_threshold(id, at)
		if item.combat.get("barrier_full_stop", false) and member.barrier >= T01CombatRules.barrier_capacity(member):
			rt.barrier_stopped = true
		if t.speed != speed(id, at): sync(id, at)
		if blocked(id, at): continue
		if t.has("waiting_command") and member.paralyzed_until <= at:
			var command: Dictionary = t.waiting_command
			t.erase("waiting_command")
			sim.cultivation.arrive(command, at)
			if sim._finished_after_action(at) or sim.queue.has_before_item_actions(at): return false
			continue
		if not t.get("threshold_active", true) or rt.get("barrier_stopped", false) or t.entry > 0 or t.cd > 0: continue
		rt.entered = true
		if item.cooldown_usec <= 0 and item.category != "talisman": continue
		# Reserves stay ready until their own trigger spends the charge.
		if EquipmentMechanics.config(item).get("op")=="reserve": continue
		if item.category == "talisman" and TalismanRules.subtype(item) == "passive": continue
		# Ready items can be visited repeatedly while waiting for a command or a hit.
		if item.combat.has("shield_reflect") and t.enabled and not t.get("reflection_granted", false):
			t.reflection_granted = true
			rt.reflection_charged = true
		if item.combat.get("prepared", false):
			var just_prepared: bool = t.enabled and not rt.get("prepared", false)
			rt.prepared = t.enabled
			if just_prepared and item.combat.get("opcode") == "followup":
				for weapon: String in sim.cultivation.weapons(member, at, true):
					_update_spell_deadline(weapon)
			if t.enabled and item.combat.get("opcode") in ["guard_critical", "force_critical"]:
				sim.cultivation.store_reserve(member, item.combat.opcode, at)
				if sim._finished_after_action(at) or sim.queue.has_before_item_actions(at): return false
			continue
		# The cooldown continues to tick, but a prepaid command owns this activation.
		if t.has("command_id"): continue
		if item_choices.has(id) and t.selection.is_empty(): continue
		if not t.auto and not t.request: continue
		if member.paralyzed_until > at: continue
		if not sim.item_rules.available(id) or not BattleItemRules.conditions_met(member, item): continue
		if not sim._can_activate(id):
			if item.category == "spell" and t.auto:
				unfunded[id] = [member.stamina, member.spirit]
			# Special equipment can also skip a cycle for its own activation conditions.
			# A weapon still uses the regular automatic-weapon payment and feedback rule.
			if item.combat.has("equipment_rules") or item.combat.get("training_only",false):
				if not item.combat.get("waste_on_insufficient",false): continue
				if item.category != "weapon":
					if t.auto: restart(id,at)
					continue
			# Ordinary automatic weapons waste this cycle when they cannot pay.
			# Recovery later in the cycle must not release a saved attack.
			if (item.category == "weapon" or item.combat.get("waste_on_insufficient", false)) and t.auto:
				var fee := sim.t01.costs(member, item, at)
				if not sim.t01.can_pay(member, fee):
					t.request = false
					activation_failed(id, at, "insufficient_resources")
					restart(id, at)
			continue
		t.request = false
		if consume_block(id, at): continue
		sim._activate({"instance_id": id, "version": sim._versions[id]}, at)
		if sim._finished_after_action(at) or sim.clock.paused or sim.queue.has_before_item_actions(at): return false
	return true

# A cancellable presentation hint only. The actual payment decision stays in
# tax_attempt, including manual casts, reactions and changes during the wind-up.
func _refresh_tax_windups(at: int) -> void:
	tax_windups.clear()
	for caster: PartyMemberState in _tax_by_caster:
		var id: String = _tax_by_caster[caster]
		var target := sim.cultivation.source_for(caster)
		var due := _next_tax_attempt(caster, target, id, at)
		# Settle the candidate on its own tick even between normal 500 ms batches.
		sim.set_spell_deadline("tax:" + caster.id, due)
		if due < 0: continue
		var spell: ItemData = sim._definitions[id]
		var track: Dictionary = sim._registry.library.spell_timelines[spell.id]
		tax_windups[id] = {"item_id":spell.id, "side":sim.state.item_runtime[id].side,
			"target_id":target.id, "at_usec":due - track.contact_usec, "due":due}

func _next_tax_attempt(caster: PartyMemberState, target: PartyMemberState, id: String, at: int) -> int:
	if not timers.has(id) or sim._owners.get(id) != caster or not timers[id].enabled or blocked(id, at): return -1
	var spell: ItemData = sim._definitions[id]
	if spell.combat.get("opcode") != "tax_cast" or not sim._registry.library.spell_timelines.has(spell.id): return -1
	if not sim.t01.can_pay(caster, sim.t01.costs(caster, spell, at)): return -1
	var ready: int = maxi(sim.state.item_runtime[id].ready_at_usec, maxi(caster.paralyzed_until, target.paralyzed_until))
	var next := -1
	for key: String in timers:
		if sim._owners[key] != target: continue
		var timer: Dictionary = timers[key]
		var due: int = sim.state.item_runtime[key].next_activation_usec
		if due <= at or due < ready or (next >= 0 and due >= next): continue
		if not timer.auto or timer.has("command_id") or timer.get("block_next", false): continue
		if item_choices.has(key) and timer.selection.is_empty(): continue
		var item: ItemData = sim._definitions[key]
		if item.combat.get("prepared", false) or not CultivationCombat.has_base_fee(item): continue
		if sim._can_activate(key): next = due
	return next

func event(payload: Dictionary, at: int) -> void:
	var id: String = payload.id
	if not timers.has(id) or timers[id].token != payload.token: return
	settle(id, at)
	timers[id].erase("rotation_elapsed")
	if timers[id].entry <= 0 and timers[id].cd <= 0 and timers[id].get("block_at_zero", false) and consume_block(id, at): return
	var holding_reserve := sim.cultivation.has_reserve(sim._owners[id], sim._definitions[id].combat.get("opcode", ""))
	if not holding_reserve and not payload.get("entry", false) and timers[id].cd <= 0 and sim._owners[id].paralyzed_until > at:
		activation_failed(id, at, "paralyzed")
		restart(id, at)
	else: sync(id, at)

func restart(id: String, at: int) -> void:
	if not timers.has(id): return
	settle(id, at)
	var adjustment := int(sim.state.item_runtime[id].get("next_cd_extra",0))
	timers[id].cd = maxf(0, float(full_cd(id)) + adjustment)
	timers[id].erase("reflection_granted")
	# A fully reduced cycle expires now. Queue the normal ready event via sync
	# so another shot still checks mode, control and payment at this timestamp.
	if adjustment < 0 and timers[id].cd == 0:
		timers[id].rotation_elapsed = true
	sim.item_rules.unit(id).erase("combo_advanced")
	sim.state.item_runtime[id].erase("next_cd_extra")
	sim.state.item_runtime[id].prepared = false
	sync(id, at)

func activation_failed(id: String, at: int, reason: String) -> void:
	# A discrete failed cycle, never a UI inference from a zero CD or a miss.
	if not sim._definitions.has(id) or sim._definitions[id].category != "weapon": return
	var owner: PartyMemberState = sim._owners[id]
	sim.t01.emit("item_activation_failed", at, {"instance_id": id, "item_id": sim._definitions[id].id, "owner_id": owner.id, "side": sim.state.item_runtime[id].side, "entry": owner.inventory.get_instance(id).duplicate(true), "reason": reason})

func set_mode(id: String, automatic: bool) -> bool:
	if not timers.has(id) or sim._definitions[id].combat.get("prepared", false): return false
	if sim._definitions[id].category == "talisman" and TalismanRules.subtype(sim._definitions[id]) == "passive": return false
	timers[id].auto = automatic
	_update_spell_deadline(id)
	timers[id].request = false
	if sim.state.phase == GameState.Phase.BATTLE: wake(sim.state.time_usec)
	return true

func set_all(member: PartyMemberState, automatic: bool) -> void:
	for id: String in timers:
		if sim._owners[id]==member and not sim._definitions[id].combat.get("prepared",false) and TalismanRules.subtype(sim._definitions[id]) != "passive":
			timers[id].auto=automatic
			_update_spell_deadline(id)
			timers[id].request=false
	if sim.state.phase==GameState.Phase.BATTLE: wake(sim.state.time_usec)

func set_enabled(id: String, enabled: bool) -> bool:
	if not timers.has(id) or not sim._definitions[id].combat.get("prepared", false): return false
	timers[id].enabled = enabled
	sim.state.item_runtime[id].prepared = enabled and timers[id].cd <= 0
	if sim._definitions[id].combat.get("opcode") == "followup":
		for weapon: String in sim.cultivation.weapons(sim._owners[id], sim.state.time_usec, true):
			_update_spell_deadline(weapon)
	if sim._definitions[id].combat.get("opcode") == "tax_cast": _refresh_tax_windups(sim.state.time_usec)
	if enabled and sim._definitions[id].combat.get("opcode") in ["guard_critical", "force_critical"]:
		wake(sim.state.time_usec)
	return true

func request(id: String, target_id := "") -> bool:
	if sim.state.phase != GameState.Phase.BATTLE or sim.clock.paused or not timers.has(id) or sim._definitions[id].combat.get("prepared", false): return false
	if timers[id].auto and (not item_choices.has(id) or not timers[id].selection.is_empty()): return false
	if item_choices.has(id) and not valid_choice(id,target_id): return false
	settle(id, sim.state.time_usec)
	if timers[id].entry > 0 or timers[id].cd > 0 or blocked(id,sim.state.time_usec) or sim._owners[id].paralyzed_until>sim.state.time_usec: return false
	if timers[id].has("command_id"): return false
	var timer: Dictionary = timers[id]
	var previous: String = timer.selection
	timer.selection = target_id
	timer.request = true
	if sim._can_activate(id):
		wake(sim.state.time_usec)
		if not timer.request: return true
	# Another action may have spent the fee during wake. Never queue a rejected click.
	timer.request = false
	timer.selection = previous
	return false

func weapon_root(member: PartyMemberState, at: int) -> Dictionary:
	var control: Dictionary = controls.get(member.id + ":root:weapons", {})
	return control if control.get("until", 0) > at else {}

func apply_control(member: PartyMemberState, kind: String, scope: String, duration: int, source: String, at: int, source_item_id := "") -> bool:
	error = ""
	if kind not in CONTROL_NAMES or duration <= 0: return reject("未知控制或无效时长：" + kind)
	if scope not in ["all", "items", "spells", "weapons"] and (not timers.has(scope) or sim._owners[scope] != member): return reject("无效控制目标：" + scope)
	if kind == "disable" and scope != "items" or kind == "silence" and scope != "spells": return reject("禁用只作用全盘道具，沉默只作用全盘法术")
	if kind in ["disrupt", "weakness"] and scope != "all": return reject("该控制必须作用角色全盘")
	if kind == "root" and scope != "weapons": return reject("当前定身只开放地脉震的武器范围")
	var key := member.id + ":" + kind + ":" + scope
	for id: String in timers:
		if sim._owners[id] == member: settle(id, at)
	var until := at + duration
	var previous: int = controls.get(key, {}).get("until", 0)
	# The party-wide frost clock stacks. A second root or a single-item
	# freeze can only extend its existing deadline, never replace it early.
	if kind == "freeze" and not timers.has(scope):
		until = maxi(at, previous) + duration
	elif kind == "weakness":
		until = maxi(until, previous)
	elif kind in ["root", "freeze"] and previous >= until:
		return true
	controls[key] = {"member": member, "kind": kind, "scope": scope, "until": until, "source": source}
	if not source_item_id.is_empty():
		controls[key].source_item_id = source_item_id
		controls[key].applied_at = at
	if kind == "freeze" and scope == "all": member.frozen_until = until
	if kind in ["freeze", "disable", "disrupt"]: sim.equipment.control_changed(member, at, false)
	if kind == "weakness": member.temporary_effects.weakness = {"until": until}
	sim.queue.schedule(until, "control_end", {"key": key, "until": until}, -4)
	for id: String in timers:
		if sim._owners[id] == member: sync(id, at)
	if not sim.equipment.flights.is_empty(): sim.equipment.sync_flights(at)
	sim.t01.emit("control", at, {"target_id": member.id, "target_name": member.definition.name, "status": CONTROL_NAMES[kind], "until": until, "source": source, "previous_expiry": previous})
	return true

func end_control(payload: Dictionary, at: int) -> void:
	if not controls.has(payload.key) or controls[payload.key].until != payload.until: return
	var c: Dictionary = controls[payload.key]
	if at >= c.until: sim.t01.emit("status_expired", at, {"target_id": c.member.id, "target_name": c.member.definition.name, "status": CONTROL_NAMES[c.kind]})
	for id: String in timers:
		if sim._owners[id] == c.member: settle(id, at)
	controls.erase(payload.key)
	if c.kind in ["freeze", "disable", "disrupt"]: sim.equipment.control_changed(c.member, at, c.kind == "disable")
	if c.kind == "freeze" and c.scope == "all": c.member.frozen_until = at
	if c.kind == "weakness": c.member.temporary_effects.erase("weakness")
	for id: String in timers:
		if sim._owners[id] != c.member: continue
		if c.kind in ["disable", "silence"] and matches(id, c.scope):
			timers[id].cd = float(full_cd(id))
			timers[id].reactive = 9_000_000.0
			# Re-arm through the normal ready pass, including on an early cleanse.
			# Do not gate ordinary shield reflection on CD after each armor tick.
			var rt: Dictionary = sim.state.item_runtime[id]
			rt.prepared = false
			if sim._definitions[id].combat.has("shield_reflect"):
				rt.reflection_charged = false
				timers[id].erase("reflection_granted")
		sync(id, at, c.kind == "disable")
	if not sim.equipment.flights.is_empty(): sim.equipment.sync_flights(at)

func finish(at: int) -> void:
	for control: Dictionary in controls.values():
		if control.kind == "weakness" and control.until > at:
			var member: PartyMemberState = control.member
			sim.t01.emit("status_expired", at, {"target_id": member.id, "target_name": member.definition.name,
				"status": "虚弱", "reason": "BattleCleanup"})
	controls.clear()
	tax_windups.clear()
	for timer: Dictionary in timers.values():
		timer.erase("command_id")
		timer.erase("waiting_command")
		timer.erase("rotation_elapsed")
		timer.erase("reflection_granted")
		timer.request = false
		timer.cd = 0.0
		timer.entry = 0.0
		timer.reactive = 0.0

func clear_control(member: PartyMemberState, scope: String, kinds: Array, at: int) -> void:
	for key: String in controls.keys():
		var c: Dictionary = controls[key]
		if c.member == member and c.kind in kinds and (scope == "all" or scope == c.scope):
			if c.until > at: sim.t01.emit("status_removed", at, {"target_id": member.id, "target_name": member.definition.name, "status": CONTROL_NAMES[c.kind], "value": 1, "whole": true, "removal": "净化"})
			end_control({"key": key, "until": c.until}, at)
	# A cleanse may be inside an activation. Finish that action before scanning again.
	sim.queue.schedule(at, "t01_wake", {}, -2)

func cleanse(member: PartyMemberState, at: int) -> void:
	if member.paralyzed_until > at: sim.t01.emit("status_removed", at, {"target_id": member.id, "target_name": member.definition.name, "status": "麻痹", "value": 1, "whole": true, "removal": "净化"})
	member.paralyzed_until = at
	clear_control(member, "all", ["weakness"], at)

func change_cd(id: String, delta: int, at: int) -> bool:
	if sim._definitions.has(id) and sim._definitions[id].combat.get("reject_external_cd",false): return false
	if not timers.has(id) or full_cd(id) <= 0 or blocked(id, at): return false
	settle(id, at)
	if timers[id].entry > 0: return false
	var previous: float = timers[id].cd
	timers[id].cd = maxf(0, float(timers[id].cd) + delta)
	if not sim.record_trace.current().is_empty() and not is_equal_approx(previous, timers[id].cd):
		var target: PartyMemberState = sim._owners[id]
		sim.t01.emit("cooldown_changed", at, {"target_id": target.id, "target_name": target.definition.name, "target_instance_id": id, "target_item_name": sim._definitions[id].display_name, "seconds": (timers[id].cd - previous) / 1000000.0})
	sync(id, at)
	return true

func set_speed(id: String, source: String, value: float, at: int) -> bool:
	if sim._definitions.has(id) and sim._definitions[id].combat.get("reject_external_cd",false): return false
	if not timers.has(id) or not is_finite(value): return false
	settle(id, at)
	timers[id].speed_modifiers[source] = value
	sync(id, at)
	return true

func remaining(id: String, entry := false) -> int:
	if not timers.has(id): return 0
	settle(id, sim.state.time_usec)
	return ceili(timers[id].entry if entry else timers[id].cd)

func remaining_at(id: String, at: int, entry := false) -> int:
	if not timers.has(id): return 0
	var timer: Dictionary = timers[id]
	var work := maxf(0, at - int(timer.at)) * float(timer.speed)
	var entry_work := minf(work, float(timer.entry))
	# Presentation estimates the pending fraction without settling authority.
	var result := ceili(maxf(0, float(timer.entry) - entry_work) if entry else maxf(0, float(timer.cd) - (work - entry_work)))
	if not entry and sim._definitions[id].category=="talisman":
		result=maxi(result,sim.talismans.remaining(sim._owners[id],sim._definitions[id],at))
	return result

# Waiting for an affordable manual cast is meaningful; an exhausted board with
# no pending resource recovery must still terminate as a draw.
func has_future_action(id: String, at: int) -> bool:
	if not timers.has(id): return false
	if not sim.item_rules.available(id): return false
	var member: PartyMemberState = sim._owners[id]
	var item: ItemData = sim._definitions[id]
	if item.category == "talisman":
		return sim.talismans.has_future_use(member, item, at)
	if full_cd(id) <= 0: return false
	if member.hp <= 0 or item.combat.get("prepared", false): return false
	if item.effects_for("on_activate").is_empty(): return false
	var meaningful := false
	for effect: Dictionary in item.effects_for("on_activate"):
		if effect.effect in ["damage","apply_toxin"]: meaningful = true
		if effect.effect in ["restore_capped", "restore_instant", "restore_ticks"] and effect.get("resource") in ["stamina", "spirit"]:
			if member.get(effect.resource) < BattleItemRules.restore_ceiling(member, effect) \
					and BattleItemRules.conditions_met(member, item) and sim.equipment.can_activate(id, at):
				meaningful = true
		if effect.effect == "restore_armor" and member.stamina < member.maximum("stamina") and item.combat.get("link_reward", {}).get("stamina", 0) > 0:
			# The same body instance must earn a net gain from its current layout.
			var recovery: int = sim.t01.link_bonus(member).stamina_recovery.get(id, 0)
			if recovery > sim.t01.costs(member, item, at).x and sim._can_activate(id): meaningful = true
		if effect.effect == "apply_status" and effect.status in ["流血","灼烧","毒蚀","润脉"]: meaningful = true
	if item.category == "spell":
		var p := sim.cultivation.data(member,item)
		if p.opcode in ["command_weapon", "weapon_union"]:
			return sim.cultivation.has_future_weapon_cast(member, id, at)
		meaningful = p.damage > 0
		for status: Dictionary in p.get("statuses",[]):
			if status.status in ["流血","灼烧","毒蚀","润脉"]: meaningful = true
	if not meaningful: return false
	if item.combat.has("resource_threshold") and not threshold_met(id): return false
	var cost := sim.t01.costs(member, item, at)
	if sim.t01.can_pay(member, cost): return true
	if sim.t01.active_injury(member, at) == 0: return false
	# Recheck on every injury tick. Keep congestion and only discounts that
	# can still apply when the weapon is ready and a layer can drop.
	var earliest := maxi(at, int(member.combat_statuses["重伤"].next))
	if item.category == "weapon":
		earliest = maxi(earliest, sim.state.item_runtime[id].ready_at_usec)
	var uninjured := sim.t01.costs(member, item, earliest, 1.0, Vector2.ZERO, false)
	return sim.t01.can_pay(member, uninjured)

func reject(message: String) -> bool:
	error = message
	return false

# Only the confirmed single-voucher case is exposed. Multi-voucher stacking and
# external calls remain rejected until their rules have been decided.
func block_next_round(id: String, at: int) -> bool:
	error = ""
	if not timers.has(id) or full_cd(id) <= 0 or sim._definitions[id].category in ["spell", "book"]: return reject("下一轮封锁需要有CD的道具")
	if timers[id].get("block_next", false): return reject("多凭证叠加尚未定案")
	settle(id, at)
	if timers[id].entry > 0: return reject("入阵期间的封锁凭证尚未定案")
	timers[id].block_next = true
	timers[id].block_at_zero = timers[id].cd > 0
	return true

func consume_block(id: String, at: int) -> bool:
	if not timers[id].get("block_next", false): return false
	timers[id].erase("block_next")
	timers[id].erase("block_at_zero")
	activation_failed(id, at, "round_blocked")
	restart(id, at)
	sim.t01.emit("cast_interrupted", at, {"item_id":sim._definitions[id].id, "label":"下一轮封锁", "target_name":sim._owners[id].definition.name})
	return true
