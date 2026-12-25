extends SceneTree
const Maintenance = preload("res://tools/save_maintenance.gd")
const EQUIPMENT_CATEGORIES := ["weapon", "armor", "artifact"]
const UNIT_PREFIX := "test.enhancement_inventory.20261115."

static func prepare(state: MapLoadoutState) -> Dictionary:
	var denied := Maintenance.test_error(state)
	if not denied.is_empty(): return {"error": denied}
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
	# Keep the reusable prepare() pure, including the shop refresh.
	var made := MapLoadoutStore.candidate_from_snapshot(state, next)
	if not made.error.is_empty(): return {"error": made.error}
	var staged: MapLoadoutState = made.state
	for shop_path in ["qingshizhen_shop", "qingshizhen_blacksmith", "qingshizhen_herbalist", "qingshizhen_sect"]:
		var shop := MapShop.new()
		var error := shop.load_catalog("res://data/shops/" + shop_path + ".json", staged)
		if error.is_empty(): error = shop.ensure_stock(staged, "")
		if not error.is_empty(): return {"error": error}
	return {"error": "", "snapshot": staged.snapshot(), "targets": targets, "added": added}

func _initialize() -> void:
	Maintenance.run.call_deferred(self, "prepare_test_enhancement_inventory", prepare)
