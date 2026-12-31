class_name MapBattleReturn
extends Node

# Scene orchestration only. The simulation owns the result; the map event state
# owns whether this encounter is alive. Reward receipts persist separately from
# the test-only runtime enemy respawn state, in the inventory's atomic save.
const Ali = preload("res://scripts/quests/ali_spring_quest.gd")
const MapScene = preload("res://scripts/map/map_scene_loader.gd")
var manager: GameManager
var player_status: MapPlayerStatus
var _final_resources := {}
var _landing_saved := false
var _progression_recorded := false
var events: MapEventState
var event_id := ""
var training := false
var map_scene_path := ""
var point_id := ""
var retreat_point_id := ""
var facing := ""
var save_path := ""
var retained_map: Control
var _recorded := false
var _returning := false
var _battle_id := Crypto.new().generate_random_bytes(16).hex_encode()
var _loot_rolls: Array = []
var reward_error := ""
var _starting_layer := 0

func _ready() -> void:
	if player_status != null:
		_starting_layer = int(player_status.growth.get("layer", 0))
	manager.presentation_events.connect(_on_battle_events)

func _on_battle_events(batch: Array[Dictionary]) -> void:
	if not _recorded and batch.any(func(event: Dictionary): return event.kind == "finished"):
		_record_result()

func _story_battle() -> bool:
	return event_id in [Ali.BATTLE, QinglanDepartureQuest.data.battle.id, DeerRestQuest.data.battle.id, MerchantRoadQuest.data.battle.id]

func _entry_error() -> String:
	if events == null or events.registry == null or manager.enemies.is_empty():
		return "缺少战斗遭遇记录。"
	var event: Dictionary = events.registry.events.get(event_id, {})
	if event.get("id") != event_id or event.get("type") != "encounter" or not event.get("enabled", true) or event.get("pending_enemy", false):
		return "战斗遭遇不存在或未启用。"
	var point: String = event.get("point_id", "")
	if point.is_empty() or (not point_id.is_empty() and point_id != point):
		return "战斗地点与遭遇记录不一致。"
	# A live map always owns the active encounter. Standalone battles may
	# have only a registered encounter, without a map or an open dialog.
	if is_instance_valid(retained_map):
		if events != retained_map.event_state or point_id != point or retained_map.travel.current_node_id != point:
			return "战斗与当前地图地点不一致。"
	if is_instance_valid(retained_map) or events.is_active() or not events.phase.is_empty():
		if events.active_id != event_id or events.phase != "encounter":
			return "当前遭遇与战斗记录不一致。"
	if manager.free_practice != training or (training and event_id != QinglanDepartureQuest.data.battle.id):
		return "练功模式与战斗记录不一致。"
	var sequence: Variant = event.get("enemy_sequence", [event.get("enemy_id")])
	if not sequence is Array or sequence.is_empty() or not event.has("enemy_id") or sequence[0] != event.enemy_id:
		return "遭遇敌人轮换记录无效。"
	if _story_battle():
		# The initial trial is entered by the quest, before the ordinary
		# post-prologue practice gate at the same point becomes available.
		if not events.is_active(): return "当前剧情战斗未开启。"
		var issue := events.registry.story_entry_error(event_id, events.active_event())
		if not issue.is_empty(): return issue
	elif events.registry.by_point.get(point) != event_id or not events.target_available(point):
		return "战斗地点未登记该遭遇或当前不可用。"
	var resolved := events.resolved_event(event_id)
	var enemy_id: String = manager.enemies[0].definition.id
	if resolved.get("type") != "encounter" or resolved.get("enemy_id") != enemy_id:
		return "战斗对手与当前遭遇不一致。"
	if events.is_active():
		var active := events.active_event()
		if active.get("id") != event_id or active.get("point_id") != point or active.get("enemy_id") != enemy_id:
			return "战斗对手或地点与开战时不一致。"
	if event_id==Ali.BATTLE and (manager._durable_loadout==null or not Ali.battle_ready(manager._durable_loadout)):
		return "潭影木虬只在返程途中迎战。"
	if event_id == QinglanDepartureQuest.data.battle.id:
		var state := manager._durable_loadout
		if state == null or not QinglanDepartureQuest.can_start_trial(state) or training != QinglanDepartureQuest.training_ready(state):
			return "木傀考核或练功资格不符。"
		var limit := 0 if training else 60_000_000
		if manager.simulation.time_limit_usec != limit or (not training and manager.simulation.state.finished_at_usec > limit):
			return "木傀考核时限无效。"
	return ""

