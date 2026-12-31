extends SceneTree

const SALAMANDER := "base.enemy.xiwenlingyuan"
const SPIDER := "base.enemy.yanfu_duzhu"
const BOOK := "base.cultivation_book.metal_01"
const Intimidation = preload("res://scripts/map/map_encounter_intimidation.gd")
const Q = preload("res://scripts/quests/mountain_side_quests.gd")
const Roster = Q.FoxReturn.Roster
var map

func _initialize() -> void:
	run.call_deferred()

func arrive(node: String, enemy: String, wins: int, enabled: bool) -> void:
	var point: String = map.definition.id + ".point." + node
	map.travel.current_node_id = point
	map.travel.mode = "idle"
	map.travel.node_arrived.emit(point)
	assert(map.encounter_dialog.visible and map.event_state.active_event().enemy_id == enemy)
	var dialog: MapEncounterDialog = map.encounter_dialog
	assert(dialog.intimidate_button.disabled != enabled and dialog.disabled_masks[2].visible != enabled)
	assert(dialog.intimidate_button.tooltip_text.contains("%d/3" % wins))
	assert(dialog.action_cards[2].tooltip_text == dialog.intimidate_button.tooltip_text)
	assert(dialog.intimidate_button.tooltip_text.contains("无掉落"))

func settle_battle() -> void:
	var event: Dictionary = map.event_state.active_event()
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = map.inventory_save_path
	game.player_snapshot = map.player_status.battle_snapshot()
	game.enemy_id = event.enemy_id
	root.add_child(game)
	game.set_process(false)
	assert(game.startup_error.is_empty())
	var flow = load("res://scripts/map/map_battle_return.gd").new()
	flow.manager = game
	flow.player_status = map.player_status
	flow.events = map.event_state
	flow.event_id = event.id
	flow.save_path = map.inventory_save_path
	game.add_child(flow)
	game.start_battle()
	assert(not flow._award_victory().is_empty())
	game.simulation._finish("victory", 0)
	flow._record_result()
	assert(flow.reward_error.is_empty() and flow._recorded)
	var settled := game._durable_snapshot.duplicate(true)
	assert(flow._award_victory().is_empty() and game._durable_snapshot == settled)
	assert(map.resume_after_battle(settled).is_empty())
	assert(MapLoadoutStore.load_into(map.loadout, map.inventory_save_path).is_empty())
	game.free()

func open_map(id: String) -> void:
	MapEventState.begin_session()
	map = load("res://scenes/maps/%s.tscn" % id).instantiate()
	map.inventory_save_path = "user://test-intimidation-settlement-%d.json" % Time.get_ticks_usec()
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	map.set_process(false)
	for frame in 4: await process_frame
	assert(map.startup_error.is_empty())

func test_promotion() -> void:
	var growth := CultivationGrowth.initial(1)
	growth.layer = 3
	growth.progress = CultivationGrowth.target(growth) - 1
	var snapshot: Dictionary = map.loadout.snapshot()
	snapshot.growth = growth
	snapshot.quests[Q.FOX].accepted_location = Q.data.quests[Q.FOX].accepted_location
	snapshot.quests[Q.FOX].done = Q.FoxReturn.STEPS.duplicate()
	Roster.recruit(snapshot.narrative, Roster.FOX)
	snapshot.battle_rewards = {"old": {"enemy_id": SALAMANDER, "drops": [], "intimidation_win": false}}
	assert(map.loadout.restore(snapshot).is_empty())
	var board: Dictionary = RiverQuest.data.scenes.gift_board.reward
	assert(map.loadout.add_reward(board).is_empty() and map.loadout.select_board(board.item_id).is_empty())
	map.player_status.apply_growth(map.loadout.growth)
	assert(MapLoadoutStore.save(map.loadout, map.inventory_save_path).is_empty())
	arrive("n07", SALAMANDER, 1, false)
	settle_battle()
	assert(map.loadout.growth.layer == 4)
	arrive("n22", SALAMANDER, 2, false)
	settle_battle()
	arrive("n24", SALAMANDER, 3, true)
	var state: MapLoadoutState = map.loadout
	var before := state.snapshot()
	assert(before.companion_growth[Roster.FOX].progress == 4400)
	var event := str(map.event_state.active_id)
	var dialog: MapEncounterDialog = map.encounter_dialog
	dialog.activate_action(2)
	assert(dialog.selected_index == 2 and state.snapshot() == before)
	# Eligibility must be checked again even if a stale dialog still looks enabled.
	state.growth.layer = 3
	dialog.activate_action(2)
	assert(dialog.visible and map.event_state.is_active() and not state.encounter_cooldowns.has(event))
	state.growth.layer = 4
	var path: String = map.inventory_save_path
	map.inventory_save_path = "user://missing-intimidation-dir/blocked.json"
	dialog.activate_action(2)
	assert(state.snapshot() == before and not map.event_state.completed.has(event))
	assert(dialog.visible and not dialog.intimidate_button.disabled and not dialog.error_label.text.is_empty())
	map.inventory_save_path = path
	dialog.activate_action(2)
	assert(not dialog.visible and not map.event_state.is_active() and not map.travel.paused)
	assert(state.growth.progress == before.growth.progress + 1100 and state.growth.experience == before.growth.experience + 4)
	assert(state.companion_growth[Roster.FOX].progress == 5500 and "小狐狸" in map.status_header._save_notice.text)
	assert(state.snapshot().owned_units == before.owned_units and state.battle_rewards.size() == 4)
	assert(state.achievements.counters.kills == before.achievements.counters.kills + 1)
	assert(state.achievements.counters.flawless_kills == before.achievements.counters.flawless_kills)
	assert(state.map_location == before.map_location and state.map_location.point_id == map.travel.current_node_id)
	assert(state.encounter_cooldowns[event] == WorldCalendar.current_day(state.calendar) + 20)
	assert(map.event_state.completed.has(event) and map.player_status.experience == state.growth.experience)
	var committed := state.snapshot()
	dialog.intimidate_requested.emit()
	assert(state.snapshot() == committed)
	assert(MapLoadoutStore.load_into(state, path).is_empty())
	assert(state.growth == committed.growth and state.battle_rewards == committed.battle_rewards)
	assert(state.companion_growth == committed.companion_growth)
	assert(WorldCalendar.advance(state.calendar, 19, "test").is_empty())
	map._sync_calendar(false)
	assert(not map.event_state.target_available(map.travel.current_node_id))
	assert(WorldCalendar.advance(state.calendar, 1, "test").is_empty())
	map._sync_calendar(false)
	assert(map.event_state.target_available(map.travel.current_node_id))
	arrive("n24", SALAMANDER, 4, true)
	map._retreat_encounter()

