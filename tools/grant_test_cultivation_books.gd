extends SceneTree
const Maintenance = preload("res://tools/save_maintenance.gd")
const RECEIPT := "test.cultivation_books.20261019"

static func prepare(state: MapLoadoutState) -> Dictionary:
	var denied := Maintenance.test_error(state)
	if not denied.is_empty(): return {"error": denied}
	var next := state.snapshot()
	var added := 0
	if not next.content_grants.get(RECEIPT, false):
		for id: String in state.registry.library.books:
			if id in next.owned_units.values(): continue
			var unit_id := "grant.%s.%s" % [RECEIPT, id]
			if next.owned_units.has(unit_id): return {"error": "功法补发单位ID冲突。"}
			next.owned_units[unit_id] = id
			added += 1
		next.content_grants[RECEIPT] = true
	return {"error": "", "snapshot": next, "added": added}

func _initialize() -> void:
	Maintenance.run.call_deferred(self, "grant_test_cultivation_books", prepare)
