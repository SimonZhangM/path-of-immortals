class_name GameManager
extends Node

signal battle_restarted
signal battle_started
signal companions_changed
signal inventory_changed
signal adjustment_changed
signal selection_changed
signal feedback(message: String)
signal presentation_events(events: Array[Dictionary])
signal inventory_interaction(kind: String)
signal battle_review_requested
signal battle_exit_requested

const BATTLE_SETTLEMENT_USEC := 500_000
const Settings = preload("res://scripts/settings/game_settings.gd")
const CompanionRoster = preload("res://scripts/core/companion_roster.gd")
const ENEMY_ID := "base.enemy.huiji_shanlang"
const SWORD_INSTANCE := "run.item.001"
const ARMOR_INSTANCE := "run.item.002"
const PLAYER_ID := "base.character.chen_yu"
var initial_equipment: Array[Dictionary] = [] # Explicit, isolated preview/test setup only.
var initial_storage_ids: Array[String] = []
var registry := ContentRegistry.new()
var party: Array[PartyMemberState] = []
var enemies: Array[PartyMemberState] = []
var companions: Array[CompanionState] = []
var _followers: Array[CompanionState] = []
var enemy_companions: Array[CompanionState] = []
var _diagnostic_seed := 0
var _diagnostic_finished := false
var simulation: BattleSimulation
var startup_error: String = ""
var storage := SharedStorage.new()
var adjustment_open: bool = false
var selected_member_index: int = 0
var interaction_epoch: int = 0
var _placement_rng := RandomNumberGenerator.new()
# Seed generation belongs to the session boundary, never to the simulation clock.
static var _battle_seed_rng := RandomNumberGenerator.new()
static var _battle_seed_initialized := false
static var _last_battle_seed: int = -1
var battle_seed_override: int = -1 # Explicit deterministic fixtures; not a player setting.
var _durable_loadout: MapLoadoutState
var _durable_snapshot: Dictionary = {}
var _pending_consumption: Dictionary = {}
var consumption_save_error := ""
var player_snapshot: Dictionary = {}
@export var use_saved_loadout := false
@export var enemy_id := ENEMY_ID
@export var cultivation_preview := false
@export var preview_spell_id := "base.spell.metal_01"
@export var preview_branch := ""
var legacy_fixed_defense := false
var free_practice := false
var allow_retreat := true
var loot_summary := ""
var loot_item_ids: Array[String] = []
var loot_practice_caption := ""
var loot_companion_caption := ""
var loot_error := ""
@export var loadout_save_path := MapLoadoutStore.DEFAULT_PATH

