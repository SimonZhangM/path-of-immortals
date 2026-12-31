extends RefCounted
## Persistent progress uses the same hundredths and layer costs as the player.
## Companions have no resource pools, experience or breakthrough preparation.

const Roster = preload("res://scripts/core/companion_roster.gd")
const MAX_LAYER := 10

static func initial() -> Dictionary:
	return {"realm": 1, "layer": 1, "progress": 0}

static func target(record: Dictionary) -> int:
	return 0 if record.layer == MAX_LAYER else CultivationGrowth.target(record)

static func valid(records: Variant, narrative: Dictionary) -> bool:
	if not records is Dictionary: return false
	for id: Variant in records:
		if not id is String or not Roster.joined(narrative, id): return false
		var row: Variant = records[id]
		if not row is Dictionary: return false
		for key in ["realm", "layer", "progress"]:
			if not ContentRegistry._nonnegative_integer(row.get(key)): return false
		if row.realm != 1 or row.layer < 1 or row.layer > MAX_LAYER: return false
		if row.layer == MAX_LAYER:
			if row.progress != 0: return false
		elif row.progress >= target(row): return false
	return true

# Old saves lack this field. Only confirmed recruits get a fresh record.
static func normalized(records: Dictionary, narrative: Dictionary) -> Dictionary:
	var result := {}
	for id in Roster.members(narrative):
		var row: Dictionary = records.get(id, initial())
		result[id] = {"realm": int(row.realm), "layer": int(row.layer), "progress": int(row.progress)}
	return result

# Mutate only the candidate record. Return the amount that fit before the cap.
static func award(record: Dictionary, amount: int) -> int:
	var remaining := amount
	while remaining > 0 and record.layer < MAX_LAYER:
		var required := target(record)
		var step := mini(remaining, required - int(record.progress))
		if step <= 0: break
		record.progress += step
		remaining -= step
		if record.progress == required:
			record.layer += 1
			record.progress = 0
	return amount - remaining

static func display(amount: int) -> String:
	return ("%.2f" % (amount / 100.0)).rstrip("0").trim_suffix(".")
