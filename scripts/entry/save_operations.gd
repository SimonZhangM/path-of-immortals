extends RefCounted
## Explicit player commands only. Automatic gameplay saving stays read-only for manual slots.
const Files = preload("res://scripts/entry/save_file.gd")
const Metadata = preload("res://scripts/entry/save_metadata.gd")
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")

static func store_manual(catalog: RefCounted, state: MapLoadoutState, source_path: String, path: String, new_character_start := false) -> String:
	if not catalog.can_store(path):
		return "自动存档不能手动覆盖，请选择快速或手动档位。"
	if new_character_start:
		if state.get("new_game_version") != 1 or state.is_test_save:
			return "新角色初始存档状态无效。"
		if catalog.is_system(path) or MapLoadoutStore.SaveSlots.is_system(path) or MapLoadoutStore.SaveSlots.is_working(path):
			return "新角色必须使用空的手动存档位。"
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			return "新角色存档位已被占用，原存档保留。"
	catalog.entries()
	if not catalog.error.is_empty(): return catalog.error
	var registered: Array[String] = catalog.paths()
	var already_registered := _contains_path(registered,path)
	if not already_registered and not MapLoadoutStore.SaveSlots.same_path(path,catalog.next_manual_slot().path): return "手动档位无效。"
	var invalid := MapLoadoutStore.growth_save_error(state)
	if not invalid.is_empty(): return invalid
	var snapshot := Metadata.stamp(MapLoadoutStore.snapshot_for_save(state,source_path),source_path)
	var quick: bool = catalog.is_quick(path) or MapLoadoutStore.SaveSlots.is_quick(path)
	snapshot.save_info.save_kind = "quick" if quick else "manual"
	if new_character_start: snapshot.save_info.new_character_start = true
	if quick: snapshot.save_info.checkpoint_reason = "manual_save"
	else: snapshot.save_info.erase("checkpoint_reason")
	return _store_snapshot(catalog, path, snapshot, already_registered, quick)

# Use the frozen, committed action. The live map may already be in another interaction.
static func rescue_quick(catalog: RefCounted, source_path: String) -> Dictionary:
	if not Checkpoints.has_pending_for(source_path):
		return {"error":"待保存的进度已变更，请返回游戏。"}
	catalog.entries()
	if not catalog.error.is_empty(): return {"error":"存档列表读取失败，请重试。"}
	var target: Dictionary = catalog.next_manual_slot()
	var path: String = target.path
	var slots := MapLoadoutStore.SaveSlots
	if not slots.same_path(catalog.quick_path(), slots.quick_path()) or not catalog.can_store(path) \
			or slots.is_system(path) or slots.is_working(path) or FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
		return {"error":"无法使用该空档位，请重试。"}
	var snapshot := Checkpoints.pending_quick.duplicate(true)
	snapshot.save_info.save_kind = "manual"
	snapshot.save_info.erase("checkpoint_reason")
	var error := _store_snapshot(catalog, path, snapshot, _contains_path(catalog.paths(), path), false)
	if not error.is_empty(): return {"error":"另存失败，请检查文件占用和写入权限。"}
	return {"error":"", "slot":target.slot, "path":path}

static func _store_snapshot(catalog: RefCounted, path: String, snapshot: Dictionary, already_registered: bool, quick: bool) -> String:
	var result := Files.write(path,snapshot)
	if result != OK: return "存储失败，原存档保留："+error_string(result)
	if not already_registered:
		result = catalog.register(path)
		if result != OK:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			return "存档列表登记失败，请稍后重试。"
	if quick:
		# A successful explicit save supersedes any older queued quick snapshot.
		if MapLoadoutStore.SaveSlots.is_quick(path):
			Checkpoints.cancel_pending_quick()
		if preload("res://scripts/entry/game_save_session.gd").remember(path)!=OK:
			push_warning("存档已保存，续玩索引暂未更新。")
	return ""

static func _contains_path(paths: Array[String], target: String) -> bool:
	for item: String in paths:
		if MapLoadoutStore.SaveSlots.same_path(item,target): return true
	return false

static func delete_slot(catalog: RefCounted, path: String) -> String:
	catalog.entries()
	if not catalog.error.is_empty(): return catalog.error
	if path.is_empty() or not _contains_path(catalog.paths(),path): return "存档不在当前列表中。"
	# Stage all recovery files together before deleting any. A failed rename rolls back.
	var staged: Array[Dictionary] = []
	var suffix := ".deleted-%d" % Time.get_ticks_usec()
	for extension in ["",".bak",".tmp",MapLoadoutStore.SaveSlots.TECHNIQUE_VIEW_SUFFIX]:
		# A leftover UI preference alone cannot make an empty slot deletable.
		if extension == MapLoadoutStore.SaveSlots.TECHNIQUE_VIEW_SUFFIX and staged.is_empty(): break
		var original := ProjectSettings.globalize_path(path+extension)
		if not FileAccess.file_exists(original): continue
		var removed := original+suffix
		var result := DirAccess.rename_absolute(original,removed)
		if result != OK:
			for entry in staged: DirAccess.rename_absolute(entry.removed,entry.original)
			return "无法删除存档，原文件保留："+error_string(result)
		staged.append({"original":original,"removed":removed})
	if staged.is_empty(): return "该存档已不存在。"
	# All slot files are now staged. An older retry must not recreate the slot.
	if MapLoadoutStore.SaveSlots.is_quick(path):
		Checkpoints.cancel_pending_quick()
	for entry in staged:
		if DirAccess.remove_absolute(entry.removed)!=OK:
			push_warning("存档已从列表移除，待清理文件："+entry.removed)
	# Retain registered slot identities as empty reservations, without renumbering others.
	preload("res://scripts/entry/save_preview_files.gd").prune(path)
	return ""