func _capture_resources() -> void:
	if _final_resources.is_empty() and player_status != null:
		_final_resources = player_status.preview_battle_resources(manager.party[0], manager.simulation.state.finish_reason == "defeat")

func _write_resources(growth: Dictionary) -> void:
	if growth.is_empty() or _final_resources.is_empty(): return
	for key: String in _final_resources.resources:
		growth.resources[key] = CultivationGrowth.cents(_final_resources.resources[key])

func _close_encounter() -> String:
	if _story_battle():
		# Quest battles must not pollute ordinary encounter session records.
		_recorded = events.active_id == event_id and events.cancel_encounter()
	else:
		_recorded = events.resolve_encounter(event_id, manager.simulation.state.result)
	return "" if _recorded else "无法结束当前遭遇。"

func _record_result() -> void:
	if _recorded or manager.simulation == null or not manager.simulation.state.is_finished(): return
	_capture_resources()
	var state := manager.simulation.state
	if state.result == "victory":
		reward_error = _award_victory()
		if reward_error.is_empty() and not _progression_recorded:
			if player_status != null:
				player_status.apply_battle_result(_final_resources, manager._durable_snapshot)
				if manager._durable_snapshot.get("growth", {}).is_empty():
					player_status.cultivation_bonus_percent = manager._durable_loadout.cultivation_bonus_percent()
					player_status.award_progression(manager.enemies[0].definition.get("progression_rewards", {}))
			_progression_recorded = true
	elif training and state.finish_reason == "retreat":
		reward_error = _award_training_retreat()
	else:
		reward_error = _entry_error()
		if reward_error.is_empty() and event_id == QinglanDepartureQuest.data.battle.id and state.finish_reason == "timeout":
			manager.loot_summary = QinglanDepartureQuest.data.trial_rules.replay_timeout_summary if _trial_replay() else QinglanDepartureQuest.data.trial_rules.timeout_summary
	# With no award transaction, the landing save owns both resources and closure.
	if reward_error.is_empty() and _progression_recorded:
		reward_error = _close_encounter()
	manager.loot_error = reward_error
	if not reward_error.is_empty():
		manager.loot_summary = reward_error + " 点击离开重试。"

func _sync_gained_storage(state: MapLoadoutState) -> void:
	for entry: Dictionary in state.storage.entries():
		var gained: Array = entry.units.filter(func(unit: Dictionary): return not manager._durable_snapshot.owned_units.has(unit.id))
		if not gained.is_empty():
			manager.storage.put({"instance_id": gained[0].id, "item_id": entry.item_id, "units": gained})

func _trial_replay() -> bool:
	return manager._durable_loadout!=null and "trial_passed" in QinglanDepartureQuest.story(manager._durable_loadout).done

func _training_reward_summary(credited_cents: int) -> String:
	var amount := ("%.2f" % (credited_cents / 100.0)).rstrip("0").trim_suffix(".")
	return "本次练功获得修为 %s 点。" % amount