func _ready() -> void:
	add_to_group("diagnostic_battle")
	if cultivation_preview and use_saved_loadout:
		startup_error = "功法预览不能使用正式存档。"
		set_process(false)
		return
	if not registry.load_base_content():
		startup_error = "\n".join(registry.errors)
	elif registry.get_enemy(enemy_id).is_empty():
		startup_error = "缺少战斗所需的敌人配置。"
	else:
		startup_error = registry.enemy_battle_error(enemy_id)
	for entry: Dictionary in initial_equipment:
		if registry.get_item(entry.item_id) == null:
			startup_error += "\n缺少预览装备配置：" + str(entry.item_id)
	for id in initial_storage_ids:
		if registry.get_item(id) == null:
			startup_error += "\n缺少储物袋物品配置：" + id
	if not startup_error.is_empty():
		DebugLogger.error(startup_error)
		set_process(false)
		return
	if use_saved_loadout and player_snapshot.is_empty():
		var current_player := MapPlayerStatus.new()
		var current_config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))
		startup_error = current_player.configure(registry, current_config)
		if not startup_error.is_empty():
			set_process(false)
			return
		player_snapshot = current_player.battle_snapshot()
	var definition: Dictionary = registry.get_character(PLAYER_ID) if player_snapshot.is_empty() else player_snapshot.get("character", {})
	var roster: Variant = player_snapshot.get("companion_ids", [])
	var leader_record := registry.get_character(definition.get("id", ""))
	if leader_record.is_empty() or leader_record.get("role") == "companion":
		startup_error = "缺少出战主角配置。"
	else:
		startup_error = MapPlayerStatus.companion_roster_error(registry, definition.id, roster)
	if not startup_error.is_empty():
		DebugLogger.error(startup_error)
		set_process(false)
		return
	var leader := PartyMemberState.new(definition, registry)
	if player_snapshot.get("growth", {}).has("layer"):
		leader.definition.cultivation_layer = int(player_snapshot.growth.layer)
	if player_snapshot.get("growth", {}).has("roots"):
		leader.roots = player_snapshot.growth.roots.duplicate()
	if not use_saved_loadout:
		for entry: Dictionary in initial_equipment:
			leader.inventory.add_item(entry.instance_id, entry.item_id, entry.cell)
	party.append(leader)
	var enemy := PartyMemberState.new(registry.get_enemy(enemy_id), registry)
	if enemy.definition.has("loadout"):
		enemy.equip_definition_loadout()
	enemies.append(enemy)
	if use_saved_loadout:
		loadout_save_path = MapLoadoutStore.session_path(loadout_save_path)
		var created := MapLoadoutStore.create_state(registry, registry.get_board(party[0].definition.board_layout))
		startup_error = created.error
		if startup_error.is_empty():
			var loadout: MapLoadoutState = created.state
			loadout.cultivation_rank_id = party[0].cultivation_rank_id
			startup_error = MapLoadoutStore.load_into(loadout, loadout_save_path, player_snapshot.get("growth", {}))
			if startup_error.is_empty():
				var adopted := MapLoadoutStore.adopt_session(loadout, loadout_save_path)
				startup_error = adopted.error
				if startup_error.is_empty(): loadout_save_path = adopted.path
			if startup_error.is_empty():
				_durable_loadout = loadout
				_durable_snapshot = loadout.snapshot()
				# Standalone battle entry also restores the saved portrait identity.
				party[0].definition.gender = loadout.narrative.identity.get("gender", party[0].definition.get("gender", "male"))
				party[0].inventory = loadout.inventory
				party[0].knowledge = loadout.knowledge
				party[0].test_spell_access = loadout.content_grants.get(MapLoadoutState.TEST_SPELL_GRANT, false)
				party[0].board = loadout.board
				if not loadout.growth.is_empty():
					party[0].roots = loadout.growth.roots.duplicate()
					party[0].cultivation_rank_id=CultivationGrowth.rank_id(loadout.growth)
					party[0].definition.cultivation_rank=party[0].cultivation_rank_id
					party[0].definition.cultivation_layer=int(loadout.growth.layer)
					var limits:=MapLoadoutState.Achievements.maxima(loadout.growth,loadout.achievements)
					party[0].definition.achievement_bonuses=MapLoadoutState.Achievements.bonuses(loadout.achievements)
					for key: String in limits: party[0].definition["max_"+key]=limits[key]
					# Map snapshots already contain live resources. Standalone entry reads durable values.
					player_snapshot.character=party[0].definition.duplicate(true)
					for key: String in limits: player_snapshot.resources[key]=int(loadout.growth.resources.get(key,limits[key]*100))/100.0
				party[0].definition.board_layout = loadout.board.id
				party[0].definition.food_modifiers = MapFood.modifiers(loadout)
				storage = loadout.storage
		if not startup_error.is_empty():
			DebugLogger.error(startup_error)
			set_process(false)
			return
	else:
		_seed_storage()
	if cultivation_preview:
		_setup_cultivation_preview()
	if _durable_loadout != null:
		roster = CompanionRoster.battle_members(_durable_loadout.narrative, roster)
		startup_error = MapPlayerStatus.companion_roster_error(registry, leader.id, roster)
		if not startup_error.is_empty():
			set_process(false)
			return
	for id: String in roster:
		var growth: Dictionary = _durable_loadout.companion_growth.get(id, {}) if _durable_loadout != null else {}
		var follower := CompanionState.new(registry.get_character(id), registry, int(growth.get("layer", 1)))
		if id==CompanionRoster.FOX and _durable_loadout!=null and CompanionRoster.human(_durable_loadout.narrative):
			var human: Dictionary = follower.definition.human_form
			follower.definition.name = human.name
			follower.definition.portrait = human.portrait
		_followers.append(follower)
	companions = _battle_followers()
	inventory_changed.connect(_refresh_infusion)
	_placement_rng.randomize()
	restart()

func _battle_followers() -> Array[CompanionState]:
	var result: Array[CompanionState] = []
	# All timed attempts are solo. The same dummy also hosts free practice.
	if not free_practice and enemy_id == QinglanDepartureQuest.data.battle.enemy_id:
		return result
	for follower in _followers:
		if follower.definition.get("role") == "companion" and party[0].board.id == "base.board.bag":
			continue
		result.append(follower)
	return result

func choose_infusion(weapon: String, artifact: String, part := 0) -> bool:
	if not can_change_board() or adjustment_open: return false
	return simulation.infusion.choose(weapon, artifact, part)

func _refresh_infusion() -> void:
	if simulation != null and (simulation.state.phase == GameState.Phase.PREPARATION or adjustment_open):
		simulation.infusion.refresh_placement()

func _seed_storage() -> void:
	for id in initial_storage_ids:
		var item := registry.get_item(id)
		var units: Array = []
		for index in (10 if item.is_consumable() else 1):
			units.append({"id": "run.storage.%s.%d" % [id, index], "uses_left": item.uses_per_unit})
		storage.put({"instance_id": units[0]["id"], "item_id": id, "units": units})

static func sword_instance(index: int) -> String:
	return SWORD_INSTANCE if index == 0 else "run.party.%d.sword" % index

