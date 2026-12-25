extends RefCounted
## Only body armor has a class. Other pieces still validate their materials.
const PATH := "res://data/equipment/material_catalog.json"
const ARMOR_SLOTS := ["身甲", "头具", "护具·臂", "护具·腿", "护具·肩", "护具·腰", "盾"]
static var _catalog: Dictionary = {}

static func catalog() -> Dictionary:
	if _catalog.is_empty():
		_catalog = JSON.parse_string(FileAccess.get_file_as_string(PATH)).materials
	return _catalog

static func armor_type(tags: Array, legacy_fallback: String = "") -> String:
	if tags.is_empty(): return legacy_fallback
	return str(catalog().get(tags[0], {}).get("armor_type", ""))

static func validation_error(raw: Dictionary) -> String:
	var tags: Variant = raw.get("material_tags", raw.get("combat", {}).get("material_tags", []))
	if not tags is Array: return "material_tags must be an array"
	var seen := {}
	for tag: Variant in tags:
		if not tag is String or not catalog().has(tag) or seen.has(tag):
			return "Unknown or duplicate item material: " + str(tag)
		seen[tag] = true
	if raw.get("rule_version", 0) != 1 or raw.get("category", raw.get("type", "")) != "armor":
		return ""
	var id := str(raw.get("id", ""))
	var slot: Variant = raw.get("armor_slot", raw.get("subcategory", ""))
	# Authored enemy parts such as the trial puppet have no player material tags.
	if id.begins_with("base.map_item.") and (slot not in ARMOR_SLOTS or tags.is_empty()):
		return "Player armor requires a slot and material: " + id
	if slot not in ["身甲", "衣甲"]:
		if raw.has("armor_type") or raw.get("combat", {}).has("armor_type"):
			return "Only body armor may declare an armor class: " + id
	elif not tags.is_empty():
		var derived := armor_type(tags)
		if derived.is_empty() or derived != raw.get("armor_type", ""):
			return "Armor class must match its primary material: " + id
	return ""
