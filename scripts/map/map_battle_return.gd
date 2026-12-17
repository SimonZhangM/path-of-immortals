class_name MapBattleReturn
extends Node

# Scene orchestration only. The simulation owns the result; the map event state
# owns whether this encounter is alive. Reward receipts persist separately from
# the test-only runtime enemy respawn state, in the inventory's atomic save.
var manager: GameManager
var player_status: MapPlayerStatus
var _resources_recorded := false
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

func _ready() -> void:
	manager.presentation_events.connect(_on_battle_events)

func _on_battle_events(batch: Array[Dictionary]) -> void:
	if not _recorded and batch.any(func(event: Dictionary): return event.kind == "finished"):
		_record_result()

func _record_result() -> void:
	if not _recorded and manager.simulation != null and manager.simulation.state.is_finished():
		# Capture the final resources once. Only an actual zero-HP defeat grants
		# one post-battle HP; withdrawal retains its actual surviving resources.
		if not _resources_recorded and player_status != null:
			var defeated := manager.simulation.state.finish_reason == "defeat" and manager.party[0].hp <= 0
			player_status.apply_battle_resources(manager.party[0],defeated)
			_resources_recorded = true
		if manager.simulation.state.result == "victory":
			reward_error = _award_victory()
			manager.loot_error = reward_error
			if not reward_error.is_empty():
				manager.loot_summary = reward_error + " 点击离开重试。"
				return
			if not _progression_recorded and player_status != null:
				if not manager._durable_snapshot.get("growth",{}).is_empty():
					player_status.achievements=manager._durable_snapshot.get("achievements",{})
					player_status.apply_growth(manager._durable_snapshot.growth)
				else:
					player_status.cultivation_bonus_percent = manager._durable_loadout.cultivation_bonus_percent()
					player_status.award_progression(manager.enemies[0].definition.get("progression_rewards", {}))
				_progression_recorded = true
		if training and not _progression_recorded and manager.simulation.state.finish_reason=="retreat":
			reward_error = _award_training_retreat()
			manager.loot_error = reward_error
			if not reward_error.is_empty():
				manager.loot_summary = reward_error + " 点击离开重试。"
				return
			_progression_recorded = true
		if event_id in [QinglanDepartureQuest.data.battle.id, DeerRestQuest.data.battle.id, MerchantRoadQuest.data.battle.id]:
			# Quest battles persist their own progress and must not pollute ordinary encounter session records.
			_recorded = events.active_id==event_id and events.cancel_encounter()
			if event_id==QinglanDepartureQuest.data.battle.id and manager.simulation.state.finish_reason=="timeout":
				manager.loot_summary = QinglanDepartureQuest.data.trial_rules.replay_timeout_summary if _trial_replay() else QinglanDepartureQuest.data.trial_rules.timeout_summary
		else:
			_recorded = events.resolve_encounter(event_id, manager.simulation.state.result)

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
	for key: String in player_status.resources: next.growth.resources[key]=CultivationGrowth.cents(player_status.resources[key])
	var credited := CultivationGrowth.award(next.growth,CultivationGrowth.cents(points))
	var book_practice := 0
	if credited > 0 and not next.knowledge.primary_book_id.is_empty():
		var primary := next.knowledge.primary_book_id
		var previous_level := next.knowledge.level(primary)
		book_practice = CultivationGrowth.award_book(next.growth, next.registry.library, next.knowledge, primary, credited)
		if next.knowledge.level(primary) > previous_level: next.sync_learned_spells(primary, previous_level)
	var error := MapLoadoutStore.save(next,save_path)
	if not error.is_empty(): return error
	_sync_gained_storage(next)
	manager._durable_snapshot = next.snapshot()
	player_status.apply_growth(next.growth)
	if book_practice > 0:
		var book_name: String = next.registry.library.books[next.knowledge.primary_book_id].name
		manager.loot_practice_caption = "《%s》修炼度 +%s" % [book_name, CultivationGrowth.display(book_practice / 100.0)]
	manager.loot_summary = _training_reward_summary(credited)
	return ""

