class_name EnemyPresentation
extends RefCounted

# Enemy-owned presentation. Encounter records describe the location and trigger only.
static func validation_error(value: Variant, require_art: bool = true) -> String:
	if not value is Dictionary: return "enemy presentation must be an object"
	for key in ["rank_label", "category_label", "description"]:
		if not value.get(key) is String or value[key].strip_edges().is_empty():
			return "enemy presentation missing " + key
	if not value.get("battle_background") is String: return "enemy background must be a path string"
	if (require_art or not value.battle_background.is_empty()) and not ResourceLoader.exists(value.battle_background, "Texture2D"):
		return "enemy battle background does not exist"
	var alignment: Variant = value.get("preview_alignment", [0.5, 0.5])
	if not alignment is Array or alignment.size() != 2:
		return "enemy preview alignment requires two normalized coordinates"
	for coordinate: Variant in alignment:
		if not (coordinate is int or coordinate is float) or not is_finite(coordinate) or coordinate < 0 or coordinate > 1:
			return "enemy preview alignment must be between zero and one"
	var traits: Variant = value.get("traits", [])
	if not traits is Array or traits.size() > 2: return "enemy traits require at most two labels"
	for caption: Variant in traits:
		if not caption is String or caption.strip_edges().is_empty(): return "invalid enemy trait"
	return ""

static func background_path(enemy: Dictionary) -> String:
	return enemy.get("presentation", {}).get("battle_background", "")

static func preview_alignment(enemy: Dictionary) -> Vector2:
	var coordinates: Array = enemy.get("presentation", {}).get("preview_alignment", [0.5, 0.5])
	return Vector2(coordinates[0], coordinates[1])

static func combat_tags(enemy: PartyMemberState) -> Dictionary:
	var armor := ""
	# Do not turn the runtime's implicit fallback into an approved classification.
	if enemy.definition.has("innate_armor_type") or not enemy.armor_type_sources.is_empty():
		armor = enemy.armor_type
	var attacks: Array[String] = []
	var missing: Array[String] = []
	if armor.is_empty(): missing.append("护甲类型")
	for entry: Dictionary in enemy.inventory.get_instances():
		var item := enemy._registry.get_item(entry.item_id)
		if item == null: continue
		for effect: Dictionary in item.effects:
			if effect.get("effect", "") != "damage": continue
			var kind: String = effect.get("damage_type", "")
			if kind.is_empty():
				if item.display_name not in missing: missing.append(item.display_name)
			elif kind not in attacks:
				attacks.append(kind)
	return {"armor": armor, "attacks": attacks, "missing": missing}