static func armor_instance(index: int) -> String:
	return ARMOR_INSTANCE if index == 0 else "run.party.%d.armor" % index

func _process(delta: float) -> void:
	if simulation == null or not _pending_consumption.is_empty():
		return
	simulation.advance(delta)
	_publish_simulation_events()

func _publish_simulation_events() -> void:
	var events := simulation.drain_events()
	if not events.is_empty():
		if use_saved_loadout and events.any(func(event: Dictionary): return event.kind == "pill_used" and event.get("consumed", false)):
			persist_consumption()
		if simulation.state.is_finished():
			if not _diagnostic_finished:
				_diagnostic_finished = true
				RuntimeTrace.event("battle.finished", diagnostic_context())
			set_adjustment(false)
		presentation_events.emit(events)
		inventory_changed.emit()

func _flush_pending_simulation() -> bool:
	if wind_targeting(): return false
	if simulation == null:
		return false
	if not _retry_pending_consumption(): return false
	if simulation.state.phase != GameState.Phase.BATTLE or simulation.clock.paused:
		return not simulation.state.is_finished()
	simulation.advance(0.0, true)
	_publish_simulation_events()
	return not simulation.clock.paused and not simulation.state.is_finished()

func persist_consumption() -> bool:
	return _persist_inventory()

# Battle-only capacity can be filled after the start, but cannot carry
# excess resources through a board change or a preparation save.
func _preparation_resource(member: PartyMemberState, key: String) -> float:
	var limit := MapPlayerStatus.map_resource_limit(key, member.definition["max_" + key], member.board.resource_bonuses, member.cultivation_rank_id)
	return minf(member.get(key), limit)

func capture_preparation_resources(growth: Dictionary) -> void:
	if growth.is_empty(): return
	var member := party[0]
	for key: String in ["hp", "stamina", "spirit"]:
		var available := CultivationGrowth.cents(_preparation_resource(member, key))
		# A larger board must not restore a balance lost on an earlier shrink.
		growth.resources[key] = mini(int(growth.resources.get(key, available)), available)

func _persist_inventory(save_layout := false) -> bool:
	if not _pending_consumption.is_empty(): return _commit_consumption()
	if _durable_loadout == null:
		return true
	var surviving := {}
	for entry: Dictionary in storage.entries() + party[0].inventory.get_instances():
		for unit: Dictionary in entry.units:
			surviving[unit.id] = true
	var next := _durable_snapshot.duplicate(true)
	# Home inventory is absent from battle storage, not consumed in combat.
	for units: Dictionary in next.get("warehouses", {}).values():
		for unit_id: String in units: surviving[unit_id] = true
	var removed := false
	for unit_id: String in next.owned_units.keys():
		if not surviving.has(unit_id):
			next.owned_units.erase(unit_id)
			next.get("unit_enhancements", {}).erase(unit_id)
			removed = true
	if not removed and not save_layout: return true
	var placements: Array = []
	if save_layout:
		next.board_id = party[0].board.id
		if next.board_id != _durable_snapshot.board_id and simulation.state.phase == GameState.Phase.PREPARATION:
			capture_preparation_resources(next.growth)
		for entry: Dictionary in party[0].inventory.get_instances():
			# Preview/compatibility spells have no owned units and are not durable items.
			var ids: Array = entry.units.map(func(unit: Dictionary): return unit.id).filter(func(id: String): return next.owned_units.has(id))
			if not ids.is_empty():
				placements.append({"instance_id": ids[0], "item_id": entry.item_id, "cell": [entry.cell.x, entry.cell.y], "unit_ids": ids})
		_durable_loadout._sort_placements(placements)
	else:
		for placement: Dictionary in next.placements:
			placement.unit_ids = placement.get("unit_ids", [placement.instance_id]).filter(func(id: String): return next.owned_units.has(id))
			if not placement.unit_ids.is_empty():
				placement.instance_id = placement.unit_ids[0]
				placements.append(placement)
	if not removed and next.board_id == _durable_snapshot.board_id and placements == _durable_snapshot.placements:
		return true
	next.placements = placements
	_pending_consumption = next
	return _commit_consumption()

func _retry_pending_consumption() -> bool:
	return _pending_consumption.is_empty() or persist_consumption()

func can_retry_inventory_save() -> bool:
	return not _pending_consumption.is_empty() and _in_adjustment_phase()

func _commit_consumption() -> bool:
	# Do not replace the live simulation inventory with the saved layout.
	var prepared := MapLoadoutStore.candidate_from_snapshot(_durable_loadout, _pending_consumption)
	var candidate: MapLoadoutState = prepared.state
	var error: String = prepared.error
	if error.is_empty():
		error = MapLoadoutStore.save(candidate, loadout_save_path)
	if not error.is_empty():
		consumption_save_error = error
		if simulation != null and simulation.state.phase == GameState.Phase.BATTLE:
			simulation.clock.paused = true
		feedback.emit("阵盘与消耗存档未完成，请重试：" + error)
		push_warning(error)
		return false
	_durable_snapshot = candidate.snapshot()
	_pending_consumption.clear()
	consumption_save_error = ""
	return true

