extends RefCounted
## Only active, repeatable field encounters can be resolved without a battle scene.
const REQUIRED_WINS := 3
const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")

static func status(state: MapLoadoutState, events: MapEventState, point_id: String) -> Dictionary:
	if events.phase != "encounter" or events.active_id.is_empty(): return {}
	if state.map_location.get("point_id", "") != point_id or events.registry.by_point.get(point_id) != events.active_id: return {}
	var event := events.resolved_event(events.active_id)
	if event.get("type") != "encounter" or event.get("pending_enemy", false) or event.get("direct_story_battle", false): return {}
	if event.get("point_id") != point_id or not event.has("respawn_days") or not events.target_available(point_id): return {}
	var active := events.active_event()
	if active.get("enemy_id") != event.enemy_id or active.get("presentation", {}).has("training_background"): return {}
	var today := WorldCalendar.current_day(state.calendar)
	if today < int(state.encounter_cooldowns.get(event.id, 0)): return {}
	var enemy := state.registry.get_enemy(event.enemy_id)
	if enemy.is_empty(): return {}
	var wins := BattleLoot.intimidation_wins(state.battle_rewards, event.enemy_id)
	var higher := BattleLoot.outranks_enemy(state, enemy)
	return {"wins": wins, "required": REQUIRED_WINS, "higher": higher, "available": higher and wins >= REQUIRED_WINS}

static func settle(state: MapLoadoutState, events: MapEventState, point_id: String, path: String, configured: Array = []) -> Dictionary:
	# Recheck the live encounter, rank, saved victories and cooldown on execution.
	if not status(state, events, point_id).get("available", false):
		return {"error": "当前不满足威压条件。"}
	var event := events.resolved_event(events.active_id)
	var today := WorldCalendar.current_day(state.calendar)
	var deadline := today + int(event.respawn_days)
	if not MapRespawnRules.valid_encounter_deadline(deadline, today): return {"error": "怪物重生间隔无效。"}
	var receipt := "intimidation.%s.%d" % [event.id, deadline]
	if state.battle_rewards.has(receipt): return {"error": "本次威压已结算。"}
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return {"error": prepared.error}
	var next: MapLoadoutState = prepared.state
	var enemy := next.registry.get_enemy(event.enemy_id)
	next.encounter_cooldowns[event.id] = deadline
	next.battle_rewards[receipt] = {"enemy_id": event.enemy_id, "drops": []}
	var gains := BattleLoot.award_progression(next, enemy.get("progression_rewards", {}), BattleLoot.Victory.INTIMIDATION)
	var deployed := BattleLoot.Roster.battle_members(next.narrative, configured) if next.board.id != "base.board.bag" else []
	gains.companions = BattleLoot.award_companions(next, enemy.get("progression_rewards", {}), BattleLoot.Victory.INTIMIDATION, deployed)
	# No actual combat took place to certify a flawless kill or a special timed feat.
	MapLoadoutState.Achievements.record_battle(next, receipt, [enemy], false, 0)
	Patrol.record_victory(next, event.id)
	OldLampQuest.record_victory(next, event.id)
	var error := MapLoadoutStore.save(next, path)
	if not error.is_empty(): return {"error": error}
	events.resolve_encounter(event.id, "victory")
	return {"error": "", "snapshot": next.snapshot(), "gains": gains, "name": enemy.name}