func _award_training_retreat() -> String:
	if not training or manager.simulation == null or not manager.simulation.state.is_finished() or manager.simulation.state.finish_reason != "retreat":
		return "仅练功撤退后可结算修为。"
	if _progression_recorded: return ""
	var issue := _entry_error()
	if not issue.is_empty(): return issue
	_capture_resources()
	manager.loot_practice_caption = ""
	var dummy := manager.enemies[0]
	var points := QinglanDepartureQuest.training_reward("retreat",dummy.hp,dummy.maximum("hp"))
	if points==0:
		manager.loot_summary = _training_reward_summary(0)
		return ""
	if not manager.persist_consumption(): return "消耗记录保存失败。"
	var prepared := MapLoadoutStore.candidate_from_snapshot(manager._durable_loadout, manager._durable_snapshot)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	_write_resources(next.growth)
	var credited := CultivationGrowth.award(next.growth,CultivationGrowth.cents(points))
	var book_practice := 0
	if credited > 0 and not next.knowledge.primary_book_id.is_empty():
		var primary := next.knowledge.primary_book_id
		book_practice = CultivationGrowth.award_book(next.growth, next.registry.library, next.knowledge, primary, credited)
	var error := MapLoadoutStore.save(next,save_path)
	if not error.is_empty(): return error
	_sync_gained_storage(next)
	manager._durable_snapshot = next.snapshot()
	_progression_recorded = true
	if player_status != null: player_status.apply_battle_result(_final_resources, manager._durable_snapshot)
	if book_practice > 0:
		var book_name: String = next.registry.library.books[next.knowledge.primary_book_id].name
		manager.loot_practice_caption = "《%s》修炼度 +%s" % [book_name, CultivationGrowth.display(book_practice / 100.0)]
	manager.loot_summary = _training_reward_summary(credited)
	return ""