static func _next_battle_seed() -> int:
	if not _battle_seed_initialized:
		_battle_seed_rng.randomize()
		_battle_seed_initialized = true
	var generated := int(_battle_seed_rng.randi())
	while generated == _last_battle_seed:
		generated = int(_battle_seed_rng.randi())
	_last_battle_seed = generated
	return generated

func restart() -> void:
	if not startup_error.is_empty() or party.is_empty():
		return
	if not _retry_pending_consumption(): return
	for member in party + enemies:
		member.reset_resources()
		member.inventory.locked = member in enemies
	loot_summary = ""
	loot_item_ids.clear()
	loot_practice_caption = ""
	loot_companion_caption = ""
	loot_error = ""
	adjustment_open = false
	interaction_epoch += 1
	var battle_seed := battle_seed_override if battle_seed_override >= 0 else _next_battle_seed()
	_diagnostic_seed = battle_seed
	_diagnostic_finished = false
	RuntimeTrace.event("battle.prepared", {"enemy": enemy_id, "seed": battle_seed, "board": party[0].board.id})
	simulation = BattleSimulation.new(party, enemies, registry, companions, enemy_companions, legacy_fixed_defense, battle_seed)
	simulation.allow_retreat = allow_retreat
	if free_practice: simulation.configure_free_practice()
	simulation.settlement_interval_usec = BATTLE_SETTLEMENT_USEC
	# A new encounter takes the preference once; in-battle commands stay local.
	simulation.clock.set_speed(float(Settings.value("battle_speed", 1.0)))
	if not player_snapshot.is_empty():
		for resource: String in player_snapshot.get("resources", {}):
			if resource in ["hp", "stamina", "spirit"]:
				party[0].set(resource, clampf(float(player_snapshot.resources[resource]), 0.0, party[0].maximum(resource)))
	battle_restarted.emit()
	adjustment_changed.emit()

func start_battle() -> void:
	if not _retry_pending_consumption(): return
	if simulation != null and simulation.start():
		if cultivation_preview: _prepare_preview_conditions()
		adjustment_open = false
		interaction_epoch += 1
		for member in party + enemies:
			member.inventory.locked = true
		RuntimeTrace.event("battle.started", diagnostic_context())
		battle_started.emit()
		adjustment_changed.emit()
	elif simulation != null and not simulation.configuration_error.is_empty():
		feedback.emit(simulation.configuration_error)

func move_item(member_index: int, instance_id: String, cell: Vector2i) -> bool:
	if not can_edit_inventory() or member_index < 0 or member_index >= party.size():
		return _inventory_result(false)
	if party[member_index].inventory.move_item(instance_id, cell):
		if simulation.t01 != null:
			simulation.t01.refresh_equipment(party[member_index])
		inventory_changed.emit()
		return _inventory_result(true)
	return _inventory_result(false)

func _inventory_result(success: bool) -> bool:
	# The live edit has already succeeded. On save failure retain that layout,
	# freeze it for retry, and pause instead of undoing simulation clocks/effects.
	if success: _persist_inventory(true)
	inventory_interaction.emit("place" if success else "invalid")
	return success

func can_edit_inventory() -> bool:
	return can_adjust() and (simulation.state.phase == GameState.Phase.PREPARATION or adjustment_open)

func wind_targeting() -> bool:
	return simulation != null and simulation.cultivation != null and not simulation.cultivation.wind_choice.is_empty()

func has_wind_targets() -> bool:
	return simulation != null and simulation.cultivation != null and not simulation.state.is_finished() and (
		not simulation.timeline.wind_triggers.is_empty() or simulation.cultivation.spec(party[0], "wind", 5, "风过无尘"))

func toggle_wind_targeting() -> void:
	if not has_wind_targets() or wind_targeting() or not _flush_pending_simulation(): return
	simulation.cultivation.wind_manual = not simulation.cultivation.wind_manual

func choose_wind_target(target: String) -> bool:
	if not wind_targeting() or not _retry_pending_consumption(): return false
	if not simulation.cultivation.resolve_wind(target): return false
	_publish_simulation_events()
	return true

func can_adjust() -> bool:
	return not wind_targeting() and _pending_consumption.is_empty() and _in_adjustment_phase()

func _in_adjustment_phase() -> bool:
	return simulation != null and (simulation.state.phase == GameState.Phase.PREPARATION or (simulation.state.phase == GameState.Phase.BATTLE and simulation.clock.paused))

