class_name BattleSimulation
extends RefCounted

const DEFAULT_RANDOM_SEED := 29092026
var random_seed: int = DEFAULT_RANDOM_SEED

const INSERTION_COOLDOWN_USEC := 3_000_000
var insertion_cooldown_usec: int = INSERTION_COOLDOWN_USEC
var settlement_interval_usec: int = 0
var time_limit_usec: int = 0
var allow_retreat := true
var _free_practice := false
var clock := SimulationClock.new()
var queue := EventQueue.new()
var state: GameState
var _definitions: Dictionary = {}
var _owners: Dictionary = {}
var _versions: Dictionary = {}
var _registry: ContentRegistry
var _effects := EffectSystem.new()
var _pending_events: Array[Dictionary] = []
var replay := preload("res://scripts/simulation/battle_replay_stats.gd").new()
var replay_enabled := true
var record_trace := preload("res://scripts/simulation/battle_record_trace.gd").new()
var _pending_restores: int = 0
var _pending_followups := 0
var _result_revision := -1
var _checked_resources: Array[Array] = [[], []]
var _spell_deadlines: Dictionary = {}
var _next_spell_deadline := -1
var _unit_entry_until: Dictionary = {}
var _paused_returns: Dictionary = {}
var _scheduled_toxins: Dictionary = {}
var configuration_error: String = ""
var _initialized := false
var t01: T01CombatRules
var timeline: CombatTimeline
var cultivation: CultivationCombat
var item_rules: BattleItemRules
var equipment: EquipmentMechanics
var talismans: TalismanRules
const Infusion := preload("res://scripts/simulation/tail_infusion.gd")
var infusion := Infusion.new(self)

func _init(allies: Array, enemies: Array, registry: ContentRegistry, ally_companions: Array = [], enemy_companions: Array = [], legacy_fixed_defense: bool = false, battle_seed: int = DEFAULT_RANDOM_SEED) -> void:
	random_seed = battle_seed
	state = GameState.new(allies, enemies, ally_companions, enemy_companions)
	state.legacy_fixed_defense = legacy_fixed_defense
	_registry = registry
	if registry == null or not registry.errors.is_empty():
		configuration_error = "战斗内容注册器无效或加载失败。"
		return
	if not legacy_fixed_defense and (registry.library == null or not registry.library.error.is_empty() or registry.library.books.is_empty() or registry.library.spells.is_empty()):
		configuration_error = "现行战斗规则缺少有效的功法／法术目录。"
		return
	for side in 2:
		if state.teams[side].size() != 1 or not state.teams[side][0] is PartyMemberState:
			configuration_error = "Each side requires one main character and at most two companions"
			return
		configuration_error = _roster_error(side, state.companions[side])
		if not configuration_error.is_empty(): return
	# Rule selection is explicit, independent of map inventory registration.
	time_limit_usec = int(state.teams[1][0].definition.get("battle_time_limit_seconds", 0)) * 1_000_000
	if not legacy_fixed_defense:
		t01 = T01CombatRules.new(self)
		timeline = CombatTimeline.new(self)
		cultivation = CultivationCombat.new(self)
		item_rules = BattleItemRules.new(self)
		equipment = EquipmentMechanics.new(self)
		talismans = TalismanRules.new(self)
	for side in 2:
		for member in state.teams[side]:
			member.defense_sources.clear()
			member.armor_capacity_sources.clear()
			member.armor_type_sources.clear()
			member.armor = 0
			if side == 1 and member.definition.has("innate_barrier_capacity"):
				member.barrier = 0
				member.barrier_sources.clear()
			for instance in member.inventory.get_instances():
				assert(not _definitions.has(instance["instance_id"]), "Combat instance IDs must be unique across teams")
				attach(member, side, instance["instance_id"], false)
	_setup_traits()
	if t01 != null:
		for team: Array in state.teams:
			t01.refresh_equipment(team[0])
			if team[0].definition.get("initialize_equipped_full", false):
				# Equipment-full initialization fills vital resources, never armor.
				for resource in ["hp", "stamina", "spirit"]:
					team[0].set(resource, team[0].maximum(resource))
	_initialized = true

static func trait_key(side: int, companion_index: int, slot: int) -> String:
	return "run.trait.%d.%d.%d" % [side, companion_index, slot]

func _roster_error(side: int, roster: Array) -> String:
	if roster.size() > 2: return "Each side requires one main character and at most two companions"
	var ids := [state.teams[side][0].id]
	for companion in roster:
		if not companion is CompanionState or companion.id in ids or companion.traits.size() > 2:
			return "Invalid or duplicate companion"
		ids.append(companion.id)
		for trait_data in companion.traits:
			if trait_data.is_empty() or _registry.get_trait(trait_data.get("id", ""), companion.cultivation_layer) != trait_data:
				return "Unknown or changed trait definition"
	return ""

func update_preparation_companions(roster: Array[CompanionState]) -> void:
	# A pre-battle board change can switch to or from the ordinary bag.
	# No action has been scheduled yet. Preserve the seed and paid resources.
	if state.phase != GameState.Phase.PREPARATION or not _roster_error(0, roster).is_empty(): return
	state.companions[0] = roster.duplicate()
	state.trait_runtime.clear()
	_setup_traits()
	infusion.refresh_placement()

