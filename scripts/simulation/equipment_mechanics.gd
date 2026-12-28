class_name EquipmentMechanics
extends RefCounted
## Data-authored equipment capabilities. No item IDs, scene nodes or wall clock.
const OPS := ["passive", "reserve", "split_attack", "missing", "attack_bonus", "restore_bonus", "listener", "conditional", "cleanse", "hit_restore", "hit_weakness", "hit_reduce_armor", "opening_armor", "entry_armor", "miss_next_cd", "delayed_attack", "target_accuracy", "training_support"]
var _simulation: WeakRef
var sim: BattleSimulation:
	get: return _simulation.get_ref()
var shared: Dictionary = {}
var reserves: Dictionary = {}
var flights: Dictionary = {}
# Physical units retain their one-time grant through detach and instance renaming.
var entry_defense_units: Dictionary = {}
var serial := 0
var dispatching := false

func _init(battle: BattleSimulation) -> void:
	_simulation = weakref(battle)

static func config(item: ItemData) -> Dictionary:
	return item.combat.get("equipment_rules", {})

static func validation_error(raw: Dictionary) -> String:
	var q: Variant = raw.get("equipment_rules", {})
	if not q is Dictionary: return "装备能力必须为对象"
	if not q.is_empty() and q.get("op") not in OPS: return "未知装备能力"
	for key in ["power", "secondary", "ratio", "threshold", "icd", "count", "limit", "delay", "seconds", "minimum", "chance", "duration", "cap", "accuracy", "evasion", "spirit_capacity", "barrier_capacity", "spell_reduction", "unarmored_reduction"]:
		if q.has(key) and (not (q[key] is float or q[key] is int) or not is_finite(float(q[key])) or q[key]<0): return "装备能力数值无效："+key
	if q.has("direction") and q.direction not in ["up","down","left","right"]: return "装备方向无效"
	if q.get("op")=="listener" and (q.get("event") not in ["attacked","pill","spell","weapon_critical","weapon_hit","heal","talisman","barrier_broken","weapon_cost","practice"] or q.get("action") not in ["armor","barrier","stamina","counter","derived_attack"]): return "装备事件或效果无效"
	if q.get("op")=="training_support" and (q.get("target_category") not in ["weapon","spell"] or not raw.get("training_only",false)): return "训练辅助目标无效"
	if not raw.get("training_only",false) is bool or not ContentRegistry._nonnegative_integer(raw.get("required_use_realm_order",0)): return "装备场景或境界无效"
	if not ContentRegistry._nonnegative_integer(raw.get("hp_cost",0)): return "气血费用无效"
	for flag in ["once","battle_only","consume_full","prepared","per_instance"]:
		if q.has(flag) and not q[flag] is bool: return "装备能力开关无效："+flag
	if q.has("count") and not ContentRegistry._positive_integer(q.count): return "装备计数必须为正整数"
	for key in ["chance","threshold","cap"]:
		if q.get(key,0)>1: return "装备比例超出范围："+key
	var required := {
		"split_attack":["power","secondary"], "missing":["resource"],
		"attack_bonus":["condition","ratio"], "restore_bonus":["condition"],
		"listener":["event","action","power"], "conditional":["resource","threshold"],
		"cleanse":["status"], "hit_restore":["power"], "hit_weakness":["chance","duration"], "hit_reduce_armor":["power"],
		"opening_armor":["power"], "entry_armor":["power"], "miss_next_cd":["seconds"], "delayed_attack":["delay"],
		"target_accuracy":["direction","power"], "training_support":["direction","target_category","power","secondary","threshold"]}
	for key: String in required.get(q.get("op",""),[]):
		if not q.has(key): return "装备能力缺少字段："+key
	if q.has("resource") and q.resource not in ["hp","stamina","spirit","barrier"]: return "装备资源无效"
	if q.get("op")=="reserve":
		if q.get("action") not in ["guard_hp","barrier"] or q.get("power",0)<=0 or raw.get("cooldown",0)<=0 or not raw.get("first_ready",false): return "储能效果、数值或冷却无效"
		if q.action=="guard_hp" and q.get("threshold",0)<=0: return "储能防护缺少气血阈值"
	if q.get("op")=="attack_bonus":
		if q.condition not in ["target_status","target_armor","target_low_hp","edge","adjacent_artifacts","every_n","every_n_hits","spell_charge"]: return "攻击条件无效"
		if q.condition in ["every_n","every_n_hits"] and not q.has("count"): return "缺少攻击计数"
		if q.condition=="adjacent_artifacts" and not q.has("limit"): return "缺少邻接上限"
		if q.condition=="target_low_hp" and not q.has("threshold"): return "缺少气血阈值"
		if q.condition=="target_status" and T01Definition.status_element(q.get("status","" )).is_empty(): return "攻击状态无效"
	if q.get("op")=="restore_bonus":
		if q.condition not in ["low_armor","corner","above_armor","adjacent_element"]: return "恢复条件无效"
		if q.condition=="low_armor" and (not q.has("ratio") or not q.has("threshold")): return "缺少低甲恢复参数"
		if q.condition!="low_armor" and not q.has("power"): return "缺少额外恢复量"
		if q.condition=="adjacent_element" and (not q.has("limit") or q.get("element","").trim_prefix("base.element.") not in T01Definition.STATUS_GROUPS): return "恢复邻接元素无效"
	if q.get("op")=="cleanse" and q.status not in ["weakness","毒蚀"]: return "净化状态无效"
	if q.get("op")=="cleanse" and q.status=="毒蚀" and not q.has("power"): return "缺少净化数量"
	if q.get("op")=="listener" and q.event=="heal" and not q.has("ratio"): return "缺少治疗转化比例"
	if q.get("op")=="listener" and q.event=="weapon_cost" and not q.has("minimum"): return "缺少武器费用阈值"
	return ""