func can_change_board() -> bool:
	# Pausing unlocks the items on the board, never the board itself.
	return can_adjust() and simulation.state.phase == GameState.Phase.PREPARATION \
		and not party.is_empty() and party[0].hp > 0 and not party[0].inventory.locked

func board_change_error(storage_id: String) -> String:
	if not can_change_board():
		return "仅可在战前准备时更换阵盘。"
	var entry := storage.get_entry(storage_id)
	if entry.is_empty() or _durable_loadout == null:
		return "未持有此阵盘。"
	var record: Dictionary = _durable_loadout.records.get(entry.item_id, {})
	if record.get("category") != "board": return "此物品不是阵盘。"
	if not _durable_loadout.can_use_item(entry.item_id):
		return "尚未达到此阵盘要求的境界。"
	var selected := registry.get_board(record.board_layout)
	if selected == null: return "阵盘配置不存在。"
	var bag := party[0].inventory
	if selected == party[0].board: return ""
	# The drag preview only needs a trial fit when some units cannot be returned.
	for placed: Dictionary in bag.get_instances():
		if bag.returnable_count(placed.instance_id) == placed.units.size(): continue
		for dropped: Dictionary in bag.refit(selected).overflow:
			if bag.returnable_count(dropped.instance_id) != dropped.units.size():
				return "新阵盘放不下尚未用完的丹药，请先用完或调整位置。"
		break
	return ""

func change_board(storage_id: String) -> bool:
	var error := board_change_error(storage_id)
	if not error.is_empty():
		feedback.emit(error)
		return _inventory_result(false)
	var entry := storage.get_entry(storage_id)
	var selected := registry.get_board(_durable_loadout.records[entry.item_id].board_layout)
	var member := party[0]
	if selected == member.board: return _inventory_result(true)
	var previous := member.inventory
	var fitted := previous.refit(selected)
	var next_inventory: InventoryState = fitted.inventory
	var overflow: Array[Dictionary] = fitted.overflow
	member.inventory = next_inventory
	next_inventory.revision = previous.revision + 1
	member.board = selected
	member.definition.board_layout = selected.id
	var next_followers := _battle_followers()
	if next_followers != companions:
		companions = next_followers
		simulation.update_preparation_companions(companions)
		companions_changed.emit()
	if _durable_loadout != null:
		_durable_loadout.board = selected
		_durable_loadout.inventory = next_inventory
	for returned: Dictionary in overflow:
		simulation.detach(returned.instance_id)
		_store_returned(returned)
	if simulation.t01 != null:
		simulation.t01.refresh_equipment(member)
		simulation.t01.clamp_status_capacities(member)
	for resource: String in ["hp", "stamina", "spirit"]:
		member.set(resource, minf(_preparation_resource(member, resource), member.maximum(resource)))
	simulation.state.revision += 1
	interaction_epoch += 1
	inventory_changed.emit()
	return _inventory_result(true)

func set_adjustment(open: bool) -> bool:
	if open and not can_adjust():
		return false
	adjustment_open = open
	interaction_epoch += 1
	for member in party:
		# Closing the bag during a failed save must not lock the preparation board after retry.
		member.inventory.locked = not open and (simulation == null or simulation.state.phase != GameState.Phase.PREPARATION)
	adjustment_changed.emit()
	return true

func select_member(index: int) -> bool:
	if not can_adjust() or index < 0 or index >= party.size():
		return false
	selected_member_index = index
	selection_changed.emit()
	return true

func can_equip(storage_id: String, member_index: int, cell: Vector2i, quantity: int = 1) -> bool:
	if not can_edit_inventory() or member_index < 0 or member_index >= party.size() or party[member_index].hp <= 0:
		return false
	var entry := storage.peek_units(storage_id, quantity)
	if entry.is_empty():
		return false
	if not party[member_index].can_use_item(registry.get_item(entry.item_id)):
		return false
	var bag := party[member_index].inventory
	var item := registry.get_item(entry.item_id)
	var matching := bag.matching_stack(entry.item_id, EquipmentEnhancement.level(entry))
	if item.rule_version == 1 and item.is_consumable() and quantity + (0 if matching.is_empty() else bag.get_instance(matching).units.size()) > 10:
		return false
	return not matching.is_empty() or bag.equipment_allowed(item) and cell in bag.available_cells(entry["item_id"]) or not bag.replacement_target(entry, cell).is_empty()