func _setup_traits() -> void:
	for side in 2:
		var main: PartyMemberState = state.teams[side][0]
		# A new simulation replaces prior companion contributions, including max HP.
		var old_bonus := main.maximum("hp") - int(main.definition["max_hp"])
		var old_hp := main.hp
		main.max_hp_sources.clear()
		for index in state.companions[side].size():
			var companion: CompanionState = state.companions[side][index]
			for slot in companion.traits.size():
				var trait_data: Dictionary = companion.traits[slot]
				var key := trait_key(side, index, slot)
				state.trait_runtime[key] = {"trait": trait_data.duplicate(true), "side": side, "order": 1 + side * 4 + index * 2 + slot, "owner_id": companion.id, "owner_name": companion.definition["name"], "next_activation_usec": 0, "activation_count": 0}
				if trait_data["kind"] == "passive":
					if trait_data["effect"] == "defense" and state.legacy_fixed_defense:
						main.defense_sources[key] = int(trait_data["value"])
					elif trait_data["effect"] == "max_hp":
						main.max_hp_sources[key] = int(trait_data["value"])
		var new_bonus := main.maximum("hp") - int(main.definition["max_hp"])
		main.hp = clampf(old_hp + new_bonus - old_bonus, minf(1.0, old_hp), main.maximum("hp")) if old_hp > 0 else 0.0

func trait_remaining_usec(key: String) -> int:
	var runtime: Dictionary = state.trait_runtime.get(key, {})
	if runtime.is_empty() or runtime["trait"]["kind"] != "active":
		return 0
	if state.phase == GameState.Phase.PREPARATION:
		return roundi(float(runtime["trait"]["cooldown"]) * 1_000_000)
	return maxi(0, int(runtime["next_activation_usec"]) - presentation_time_usec())

func _schedule_trait(key: String, at_usec: int) -> void:
	var runtime: Dictionary = state.trait_runtime[key]
	var due := at_usec + roundi(float(runtime["trait"]["cooldown"]) * 1_000_000)
	runtime["next_activation_usec"] = due
	# Items first, then support slots in roster order, then retreat.
	queue.schedule(due, "trait", {"key": key}, runtime["order"])

func _activate_trait(key: String, at_usec: int) -> void:
	var runtime: Dictionary = state.trait_runtime[key]
	var side: int = runtime["side"]
	if not state.has_survivor(side) or not state.has_survivor(1 - side):
		return
	var trait_data: Dictionary = runtime["trait"]
	runtime["activation_count"] += 1
	var source := {"trait_id": trait_data["id"], "trait_key": key, "owner_id": runtime["owner_id"], "owner_name": runtime["owner_name"], "side": side, "stamina_cost": 0, "kind": "trait"}
	record_trace.begin(source, at_usec, "trait")
	var activation := source.duplicate(true)
	activation.merge({"kind": "trait_activated", "at_usec": at_usec, "key": key}, true)
	enqueue_event(activation)
	var result: Dictionary
	var target: PartyMemberState
	if trait_data["effect"] == "damage":
		target = state.target_for(side)
		if t01 != null:
			var damage_type: String = trait_data.get("damage_type", "法术型")
			t01.damage(state.teams[side][0], target, trait_data.value, damage_type, "base.element.none", at_usec, source, false, {"special": cultivation.has_special(target)})
		else:
			result = _effects.apply({"trigger": "on_activate", "effect": "damage", "value": trait_data["value"]}, state, target, at_usec, source)
	elif trait_data["effect"] == "restore_armor":
		if t01 != null:
			t01.restore(state.teams[side][0], "armor", trait_data.value, at_usec, -1.0, source)
		else:
			result = _effects.restore(state.teams[side][0], "armor", int(trait_data["value"]), at_usec, source)
	else:
		if t01 != null:
			t01.restore(state.teams[side][0], "hp", trait_data.value, at_usec, -1.0, source)
		else:
			result = _effects.restore(state.teams[side][0], "hp", int(trait_data["value"]), at_usec, source)
	if not result.is_empty():
		enqueue_event(result)
	if target != null and target.hp == 0:
		enqueue_event({"kind": "fallen", "at_usec": at_usec, "target_name": target.definition["name"], "target_id": target.id})
	record_trace.end()
	state.revision += 1
	_schedule_trait(key, at_usec)

func attach(member: PartyMemberState, side: int, id: String, inserted_during_battle: bool) -> void:
	var entry := member.inventory.get_instance(id)
	assert(not entry.is_empty())
	if _owners.has(id):
		_owners[id].defense_sources.erase(id)
		_owners[id].remove_armor_source(id)
	_versions[id] = int(_versions.get(id, 0)) + 1
	var item := _registry.item_for_entry(entry)
	if not member.can_use_item(item):
		detach(id)
		return
	_definitions[id] = item
	_owners[id] = member
	# Also index a prepared spell restored from a paused board adjustment.
	if timeline != null and item.combat.get("opcode") == "tax_cast": timeline.index_tax(member, id)
	if item_rules != null: item_rules.attach(id)
	if item.armor_capacity > 0:
		member.armor_capacity_sources[id] = item.armor_capacity
	if not item.armor_type.is_empty() and (item.armor_slot.is_empty() or item.armor_slot in ["身甲", "衣甲"]):
		member.armor_type_sources[id] = item.armor_type
	var saved := _paused_return(member, entry.units[0].id) if inserted_during_battle else {}
	if saved.has("runtime"):
		register_inserted_units(entry.units, item)
		state.item_runtime[id] = saved.runtime.duplicate(true)
		if timeline != null:
			# detach() released the held strike. In-flight spells still belong to the queue.
			if saved.timer.has("waiting_command") and not timeline.timers.has(id):
				cultivation.pending_impacts += 1
			timeline.timers[id] = saved.timer.duplicate(true)
			t01.refresh_equipment(member)
			equipment.grant_entry_defense(id)
			timeline.sync(id, state.time_usec)
			if saved.has("flights"): equipment.return_flights(id, saved.flights, state.time_usec)
		elif int(state.item_runtime[id].next_activation_usec) > 0:
			queue.schedule(maxi(state.time_usec, state.item_runtime[id].next_activation_usec), "activate", {"instance_id": id, "version": _versions[id]})
		if saved.defense > 0:
			member.defense_sources[id] = saved.defense
		if not state.item_runtime[id].entered:
			queue.schedule(_entry_deadline(id), "enter", {"instance_id": id, "version": _versions[id]}, -1)
		state.revision += 1
		return
	var frozen_until := state.time_usec + insertion_cooldown_usec if inserted_during_battle and item.category != "talisman" else state.time_usec
	if inserted_during_battle:
		register_inserted_units(entry["units"], item)
	state.item_runtime[id] = {"item_id": item.id, "owner_id": member.id, "side": side, "next_activation_usec": 0, "activation_count": 0, "frozen_until_usec": frozen_until, "ready_at_usec": frozen_until + item.cooldown_usec, "entered": false}
	if t01 != null:
		timeline.attach(id, inserted_during_battle)
		equipment.register(id, state.time_usec, inserted_during_battle)
		t01.refresh_equipment(member)
		equipment.grant_entry_defense(id)
		state.item_runtime[id].reactive_ready = state.time_usec + 9_000_000
		if item.combat.get("first_ready", false):
			state.item_runtime[id].ready_at_usec = frozen_until
	if state.phase == GameState.Phase.BATTLE and timeline != null:
		timeline.sync(id, state.time_usec)
	if state.phase == GameState.Phase.BATTLE:
		# Cooldown completion becomes authoritative before attacks at the same timestamp.
		queue.schedule(frozen_until, "enter", {"instance_id": id, "version": _versions[id]}, -1)
		_wake_items(state.time_usec)
	state.revision += 1

