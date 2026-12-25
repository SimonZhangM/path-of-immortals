extends RefCounted
## Explicit offline tools only. Never select a session, rotate a backup or
## write an index. Publish both verified files with one directory rename.
const Files = preload("res://scripts/entry/save_file.gd")
const OUTPUT := "res://artifacts/save-maintenance"
const USAGE := "请指定 --source=<已有存档>，默认仅预演，另加 --export 导出独立候选与报告。"

static func test_error(state: MapLoadoutState) -> String:
	return "" if state.is_test_save and state.new_game_version == 0 else "仅允许补发至已有测试档，正式创角和非测试档不可用。"

static func run(tree: SceneTree, tool: String, prepare: Callable) -> void:
	var result := execute(OS.get_cmdline_user_args(), tool, prepare)
	if not result.error.is_empty():
		printerr("维护失败，未写入源档。", result.error)
		tree.quit(1)
		return
	print("EXPORTED " if result.report.exported else "DRY RUN ", JSON.stringify(result.report))
	tree.quit(0)

static func options(args: PackedStringArray) -> Dictionary:
	var source := ""
	var mode := ""
	for arg in args:
		if arg.begins_with("--source=") and source.is_empty():
			source = arg.trim_prefix("--source=")
			if source.strip_edges().is_empty(): return {"error": USAGE}
		elif arg in ["--dry-run", "--export"] and mode.is_empty():
			mode = arg
		elif arg == "--apply" or arg.begins_with("--output="):
			return {"error": "已停用原地写入和自选输出路径。" + USAGE}
		else:
			return {"error": "参数未知、重复或冲突。" + USAGE}
	if source.is_empty() or not FileAccess.file_exists(source):
		return {"error": USAGE}
	return {"error": "", "source": source, "exported": mode == "--export"}