func equip(storage_id: String, member_index: int, cell: Vector2i, quantity: int = 1) -> bool:
	if not can_equip(storage_id, member_index, cell, quantity):
		return _inventory_result(false)
	var entry := storage.peek_units(storage_id, quantity)
	var bag := party[member_index].inventory
	var stacking := not bag.matching_stack(entry["item_id"], EquipmentEnhancement.level(entry)).is_empty()
	var placed := ""
	var returned := {}
	var displaced := bag.replacement_target(entry, cell) if not stacking else ""
	if not displaced.is_empty():
		returned = bag.replace_item(entry, cell)
		if returned.is_empty():
			return _inventory_result(false)
		simulation.remember_paused_item(displaced, returned.units)
		simulation.detach(displaced)
		placed = entry.instance_id
	else:
		placed = bag.put(entry, cell)
	if placed.is_empty():
		return _inventory_result(false)
	storage.take_units(storage_id, quantity)
	if not returned.is_empty(): _store_returned(returned)
	if not stacking:
		simulation.attach(party[member_index], 0, placed, simulation.state.phase == GameState.Phase.BATTLE)
	elif simulation.state.phase == GameState.Phase.BATTLE:
		simulation.register_inserted_units(entry["units"], registry.get_item(entry.item_id))
	inventory_changed.emit()
	return _inventory_result(true)

func equip_random(storage_id: String, quantity: int = 1) -> bool:
	if not can_edit_inventory():
		return _inventory_result(false)
	var entry := storage.peek_units(storage_id, quantity)
	if entry.is_empty():
		return _inventory_result(false)
	var bag := party[selected_member_index].inventory
	if not bag.matching_stack(entry["item_id"], EquipmentEnhancement.level(entry)).is_empty():
		return equip(storage_id, selected_member_index, Vector2i.ZERO, quantity)
	var cells := bag.available_cells(entry["item_id"])
	if cells.is_empty():
		var reason := bag.quality_error(registry.get_item(entry.item_id))
		feedback.emit(reason if not reason.is_empty() else "阵盘空间不足，物品仍保留在储物袋中")
		return _inventory_result(false)
	return equip(storage_id, selected_member_index, cells[_placement_rng.randi_range(0, cells.size() - 1)], quantity)

func can_unequip(member_index: int, id: String) -> bool:
	return can_edit_inventory() and member_index >= 0 and member_index < party.size() and party[member_index].inventory.returnable_count(id) > 0

func unequip(member_index: int, id: String, single: bool = false) -> bool:
	if not can_edit_inventory() or member_index < 0 or member_index >= party.size():
		return _inventory_result(false)
	var bag := party[member_index].inventory
	var entry := bag.take_returnable(id, single)
	if entry.is_empty():
		feedback.emit("已开启的丹药需留在阵盘用完，不能收回")
		return _inventory_result(false)
	var removed_stack := bag.get_instance(id).is_empty()
	simulation.remember_paused_item(id, entry.units, removed_stack)
	if removed_stack: simulation.detach(id)
	_store_returned(entry)
	inventory_changed.emit()
	return _inventory_result(true)

func _store_returned(entry: Dictionary) -> void:
	if registry.get_item(entry.item_id).category != "book":
		# A merged card should hand back the just-removed units before unused spares.
		storage.put(entry, simulation.state.phase == GameState.Phase.BATTLE and simulation.clock.paused)

func set_speed(speed: float) -> void:
	if simulation != null:
		simulation.clock.set_speed(speed)

func play_normal() -> void:
	if simulation == null or simulation.state.is_finished():
		return
	set_speed(1.0)
	if simulation.state.phase == GameState.Phase.PREPARATION:
		start_battle()
	elif simulation.clock.paused:
		toggle_pause()

func pause_battle() -> void:
	if simulation != null and simulation.state.phase == GameState.Phase.BATTLE and not simulation.clock.paused:
		toggle_pause()

func request_retreat() -> bool:
	if not allow_retreat: return false
	if not _flush_pending_simulation(): return false
	RuntimeTrace.event("battle.retreat", diagnostic_context())
	if simulation.state.phase == GameState.Phase.PREPARATION:
		battle_exit_requested.emit()
		return true
	if not simulation.request_retreat(): return false
	_publish_simulation_events()
	return true

func request_battle_review() -> void:
	if simulation != null and simulation.state.is_finished():
		battle_review_requested.emit()

func request_battle_exit() -> bool:
	if simulation == null or not simulation.state.is_finished(): return false
	if not _retry_pending_consumption(): return false
	battle_exit_requested.emit()
	return true

func toggle_pause() -> void:
	if wind_targeting(): return
	if simulation != null and simulation.state.phase == GameState.Phase.BATTLE:
		if not _retry_pending_consumption(): return
		if not simulation.clock.paused:
			if not _flush_pending_simulation(): return
		simulation.clock.paused = not simulation.clock.paused
		if not simulation.clock.paused:
			simulation.clear_paused_returns()
			set_adjustment(false)
			simulation._wake_items(simulation.state.time_usec)
			_publish_simulation_events()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var ui := get_node_or_null("../MainUI")
	if ui != null and ui.has_method("blocks_battle_shortcuts") and ui.blocks_battle_shortcuts():
		return
	if event.is_action_pressed("ui_cancel") and adjustment_open:
		set_adjustment(false)
	elif event.is_action_pressed("map_inventory", false, true) and can_adjust():
		set_adjustment(not adjustment_open)
	elif event.is_action_pressed("battle_pause", false, true):
		if simulation != null and simulation.state.phase == GameState.Phase.PREPARATION:
			start_battle()
		else:
			toggle_pause()
	elif event.is_action_pressed("speed_half", false, true):
		set_speed(0.5)
	elif event.is_action_pressed("speed_normal", false, true):
		set_speed(1.0)
	elif event.is_action_pressed("speed_double", false, true):
		set_speed(2.0)
	else:
		return
	get_viewport().set_input_as_handled()