func register_inserted_units(units: Array, item: ItemData = null) -> void:
	for unit in units:
		var returned: Dictionary = _paused_returns.get(unit.id, {})
		_paused_returns.erase(unit.id)
		if item != null and item.category == "talisman":
			_unit_entry_until[unit.id] = 0
			continue
		if clock.paused and returned.get("at", -1) == state.time_usec:
			continue
		_unit_entry_until[unit["id"]] = state.time_usec + insertion_cooldown_usec

# A temporary inventory round trip within one pause is not a new insertion.
# Preserve per-instance clocks/modes, never another copy of the same definition.
func remember_paused_item(id: String, units: Array, removed_stack := true) -> void:
	if state.phase != GameState.Phase.BATTLE or not clock.paused or not state.item_runtime.has(id): return
	for unit: Dictionary in units:
		_paused_returns[unit.id] = {"at":state.time_usec, "owner":_owners[id]}
	# A surviving stack keeps its own timer. Only the head of a removed stack
	# may carry that timer and mode back onto the board.
	if removed_stack and not units.is_empty():
		if timeline != null: timeline.settle(id, state.time_usec)
		var head: Dictionary = _paused_returns[units[0].id]
		head.runtime = state.item_runtime[id].duplicate(true)
		head.timer = timeline.timers[id].duplicate(true) if timeline != null else {}
		head.defense = _owners[id].defense_sources.get(id,0)
		if equipment != null and not equipment.flights.is_empty():
			head.flights = equipment.take_flights(id, state.time_usec)

func _paused_return(member: PartyMemberState, unit_id: String) -> Dictionary:
	var saved: Dictionary = _paused_returns.get(unit_id, {})
	if not clock.paused or saved.is_empty() or saved.at != state.time_usec or saved.owner != member: return {}
	return saved

func clear_paused_returns() -> void:
	_paused_returns.clear()

func _entry_deadline(id: String) -> int:
	if _definitions[id].category == "talisman": return 0
	var deadline: int = state.item_runtime[id]["frozen_until_usec"]
	var entry: Dictionary = _owners[id].inventory.get_instance(id)
	if not entry.is_empty():
		deadline = maxi(deadline, int(_unit_entry_until.get(entry["units"][0]["id"], 0)))
	return deadline

func detach(id: String) -> void:
	set_spell_deadline(id, -1)
	if _owners.has(id):
		_owners[id].defense_sources.erase(id)
		if t01 != null:
			# A replacement is already in the inventory. Clamp once against the
			# final equipment and its links, before any first-entry armor grant.
			t01.refresh_equipment(_owners[id], id)
			if _definitions[id].combat.has("status_capacity_bonuses"):
				t01.clamp_status_capacities(_owners[id], id)
		else:
			_owners[id].remove_armor_source(id)
	_versions[id] = int(_versions.get(id, 0)) + 1
	_definitions.erase(id)
	_owners.erase(id)
	state.item_runtime.erase(id)
	if timeline != null:
		if timeline.timers.get(id, {}).has("waiting_command"): cultivation.pending_impacts -= 1
		timeline.forget_item(id)
		timeline.timers.erase(id)
		if not equipment.flights.is_empty(): equipment.sync_flights(state.time_usec)
	state.revision += 1