static func passive(member: PartyMemberState, key: String, excluded_id := "") -> float:
	var groups := {}
	for entry: Dictionary in member.inventory.get_instances():
		if entry.instance_id==excluded_id: continue
		var item: ItemData = member._registry.item_for_entry(entry)
		var q := config(item)
		if q.get("op") not in ["passive","reserve"] or not member.can_use_item(item): continue
		if q.get("battle_only",false) and member.definition.get("training_precision",false): continue
		groups[item.id]=maxf(groups.get(item.id,0),float(q.get(key,0)))
	var total := 0.0
	for value: float in groups.values(): total+=value
	return total

func active(id: String, at: int) -> bool:
	if not sim._definitions.has(id) or not sim.timeline.timers.has(id): return false
	var item: ItemData = sim._definitions[id]
	if item.combat.get("training_only",false) and not sim is CultivationTraining: return false
	return sim._owners[id].hp>0 and sim.timeline.timers[id].entry<=0 and sim.timeline.timers[id].enabled and not sim.timeline.blocked(id,at,true)

func ordered(member: PartyMemberState) -> Array:
	return sim.cultivation.ordered(member)

func adjacent(a: Dictionary, b: Dictionary, direction := "") -> bool:
	var sa: Vector2i = sim._definitions[a.instance_id].grid_size
	var sb: Vector2i = sim._definitions[b.instance_id].grid_size
	var side := contact_side(Rect2i(a.cell,sa), Rect2i(b.cell,sb))
	return not side.is_empty() and (direction.is_empty() or side == direction)

static func contact_side(a: Rect2i, b: Rect2i) -> String:
	if a.position.x < b.end.x and b.position.x < a.end.x:
		if b.end.y == a.position.y: return "up"
		if a.end.y == b.position.y: return "down"
	if a.position.y < b.end.y and b.position.y < a.end.y:
		if b.end.x == a.position.x: return "left"
		if a.end.x == b.position.x: return "right"
	return ""

func neighbors(id: String, at: int, direction := "", category := "", element := "") -> Array:
	var result := []
	var owner: PartyMemberState = sim._owners[id]
	var own: Dictionary = owner.inventory.get_instance(id)
	for entry: Dictionary in ordered(owner):
		var other: String = entry.instance_id
		if other==id or not active(other,at): continue
		var item: ItemData = sim._definitions[other]
		if not category.is_empty() and item.category!=category: continue
		if not element.is_empty() and (item.element!=element or item.category in ["spell","book"]): continue
		if adjacent(own,entry,direction): result.append(other)
	return result

func boundary(id: String, corner: bool) -> bool:
	var owner: PartyMemberState = sim._owners[id]
	var entry: Dictionary = owner.inventory.get_instance(id)
	var size: Vector2i = sim._definitions[id].grid_size
	var edge_x: bool = entry.cell.x==0 or entry.cell.x+size.x==owner.inventory.grid_size.x
	var edge_y: bool = entry.cell.y==0 or entry.cell.y+size.y==owner.inventory.grid_size.y
	return edge_x and edge_y if corner else edge_x or edge_y

func group_key(id: String) -> String:
	return sim._owners[id].id+"/"+sim._definitions[id].id

func register(id: String, at: int, inserted: bool) -> void:
	var q := config(sim._definitions[id])
	if q.is_empty(): return
	var key := group_key(id)
	if not shared.has(key): shared[key] = {"count":0, "used":false}
	if q.op == "reserve":
		if sim is CultivationTraining: return
	elif q.op != "listener" or not q.has("icd"): return
	var group: Dictionary = shared[key]
	if not group.has("owner"):
		var interval := roundi(float(q.get("icd", 0)) * 1e6)
		group.merge({"owner":sim._owners[id], "carrier":"", "period":interval, "at":at, "rate":1.0,
			"left":float(interval + (sim.insertion_cooldown_usec if inserted and interval > 0 else 0))})
	if q.op == "reserve":
		# A spare has its own entry gate, not another charge.
		sim.timeline.timers[id].cd = 0.0