# Explicit stage grants are for isolated previews and test saves only.
# Ordinary characters advance through CultivationGrowth.award_book().
func record_cultivation_achievement(book_id: String, stage: int) -> bool:
	if use_saved_loadout:
		if _durable_loadout == null or not _durable_loadout.is_test_save: return false
	elif not cultivation_preview or _durable_loadout != null:
		return false
	if not can_adjust() or simulation.state.phase != GameState.Phase.PREPARATION: return false
	var old := party[0].knowledge.snapshot()
	if not party[0].knowledge.complete_stage(registry.library,book_id,stage,T01CombatRules.rank(party[0])):
		feedback.emit(party[0].knowledge.error)
		return false
	return _save_knowledge(old)

func choose_cultivation_branch(book_id: String, stage: int, choice: String) -> bool:
	if not can_adjust() or simulation.state.phase != GameState.Phase.PREPARATION: return false
	if _durable_loadout != null and registry.library.books.get(book_id, {}).get("max_level", 0) == 8:
		if stage % 2 != 0: return false
		# Keep the battle inventory and timer identities intact when publishing.
		var prepared := MapLoadoutStore.candidate_from_snapshot(_durable_loadout, _durable_snapshot)
		if not prepared.error.is_empty(): return false
		var next: MapLoadoutState = prepared.state
		var error := MapLoadoutStore.learn_combat_stage(next, book_id, stage, choice, loadout_save_path)
		if not error.is_empty():
			feedback.emit(error)
			return false
		_durable_snapshot = next.snapshot()
		_durable_loadout.growth = next.growth
		_durable_loadout.spirit_stones = next.spirit_stones
		_durable_loadout.achievements = next.achievements
		party[0].knowledge.adopt(next.knowledge)
		inventory_changed.emit()
	else:
		var old := party[0].knowledge.snapshot()
		if not party[0].knowledge.choose(registry.library,book_id,stage,choice):
			feedback.emit(party[0].knowledge.error)
			return false
		if not _save_knowledge(old): return false
	for id: String in simulation.timeline.timers:
		if simulation._owners[id]==party[0]: simulation.timeline.restart(id,0)
	return true

func _save_knowledge(old: Dictionary) -> bool:
	var error := ""
	if use_saved_loadout and _durable_snapshot.has("growth"):
		var raw := _durable_snapshot.duplicate(true)
		raw.learning = party[0].knowledge.snapshot()
		var prepared := MapLoadoutStore.candidate_from_snapshot(_durable_loadout, raw)
		error = prepared.error
		if error.is_empty():
			var next: MapLoadoutState = prepared.state
			error = MapLoadoutStore.save(next, loadout_save_path)
			if error.is_empty(): _durable_snapshot = next.snapshot()
	else:
		error=CultivationStore.save(party[0].knowledge,loadout_save_path+".cultivation.json" if use_saved_loadout else "")
	if not error.is_empty():
		party[0].knowledge.restore(old,registry.library,T01CombatRules.rank(party[0]))
		feedback.emit(error)
		return false
	inventory_changed.emit()
	return true

func record_book_acquired(book_id: String) -> bool:
	if not can_edit_inventory() or simulation.state.phase != GameState.Phase.PREPARATION: return false
	var old := party[0].knowledge.snapshot()
	if not party[0].knowledge.acquire(registry.library,book_id): return false
	return _save_knowledge(old)

func equip_known_book(book_id: String, cell: Vector2i, vertical := false) -> bool:
	# Compatibility command: physical books can never occupy a battle cell.
	return false

func equip_learned_spell(spell_id: String, cell: Vector2i) -> bool:
	var item := registry.get_item(spell_id)
	if not can_edit_inventory() or item==null or item.category!="spell" or not party[0].can_use_item(item): return false
	var id := "run."+spell_id
	if not party[0].inventory.add_item(id,spell_id,cell): return false
	simulation.attach(party[0],0,id,simulation.state.phase==GameState.Phase.BATTLE)
	inventory_changed.emit()
	return true

func is_item_automatic(id: String) -> bool:
	return simulation != null and simulation.timeline != null and simulation.timeline.timers.get(id, {}).get("auto", false)

func set_item_automatic(id: String, automatic: bool) -> bool:
	if simulation==null or simulation.timeline==null or simulation._owners.get(id)!=party[0]: return false
	if not _flush_pending_simulation(): return false
	var changed := simulation.timeline.set_mode(id,automatic)
	_publish_simulation_events()
	return changed