func start() -> bool:
	if not _initialized: return false
	if t01 != null:
		configuration_error = t01.configuration_issue()
	if not configuration_error.is_empty() or state.phase != GameState.Phase.PREPARATION:
		return false
	infusion.refresh_placement()
	state.phase = GameState.Phase.BATTLE
	# Capture physical unit order before opening effects can spend anything.
	if replay_enabled: replay.register(state.teams, state.trait_runtime)
	if time_limit_usec > 0:
		# Damage at the deadline resolves first; never use a UI/wall-clock timer.
		queue.schedule(time_limit_usec, "time_limit", {}, 10)
	enqueue_event({"kind": "started", "at_usec": 0, "random_seed": random_seed})
	if t01 != null:
		for team: Array in state.teams:
			t01.refresh_equipment(team[0])
			# Equipment grants capacity, not current armor. Only an explicit
			# starting grant can bypass waiting for armor-restoration cooldowns.
			team[0].armor = clampf(float(team[0].definition.get("initial_armor", 0)), 0.0, team[0].maximum("armor"))
			# Enemy opening protection comes from equipped components.
			# Ignore legacy fixed/full armor even in cached or imported definitions.
			if team[0] in state.teams[1]: team[0].armor = 0
			if team[0].definition.get("initialize_equipped_full", false):
				for resource in ["hp", "stamina", "spirit"]: team[0].set(resource, team[0].maximum(resource))
	for team: Array in state.teams:
		for member: PartyMemberState in team:
			member.combat_hp_loss=0.0
			member.completed_hp_recoveries.clear()
			member.combat_tracking=true
	if t01 != null:
		equipment.start()
	_sync_toxins()
	if timeline != null:
		for id: String in _definitions: timeline.sync(id, 0)
	for id in _definitions:
		_enter({"instance_id": id, "version": _versions[id]}, 0)
	_wake_items(0)
	if state.is_finished(): return true
	for key in state.trait_runtime:
		if state.trait_runtime[key]["trait"]["kind"] == "active":
			_schedule_trait(key, 0)
	_check_result(0)
	return true

func _can_activate(id: String) -> bool:
	if not _initialized or not _definitions.has(id):
		return false
	var owner: PartyMemberState = _owners[id]
	var item: ItemData = _definitions[id]
	if item_rules != null and not item_rules.available(id): return false
	if t01 != null and (item.rule_version == 1 or item.category == "weapon" and item.effects.all(func(e: Dictionary): return e.effect == "damage")):
		return owner.can_use_item(item) and (not item.effects_for("on_activate").is_empty() or equipment.has_action(item)) and equipment.can_activate(id,state.time_usec) and t01.can_activate(owner, item, state.time_usec)
	if not owner.can_use_item(item) or owner.hp <= 0 or item.effects_for("on_activate").is_empty() or owner.stamina < item.stamina_cost:
		return false
	if item.is_consumable():
		var entry := owner.inventory.get_instance(id)
		if entry.is_empty():
			return false
		var opened: bool = int(entry["units"][0]["uses_left"]) < item.uses_per_unit
		if opened:
			return true
		for effect: Dictionary in item.effects_for("on_activate"):
			if effect.effect == "cleanse_toxin":
				return true
			if effect.get("resource") in ["hp", "stamina", "spirit"] and float(owner.get(effect.resource)) < owner.maximum(effect.resource):
				return true
		return false
	return true

func request_retreat() -> bool:
	if not allow_retreat or state.phase != GameState.Phase.BATTLE or state.retreat_at_usec >= 0:
		return false
	if state.teams[1][0].definition.get("immediate_retreat", false):
		_finish("retreat", state.time_usec)
		return true
	state.retreat_at_usec = state.time_usec + 3_000_000
	# Resolve all combat events at the deadline first, so a normal result wins.
	queue.schedule(state.retreat_at_usec, "retreat", {}, 9)
	state.revision += 1
	enqueue_event({"kind": "retreat_started", "at_usec": state.time_usec})
	return true

# Wake on commands/resource events, never poll items each rendered frame.
func _wake_items(at_usec: int) -> void:
	if state.phase != GameState.Phase.BATTLE: return
	if timeline != null:
		if not cultivation.wind_choice.is_empty(): return
		if clock.paused:
			equipment.sync_flights(at_usec)
			item_rules.wake(at_usec)
			return
		while not _finished_after_action(at_usec) and not clock.paused:
			if queue.has_before_item_actions(at_usec):
				_resolve_before_items(queue.pop_next(), at_usec)
				continue
			equipment.sync_flights(at_usec)
			item_rules.wake(at_usec)
			timeline.activate_ready(at_usec)
			if not queue.has_before_item_actions(at_usec): break
		return
	if _finished_after_action(at_usec): return
	for id in _definitions:
		var runtime: Dictionary = state.item_runtime[id]
		if t01 != null:
			var owner: PartyMemberState = _owners[id]
			var definition: ItemData = _definitions[id]
			if definition.combat.get("barrier_full_stop", false) and owner.barrier >= T01CombatRules.barrier_capacity(owner):
				if not runtime.get("barrier_stopped", false):
					runtime.barrier_stopped = true
					runtime.next_activation_usec = 0
					_versions[id] += 1
				continue
			if owner.frozen_until > at_usec or runtime.get("barrier_stopped", false):
				continue
		if int(runtime["next_activation_usec"]) != 0 or not _can_activate(id):
			continue
		var item: ItemData = _definitions[id]
		var ready: int = runtime["ready_at_usec"]
		if ready == 0 and not (t01 != null and item.combat.get("first_ready", false) and runtime.activation_count == 0):
			ready = at_usec + item.cooldown_usec
		_schedule(id, maxi(at_usec, ready))

func _schedule(id: String, at_usec: int) -> void:
	if timeline != null:
		timeline.restart(id, state.time_usec)
		return
	var first_ready: bool = t01 != null and _definitions[id].combat.get("first_ready", false) and state.item_runtime[id].activation_count == 0
	at_usec = maxi(at_usec, _entry_deadline(id) + (0 if first_ready else _definitions[id].cooldown_usec))
	state.item_runtime[id]["next_activation_usec"] = at_usec
	queue.schedule(at_usec, "activate", {"instance_id": id, "version": _versions[id]})

func presentation_time_usec() -> int:
	return state.finished_at_usec if state.is_finished() else clock.time_usec

func cooling_remaining_usec(id: String) -> int:
	if state.phase != GameState.Phase.BATTLE or not state.item_runtime.has(id):
		return 0
	if timeline != null: return timeline.remaining_at(id, presentation_time_usec(), true)
	var now := maxi(presentation_time_usec(), _owners[id].frozen_until) if t01 != null else presentation_time_usec()
	return maxi(0, _entry_deadline(id) - now)