# Same-name listeners have no active rotation. Count their remaining work
# only at events, control boundaries and changes to the board.
func _settle_interval(group: Dictionary, at: int) -> void:
	group.left = maxf(0, float(group.left) - maxi(0, at - int(group.at)) * float(group.rate))
	group.at = at

func _interval_rate(group: Dictionary, at: int) -> float:
	if group.carrier != "": return sim.timeline.speed(group.carrier, at)
	# Taking the last copy off the board cannot skip a party-wide control.
	var rate := 1.0
	for c: Dictionary in sim.timeline.controls.values():
		if c.member != group.owner or c.until <= at or c.scope not in ["all", "items"]: continue
		if c.kind in ["freeze", "disable"]: return 0.0
		if c.kind == "disrupt": rate -= CombatTimeline.DISRUPT_PENALTY
	return rate

func control_changed(owner: PartyMemberState, at: int, reset: bool) -> void:
	for group: Dictionary in shared.values():
		if group.get("owner") != owner: continue
		_settle_interval(group, at)
		if reset: group.left = float(group.period)
		group.rate = _interval_rate(group, at)

# Refresh in board order. The selected reserve's live timer is authoritative
# until another copy takes over. Keep only outstanding work, never a stale deadline.
func rebind_intervals(owner: PartyMemberState, selected: Dictionary, at: int) -> void:
	for key: String in shared:
		var group: Dictionary = shared[key]
		if group.get("owner") != owner: continue
		var id: String = selected.get(key, "")
		var previous: String = group.carrier
		if previous == id: continue
		_settle_interval(group, at)
		if not previous.is_empty() and config(sim._definitions[previous]).op == "reserve":
			sim.timeline.settle(previous, at)
			var t: Dictionary = sim.timeline.timers[previous]
			# Entry and shared recharge run concurrently. A longer entry gate
			# belongs to that copy alone and must not extend the shared wait.
			group.left = t.cd + t.entry if t.cd > 0 else minf(group.left, t.entry)
		group.carrier = id
		group.rate = _interval_rate(group, at)
		if id.is_empty(): continue
		var rule := config(sim._definitions[id])
		if rule.op == "reserve":
			group.period = sim.timeline.full_cd(id)
			sim.timeline.settle(id, at)
			var timer: Dictionary = sim.timeline.timers[id]
			var cd := maxf(0, group.left - timer.entry)
			if timer.cd != cd:
				timer.cd = cd
				# Fresh timers are scheduled by BattleSimulation.attach().
				if timer.token != 0 and sim.state.phase == GameState.Phase.BATTLE:
					sim.timeline.sync(id, at)
		else:
			group.period = roundi(float(rule.icd) * 1e6)
			if sim.state.phase == GameState.Phase.PREPARATION: group.left = float(group.period)

func index_interval(selected: Dictionary, id: String, rule: Dictionary) -> void:
	if not sim._definitions.has(id) or (sim is CultivationTraining and rule.op == "reserve"): return
	var key := group_key(id)
	if selected.has(key):
		var current := config(sim._definitions[selected[key]])
		if rule.power < current.power or (rule.power == current.power and rule.get("icd", 0) >= current.get("icd", 0)): return
	selected[key] = id
	if rule.op == "reserve":
		var owner: PartyMemberState = sim._owners[id]
		if not reserves.has(owner): reserves[owner] = {}
		reserves[owner][rule.action] = id

func ready_reserve(owner: PartyMemberState, action: String, at: int) -> String:
	if not reserves.has(owner) or owner.hp<=0: return ""
	var best: String = reserves[owner].get(action,"")
	if best.is_empty() or not active(best,at) or sim.timeline.remaining_at(best,at)>0: return ""
	return best

func spend_reserve(id: String, at: int) -> void:
	var owner: PartyMemberState = sim._owners[id]
	var item: ItemData = sim._definitions[id]
	sim.state.item_runtime[id].activation_count+=1
	# A spent reserve restarts its timer even when it fires inside an enemy hit.
	var source := sim.t01.record_source(owner, sim.t01.item_source(id))
	sim.enqueue_event(source.merged({"kind":"replay_trigger", "at_usec":at, "restarts":true}))
	for entry: Dictionary in ordered(owner):
		var other: String = entry.instance_id
		if not sim._definitions.has(other) or sim._definitions[other].id!=item.id: continue
		sim.timeline.settle(other,at)
		sim.timeline.timers[other].cd=float(item.cooldown_usec)
		sim.timeline.sync(other,at)
	sim.state.revision+=1