func test_guardian() -> void:
	var state: MapLoadoutState = map.loadout
	var snapshot := state.snapshot()
	snapshot.growth.layer = 7
	snapshot.growth.progress = 0
	for i in 3:
		snapshot.battle_rewards["guard_%d" % i] = {"enemy_id": "base.enemy.yanbilingyuan_shouxue", "drops": []}
	assert(state.restore(snapshot).is_empty())
	arrive("n30", "base.enemy.yanbilingyuan_huguo", 3, true)
	var point: String = map.travel.current_node_id
	var event: Dictionary = map.event_state.active_event()
	map.encounter_dialog.activate_action(2)
	map.encounter_dialog.activate_action(2)
	assert(not map.event_state.is_active() and state.snapshot().owned_units == snapshot.owned_units)
	assert(not state.achievements.sets.quick_ape.has("base.enemy.yanbilingyuan"))
	assert(map.event_state.resolved_event(event.id).get("harvest_source_event_id") == event.id)
	assert(map.event_state.target_available(point))

func test_mortal_history() -> void:
	var state: MapLoadoutState = map.loadout
	var snapshot := state.snapshot()
	snapshot.growth = CultivationGrowth.initial(0)
	snapshot.board_id = "base.board.bag"
	snapshot.placements = []
	snapshot.learning = CultivationKnowledge.new().snapshot()
	snapshot.battle_rewards = {}
	for i in 3:
		snapshot.battle_rewards[str(i)] = {"enemy_id": SPIDER, "drops": []}
	snapshot.battle_rewards["other"] = {"enemy_id": "base.enemy.huiyi_fu", "drops": []}
	var restore_error := state.restore(snapshot)
	assert(restore_error.is_empty(), restore_error)
	arrive("n05", SPIDER, 3, false)
	assert(not Intimidation.settle(state, map.event_state, map.travel.current_node_id, "").error.is_empty())
	map._retreat_encounter()
	CultivationGrowth.advance_realm(state.growth)
	var joined := state.snapshot()
	joined.quests[Q.FOX].accepted_location = Q.data.quests[Q.FOX].accepted_location
	joined.quests[Q.FOX].done = Q.FoxReturn.STEPS.duplicate()
	Roster.recruit(joined.narrative, Roster.FOX)
	assert(state.restore(joined).is_empty())
	assert(state.knowledge.admit(state.registry.library, BOOK))
	assert(MapLoadoutStore.set_primary_book(state, BOOK, map.inventory_save_path).is_empty())
	var previous_exp := int(state.growth.experience)
	var units: Dictionary = state.snapshot().owned_units
	for node in ["n05", "n23"]:
		arrive(node, SPIDER, 3 if node == "n05" else 4, true)
		var dialog: MapEncounterDialog = map.encounter_dialog
		dialog.activate_action(2)
		dialog.activate_action(2)
		assert(not dialog.visible and state.snapshot().owned_units == units)
		assert(MapLoadoutStore.load_into(state, map.inventory_save_path).is_empty())
		if node == "n05":
			assert(state.growth.experience == previous_exp + 2 and state.achievements.experience_remainder == 5000)
	assert(state.growth.progress == 500 and state.growth.experience == previous_exp + 5)
	assert(state.achievements.experience_remainder == 0 and state.knowledge.practice_value(BOOK) == 5.0)
	assert(BattleLoot.intimidation_wins(state.battle_rewards, SPIDER) == 5)
	assert(state.companion_growth[Roster.FOX].progress == 0, "The initial bag cannot deploy a companion for intimidation")

func close_map() -> void:
	var path: String = map.inventory_save_path
	map.free()
	MapLoadoutStore.SaveMetadata.stop()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for frame in 4: await process_frame

func run() -> void:
	create_timer(60).timeout.connect(func(): quit(2))
	await open_map("diecuifeng")
	test_promotion()
	test_guardian()
	await close_map()
	await open_map("wumingjiuci")
	test_mortal_history()
	await close_map()
	print("INTIMIDATION SETTLEMENT passed: legacy wins, promotion, atomic retry, half rewards, no drops, respawn")
	quit()