func activation_progress(id: String) -> float:
	if state.phase != GameState.Phase.BATTLE or not _definitions.has(id):
		return 1.0
	if cooling_remaining_usec(id) > 0:
		return 0.0
	var item: ItemData = _definitions[id]
	if item.category == "talisman" and TalismanRules.subtype(item) == "instant":
		return clampf(1.0 - float(talismans.remaining(_owners[id],item,presentation_time_usec())) / 2_000_000.0,0,1)
	if item.cooldown_usec == 0:
		return 1.0
	var runtime: Dictionary = state.item_runtime[id]
	if runtime.get("barrier_stopped", false): return 1.0
	if timeline != null: return clampf(1.0 - float(timeline.remaining_at(id, presentation_time_usec())) / timeline.full_cd(id), 0, 1)
	var next: int = runtime["next_activation_usec"]
	if next == 0:
		next = runtime["ready_at_usec"]
	var now := maxi(presentation_time_usec(), _owners[id].frozen_until) if t01 != null else presentation_time_usec()
	return clampf(1.0 - float(next - now) / item.cooldown_usec, 0.0, 1.0) if next > 0 else 1.0

func schedule_followup(due_usec: int, payload: Dictionary) -> void:
	_pending_followups += 1
	queue.schedule(due_usec, "item_followup", payload)

func set_spell_deadline(key: Variant, due: int) -> void:
	if _spell_deadlines.get(key, -1) == due: return
	if due < 0: _spell_deadlines.erase(key)
	else: _spell_deadlines[key] = due
	_next_spell_deadline = -1 if _spell_deadlines.is_empty() else int(_spell_deadlines.values().min())

func advance(real_delta: float, flush_pending := false) -> void:
	if state.phase != GameState.Phase.BATTLE or clock.paused:
		return
	if t01 != null:
		configuration_error = t01.configuration_issue()
		if not configuration_error.is_empty():
			clock.paused = true
			t01.emit("effect_error",state.time_usec,{"message":configuration_error})
			return
	_sync_toxins()
	if _result_inputs_changed():
		_check_result(state.time_usec)
		if state.is_finished(): return
	var clock_usec := clock.advance(real_delta)
	var target_usec := clock_usec
	if settlement_interval_usec > 0 and not flush_pending:
		target_usec = maxi(state.time_usec, target_usec - target_usec % settlement_interval_usec)
	# Between regular batches, settle in queue order through a spell deadline.
	# Check again after every event: one cast can schedule an arrival in the same advance.
	while not state.is_finished():
		var settle_until := maxi(target_usec, state.time_usec)
		if _next_spell_deadline >= 0 and _next_spell_deadline <= clock_usec:
			settle_until = maxi(settle_until, _next_spell_deadline)
		if not queue.has_due(settle_until): break
		var event := queue.pop_next()
		var at_usec: int = event["due_usec"]
		state.time_usec = at_usec
		if event.priority < 0:
			_resolve_before_items(event, at_usec)
		elif event["kind"] == "time_limit":
			_check_result(at_usec)
			if not state.is_finished(): _finish("timeout", at_usec)
			break
		elif event["kind"] == "retreat":
			_check_result(at_usec)
			if not state.is_finished():
				_finish("retreat", at_usec)
			break
		elif event["kind"] == "restore":
			_apply_restore(event["payload"], at_usec)
		elif event["kind"] == "trait":
			_activate_trait(event["payload"]["key"], at_usec)
		elif event["kind"] == "toxin":
			_tick_toxin(event["payload"], at_usec)
		elif event.kind == "item_periodic":
			if not item_rules.periodic_tick(event.payload.key, at_usec): continue
		elif event.kind == "item_followup":
			_pending_followups -= 1
			item_rules.followup(event.payload, at_usec)
		elif event.kind == "spell_arrival":
			cultivation.arrive(event.payload, at_usec)
		elif event.kind in ["thunder_launch", "thunder_contact"]:
			cultivation.thunder_step(event.payload.target, at_usec, event.kind == "thunder_launch")
		elif event.kind == "equipment_flight":
			if not equipment.flight_event(event.payload, at_usec): continue
		else:
			_activate(event["payload"], at_usec)
		_wake_items(at_usec)
		if state.is_finished(): break
		if clock.paused:
			_finished_after_action(at_usec)
			return
		_sync_toxins()
		_check_result(at_usec)
	state.time_usec = state.finished_at_usec if state.is_finished() else maxi(state.time_usec, target_usec)

# Control changes, recovery, statuses and timer boundaries precede the item scan.
func _resolve_before_items(event: Dictionary, at_usec: int) -> void:
	var payload: Dictionary = event.payload
	match event.kind:
		"control_end": timeline.end_control(payload, at_usec)
		"t01_status": t01.tick_status(payload, at_usec)
		"talisman_pulse": talismans.pulse(payload, at_usec)
		"timeline": timeline.event(payload, at_usec)
		"enter": _enter(payload, at_usec)
		"t01_wake": pass
		"t01_restore":
			_pending_restores -= 1
			if payload.member.temporary_effects.get(payload.item_id, {}).get("token", -1) == payload.token:
				if payload.get("final_hp_tick", false) and payload.member.hp > 0:
					payload.member.completed_hp_recoveries[payload.item_id] = true
				t01.restore(payload.member, payload.resource, payload.value, at_usec, -1.0, payload.get("source", {}))

# Check casualties after a complete action. A temporary lack of resources
# must not decide a draw while recovery or another action is still settling.
func _finished_after_action(at_usec: int) -> bool:
	if not state.is_finished() and (not state.has_survivor(0) or not state.has_survivor(1)):
		_check_result(at_usec)
	return state.is_finished()

func _record_resource_payment(_owner: PartyMemberState, _id: String, _cost: Vector2, _at: int, _participant_scale := 0.0) -> void:
	# Training may account for exact committed costs before effects restore resources.
	pass