func fill_empty_barrier(owner: PartyMemberState, at: int) -> void:
	if owner.barrier>0: return
	var id := ready_reserve(owner,"barrier",at)
	if id.is_empty(): return
	var item: ItemData = sim._definitions[id]
	sim.record_trace.begin(sim.t01.record_source(owner,sim.t01.item_source(id)),at,"equipment_event")
	if sim.cultivation.add_barrier(owner,config(item).power,item.id)>0:
		spend_reserve(id,at)
	sim.record_trace.end()

func start() -> void:
	for side in 2:
		var owner: PartyMemberState = sim.state.teams[side][0]
		var opening_grants := {}
		for entry: Dictionary in ordered(owner):
			var id: String = entry.instance_id
			if not sim._definitions.has(id): continue
			var item: ItemData = sim._definitions[id]
			var q := config(item)
			grant_entry_defense(id)
			# Opening only. Leave the organ's first full cooldown and other effects untouched.
			if side == 1:
				var shield := item.organ_opening_barrier() * enemy_entry_barrier_ratio(owner.armor_type)
				if shield > 0:
					_grant_entry_barrier(owner, id, shield)
			if q.get("op")=="opening_armor" and allows_entry_armor(owner):
				# Apply all opening grants after entry armor, in board order.
				var key: String = "instance:" + id if q.get("per_instance", false) else sim._definitions[id].id
				if not opening_grants.has(key) or q.power > opening_grants[key].power:
					opening_grants[key] = {"id": id, "power": q.power}
		for grant: Dictionary in opening_grants.values():
			sim.t01.restore(owner, "armor", grant.power, 0, -1, sim.t01.item_source(grant.id))

func allows_entry_armor(owner: PartyMemberState) -> bool:
	return owner not in sim.state.teams[1] or owner.armor_type in ["轻甲", "重甲"]

func entry_armor_ratio(owner: PartyMemberState, item: ItemData) -> float:
	if owner in sim.state.teams[0]:
		if item.combat.get("entry_from_capacity", false): return 1.0
		return player_entry_armor_ratio(owner.armor_type)
	# Enemy body components inherit the creature's authored armor class.
	return enemy_entry_armor_ratio(item.armor_type if item.category == "armor" else owner.armor_type)

static func enemy_entry_armor_ratio(armor_type: String) -> float:
	return 0.5 if armor_type == "轻甲" else 1.0 if armor_type == "重甲" else 0.0

static func enemy_entry_barrier_ratio(armor_type: String) -> float:
	return 1.0 if armor_type == "灵甲" else 0.0

static func player_entry_armor_ratio(armor_type: String) -> float:
	match armor_type:
		"轻甲", "灵甲": return 0.5
		"重甲": return 1.0
	return 0.0

static func entry_barrier_ratio(armor_type: String) -> float:
	match armor_type:
		"灵甲": return 1.0
		"轻甲", "重甲": return 0.5
	return 0.0

func _grant_entry_barrier(owner: PartyMemberState, id: String, amount: float) -> void:
	if amount <= 0 or owner.barrier >= sim.t01.barrier_capacity(owner): return
	sim.record_trace.begin(sim.t01.record_source(owner, sim.t01.item_source(id)), sim.state.time_usec, "equipment_event")
	sim.cultivation.add_barrier(owner, amount, sim._definitions[id].id)
	sim.record_trace.end()

func grant_entry_defense(id: String) -> void:
	if sim.state.phase != GameState.Phase.BATTLE or not sim._definitions.has(id): return
	var item: ItemData = sim._definitions[id]
	var owner: PartyMemberState = sim._owners[id]
	if owner.hp <= 0 or not owner.can_use_item(item): return
	if item.cooldown_usec <= 0 or config(item).get("op") in ["listener", "opening_armor"]: return
	var player: bool = owner in sim.state.teams[0]
	if player and item.category != "armor": return
	var ratio := entry_armor_ratio(owner, item)
	if not player and ratio <= 0: return
	var base_value := 0.0
	var barrier := 0.0
	for effect: Dictionary in item.effects_for("on_activate"):
		if effect.get("effect") == "restore_armor": base_value += float(effect.get("value", 0))
		elif player and effect.get("effect") == "barrier" and effect.get("target", "self") == "self" and effect.get("gate", "always") == "always":
			barrier += float(effect.get("value", 0))
	if base_value <= 0 and barrier <= 0: return
	var entry := owner.inventory.get_instance(id)
	if entry.is_empty() or entry.units.is_empty(): return
	var unit_id: String = entry.units[0].id
	if entry_defense_units.has(unit_id): return
	# A full pool or a zero player ratio still spends this unit's first entry.
	entry_defense_units[unit_id] = true
	var at := sim.state.time_usec
	if base_value > 0 and ratio > 0:
		var value := float(item.armor_capacity) if item.combat.get("entry_from_capacity", false) else sim.t01.armor_restore_value(id, base_value, at) * ratio
		sim.t01.restore(owner, "armor", value, at, -1, sim.t01.item_source(id))
	if barrier > 0:
		var amount := sim.t01.barrier_restore_value(id, barrier, at) * entry_barrier_ratio(owner.armor_type)
		_grant_entry_barrier(owner, id, amount)