func choose_armor_type(armor_type: String) -> bool:
	if not can_adjust() or armor_type not in party[0].armor_candidates: return false
	party[0].armor_choice = armor_type
	simulation.t01.refresh_equipment(party[0])
	simulation.configuration_error = simulation.t01.configuration_issue()
	inventory_changed.emit()
	return true

func set_all_automatic(automatic: bool) -> void:
	if simulation!=null and simulation.timeline!=null:
		if not _flush_pending_simulation(): return
		simulation.timeline.set_all(party[0],automatic)
		_publish_simulation_events()

func set_prepared_enabled(id: String, enabled: bool) -> bool:
	if simulation==null or simulation.timeline==null or simulation._owners.get(id)!=party[0]: return false
	if not _flush_pending_simulation(): return false
	return simulation.timeline.set_enabled(id,enabled)

func activate_manual(id: String, target_id := "") -> bool:
	if simulation==null or simulation.timeline==null or simulation._owners.get(id)!=party[0]: return false
	if not _flush_pending_simulation(): return false
	var result := simulation.timeline.request(id,target_id)
	_publish_simulation_events()
	return result

func _setup_cultivation_preview() -> void:
	# This separate scene has no durable inventory/learning store.
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--preview-spell="): preview_spell_id=argument.trim_prefix("--preview-spell=")
		if argument.begins_with("--preview-branch="): preview_branch=argument.trim_prefix("--preview-branch=")
	var created := MapLoadoutStore.create_state(registry,registry.get_board(party[0].definition.board_layout))
	if not created.error.is_empty(): startup_error=created.error; return
	if not registry.library.spells.has(preview_spell_id): startup_error="未知预览法术："+preview_spell_id; return
	var spell: Dictionary = registry.library.spells[preview_spell_id]
	for stage in range(1,int(spell.learned_at_book_level)+2):
		if not party[0].knowledge.record_achievement(registry.library,spell.book_id,stage,T01CombatRules.rank(party[0])): startup_error=party[0].knowledge.error; return
	if not preview_branch.is_empty() and not party[0].knowledge.choose(registry.library,spell.book_id,int(spell.learned_at_book_level)+1,preview_branch): startup_error=party[0].knowledge.error; return
	party[0].inventory=InventoryState.new(registry,party[0].board.grid_size)
	party[0].inventory.add_item("preview.spell",preview_spell_id,Vector2i.ZERO)
	party[0].inventory.add_item("preview.weapon","base.map_item.qingshi_short_sword",Vector2i(0,1))
	storage=SharedStorage.new()
	if spell.opcode=="guard_critical":
		# The default wolf organs cannot crit. Give the observation dummy a
		# weapon so its first attack can spend the stored guard.
		enemies[0].inventory = InventoryState.new(registry,enemies[0].board.grid_size)
		enemies[0].inventory.add_item("preview.enemy_sword","base.map_item.qingshi_short_sword",Vector2i.ZERO)
	enemies[0].definition.max_hp=5000
	enemies[0].definition.name="法术观察用木桩"
	enemies[0].definition.combat_rank=T01CombatRules.rank(party[0])

func _prepare_preview_conditions() -> void:
	var p := party[0]
	var e := enemies[0]
	var spell := registry.library.resolved(p,preview_spell_id)
	# Temporary fixtures make reactive spells observable without changing any
	# player save or formal growth values.
	for entry: Dictionary in e.inventory.get_instances():
		if not simulation.timeline.timers.has(entry.instance_id): continue
		simulation.timeline.timers[entry.instance_id].cd = 12_000_000.0
		simulation.timeline.sync(entry.instance_id,0)
	match spell.opcode:
		"heal": p.hp = 20
		"armor_counter":
			p.armor_capacity_sources.preview = 30
			p.armor = 30
		"thunder_counter": p.thunder_shields.assign([2.0])
		"guard_critical":
			simulation.timeline.timers["preview.weapon"].cd = 13_000_000.0
			simulation.timeline.sync("preview.weapon",0)
			simulation.t01.forced_rolls.assign([0.0,0.0,0.0,0.0,0.0,0.0])
		"change_cd":
			simulation.timeline.timers["preview.weapon"].cd = 20_000_000.0
			simulation.timeline.sync("preview.weapon",0)

func diagnostic_context() -> Dictionary:
	if simulation == null: return {"enemy": enemy_id, "startup_error": startup_error}
	return {"enemy": enemy_id, "seed": _diagnostic_seed, "phase": simulation.state.phase, "result": simulation.state.result, "simulation_usec": simulation.clock.time_usec, "paused": simulation.clock.paused, "speed": simulation.clock.speed_multiplier, "adjustment": adjustment_open, "save_error": consumption_save_error}