func _activate(payload: Dictionary, at_usec: int) -> void:
	var id: String = payload["instance_id"]
	if not _definitions.has(id): return
	var owner: PartyMemberState = _owners[id]
	record_trace.begin({"owner_id": owner.id, "owner_name": owner.definition.name, "side": state.item_runtime[id].side, "item_id": _definitions[id].id, "instance_id": id}, at_usec, "dispatch" if t01 != null else "action")
	_activate_item(payload, at_usec)
	record_trace.end()

func _activate_item(payload: Dictionary, at_usec: int) -> void:
	var id: String = payload["instance_id"]
	if not _definitions.has(id) or payload["version"] != _versions[id]:
		return
	var runtime: Dictionary = state.item_runtime[id]
	runtime["next_activation_usec"] = 0
	if t01 != null:
		var controlled: PartyMemberState = _owners[id]
		if controlled.frozen_until > at_usec:
			_schedule(id, controlled.frozen_until)
			return
		if controlled.paralyzed_until > at_usec:
			runtime.ready_at_usec = at_usec + _definitions[id].cooldown_usec
			_schedule(id, runtime.ready_at_usec)
			return
	if not _can_activate(id):
		if t01 == null and not _definitions[id].is_consumable():
			runtime["ready_at_usec"] = 0
		return
	var owner: PartyMemberState = _owners[id]
	var item: ItemData = _definitions[id]
	var side: int = runtime["side"]
	if t01 != null and (item.rule_version == 1 or item.category == "weapon" and item.effects.all(func(e: Dictionary): return e.effect == "damage")):
		if not cultivation.tax_attempt(id,at_usec): return
		if item.category == "spell": cultivation.cast(id, at_usec)
		else: t01.activate(id, at_usec)
		return
	owner.stamina -= item.stamina_cost
	_record_resource_payment(owner,id,Vector2(item.stamina_cost,0),at_usec)
	runtime["activation_count"] += 1
	state.revision += 1
	var source := {"item_id": item.id, "instance_id": id, "owner_id": owner.id, "owner_name": owner.definition["name"], "side": side, "stamina_cost": item.stamina_cost, "stamina_after": owner.stamina}
	source.entry = owner.inventory.get_instance(id).duplicate(true)
	source = record_trace.capture(source)
	var activation := source.duplicate(true)
	activation.merge({"kind": "item_activated", "at_usec": at_usec}, true)
	enqueue_event(activation)
	if not item.effects_for("on_activate").filter(func(effect: Dictionary): return effect.effect in ["restore_capped", "restore_ticks", "cleanse_toxin"]).is_empty():
		for effect: Dictionary in item.effects_for("on_activate"):
			if effect.effect == "restore_capped":
				var limit := int(owner.maximum(effect.resource) * int(effect.cap_numerator) / int(effect.cap_denominator))
				enqueue_event(_effects.restore(owner, effect.resource, int(effect.value), at_usec, source, limit))
			elif effect.effect == "restore_ticks":
				for tick in range(1, int(effect.ticks) + 1):
					queue.schedule(at_usec + roundi(tick * float(effect.interval) * 1_000_000), "restore", {"owner": owner, "resource": effect.resource, "amount": int(effect.value), "source": source})
					_pending_restores += 1
			elif effect.effect == "cleanse_toxin":
				owner.cleanse_toxin(at_usec, roundi(float(effect.duration) * 1_000_000))
				enqueue_event({"kind": "toxin_cleansed", "at_usec": at_usec, "owner_id": owner.id, "immune_until_usec": owner.toxin_immune_until_usec})
		if item.is_consumable():
			var consumed := owner.inventory.use_consumable(id)
			enqueue_event({"kind": "pill_used", "at_usec": at_usec, "owner_name": owner.definition["name"], "item_id": item.id, "consumed": consumed})
			if owner.inventory.get_instance(id).is_empty():
				detach(id)
				return
	elif item.is_consumable():
		var effect: Dictionary = item.effects[0]
		var duration: int = effect["duration"]
		for tick in range(1, duration + 1):
			# Integer ticks conserve totals: 5 over 3 seconds -> 1,2,2.
			var amount := int(effect["value"]) * tick / duration - int(effect["value"]) * (tick - 1) / duration
			queue.schedule(at_usec + tick * 1_000_000, "restore", {"owner": owner, "resource": effect["resource"], "amount": amount, "source": source})
			_pending_restores += 1
		var consumed := owner.inventory.use_consumable(id)
		enqueue_event({"kind": "pill_used", "at_usec": at_usec, "owner_name": owner.definition["name"], "item_id": item.id, "consumed": consumed})
		if owner.inventory.get_instance(id).is_empty():
			detach(id)
			return
	elif item.category == "armor":
		for effect in item.effects_for("on_activate"):
			if effect["effect"] == "restore_armor":
				enqueue_event(_effects.restore(owner, "armor", int(effect["value"]), at_usec, source))
	else:
		var target := state.target_for(side)
		if target == null:
			return
		state.activation_counts[side] += 1
		for effect in item.effects_for("on_activate"):
			if effect.effect == "apply_toxin":
				apply_toxin(target, int(effect.value), side, source)
				continue
			var result: Dictionary = {}
			if t01 != null and effect.effect == "damage":
				var attack: Dictionary = effect.duplicate()
				attack.damage_type = effect.get("damage_type", "钝击")
				t01.attack_item(owner, target, item, attack, at_usec, source)
			else:
				result = _effects.apply(effect, state, target, at_usec, source)
			if not result.is_empty():
				enqueue_event(result)
		if target.hp == 0:
			enqueue_event({"kind": "fallen", "at_usec": at_usec, "target_name": target.definition["name"], "target_id": target.id})
		elif t01 == null and not item.effects_for("on_activate").filter(func(effect: Dictionary): return effect.effect == "damage").is_empty():
			_counterattack(target, owner, 1 - side, at_usec)
	runtime["ready_at_usec"] = at_usec + item.cooldown_usec
	if _can_activate(id):
		_schedule(id, runtime["ready_at_usec"])