static func _digest(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""

static func _unchanged(inputs: Dictionary) -> bool:
	for path: String in inputs:
		if _digest(path) != inputs[path]: return false
	return true

static func execute(args: PackedStringArray, tool: String, prepare: Callable) -> Dictionary:
	var opts := options(args)
	if not opts.error.is_empty(): return opts
	var source: String = opts.source
	var primary := source.left(-4) if source.to_lower().ends_with(".bak") else source
	var side := primary + ".cultivation.json"
	var inputs := {source: _digest(source), side: _digest(side), side + ".bak": _digest(side + ".bak")}
	if inputs[source].is_empty(): return {"error": "无法核对源文件。"}
	var parsed := MapLoadoutStore.read_snapshot(source, primary)
	if not parsed.error.is_empty(): return parsed
	var raw: Dictionary = parsed.data
	if not raw.get("board_id") is String or not raw.get("save_info", {}) is Dictionary:
		return {"error": "存档阵盘或保存信息格式无效。"}
	if raw.get("new_game_version", 0) == 1:
		if raw.get("version") != 2 or not raw.get("growth") is Dictionary or raw.growth.is_empty():
			return {"error": "正式创角缺少完整的库存版本或成长账本，无法推断原有修为和灵根。"}
	var learning_path := ""
	if parsed.imported_learning:
		learning_path = side if FileAccess.file_exists(side) else side + ".bak"
		if inputs[learning_path].is_empty(): return {"error": "无法核对学习附档。"}
	elif raw.has("learning"):
		# Embedded learning wins, even if an unrelated old sidecar is damaged.
		inputs = {source: inputs[source]}
	var result := _prepare(raw, tool, prepare)
	if not result.error.is_empty(): return result
	var after: Dictionary = result.after
	var encoded: String = result.encoded
	var state: MapLoadoutState = result.state
	var report := {
		"tool": tool, "exported": opts.exported, "source": ProjectSettings.globalize_path(source),
		"source_sha256": inputs[source], "learning_source": learning_path,
		"learning_sha256": inputs.get(learning_path, ""), "repaired_deadline": parsed.repaired_deadline,
		"source_version": raw.version, "version": after.version, "candidate_sha256": encoded.sha256_text(),
		"units": after.owned_units.size(), "granted_units": result.prepared.get("added", 0),
		"added_units": after.owned_units.size() - raw.owned_units.size() if raw.version == 2 else null,
		"source_units": raw.owned_units.size() if raw.version == 2 else null,
		"equipped_stacks": after.placements.size(), "bag_kinds": state.storage_used_slots(),
		"realm": state.growth.realm, "roots": state.growth.roots, "learned_books": state.knowledge.learned.size()
	}
	if result.prepared.has("targets"):
		report.targets = result.prepared.targets
		report.test_running_allowed = not state.storage_blocks_running()
	if not _unchanged(inputs): return {"error": "源文件或学习附档已改变，请重试。"}
	if opts.exported:
		var error := _publish(state, encoded, after, report, inputs)
		if not error.is_empty(): return {"error": error}
	return {"error": "", "report": report}

static func _prepare(raw: Dictionary, tool: String, prepare: Callable) -> Dictionary:
	var registry := ContentRegistry.new()
	if not registry.load_base_content(): return {"error": str(registry.errors)}
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	if not made.error.is_empty(): return {"error": made.error}
	var state: MapLoadoutState = made.state
	var error := state.restore(raw)
	if not error.is_empty(): return {"error": error}
	# Normal legacy conversions happen once before checking the tool's own delta.
	var before := state.snapshot()
	var prepared: Dictionary = prepare.call(state)
	if not prepared.error.is_empty(): return prepared
	var candidate: Dictionary = prepared.snapshot
	if raw.has("save_info"): candidate.save_info = raw.save_info.duplicate(true)
	if tool == "prepare_prologue_start":
		if not candidate.has("save_info"): candidate.save_info = {}
		candidate.save_info.erase("new_character_start")
		candidate.save_info.checkpoint_reason = "prologue_home_opening"
	for key: String in raw:
		if not before.has(key) and not candidate.has(key): candidate[key] = raw[key]
	error = state.restore(candidate)
	if not error.is_empty(): return {"error": error}
	var after := state.snapshot()
	error = _validate(tool, raw, before, after)
	if not error.is_empty(): return {"error": error}
	candidate.merge(after, true)
	var encoded := Files.encode_snapshot(candidate)
	error = _verify(state, encoded, after)
	if not error.is_empty(): return {"error": error}
	return {"error": "", "state": state, "after": after, "encoded": encoded, "prepared": prepared}

static func _validate(tool: String, raw: Dictionary, before: Dictionary, after: Dictionary) -> String:
	if not raw.get("owned_units", {}) is Dictionary: return "原持有账本无效。"
	for id: String in raw.get("owned_units", {}):
		if after.owned_units.get(id) != raw.owned_units[id]: return "原持有单位发生改变。" + id
	if raw.has("growth") and raw.growth.has("roots") and raw.growth.roots != after.growth.roots:
		return "原灵根发生改变。"
	var allowed := []
	match tool:
		"grant_test_combat_spells", "grant_test_cultivation_books":
			allowed = ["owned_units", "content_grants", "map_shortcuts"]
		"prepare_test_enhancement_inventory":
			allowed = ["owned_units", "shop_stocks", "test_allow_overcapacity_running", "map_shortcuts"]
		"prepare_prologue_start":
			allowed = ["quests", "quest_tracking", "map_location", "narrative", "gathering_offers", "map_shortcuts"]
			if before.narrative.identity != after.narrative.identity or before.narrative.npcs != after.narrative.npcs:
				return "开场准备改变了姓名或普通对话历史。"
	for id: String in before.owned_units:
		if after.owned_units.get(id) != before.owned_units[id]: return "原持有单位发生改变。" + id
	for id: String in before.content_grants:
		if before.content_grants[id] and not after.content_grants.get(id, false): return "原凭证丢失。" + id
	for key: String in before.merged(after):
		if key not in allowed and before.get(key) != after.get(key): return "无关字段发生改变。" + key
	return ""

static func _verify(state: MapLoadoutState, encoded: String, expected: Dictionary) -> String:
	var parser := JSON.new()
	if parser.parse(encoded) != OK or not parser.data is Dictionary: return "候选文件解析失败。"
	var copy := MapLoadoutStore.candidate_from_snapshot(state, parser.data)
	if not copy.error.is_empty(): return copy.error
	if Files.encode_snapshot(copy.state.snapshot()) != Files.encode_snapshot(expected): return "候选回读与预演不符。"
	return ""

static func _write_checked(path: String, text: String) -> String:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return "无法创建 " + path.get_file()
	var stored := file.store_string(text)
	file.flush()
	var code := file.get_error()
	file.close()
	if not stored or code != OK or _digest(path) != text.sha256_text():
		return "文件写入或哈希核对失败。" + path.get_file()
	return ""

static func _publish(state: MapLoadoutState, encoded: String, expected: Dictionary, report: Dictionary, inputs: Dictionary) -> String:
	var dir := DirAccess.open("res://")
	for part in ["artifacts", "save-maintenance"]:
		if dir == null or dir.is_link(part): return "输出目录不可用或为链接。"
		if not dir.dir_exists(part) and dir.make_dir(part) != OK: return "不能创建独立输出目录。"
		if dir.change_dir(part) != OK: return "无法进入输出目录。"
	var name := "%s-%d-%d-%d" % [report.tool, int(Time.get_unix_time_from_system()), OS.get_process_id(), Time.get_ticks_usec()]
	var stage := "." + name + ".tmp"
	if dir.dir_exists(name) or dir.file_exists(name) or dir.make_dir(stage) != OK:
		return "无法独占新的候选目录。"
	var temp := OUTPUT.path_join(stage)
	var candidate := temp.path_join("candidate.json")
	var summary := temp.path_join("report.json")
	report.candidate = OUTPUT.path_join(name).path_join("candidate.json")
	var error := _write_checked(candidate, encoded)
	if error.is_empty(): error = _verify(state, FileAccess.get_file_as_string(candidate), expected)
	if error.is_empty(): error = _write_checked(summary, JSON.stringify(report, "\t"))
	if error.is_empty() and not _unchanged(inputs): error = "源文件或学习附档已改变，请重试。"
	if error.is_empty() and (dir.dir_exists(name) or dir.file_exists(name) or dir.rename(stage, name) != OK):
		error = "候选与核验报告未能同时发布。"
	if not error.is_empty():
		for path in [summary, candidate]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if dir.remove(stage) != OK: error += " 请检查未发布的暂存目录 " + temp
	return error