func can_activate(id: String, at: int) -> bool:
	var owner: PartyMemberState = sim._owners[id]
	var item: ItemData = sim._definitions[id]
	var q := config(item)
	if item.combat.get("training_only",false) and not sim is CultivationTraining: return false
	if owner.hp<=float(item.combat.get("hp_cost",0)): return false
	if q.is_empty() and not item.combat.get("training_only",false): return true
	if q.get("op")=="listener": return false
	if q.get("once",false) and shared[group_key(id)].used: return false
	if q.get("op")=="cleanse":
		return owner.temporary_effects.get("weakness",{}).get("until",0)>at if q.status=="weakness" else sim.t01.layers(owner,q.status)>0
	if q.get("op")=="conditional" and owner.get(q.resource)>=owner.maximum(q.resource)*q.threshold: return false
	if q.get("op")=="missing" and q.resource=="barrier" and owner.barrier>=sim.t01.barrier_capacity(owner): return false
	var restores := false
	for e: Dictionary in item.effects_for("on_activate"):
		if e.effect=="barrier":
			restores=true
			if owner.barrier<sim.t01.barrier_capacity(owner): return true
		if e.effect in ["restore_instant","restore_capped"]:
			restores=true
			if owner.get(e.resource) < BattleItemRules.restore_ceiling(owner, e): return true
	return not restores

func has_action(item: ItemData) -> bool:
	return config(item).get("op")=="cleanse"

func begin_action(id: String, at: int, quoted_hp := -1.0) -> void:
	var item: ItemData = sim._definitions[id]
	var owner: PartyMemberState = sim._owners[id]
	var fee: float = quoted_hp if quoted_hp >= 0 else item.combat.get("hp_cost",0)
	if fee>0:
		owner.hp=sim.t01.resource_q(owner,owner.hp-fee)
		sim.t01.emit("resource_cost",at,sim.t01.item_source(id).merged({"hp_cost":fee}))
	var q := config(item)
	if q.get("once",false): shared[group_key(id)].used=true
	if q.get("op")=="cleanse":
		if q.status=="weakness": sim.timeline.clear_control(owner,"all",["weakness"],at)
		else:
			var n := mini(sim.t01.layers(owner,q.status),int(q.power))
			sim.t01.consume(owner,q.status,n,false)
			if n > 0: sim.t01.emit("status_removed",at,{"target_id":owner.id,"status":q.status,"value":n,"removal":"净化"})

func charge_for_spell(id: String, at: int) -> void:
	if not dispatching and active(id, at):
		_apply_spell_charge(id, config(sim._definitions[id]))

func _apply_spell_charge(id: String, rule: Dictionary) -> void:
	if rule.get("condition") == "spell_charge":
		sim.item_rules.unit(id).charge = true

func completed(id: String, at: int, cost: Vector2, precharged := "") -> void:
	if not sim._definitions.has(id): return
	var owner: PartyMemberState = sim._owners[id]
	var item: ItemData = sim._definitions[id]
	if item.category == "spell": dispatch(owner, "spell", at, {"precharged": precharged})
	if item.category=="weapon": dispatch(owner,"weapon_cost",at,{"stamina":cost.x})
	if sim is CultivationTraining and cost.x+cost.y>0 and item.category in ["weapon","spell"]:
		if item.category=="spell":
			var p := sim.cultivation.data(owner,item)
			if not owner.knowledge.knows_spell(p): return
		dispatch(owner,"practice",at,{})

# Only intrinsic damage belongs here. Reading the parts of a weapon for a joint
# attack must not advance its attack counters or spend its charged effects.
static func damage_parts(item: ItemData, attack: Dictionary, base_bonus := 0.0) -> Array:
	var rule := config(item)
	if rule.get("op") != "split_attack":
		return [{"base":float(attack.value) + base_bonus, "original":float(attack.value), "element":attack.get("hit_element", item.element), "type":attack.damage_type, "main":true}]
	var water := float(rule.power)
	var fire := float(rule.secondary)
	# Apply 返锋 once to the original base, then split before element and armor modifiers.
	var total := water + fire + base_bonus
	var water_base := total * water / (water + fire) if water + fire > 0.0 else 0.0
	return [
		{"base":water_base, "original":water, "element":"base.element.water", "type":attack.damage_type, "main":true},
		{"base":total - water_base, "original":fire, "element":"base.element.fire", "type":attack.damage_type, "main":true},
	]

