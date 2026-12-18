class_name MapLoadoutStore
extends RefCounted

const DEFAULT_PATH := "user://inventory_loadout.json"
const GameSaveSession = preload("res://scripts/entry/game_save_session.gd")
const SaveMetadata = preload("res://scripts/entry/save_metadata.gd")
const SaveSlots = preload("res://scripts/entry/save_slot_policy.gd")

static func session_path(configured: String) -> String:
	if not GameSaveSession.active_path.is_empty(): return GameSaveSession.active_path
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--loadout-save="):
			return argument.trim_prefix("--loadout-save=")
	if configured==DEFAULT_PATH:
		var latest := GameSaveSession.resume_path(configured)
		if not latest.is_empty(): return latest
	return configured

static func create_state(registry: ContentRegistry, board: BoardLayout) -> Dictionary:
	var catalog := MapInventoryCatalog.new()
	catalog.configure(JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json")))
	var error := catalog.load_entries("res://data/maps/inventory_items.json")
	if not error.is_empty():
		return {"state": null, "error": error}
	var state := MapLoadoutState.new()
	var definitions := catalog.visible_entries()
	var pill_records := {}
	for record: Dictionary in definitions: pill_records[record.id] = record
	error = catalog.load_entries("res://data/maps/pill_recipes.json")
	if not error.is_empty(): return {"state":null,"error":error}
	for record: Dictionary in catalog.visible_entries():
		var output: Dictionary = pill_records.get(record.get("recipe_output_item_id",""),{})
		record.pill_function = output.get("pill_function","")
		record.icon = output.get("icon",record.icon)
		definitions.append(record)
	var materials: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/enemy_materials.json"))
	if not materials is Array: return {"state": null, "error": "兽材目录必须为数组。"}
	var resolved: Array[Dictionary] = []
	for raw: Variant in materials:
		if not raw is Dictionary: return {"state": null, "error": "兽材定义必须为对象。"}
		var record := MapItemQuality.material_record(raw, registry)
		if record.is_empty(): return {"state": null, "error": "兽材来源怪物境界／品级无效。"}
		resolved.append(record)
	error = catalog.replace_entries(resolved)
	if not error.is_empty(): return {"state": null, "error": error}
	definitions.append_array(catalog.visible_entries())
	error = catalog.load_entries("res://data/maps/herbs.json")
	if not error.is_empty(): return {"state": null, "error": error}
	definitions.append_array(catalog.visible_entries())
	error = catalog.load_entries("res://data/maps/minerals.json")
	if not error.is_empty(): return {"state": null, "error": error}
	definitions.append_array(catalog.visible_entries())
	error = catalog.load_entries("res://data/maps/enhancement_materials.json")
	if not error.is_empty(): return {"state": null, "error": error}
	definitions.append_array(catalog.visible_entries())
	var boards: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/qinglan_boards.json"))
	error = catalog.load_entries("res://data/maps/foods.json")
	if not error.is_empty(): return {"state": null, "error": error}
	definitions.append_array(catalog.visible_entries())
	if not boards is Array: return {"state": null, "error": "阵盘目录必须为数组。"}
	error = catalog.replace_entries(boards)
	if not error.is_empty(): return {"state": null, "error": error}
	definitions.append_array(catalog.visible_entries())
	error = catalog.replace_entries(registry.library.inventory_records())
	if not error.is_empty(): return {"state": null, "error": error}
	definitions.append_array(catalog.visible_entries())
	error = state.configure(registry, board, definitions)
	if error.is_empty(): error = EquipmentEnhancement.validation_error(state.records)
	if error.is_empty(): error = preload("res://scripts/map/map_alchemy.gd").validation_error(state.records)
	if error.is_empty(): error = MapLoadoutState.Achievements.registry_error(registry)
	if error.is_empty():
		for enemy: Dictionary in registry._enemies.values():
			for row: Dictionary in enemy.get("loot", []):
				if not state.records.has(row.item_id) or state.records[row.item_id].category != "beast":
					error = "敌方掉落引用了未知兽材：" + row.item_id
	return {"state": state, "error": error}

static func adopt_session(state: MapLoadoutState, path: String) -> Dictionary:
	if not SaveSlots.is_snapshot(path): return {"path": path, "error": ""}
	var target := SaveSlots.working_path()
	var error := save(state, target, path)
	if not error.is_empty(): return {"path": path, "error": error}
	GameSaveSession.active_path = target
	return {"path": target, "error": ""}

static func load_into(state: MapLoadoutState, path: String, legacy_growth: Dictionary = {}) -> String:
	var op := RuntimeTrace.begin("loadout.read", {"file": path.get_file()})
	var error := _load_inventory(state, path, legacy_growth)
	RuntimeTrace.end(op, error)
	return error

static func _initialize_growth(state: MapLoadoutState, legacy_growth: Dictionary) -> String:
	var value := state.initial_growth(legacy_growth) if state.growth.is_empty() else state.growth
	if not CultivationGrowth.valid(value): return "旧档默认成长数据无效。"
	state.growth = value
	state.cultivation_rank_id = CultivationGrowth.rank_id(value)
	return ""

static func _load_inventory(state: MapLoadoutState, path: String, legacy_growth: Dictionary) -> String:
	if path.is_empty():
		return _initialize_growth(state, legacy_growth)
	var target_path := path
	if not FileAccess.file_exists(path):
		# Recover the last complete file if shutdown interrupted the rename.
		if not FileAccess.file_exists(path + ".bak"):
			if GameSaveSession.resume_requested:
				return "最后使用的存档已不存在，无法继续修行。"
			var growth_error := _initialize_growth(state, legacy_growth)
			if not growth_error.is_empty(): return growth_error
			if SaveSlots.is_system(path): return ""
			return save(state, path)
		path += ".bak"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "无法读取行囊存档。"
	var parser := JSON.new()
	var saved_text := file.get_as_text()
	file.close() # Windows cannot rename the v1 file while our read handle is open.
	if parser.parse(saved_text) != OK:
		return "行囊存档内容不完整，原文件已保留。"
	# Embedded learning is authoritative. Only unmigrated files use the sidecar.
	var imported_learning := false
	if parser.data is Dictionary and not parser.data.has("learning"):
		var sidecar := CultivationStore.read_learning(target_path+".cultivation.json")
		if not sidecar.error.is_empty(): return sidecar.error
		if sidecar.has("learning"):
			parser.data.learning = sidecar.learning
			imported_learning = true
	var repaired_deadline := parser.data is Dictionary and CultivationGrowth.repair_saved_deadline(parser.data.get("growth"))
	if SaveSlots.is_snapshot(target_path):
		return state.restore(parser.data, false, legacy_growth)
	# A failed migration write must leave an already-visible model and its observers intact.
	var staged := _restore_context(state)
	var error := staged.restore(parser.data, false, legacy_growth)
	if not error.is_empty(): return error
	var removed_book := false
	var migrated_gathering: bool = parser.data.get("gathering_offers", {}) != staged.gathering_offers
	for placement: Dictionary in parser.data.get("placements", []):
		var item := state.registry.get_item(str(placement.get("item_id", "")))
		if item != null and item.category == "book": removed_book = true
	if repaired_deadline or imported_learning or migrated_gathering or not parser.data.has("achievements") or parser.data.get("growth", {}).is_empty() or removed_book or parser.data.get("formations", []) != staged.formations or path != target_path or not parser.data.has("calendar") or parser.data.get("bag_capacity",0)!=staged.bag_capacity or parser.data.get("bag_capacity_version",0)!=MapLoadoutState.BAG_CAPACITY_VERSION or parser.data.get("respawn_rules_version",0)!=MapLoadoutState.RESPAWN_RULES.VERSION or parser.data.get("version", 1) == 1 or parser.data.get("content_grants", {}) != staged.content_grants:
		error = save(staged, target_path)
		if not error.is_empty(): return error
	return state.restore(staged.snapshot())

static func candidate(state: MapLoadoutState) -> Dictionary:
	return candidate_from_snapshot(state, state.snapshot())

# A battle's live stack keeps its original timer ID after its first unit is
# spent. Only the committed layout has the surviving unit ID needed on disk.
static func candidate_from_snapshot(state: MapLoadoutState, snapshot: Dictionary) -> Dictionary:
	var copy := _restore_context(state)
	return {"state":copy,"error":copy.restore(snapshot)}

static func _restore_context(state: MapLoadoutState) -> MapLoadoutState:
	var copy := MapLoadoutState.new()
	copy.registry = state.registry
	copy.board = state.board
	copy.records = state.records
	copy._seed_owned = state._seed_owned
	copy.cultivation_rank_id = state.cultivation_rank_id
	copy.formation_icons = state.formation_icons
	copy.storage_capacity_rules = state.storage_capacity_rules
	copy.warehouse_rules = state.warehouse_rules
	return copy

static func snapshot_for_save(state: MapLoadoutState, path: String) -> Dictionary:
	var before := state.achievements
	# Do not mutate a ledger still referenced by player/UI models before commit.
	state.achievements = before.duplicate(true)
	MapLoadoutState.Achievements.reconcile(state,SaveMetadata.current_playtime_ms(path))
	var snapshot := state.snapshot()
	state.achievements = before
	return snapshot

static func save(state: MapLoadoutState, path: String, metadata_source := "") -> String:
	var playtime_source := path if metadata_source.is_empty() else metadata_source
	var snapshot := snapshot_for_save(state, playtime_source)
	var error := _write(snapshot,path,metadata_source)
	if error.is_empty(): state.achievements = snapshot.achievements
	return error

static func _write(snapshot: Dictionary, path: String, metadata_source: String) -> String:
	var op := RuntimeTrace.begin("loadout.write", {"file": path.get_file()})
	var error := _write_impl(snapshot, path, metadata_source)
	RuntimeTrace.end(op, error)
	return error

static func _write_impl(snapshot: Dictionary, path: String, metadata_source: String) -> String:
	if path.is_empty():
		return ""
	if SaveSlots.is_snapshot(path): return "可读取的存档为独立快照，即时结算不能覆盖。"
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return "无法保存行囊，请检查本地目录的写入权限。"
	var stored := file.store_string(preload("res://scripts/entry/save_file.gd").encode_snapshot(SaveMetadata.stamp(snapshot, path, metadata_source)))
	file.flush()
	var error := file.get_error()
	file.close()
	var target := ProjectSettings.globalize_path(path)
	var tmp := target + ".tmp"
	if not stored or error != OK:
		if FileAccess.file_exists(path + ".tmp"): DirAccess.remove_absolute(tmp)
		return "行囊存档写入失败，原存档保留。"
	var backup := target + ".bak"
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak") and DirAccess.remove_absolute(backup) != OK:
			if FileAccess.file_exists(path + ".tmp"): DirAccess.remove_absolute(tmp)
			return "无法更新行囊备份，原存档保留。"
		if DirAccess.rename_absolute(target, backup) != OK:
			if FileAccess.file_exists(path + ".tmp"): DirAccess.remove_absolute(tmp)
			return "无法备份行囊，原存档保留。"
	if DirAccess.rename_absolute(tmp, target) != OK:
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.rename_absolute(backup, target)
		if FileAccess.file_exists(path + ".tmp"): DirAccess.remove_absolute(tmp)
		return "无法完成行囊保存，已保留上一份配置。"
	return ""

static func admit_book(state: MapLoadoutState, book_id: String, path: String) -> String:
	if state == null: return "行囊状态无效。"
	var error := state.book_admission_error(book_id)
	if not error.is_empty(): return error
	var prepared := candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	if not next.knowledge.admit(next.registry.library, book_id): return next.knowledge.error
	next.growth["experience"] = int(next.growth.get("experience", 0)) - MapLoadoutState.BOOK_ADMISSION_COST
	error = save(next, path)
	if not error.is_empty(): return error
	return state.restore(next.snapshot())

static func choose_book_branch(state: MapLoadoutState, book_id: String, stage: int, choice: String, path: String) -> String:
	if state == null: return "行囊状态无效。"
	var error := state.branch_learning_error(book_id, stage, choice)
	if not error.is_empty(): return error
	var prepared := candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	if not next.knowledge.choose(next.registry.library, book_id, stage, choice): return next.knowledge.error
	error = save(next, path)
	if not error.is_empty(): return error
	return state.restore(next.snapshot())

static func learn_combat_stage(state: MapLoadoutState, book_id: String, stage: int, choice: String, path: String) -> String:
	if state == null: return "行囊状态无效。"
	var error := state.combat_learning_error(book_id, stage, choice)
	if not error.is_empty(): return error
	var prepared := candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	if stage % 2 == 1:
		if not next.knowledge.learn_spell(next.registry.library, book_id, stage): return next.knowledge.error
		next.sync_learned_spells(book_id, stage)
	elif not next.knowledge.choose(next.registry.library, book_id, stage, choice):
		return next.knowledge.error
	var cost := CultivationGrowth.combat_learning_cost(stage)
	next.growth["experience"] = int(next.growth.get("experience", 0)) - int(cost.experience)
	next.spirit_stones -= int(cost.stones)
	error = save(next, path)
	if not error.is_empty(): return error
	return state.restore(next.snapshot())

static func set_primary_book(state: MapLoadoutState, book_id: String, path: String) -> String:
	if state == null: return "行囊状态无效。"
	if not book_id.is_empty():
		var reason := CultivationGrowth.book_error(state.growth, state.registry.library, state.knowledge, book_id)
		if not reason.is_empty(): return reason
	if state.knowledge.primary_book_id == book_id: return ""
	var prepared := candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	next.knowledge.primary_book_id = book_id
	var error := save(next, path)
	if not error.is_empty(): return error
	return state.restore(next.snapshot())

static func claim_reward(state: MapLoadoutState, reward: Dictionary, path: String) -> String:
	if state.has_reward(reward.get("id", "")) and not reward.get("test_replay_on_restart", false):
		return ""
	# Save a candidate before publishing ownership/UI changes. Failure leaves the
	# live inventory and receipt untouched, so the same button can safely retry.
	var prepared := state.reward_candidate(reward)
	var candidate: MapLoadoutState = prepared.state
	var error: String = prepared.error
	if error.is_empty():
		error = save(candidate, path)
	if not error.is_empty():
		return error
	return state.restore(candidate.snapshot())
