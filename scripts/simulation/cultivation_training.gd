class_name CultivationTraining
extends BattleSimulation

# Independent non-combat context. Reuses the deterministic board event timeline;
# no enemy attacks, encounter rewards, consumables, kill or retaliation events.
var paid_actions: Array[Dictionary] = []
var use_actual_resource_payments := false
## First-qi stops at the end of the complete action that pays the remaining amount.
## Ordinary cultivation has no payment target.
var remaining_payment_cents := -1

func _record_resource_payment(owner: PartyMemberState, id: String, cost: Vector2, at: int, participant_scale := 0.0) -> void:
	if not _definitions.has(id): return
	if not use_actual_resource_payments:
		if participant_scale == 0.0: return
		var weapon: ItemData = _definitions[id]
		cost.x = minf(cost.x, T01CombatRules.q(weapon.stamina_cost * participant_scale))
		cost.y = minf(cost.y, T01CombatRules.q(weapon.spirit_cost * participant_scale))
	if cost.x + cost.y <= 0: return
	if remaining_payment_cents>0:
		remaining_payment_cents=maxi(0,remaining_payment_cents-CultivationGrowth.cents(cost.x+cost.y))
	paid_actions.append({"item_id":_definitions[id].id,"instance_id":id,"owner_id":owner.id,
		"element":"none","stamina":cost.x,"spirit":cost.y,"at":at})

func _init(player: PartyMemberState, registry: ContentRegistry) -> void:
	player.definition.training_precision = true
	var dummy := PartyMemberState.new({"id":"run.training.target", "name":"修炼靶", "max_hp":1000000000, "max_stamina":1000000000, "max_spirit":1000000000, "cultivation_rank":player.cultivation_rank_id},registry)
	super([player],[dummy],registry)
	replay_enabled = false

func _finished_after_action(at: int) -> bool:
	if remaining_payment_cents==0: _check_result(at)
	return super(at)

func _check_result(at: int) -> void:
	if remaining_payment_cents==0 and not state.is_finished():
		_finish("training_complete",at)
		return
	# A target never dies or grants anything. Clear incoming effects only on it;
	# actor cooldowns and resource restoration remain continuous across days.
	var dummy: PartyMemberState = state.teams[1][0]
	dummy.hp = dummy.maximum("hp")

func _can_activate(id: String) -> bool:
	if not _definitions.has(id): return false
	var item: ItemData = _definitions[id]
	if item.is_consumable() or item.combat.get("prepared",false): return false
	if item.training:
		var owner: PartyMemberState = _owners[id]
		return owner.hp>0 and owner.stamina>=item.stamina_cost and owner.spirit>=item.spirit_cost
	return super(id)

func _activate(payload: Dictionary, at: int) -> void:
	var id := str(payload.instance_id)
	if not _definitions.has(id): return
	var item: ItemData = _definitions[id]
	var owner: PartyMemberState = _owners[id]
	if item.training:
		if not _can_activate(id): return
		owner.stamina = CultivationGrowth.quantize(owner.stamina-item.stamina_cost)
		owner.spirit = CultivationGrowth.quantize(owner.spirit-item.spirit_cost)
		state.item_runtime[id].activation_count += 1
		timeline.restart(id,at)
		if use_actual_resource_payments:
			_record_resource_payment(owner,id,Vector2(item.stamina_cost,item.spirit_cost),at)
		else:
			paid_actions.append({"item_id":item.id,"instance_id":id,"owner_id":owner.id,"element":"all","stamina":item.stamina_cost,"spirit":item.spirit_cost,"at":at})
		_pending_events.append({"kind":"training_activated","at_usec":at,"item_id":item.id,"instance_id":id,"owner_id":owner.id})
		return
	var before := int(state.item_runtime[id].activation_count)
	var payment_index := paid_actions.size()
	super(payload,at)
	if use_actual_resource_payments: return
	if int(state.item_runtime[id].activation_count)==before: return
	if item.category not in ["weapon","spell"]: return
	# Actual successful payment only. Weapon congestion surcharges do not train.
	var p := _registry.library.resolved(owner,item.id) if item.category=="spell" else {}
	var spirit := CultivationGrowth.quantize(item.spirit_cost*(1.0+float(p.get("cost_pct",0))))
	var extra: Vector2 = state.item_runtime[id].get("training_extra",Vector2.ZERO)
	var element := item.element.trim_prefix("base.element.") if item.category=="spell" else "none"
	# Test-only spells can run on the board, but cannot bypass learned-source rules.
	if item.category=="spell" and not owner.knowledge.knows_spell(p): element="none"
	# Settle the caster first when a shared daily budget runs out during this cast.
	paid_actions.insert(payment_index, {"item_id":item.id,"instance_id":id,"owner_id":owner.id,"element":element,"stamina":item.stamina_cost+extra.x,"spirit":spirit+extra.y,"at":at})

func take_payments() -> Array[Dictionary]:
	var result := paid_actions
	paid_actions = []
	drain_events()
	return result