func modify_attack(id: String, attack: Dictionary, source: Dictionary, target: PartyMemberState, at: int) -> void:
	var q := config(sim._definitions[id])
	var history: Dictionary = sim.item_rules.unit(id)
	if q.get("op")=="split_attack":
		source.components = damage_parts(sim._definitions[id], attack)
	if q.get("op")!="attack_bonus": return
	var factor := 0.0
	match q.condition:
		"target_status": factor=1 if sim.t01.layers(target,q.status)>0 else 0
		"target_armor": factor=1 if target.armor>0 else 0
		"target_low_hp": factor=1 if target.hp<target.maximum("hp")*q.threshold else 0
		"edge": factor=1 if boundary(id,false) else 0
		"adjacent_artifacts": factor=mini(int(q.limit),neighbors(id,at,"","artifact").size())
		"every_n":
			history.counter=(int(history.get("counter",0))+1)%int(q.count)
			factor=1 if history.counter==0 else 0
		"every_n_hits":
			# Price the pending hit now. Only after_attack commits a successful hit.
			factor=1 if int(history.get("hit_counter",0))==int(q.count)-1 else 0
		"spell_charge":
			factor=1 if history.get("charge",false) else 0
	source.damage_pct=float(source.get("damage_pct",0))+factor*q.ratio

func restore_value(id: String, value: float, at: int) -> float:
	var q := config(sim._definitions[id])
	if q.get("op")!="restore_bonus": return value
	var owner: PartyMemberState = sim._owners[id]
	match q.condition:
		"low_armor": return value*(1+q.ratio) if owner.armor<owner.maximum("armor")*q.threshold else value
		"corner": return value+q.power if boundary(id,true) else value
		"above_armor": return value+q.power if not neighbors(id,at,"up","armor").is_empty() else value
		"adjacent_element": return value+mini(int(q.limit),neighbors(id,at,"","",q.element).size())*q.power
	return value

func accuracy(id: String, at: int) -> float:
	var owner: PartyMemberState = sim._owners[id]
	var best := 0.0
	for entry: Dictionary in ordered(owner):
		var other: String = entry.instance_id
		var q := config(sim._definitions[other])
		if q.get("op")!="target_accuracy" or not active(other,at): continue
		var targets := neighbors(other,at,q.direction,"weapon")
		if not targets.is_empty() and targets[0]==id: best=maxf(best,q.power)
	return passive(owner,"accuracy")+best

func incoming(target: PartyMemberState, attack_type: String, source: Dictionary) -> float:
	if source.get("kind","") in ["dot","status","status_tick"] or source.has("tick_status"): return 0
	var value := passive(target,"spell_reduction") if attack_type=="法术型" else 0.0
	if attack_type in ["斩击", "穿刺", "钝击"] and source.get("unarmored_before", target.armor <= 0):
		value += passive(target, "unarmored_reduction")
	return -value

func after_attack(owner: PartyMemberState, target: PartyMemberState, item: ItemData, source: Dictionary, result: Dictionary, at: int, barrier_before: float, critical: bool) -> void:
	var id: String = source.get("instance_id","")
	var autonomous: bool = source.get("kind")=="active" and source.get("item_id")==item.id and not source.has("spell")
	if autonomous and sim._definitions.has(id):
		var q := config(item)
		if result.hit and q.get("op")=="attack_bonus":
			var history: Dictionary = sim.item_rules.unit(id)
			match q.condition:
				"every_n_hits": history.hit_counter=(int(history.get("hit_counter",0))+1)%int(q.count)
				"spell_charge": history.charge=false
		if q.get("op")=="miss_next_cd":
			var history: Dictionary = sim.item_rules.unit(id)
			if result.hit:
				history.erase("consecutive_misses")
			else:
				history.consecutive_misses=int(history.get("consecutive_misses",0))+1
				sim.state.item_runtime[id].next_cd_extra=-roundi(q.seconds*1e6)*int(history.consecutive_misses)
		if result.hit and q.get("op")=="hit_restore": sim.t01.restore(owner,"hp",q.power,at,-1,source)
		if result.hit and q.get("op")=="hit_weakness" and sim.t01.roll()<q.chance: sim.timeline.apply_control(target,"weakness","all",roundi(q.duration*1e6),owner.id,at)
		if result.get("armor_loss",0) > 0 and target.hp > 0 and q.get("op") == "hit_reduce_armor":
			var reduced := minf(q.power,target.armor)
			target.armor = sim.t01.q(target.armor-reduced)
			if reduced > 0:
				var reduction := source.merged({"target_id": target.id, "target_name": target.definition.name, "value": reduced})
				reduction.armor_depleted = target.armor <= 0
				sim.t01.emit("armor_reduced", at, reduction)
		if result.hit and item.category=="weapon":
			dispatch(owner,"weapon_hit",at,{})
			if critical: dispatch(owner,"weapon_critical",at,{})
	if result.hit and source.get("kind")=="active" and target.hp>0:
		if barrier_before>0 and target.barrier<=0: dispatch(target,"barrier_broken",at,{})