# Public entry point for future enemy effects; current monsters receive no toxin.
func apply_toxin(target: PartyMemberState, stacks: int, source_side: int, source: Dictionary = {}) -> bool:
	if state.is_finished() or source_side not in [0, 1] or target not in state.teams[1 - source_side]:
		return false
	# Keep only the verified identity at application time. A later tick is
	# not another payment or activation, and the item may have left the board.
	var attribution := {"side": source_side}
	var id: String = source.get("instance_id", "")
	var owner: PartyMemberState = state.teams[source_side][0]
	if _owners.get(id) == owner and source.get("owner_id", owner.id) == owner.id:
		var item: ItemData = _definitions[id]
		if source.get("item_id", item.id) == item.id:
			attribution.merge({"instance_id":id, "item_id":item.id, "owner_id":owner.id, "owner_name":owner.definition.name})
	if not target.apply_toxin(stacks, state.time_usec, attribution):
		return false
	state.revision += 1
	enqueue_event({"kind": "toxin_applied", "at_usec": state.time_usec, "target_id": target.id, "target_name": target.definition.name, "stacks": target.toxin_stacks})
	if state.phase == GameState.Phase.BATTLE:
		_sync_toxins()
	return true

func _sync_toxins() -> void:
	for side in 2:
		var member: PartyMemberState = state.teams[side][0]
		if member.hp <= 0 or member.toxin_stacks <= 0 or member.toxin_next_tick_usec <= 0:
			_scheduled_toxins.erase(member.id)
			continue
		var token := [member.toxin_version, member.toxin_next_tick_usec]
		if _scheduled_toxins.get(member.id) == token:
			continue
		_scheduled_toxins[member.id] = token
		# Same-time item actions (including cleansing) resolve before the toxin tick.
		queue.schedule(member.toxin_next_tick_usec, "toxin", {"target": member, "side": side, "version": member.toxin_version}, 8)

func _tick_toxin(payload: Dictionary, at_usec: int) -> void:
	var target: PartyMemberState = payload.target
	if target.hp <= 0 or target.toxin_stacks <= 0 or payload.version != target.toxin_version or target.toxin_next_tick_usec != at_usec:
		return
	var source_side := int(target.toxin_source.get("side", 1 - int(payload.side)))
	var amount := target.toxin_stacks*(1.0+float(state.teams[source_side][0].definition.get("achievement_bonuses",{}).get("damage_bp",0))/10000.0)
	var dealt := minf(target.hp, float(amount))
	target.hp = maxf(0.0, target.hp - dealt)
	if is_zero_approx(target.hp):
		target.hp = 0.0
	target.toxin_stacks -= 1
	target.toxin_next_tick_usec = at_usec + 1_000_000 if target.toxin_stacks > 0 else 0
	state.damage_totals[source_side] += dealt
	state.revision += 1
	var tick := {"kind": "toxin_damage", "label": "毒蚀", "at_usec": at_usec, "side": source_side,
		"target_id": target.id, "target_name": target.definition.name, "value": dealt,
		"raw_damage": amount, "hp_after": target.hp, "stacks_after": target.toxin_stacks}
	for key in ["instance_id", "item_id", "owner_id", "owner_name"]:
		if target.toxin_source.has(key): tick[key] = target.toxin_source[key]
	enqueue_event(tick)
	if target.toxin_stacks == 0: target.toxin_source.clear()
	if target.hp == 0:
		enqueue_event({"kind": "fallen", "at_usec": at_usec, "target_name": target.definition.name, "target_id": target.id})

func _apply_restore(payload: Dictionary, at_usec: int) -> void:
	_pending_restores -= 1
	var result := _effects.restore(payload["owner"], payload["resource"], payload["amount"], at_usec, payload["source"])
	if not result.is_empty():
		state.revision += 1
		enqueue_event(result)

func _enter(payload: Dictionary, at_usec: int) -> void:
	var id: String = payload["instance_id"]
	if not _definitions.has(id) or payload["version"] != _versions[id] or state.item_runtime[id]["entered"]:
		return
	if timeline != null and timeline.remaining(id,true)>0: return
	var owner: PartyMemberState = _owners[id]
	if owner.hp <= 0:
		return
	var item: ItemData = _definitions[id]
	if not owner.can_use_item(item):
		return
	state.item_runtime[id]["entered"] = true
	if not state.legacy_fixed_defense:
		state.revision += 1
		return
	var defense := item.defense
	for effect in item.effects_for("on_enter"):
		defense += int(effect["value"])
		enqueue_event({"kind": "entered", "at_usec": at_usec, "owner_name": owner.definition["name"], "item_id": item.id, "defense": int(effect["value"])})
	if defense > 0:
		owner.defense_sources[id] = defense
	state.revision += 1

func _counterattack(defender: PartyMemberState, attacker: PartyMemberState, side: int, at_usec: int) -> void:
	# A bounded reaction pass: counters do not enter this method recursively.
	for id in _definitions:
		if attacker.hp <= 0:
			break
		if _owners[id] != defender or not state.item_runtime[id]["entered"]:
			continue
		var item: ItemData = _definitions[id]
		if not defender.can_use_item(item):
			continue
		for effect in item.effects_for("on_attacked"):
			var source := {"item_id": item.id, "instance_id": id, "owner_id": defender.id, "owner_name": defender.definition["name"], "side": side, "stamina_cost": 0}
			var result := _effects.apply(effect, state, attacker, at_usec, source)
			if not result.is_empty():
				enqueue_event(result)
				if attacker.hp == 0:
					enqueue_event({"kind": "fallen", "at_usec": at_usec, "target_name": attacker.definition["name"], "target_id": attacker.id})

