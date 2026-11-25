extends RefCounted
## Primary material determines armor class; display tags remain separate.
const PATH := "res://data/equipment/material_catalog.json"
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
	# Legacy prototypes and enemy anatomical components are not T01 armor items.
	if raw.get("rule_version", 0) == 1 and raw.get("category", raw.get("type", "")) == "armor" and not tags.is_empty():
		var derived := armor_type(tags)
		if derived.is_empty() or derived != raw.get("armor_type", ""):
			return "Armor class must match its primary material: " + str(raw.get("id", ""))
	return ""