func respond_to_hit(owner: PartyMemberState, target: PartyMemberState, source: Dictionary, result: Dictionary, at: int) -> void:
	if source.get("kind") != "active" or target.hp <= 0: return
	dispatch(target,"attacked",at,{"enemy":owner})
	if not source.get("periodic", false):
		var loss := sim.t01.q(result.get("armor_loss", 0.0) + result.get("hp_loss", 0.0))
		reflect_shields(target, owner, loss, at)

func reflect_shields(defender: PartyMemberState, attacker: PartyMemberState, loss: float, at: int) -> void:
	if loss <= 0 or defender == attacker or attacker.hp <= 0: return
	# Direct armor and HP losses are pooled once across this attack's components.
	for entry: Dictionary in ordered(defender):
		if defender.hp <= 0 or attacker.hp <= 0: break
		var id: String = entry.instance_id
		var rt: Dictionary = sim.state.item_runtime.get(id, {})
		if not rt.get("reflection_charged", false) or not active(id, at): continue
		var rate := float(sim._definitions[id].combat.get("shield_reflect", 0))
		if rate <= 0: continue
		rt.reflection_charged = false
		var src := sim.t01.item_source(id)
		src.kind = "counter"
		src.label = sim._definitions[id].display_name + "·反弹"
		# Fixed share of damage actually taken. Resolve defenses without another attack roll.
		src.adjusted = true
		sim.t01.damage(defender, attacker, loss * rate, "钝击", "base.element.none", at, src, false, {"special":sim.cultivation.has_special(attacker)})

func dispatch(owner: PartyMemberState, event: String, at: int, details: Dictionary) -> void:
	if dispatching or owner.hp<=0: return
	var selected := {}
	for entry: Dictionary in ordered(owner):
		var id: String = entry.instance_id
		if not active(id,at): continue
		var item: ItemData = sim._definitions[id]
		var q := config(item)
		if event == "spell" and id != details.get("precharged", ""):
			_apply_spell_charge(id, q)
		if q.get("op")!="listener" or q.event!=event: continue
		if event=="practice" and not sim is CultivationTraining: continue
		if event=="weapon_cost" and details.get("stamina",0)<q.minimum: continue
		if event=="heal" and (details.get("amount",0)<=0 or details.get("periodic",false)): continue
		var key := group_key(id)
		if q.has("icd"):
			_settle_interval(shared[key], at)
			if shared[key].left > 0: continue
		if q.get("prepared",false) and (not sim.state.item_runtime[id].get("prepared",false) or owner.paralyzed_until>at): continue
		var fee := sim.t01.costs(owner,item,at)
		if not sim.t01.can_pay(owner, fee): continue
		if not selected.has(key) or q.power>config(sim._definitions[selected[key]]).power: selected[key]=id
	dispatching=true
	for key: String in selected:
		var id: String = selected[key]
		var item: ItemData = sim._definitions[id]
		var q := config(item)
		if q.has("count"):
			shared[key].count=(int(shared[key].count)+1)%int(q.count)
			if shared[key].count!=0: continue
		var amount := float(q.power)
		if event=="heal": amount=minf(amount,details.amount*q.ratio)
		var enemy: PartyMemberState = details.get("enemy",sim.cultivation.source_for(owner))
		var resource: String = q.action
		var ceiling := float(owner.maximum(resource)) if resource in ["armor","stamina"] else sim.t01.barrier_capacity(owner)
		if q.has("cap"): ceiling=floorf(owner.maximum(resource)*q.cap)
		if resource in ["armor","barrier","stamina"] and owner.get(resource)>=ceiling and not q.get("consume_full",false): continue
		if resource in ["counter","derived_attack"] and (enemy==null or enemy.hp<=0): continue
		var quote := sim.t01.quote_fee(id, at)
		var fee := quote.cost
		if not sim.t01.can_pay(owner, fee): continue
		var src := sim.t01.item_source(id)
		sim.record_trace.begin(sim.t01.record_source(owner,src),at,"equipment_event")
		sim.t01.commit_fee(id, quote, at)
		sim.t01.emit("resource_cost",at,src.merged({"stamina_cost":fee.x,"spirit_cost":fee.y,
			"equipment_action":resource, "restarts":q.get("prepared",false)}))
		if q.has("icd"): shared[key].left = roundi(float(q.icd) * 1e6)
		if q.get("prepared",false): sim.timeline.restart(id,at)
		if resource=="barrier": sim.cultivation.add_barrier(owner,amount,item.id)
		elif resource in ["armor","stamina"]: sim.t01.restore(owner,resource,amount,at,ceiling,src)
		else:
			src.kind="counter" if resource=="counter" else "derived"
			src.replay_counted_equipment = true
			if resource=="counter":
				# Prepared shield retaliation applies directly, without hit or critical rolls.
				sim.t01.damage(owner,enemy,amount,"钝击","base.element.none",at,src,false,{"special":sim.cultivation.has_special(enemy)})
			else:
				src.direct_elemental = true
				var chance := sim.cultivation.hit_chance(owner,enemy,.95,"base.element.none",at,false)
				if sim.t01.roll()<chance: sim.t01.damage(owner,enemy,amount,"法术型",item.element,at,src,false,{"special":sim.cultivation.has_special(enemy)})
				else: sim.t01.emit("miss",at,{"target_id":enemy.id})
		sim.record_trace.end()
	dispatching=false