func configure_free_practice() -> void:
	_free_practice = true
	time_limit_usec = 0

# Events always check the result after settlement. Between events only commands,
# loadout edits and externally changed combatants can invalidate that decision.
func _result_inputs_changed() -> bool:
	if state.revision != _result_revision: return true
	for side in 2:
		var member: PartyMemberState = state.teams[side][0]
		var last := _checked_resources[side]
		if member.hp != last[0] or member.stamina != last[1] or member.spirit != last[2] or member.toxin_stacks != last[3]:
			return true
	return false

func _check_result(at_usec: int) -> void:
	_result_revision = state.revision
	for side in 2:
		var actor: PartyMemberState = state.teams[side][0]
		_checked_resources[side] = [actor.hp, actor.stamina, actor.spirit, actor.toxin_stacks]
	if not state.has_survivor(0):
		_finish("defeat", at_usec)
	elif not state.has_survivor(1):
		_finish("victory", at_usec)
	else:
		# Timed assessments remain available for paused loadout adjustments,
		# even if the current loadout cannot attack. The deadline ends the trial.
		if time_limit_usec > 0 or _free_practice: return
		if t01 != null:
			for team: Array in state.teams:
				var member: PartyMemberState = team[0]
				for status in ["流血", "灼烧", "毒蚀"]:
					if T01CombatRules.layers(member, status) > 0:
						return
				if T01CombatRules.layers(member, "润脉") > 0:
					return
		if _pending_followups > 0 or _pending_restores > 0 or (cultivation != null and cultivation.pending_impacts > 0):
			return
		if equipment != null and not equipment.flights.is_empty(): return
		if item_rules != null and item_rules.has_future_recovery(): return
		for side in 2:
			if state.teams[side][0].toxin_stacks > 0:
				return
		for id in _definitions:
			if timeline != null and timeline.has_future_action(id, at_usec):
				return
			if _can_activate(id):
				if state.legacy_fixed_defense or _definitions[id].is_consumable() or not _definitions[id].effects_for("on_activate").filter(func(effect: Dictionary): return effect["effect"] in ["damage", "apply_toxin"]).is_empty():
					return
		for runtime in state.trait_runtime.values():
			var trait_data: Dictionary = runtime["trait"]
			if trait_data["kind"] == "active" and trait_data["effect"] == "damage":
				var target := state.target_for(runtime["side"])
				if target != null and int(trait_data["value"]) > (target.defense if state.legacy_fixed_defense else 0):
					return
		_finish("draw", at_usec)

func _finish(result: String, at_usec: int) -> void:
	state.finish_reason = result
	if result in ["retreat", "timeout"]: result = "defeat"
	state.result = result
	state.retreat_at_usec = -1
	state.phase = GameState.Phase.FINISHED
	state.finished_at_usec = at_usec
	state.time_usec = at_usec
	clock.time_usec = at_usec
	state.revision += 1
	queue.clear()
	_spell_deadlines.clear()
	_next_spell_deadline = -1
	if cultivation != null:
		cultivation.pending_impacts = 0
		cultivation.pending_delays.clear()
		cultivation.wind_choice.clear()
		cultivation.wind_manual = false
		for team: Array in state.teams:
			cultivation.counters.erase(team[0].id + ":dispel")
		cultivation.thunder_pending.clear()
		cultivation.thunder_free_at.clear()
	_scheduled_toxins.clear()
	_pending_restores = 0
	_pending_followups = 0
	if equipment != null: equipment.flights.clear()
	if talismans != null:
		talismans.actions.clear()
		talismans.shared_ready.clear()
	_unit_entry_until.clear()
	clear_paused_returns()
	if timeline != null:
		timeline.finish(at_usec)
	# End tracking without resetting the last hit, combat totals or equipped capacity.
	for team: Array in state.teams:
		for member: PartyMemberState in team:
			member.combat_tracking = false
			member.reset_toxin()
			member.armor = 0.0
			member.pending_item_attacks.clear()
			member.pending_attack_origins.clear()
	if t01 != null:
		t01.clear_status_timers()
		for team: Array in state.teams:
			var member: PartyMemberState = team[0]
			member.combat_statuses.clear()
			member.temporary_effects.clear()
			member.thunder_shields.clear()
			member.thunder_shield_origins.clear()
			member.barrier = 0
			member.barrier_sources.clear()
			member.sword_screen.clear()
			member.weapon_enchantment.clear()
			member.mountain_guard.clear()
			member.mountain_strike.clear()
			member.stored_armor_loss = 0.0
			member.return_edge=""
			member.paralyzed_until = 0
			member.frozen_until = 0
	for runtime in state.item_runtime.values():
		runtime["next_activation_usec"] = 0
		if timeline != null:
			runtime.prepared = false
			runtime.reflection_charged = false
			runtime.manual_spell_ready = false
			runtime.ready_at_usec = 0
			runtime.frozen_until_usec = 0
			runtime.reactive_ready = 0
	for runtime in state.trait_runtime.values():
		runtime["next_activation_usec"] = 0
	enqueue_event({"kind": "finished", "at_usec": at_usec, "result": result, "finish_reason": state.finish_reason})

# Number events at publication so consumer batching cannot change their identity.
func enqueue_event(event: Dictionary) -> void:
	_pending_events.append(record_trace.annotate(event))

func drain_events() -> Array[Dictionary]:
	var events := _pending_events
	_pending_events = []
	if events.is_empty(): return events
	if replay_enabled:
		replay.consume(events, state.teams)
	return events
