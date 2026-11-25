extends SceneTree
## Prepares an explicitly selected test save in a separate output file.

const EQUIPMENT_CATEGORIES := ["weapon", "armor", "artifact"]
const UNIT_PREFIX := "test.enhancement_inventory.20261115."

static func prepare(state: MapLoadoutState) -> Dictionary:
	if not state.is_test_save: return {"error": "只允许补充已标记的测试存档。"}
	var next := state.snapshot()
	var counts := {}
	for item_id: String in state.carried_owned().values():
		counts[item_id] = int(counts.get(item_id, 0)) + 1
	var targets := {}
	for item_id: String in counts:
		var category: String = state.records[item_id].category
		if category in EQUIPMENT_CATEGORIES: targets[item_id] = 5
		elif category in MapShop.Stock.MATERIAL_CATEGORIES: targets[item_id] = 10
	for path in ["res://data/maps/minerals.json", "res://data/maps/enhancement_materials.json"]:
		for record: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(path)):
			targets[record.id] = 10
	var added := 0
	for item_id: String in targets:
		var serial := 0
		for index in maxi(0, int(targets[item_id]) - int(counts.get(item_id, 0))):
			var unit_id := UNIT_PREFIX + item_id + ".%d" % serial
			while next.owned_units.has(unit_id):
				serial += 1
				unit_id = UNIT_PREFIX + item_id + ".%d" % serial
			next.owned_units[unit_id] = item_id
			added += 1
	next.test_allow_overcapacity_running = true
	return {"error": "", "snapshot": next, "targets": targets, "added": added}

func _initialize() -> void:
	run.call_deferred()

func fail(message: String) -> void:
	push_error(message)
	quit(1)

func run() -> void:
	var source := ""
	var output := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--source="): source = argument.trim_prefix("--source=")
		if argument.begins_with("--output="): output = argument.trim_prefix("--output=")
	if source.is_empty() or output.is_empty() or not FileAccess.file_exists(source):
		fail("请指定现有测试档--source与独立候选文件--output。"); return
	if ProjectSettings.globalize_path(source) == ProjectSettings.globalize_path(output):
		fail("候选文件必须与原存档分开。"); return
	var original: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
	var registry := ContentRegistry.new()
	if not registry.load_base_content(): fail(str(registry.errors)); return
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	if not made.error.is_empty(): fail(made.error); return
	var state: MapLoadoutState = made.state
	var error := state.restore(original)
	if not error.is_empty(): fail(error); return
	var prepared := prepare(state)
	if not prepared.error.is_empty(): fail(prepared.error); return
	error = state.restore(prepared.snapshot)
	if not error.is_empty(): fail(error); return
	for shop_path in ["qingshizhen_shop", "qingshizhen_blacksmith", "qingshizhen_herbalist", "qingshizhen_sect"]:
		var shop := MapShop.new()
		error = shop.load_catalog("res://data/shops/" + shop_path + ".json", state)
		if error.is_empty(): error = shop.ensure_stock(state, "")
		if not error.is_empty(): fail(error); return
	# Preserve unrelated raw save fields, including timestamps and character progress.
	var candidate: Dictionary = original.duplicate(true)
	candidate.owned_units = state.snapshot().owned_units
	candidate.is_test_save = true
	candidate.test_allow_overcapacity_running = true
	candidate.shop_stocks = state.shop_stocks.duplicate(true)
	error = state.restore(candidate)
	if not error.is_empty(): fail(error); return
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null: fail("无法写入候选文件。"); return
	file.store_string(JSON.stringify(candidate, "\t"))
	file.close()
	var report := {"added_units": prepared.added, "targets": prepared.targets, "bag_kinds": state.storage_used_slots(), "test_running_allowed": not state.storage_blocks_running()}
	file = FileAccess.open(output + ".report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("TEST INVENTORY: added %d, %d target kinds, capacity %d/%d, running allowed %s" % [prepared.added, prepared.targets.size(), state.storage_used_slots(), state.storage_capacity_limit(), not state.storage_blocks_running()])
	quit()