func training_extra(id: String, normal: Vector2, at: int) -> Vector2:
	if not sim is CultivationTraining: return Vector2.ZERO
	var owner: PartyMemberState = sim._owners[id]
	var target: ItemData = sim._definitions[id]
	var candidates := {}
	for entry: Dictionary in ordered(owner):
		var other: String = entry.instance_id
		var q := config(sim._definitions[other])
		if q.get("op")!="training_support" or not active(other,at) or q.target_category!=target.category: continue
		if target.category=="weapon" and target.stamina_cost<=0 or target.category=="spell" and target.spirit_cost<=0: continue
		if target.category=="spell":
			var p := sim.cultivation.data(owner,target)
			if not owner.knowledge.knows_spell(p): continue
		var targets := neighbors(other,at,q.direction,q.target_category)
		targets=targets.filter(func(t): return practice_target(owner,sim._definitions[t]))
		if targets.is_empty() or targets[0]!=id: continue
		var key: String = sim._definitions[other].id
		if not candidates.has(key) or q.power+q.secondary>config(sim._definitions[candidates[key]]).power+config(sim._definitions[candidates[key]]).secondary: candidates[key]=other
	if candidates.is_empty(): return Vector2.ZERO
	var chosen := ""
	for entry: Dictionary in ordered(owner):
		if entry.instance_id in candidates.values():
			chosen=entry.instance_id
			break
	var q := config(sim._definitions[chosen])
	if owner.spirit<owner.maximum("spirit")*q.threshold: return Vector2.ZERO
	var extra := Vector2(q.power,q.secondary)
	return extra if sim.t01.can_pay(owner, normal + extra) else Vector2.ZERO

func practice_target(owner: PartyMemberState, item: ItemData) -> bool:
	if item.category=="weapon": return item.stamina_cost>0
	if item.category!="spell" or item.spirit_cost<=0: return false
	var p := sim.cultivation.data(owner,item)
	return owner.knowledge.knows_spell(p)

func delay_attack(id: String, attack: Dictionary, source: Dictionary, target: PartyMemberState, at: int) -> bool:
	var q := config(sim._definitions[id])
	if q.get("op")!="delayed_attack": return false
	sim.t01.launch_attack(sim._owners[id],target,sim._definitions[id],source)
	serial+=1
	flights[serial]={"id":id,"item":sim._definitions[id],"owner":sim._owners[id],"target":target,"attack":attack.duplicate(true),"source":source.duplicate(true),"remaining":float(q.delay)*1e6,"at":at,"speed":1.0,"token":0,"due":-1}
	sync_flights(at)
	return true

# The simulation clock and queue are stopped throughout a pause. Preserve
# the original tokens so equal-time impacts keep their queue order.
func take_flights(id: String, at: int) -> Dictionary:
	var held := {}
	sync_flights(at)
	for key: int in flights.keys():
		if flights[key].id == id:
			held[key] = flights[key]
			flights.erase(key)
	return held

func return_flights(id: String, held: Dictionary, at: int) -> void:
	for key: int in held:
		var f: Dictionary = held[key]
		f.id = id
		f.source.instance_id = id
		flights[key] = f
	sync_flights(at)

func sync_flights(at: int) -> void:
	for key: int in flights.keys():
		var f: Dictionary = flights[key]
		f.remaining=maxf(0,f.remaining-(at-int(f.at))*f.speed);f.at=at
		if not sim._definitions.has(f.id) or f.owner.hp<=0 or f.target.hp<=0: flights.erase(key);continue
		var cancelled := false
		f.speed=1.0
		for c: Dictionary in sim.timeline.controls.values():
			if c.member!=f.owner or c.until<=at or not sim.timeline.matches(f.id,c.scope): continue
			if c.kind=="disable": cancelled=true
			if c.kind in ["freeze","root"]: f.speed=0.0
		if cancelled: flights.erase(key);continue
		# Unrelated wakes must preserve the original time and queue order, even at impact.
		var due := at + ceili(f.remaining) if f.speed > 0 else -1
		if due == f.due: continue
		f.due = due
		serial += 1
		f.token = serial
		if due >= 0:
			sim.queue.schedule(due, "equipment_flight", {"key":key, "token":f.token})

func flight_event(payload: Dictionary, at: int) -> bool:
	if not flights.has(payload.key) or flights[payload.key].token != payload.token: return false
	var f: Dictionary = flights[payload.key]
	flights.erase(payload.key)
	if f.owner.hp > 0 and f.target.hp > 0:
		sim.t01.attack_item(f.owner, f.target, f.item, f.attack, at, f.source)
	return true