func _award_victory() -> String:
	if manager.simulation == null or not manager.simulation.state.is_finished() or manager.simulation.state.result != "victory":
		return "仅战斗胜利后可结算掉落。"
	if _recorded and manager._durable_snapshot.get("battle_rewards", {}).has(_battle_id): return ""
	var issue := _entry_error()
	if not issue.is_empty(): return issue
	_capture_resources()
	var enemy: Dictionary = manager.enemies[0].definition
	if manager._durable_loadout == null: return "缺少战利品库存。"
	if not manager.persist_consumption(): return "消耗记录保存失败。"
	if _loot_rolls.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for row in enemy.get("loot",[]): _loot_rolls.append(float(rng.randi()) / 4294967296.0)
	var committed := MapLoadoutStore.candidate_from_snapshot(manager._durable_loadout, manager._durable_snapshot)
	if not committed.error.is_empty(): return committed.error
	var state: MapLoadoutState = committed.state
	# The receipt covers progression and achievements as well as physical loot.
	if state.battle_rewards.has(_battle_id): return ""
	var remaining_items: Array = manager.enemies[0].inventory.get_instances().map(func(entry: Dictionary): return entry.item_id)
	var prepared := BattleLoot.candidate(state, enemy, _battle_id, _loot_rolls, remaining_items)
	if not prepared.error.is_empty(): return prepared.error
	# Victory loot may overflow the bag; map travel then disables running.
	# Never block the result screen or discard earned drops because the bag is full.
	var error := state.restore(prepared.snapshot)
	var book_practice := 0
	var training_credited := 0
	var companion_caption := ""
	var kind := BattleLoot.Victory.TRAINING if training else BattleLoot.Victory.BATTLE
	var respawn_days := int(events.registry.events[event_id].get("respawn_days",0))
	if error.is_empty() and respawn_days>0:
		# Defeat deadline and loot receipt commit together; battle seconds cost no days.
		var today := WorldCalendar.current_day(state.calendar)
		var deadline := today + respawn_days
		if not MapRespawnRules.valid_encounter_deadline(deadline, today): return "怪物重生间隔无效。"
		state.encounter_cooldowns[event_id] = deadline
	if error.is_empty() and not state.growth.is_empty() and player_status!=null:
		_write_resources(state.growth)
		var gains := BattleLoot.award_progression(state, enemy.get("progression_rewards", {}), kind)
		book_practice = gains.practice
		if training: training_credited = gains.cultivation
	if error.is_empty():
		var deployed: Array = manager.simulation.state.companions[0].map(func(member): return member.id)
		companion_caption = BattleLoot.award_companions(state, enemy.get("progression_rewards", {}), kind, deployed)
		MapLoadoutState.Achievements.record_battle(state,_battle_id,manager.enemies.map(func(member): return member.definition),manager.party[0].combat_hp_loss==0,manager.simulation.state.finished_at_usec)
		MapLoadoutState.Achievements.record_ape_victory(state, manager.enemies[0])
		MerchantRoadQuest.record_victory(state,event_id)
		preload("res://scripts/quests/monthly_patrol_quest.gd").record_victory(state,event_id)
		DeerRestQuest.record_victory(state,event_id)
		OldLampQuest.record_victory(state,event_id)
		QinglanDepartureQuest.record_victory(state,event_id,manager.simulation.state.finished_at_usec)
		if event_id==Ali.BATTLE: error = Ali.settle(state,"victory","victory")
		if error.is_empty(): error = MapLoadoutStore.save(state, save_path)
	if not error.is_empty(): return error
	# Publish ownership only after the inventory and first-victory receipt save.
	_sync_gained_storage(state)
	manager._durable_snapshot = state.snapshot()
	manager.loot_companion_caption = companion_caption
	manager.loot_practice_caption = ""
	if book_practice > 0:
		var book_name: String = state.registry.library.books[state.knowledge.primary_book_id].name
		manager.loot_practice_caption = "《%s》修炼度 +%s" % [book_name, CultivationGrowth.display(book_practice / 100.0)]
	manager.loot_item_ids.assign(prepared.drops)
	var names: PackedStringArray = []
	for item_id: String in prepared.drops: names.append(manager.registry.get_item(item_id).display_name + " ×1")
	manager.loot_summary = "获得材料：\n" + "\n".join(names) if not names.is_empty() else "本次未掉落材料。"
	if event_id==Ali.BATTLE and not names.is_empty():
		manager.loot_summary = "从岸边的旧蜕中拾得：\n"+"\n".join(names)
	elif training:
		manager.loot_summary = _training_reward_summary(training_credited)
	elif event_id==QinglanDepartureQuest.data.battle.id:
		manager.loot_summary = QinglanDepartureQuest.data.trial_rules.replay_victory_summary if _trial_replay() else "木傀考核通过。返回台边，与执事交谈。"
	if state.storage_blocks_running(): manager.loot_summary += "\n储物袋已超容量，地图上暂时只能行走。"
	return ""

func _save_landing(preparing: bool, landing_point: String) -> String:
	if preparing:
		if not manager.allow_retreat: return "此战无法撤退。"
		var issue := _entry_error()
		if not issue.is_empty(): return issue
	else:
		if not manager.simulation.state.is_finished(): return "战斗尚未结束。"
		_record_result()
		if not reward_error.is_empty(): return reward_error
	if not manager.persist_consumption():
		return "消耗记录保存失败，请重试。"
	var next: MapLoadoutState
	if manager._durable_loadout != null:
		var prepared := MapLoadoutStore.candidate_from_snapshot(manager._durable_loadout, manager._durable_snapshot)
		if not prepared.error.is_empty(): return prepared.error
		next = prepared.state
		if preparing:
			manager.capture_preparation_resources(next.growth)
		elif not _progression_recorded:
			_write_resources(next.growth)
		if event_id==Ali.BATTLE and not _progression_recorded:
			var issue := Ali.settle(next, manager.simulation.state.result, manager.simulation.state.finish_reason)
			if not issue.is_empty(): return issue
		next.set_map_location(point_id.get_slice(".point.",0),landing_point)
		if manager.simulation.state.finish_reason=="timeout":
			QinglanDepartureQuest.record_timeout(next,event_id)
		next.visit_map_point(point_id.get_slice(".point.",0),landing_point)
		if landing_point!=point_id: next.map_previous_location.clear()
		var save_error := MapLoadoutStore.save(next,save_path)
		if not save_error.is_empty(): return save_error
		manager._durable_snapshot = next.snapshot()
	if preparing:
		if events.is_active() and not events.cancel_encounter(): return "无法结束当前遭遇。"
	elif not _recorded:
		var issue := _close_encounter()
		if not issue.is_empty(): return issue
		if player_status != null and not is_instance_valid(retained_map):
			player_status.apply_battle_result(_final_resources, manager._durable_snapshot)
	if next != null and event_id!=Ali.BATTLE:
		preload("res://scripts/entry/save_checkpoints.gd").after_action(next,save_path,"battle_return")
	return ""

