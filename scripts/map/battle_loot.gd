class_name BattleLoot
extends RefCounted

enum Victory { BATTLE, TRAINING, INTIMIDATION }

const ENEMY_PHASES := {"初期": 0, "中期": 1, "后期": 2, "圆满": 3, "大圆满": 3}

static func outranks_enemy(state: MapLoadoutState, enemy: Dictionary) -> bool:
	if state.growth.is_empty() or not enemy.has("cultivation_rank"): return false
	var rank := state.registry.get_cultivation(enemy.cultivation_rank)
	if rank.is_empty(): return false
	var realm := int(state.growth.realm)
	if realm != int(rank.order): return realm > int(rank.order)
	var enemy_phase: int = ENEMY_PHASES.get(enemy.get("cultivation_stage", ""), -1)
	return realm > 0 and enemy_phase >= 0 and CultivationGrowth.phase_index(int(state.growth.layer)) > enemy_phase

static func intimidation_wins(receipts: Dictionary, enemy_id: String) -> int:
	var species := MapLoadoutState.Achievements.enemy_species(enemy_id)
	var total := 0
	for receipt: Dictionary in receipts.values():
		# Old receipts may lack the former victory-time eligibility flag or have it set to false.
		if MapLoadoutState.Achievements.enemy_species(receipt.enemy_id) == species:
			total += 1
	return total

# The caller owns the uncommitted candidate. Practice follows actual credited
# cultivation, including the smaller reward and any cap on the current realm.
static func award_progression(state: MapLoadoutState, rewards: Dictionary, kind: Victory) -> Dictionary:
	var half_reward := kind == Victory.INTIMIDATION
	var amount: int
	if kind == Victory.TRAINING:
		amount = CultivationGrowth.cents(QinglanDepartureQuest.training_reward("victory", 0, 1))
	else:
		var base := float(rewards.get("cultivation", 0)) * (0.5 if half_reward else 1.0)
		amount = MapLoadoutState.Achievements.cultivation(state, CultivationGrowth.cents(base))
	var credited := CultivationGrowth.award(state.growth, amount)
	if kind != Victory.TRAINING and credited < amount: state.achievements.cultivation_remainder = 0
	var practice := 0
	var primary := state.knowledge.primary_book_id
	if credited > 0 and not primary.is_empty():
		practice = CultivationGrowth.award_book(state.growth, state.registry.library, state.knowledge, primary, credited)
	var experience := MapLoadoutState.Achievements.experience(state, int(rewards.get("experience", 0)), half_reward)
	return {"cultivation": credited, "practice": practice, "experience": CultivationGrowth.award_experience(state.growth, experience)}

# Pure reward selection. Caller owns randomness and persists inventory plus
# receipt together; retries must reuse the same battle ID and sampled rolls.
static func candidate(state: MapLoadoutState, enemy: Dictionary, battle_id: String, rolls: Array, remaining_items: Array = []) -> Dictionary:
	var snapshot := state.snapshot()
	var receipts: Dictionary = snapshot.get("battle_rewards", {})
	if receipts.has(battle_id): return {"error": "", "snapshot": snapshot, "drops": receipts[battle_id].drops}
	if battle_id.is_empty() or rolls.size() != enemy.get("loot", []).size(): return {"error": "掉落判定参数无效。"}
	var first := true
	for receipt: Dictionary in receipts.values():
		if receipt.enemy_id == enemy.id: first = false
	var drops: Array[String] = []
	var index := 0
	for row: Dictionary in enemy.get("loot", []):
		if not state.records.has(row.item_id) or state.records[row.item_id].category != "beast": return {"error": "未知的掉落材料。"}
		var value: Variant = rolls[index]
		if not (value is float or value is int) or not is_finite(value) or value < 0 or value >= 1: return {"error": "掉落随机数无效。"}
		var available: bool = not row.has("requires_remaining_item") or row.requires_remaining_item in remaining_items
		if available and (first and row.get("first_victory_guaranteed", false) or value < row.chance):
			drops.append(row.item_id)
			snapshot.owned_units["loot.%s.%d" % [battle_id, index]] = row.item_id
		index += 1
	receipts[battle_id] = {"enemy_id": enemy.id, "drops": drops}
	snapshot.battle_rewards = receipts
	return {"error": "", "snapshot": snapshot, "drops": drops}

static func validate_receipts(raw: Variant, records: Dictionary, registry: ContentRegistry) -> bool:
	if not raw is Dictionary: return false
	for key: Variant in raw:
		if not key is String or key.is_empty() or not raw[key] is Dictionary: return false
		var receipt: Dictionary = raw[key]
		if not receipt.get("enemy_id") is String or registry.get_enemy(receipt.enemy_id).is_empty() or not receipt.get("drops") is Array: return false
		if not receipt.get("intimidation_win", false) is bool: return false
		var seen := {}
		for item_id: Variant in receipt.drops:
			if not item_id is String or not records.has(item_id) or records[item_id].category != "beast" or seen.has(item_id): return false
			seen[item_id] = true
	return true