func _award_victory() -> String:
	if manager.simulation == null or manager.simulation.state.result != "victory": return "仅战斗胜利后可结算掉落。"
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
	var respawn_days := int(events.registry.events[event_id].get("respawn_days",0))
	if error.is_empty() and respawn_days>0:
		# Defeat deadline and loot receipt commit together; battle seconds cost no days.
		# Clamp at MAX_DAY so victories near the calendar ceiling still settle cleanly.
		state.encounter_cooldowns[event_id] = mini(WorldCalendar.MAX_DAY, WorldCalendar.current_day(state.calendar)+respawn_days)
	if error.is_empty() and not state.growth.is_empty() and player_status!=null:
		for key: String in player_status.resources: state.growth.resources[key]=CultivationGrowth.cents(player_status.resources[key])
		var rewards: Dictionary=enemy.get("progression_rewards",{})
		var cultivation_reward := CultivationGrowth.cents(QinglanDepartureQuest.training_reward("victory",0,1)) if training else MapLoadoutState.Achievements.cultivation(state,CultivationGrowth.cents(float(rewards.get("cultivation",0))))
		var credited := CultivationGrowth.award(state.growth, cultivation_reward)
		if training: training_credited = credited
		elif credited < cultivation_reward: state.achievements.cultivation_remainder=0
		if credited > 0 and not state.knowledge.primary_book_id.is_empty():
			var primary := state.knowledge.primary_book_id
			var previous_level := state.knowledge.level(primary)
			book_practice = CultivationGrowth.award_book(state.growth, state.registry.library, state.knowledge, primary, credited)
			if state.knowledge.level(primary) > previous_level: state.sync_learned_spells(primary, previous_level)
		state.growth.experience=int(state.growth.get("experience",0))+MapLoadoutState.Achievements.experience(state,int(rewards.get("experience",0)))
	if error.is_empty():
		MapLoadoutState.Achievements.record_battle(state,_battle_id,manager.enemies.map(func(member): return member.definition),manager.party[0].combat_hp_loss==0,manager.simulation.state.finished_at_usec)
		MapLoadoutState.Achievements.record_ape_victory(state, manager.enemies[0])
		MerchantRoadQuest.record_victory(state,event_id)
		preload("res://scripts/quests/monthly_patrol_quest.gd").record_victory(state,event_id)
		DeerRestQuest.record_victory(state,event_id)
		QinglanDepartureQuest.record_victory(state,event_id,manager.simulation.state.finished_at_usec)
		error = MapLoadoutStore.save(state, save_path)
	if not error.is_empty(): return error
	# Publish ownership only after the inventory and first-victory receipt save.
	_sync_gained_storage(state)
	manager._durable_snapshot = state.snapshot()
	manager.loot_practice_caption = ""
	if book_practice > 0:
		var book_name: String = state.registry.library.books[state.knowledge.primary_book_id].name
		manager.loot_practice_caption = "《%s》修炼度 +%s" % [book_name, CultivationGrowth.display(book_practice / 100.0)]
	manager.loot_item_ids.assign(prepared.drops)
	var names: PackedStringArray = []
	for item_id: String in prepared.drops: names.append(manager.registry.get_item(item_id).display_name + " ×1")
	manager.loot_summary = "获得材料：\n" + "\n".join(names) if not names.is_empty() else "本次未掉落材料。"
	if training:
		manager.loot_summary = _training_reward_summary(training_credited)
	elif event_id==QinglanDepartureQuest.data.battle.id:
		manager.loot_summary = QinglanDepartureQuest.data.trial_rules.replay_victory_summary if _trial_replay() else "木傀考核通过。返回台边，与执事交谈。"
	if state.storage_blocks_running(): manager.loot_summary += "\n储物袋已超容量，地图上暂时只能行走。"
	return ""

func return_to_map() -> String:
	if _returning:
		return ""
	if manager.simulation == null:
		return "战斗尚未结束。"
	var preparing := manager.simulation.state.phase == GameState.Phase.PREPARATION
	if not preparing:
		if not manager.simulation.state.is_finished(): return "战斗尚未结束。"
		_record_result()
		if not reward_error.is_empty(): return reward_error
	if not manager.persist_consumption():
		return "消耗记录保存失败，请重试。"
	var landing_point := point_id
	if manager.simulation.state.result!="victory" and not retreat_point_id.is_empty():
		landing_point = retreat_point_id
	if manager._durable_loadout!=null:
		var prepared := MapLoadoutStore.candidate_from_snapshot(manager._durable_loadout, manager._durable_snapshot)
		if not prepared.error.is_empty(): return prepared.error
		var next: MapLoadoutState=prepared.state
		if preparing:
			manager.capture_preparation_resources(next.growth)
		elif manager.simulation.state.result!="victory" and player_status!=null and not next.growth.is_empty():
			for key: String in player_status.resources: next.growth.resources[key]=CultivationGrowth.cents(player_status.resources[key])
		next.set_map_location(point_id.get_slice(".point.",0),landing_point)
		if manager.simulation.state.finish_reason=="timeout":
			QinglanDepartureQuest.record_timeout(next,event_id)
		next.visit_map_point(point_id.get_slice(".point.",0),landing_point)
		if landing_point!=point_id: next.map_previous_location.clear()
		var save_error:=MapLoadoutStore.save(next,save_path)
		if not save_error.is_empty(): return save_error
		manager._durable_snapshot=next.snapshot()
		preload("res://scripts/entry/save_checkpoints.gd").after_action(next,save_path,"battle_return")
	if preparing and events.active_id == event_id:
		events.cancel_encounter()
	if is_instance_valid(retained_map):
		var restore_error: String = retained_map.resume_after_battle(manager._durable_snapshot)
		if not restore_error.is_empty(): return restore_error
		_returning = true
		var battle := get_parent()
		var ui := battle.get_node("MainUI")
		await MapPresentation.change_battle_scene(battle, retained_map, ui, retained_map, false, ui.game_audio)
		retained_map = null
		if is_instance_valid(battle): battle.queue_free()
		return ""
	var scene := load(map_scene_path) as PackedScene
	if scene == null:
		return "原地图暂时无法载入，请重试。"
	_returning = true
	var destination = scene.instantiate()
	destination.player_status = player_status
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
	await MapPresentation.change_battle_scene(battle, destination, ui, destination, false, ui.game_audio)
	if is_instance_valid(battle): battle.queue_free()
	return ""

func _exit_tree() -> void:
	# If the battle is abandoned by a scene replacement, its hidden map has no
	# future owner. Never delete the map that has just become current again.
	var tree := get_tree() if is_inside_tree() else null
	if is_instance_valid(retained_map) and (tree == null or tree.current_scene != retained_map):
		retained_map.queue_free()
	retained_map = null