func _after_return(destination: Control) -> void:
	if not _progression_recorded or training or _story_battle(): return
	if not MountainSideQuests.FoxReturn.won_with_slash(manager.simulation.state): return
	# Arrival controllers get the first frame. This beat cannot displace a quest.
	destination.mountain_side_controller.call_deferred("try_first_slash", point_id)

func return_to_map() -> String:
	if _returning:
		return ""
	if manager.simulation == null:
		return "战斗尚未结束。"
	var preparing := manager.simulation.state.phase == GameState.Phase.PREPARATION
	var landing_point := point_id
	if manager.simulation.state.result != "victory" and not retreat_point_id.is_empty():
		landing_point = retreat_point_id
	if not _landing_saved:
		var error := _save_landing(preparing, landing_point)
		if not error.is_empty(): return error
		_landing_saved = true
	if is_instance_valid(retained_map):
		var restore_error: String = retained_map.resume_after_battle(manager._durable_snapshot)
		if not restore_error.is_empty(): return restore_error
		_returning = true
		var battle := get_parent()
		var ui := battle.get_node("MainUI")
		if _progression_recorded: retained_map.present_layer_gain(_starting_layer)
		await MapPresentation.change_battle_scene(battle, retained_map, ui, retained_map, false, ui.game_audio)
		_after_return(retained_map)
		retained_map = null
		if is_instance_valid(battle): battle.queue_free()
		return ""
	var scene := load(map_scene_path) as PackedScene
	var destination = MapScene.instantiate_map(scene, point_id.get_slice(".point.", 0))
	if destination == null:
		return "原地图暂时无法载入，请重试。"
	if not MapScene.has_point(destination, landing_point):
		destination.free()
		return "返回地图的落点无效，请重试。"
	_returning = true
	destination.player_status = player_status
	if not manager._durable_snapshot.is_empty():
		destination.startup_appearance = MapPlayer.appearance_hint(manager._durable_snapshot)
	# Rebuild authoritative map state now; unopened inventory/technique/event
	# views use the same on-demand construction as a normal saved-game entry.
	destination.defer_optional_views = true
	destination.defer_map_music = true
	destination.defer_location_save = true
	destination.hide()
	destination.process_mode = Node.PROCESS_MODE_DISABLED
	destination.inventory_save_path = save_path
	destination.arrival_point_id = landing_point
	destination.arrival_facing = facing
	get_tree().root.add_child(destination)
	if not destination.startup_error.is_empty():
		destination.queue_free()
		_returning = false
		return "返回地图失败，请重试。"
	var battle := get_parent()
	var ui := battle.get_node("MainUI")
	if _progression_recorded: destination.present_layer_gain(_starting_layer)
	await MapPresentation.change_battle_scene(battle, destination, ui, destination, false, ui.game_audio)
	_after_return(destination)
	if is_instance_valid(battle): battle.queue_free()
	return ""

func _exit_tree() -> void:
	# If the battle is abandoned by a scene replacement, its hidden map has no
	# future owner. Never delete the map that has just become current again.
	var tree := get_tree() if is_inside_tree() else null
	if is_instance_valid(retained_map) and (tree == null or tree.current_scene != retained_map):
		retained_map.queue_free()
	retained_map = null
