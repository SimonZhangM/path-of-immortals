class_name ItemData
extends RefCounted

var id: String
var raw_data: Dictionary
var enhanced_versions: Dictionary = {}
var display_name: String
var type: String
var tags: Array
var material_tags: Array # Internal art/content metadata; never merged into display tags.
var cooldown_usec: int
var stamina_cost: float
var spirit_cost: float
var rule_version := 0
var combat: Dictionary = {}
var training := false
var effects: Array
var grid_size: Vector2i
var icon_path: String
var uses_per_unit: int
var category: String
var quality: String
var quality_level: int:
	get:
		return MapItemQuality.level(quality)
var element: String
var defense: int
var armor_capacity: int
var barrier_capacity: int
var armor_type: String
var armor_slot: String

# Registry validates input before constructing an immutable-by-convention definition.
func _init(raw: Dictionary) -> void:
	raw_data = raw.duplicate(true)
	training = bool(raw.get("training", false))
	element = raw.get("element", "base.element.none")
	id = raw["id"]
	rule_version = int(raw.get("rule_version", 0))
	combat = raw.get("combat", {}).duplicate(true)
	spirit_cost = float(raw.get("spirit_cost", 0))
	display_name = raw["name"]
	type = raw["type"]
	tags = raw["tags"].duplicate()
	material_tags = raw.get("material_tags", combat.get("material_tags", [])).duplicate()
	cooldown_usec = roundi(float(raw["cooldown"]) * 1_000_000.0)
	stamina_cost = float(raw.get("stamina_cost", 0))
	effects = raw["effects"].duplicate(true)
	grid_size = Vector2i(int(raw["size"][0]), int(raw["size"][1]))
	icon_path = raw.get("icon", "")
	uses_per_unit = int(raw.get("uses_per_unit", 0))
	category = raw.get("category", type)
	quality = raw.get("quality", "凡品")
	defense = int(raw.get("defense", 0))
	armor_capacity = int(raw.get("armor_capacity", 0))
	barrier_capacity = int(raw.get("barrier_capacity", 0))
	armor_type = raw.get("armor_type", "")
	armor_slot = raw.get("armor_slot", "")

func is_consumable() -> bool:
	return uses_per_unit > 0

func effects_for(trigger: String) -> Array:
	return effects.filter(func(effect: Dictionary): return effect["trigger"] == trigger)

func organ_opening_barrier() -> float:
	if barrier_capacity <= 0 or cooldown_usec <= 0 or "器官" not in tags:
		return 0.0
	var amount := 0.0
	for effect: Dictionary in effects_for("on_activate"):
		if effect.effect == "barrier": amount += float(effect.value)
	return amount

func activation_damage_type() -> String:
	for effect: Dictionary in effects:
		if effect.trigger != "on_activate": continue
		if effect.effect == "damage": return effect.get("damage_type", "")
		if effect.effect == "talisman_action" and effect.has("attack_type"):
			return effect.attack_type
	return ""

func is_key_item() -> bool:
	return category == "key" or raw_data.get("key_item", false) or combat.get("key_item", false) or "关键物品" in tags

func key_equipment_allowed() -> bool:
	return not is_key_item() or raw_data.get("allow_key_equipment", false) or combat.get("allow_key_equipment", false)
