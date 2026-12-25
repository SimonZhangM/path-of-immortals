class_name PartyMemberState
extends RefCounted

# Explicit test-save access; never changes learned levels or chosen branches.
var test_spell_access := false

var id: String
var definition: Dictionary
var knowledge := CultivationKnowledge.new()
# Standalone previews without a growth record retain their full-strength baseline.
var roots: Array
var inventory: InventoryState
var board: BoardLayout
var combat_tracking := false
var combat_hp_loss := 0.0
var completed_hp_recoveries := {}
var hp: float:
	set(value):
		if combat_tracking and value < hp: combat_hp_loss += hp-value
		hp = value
var stamina: float
var spirit: float
var combat_statuses: Dictionary = {}
var barrier := 0.0
var barrier_sources: Array = []
var sword_screen: Dictionary = {}
var weapon_enchantment: Dictionary = {}
var mountain_guard: Dictionary = {}
var mountain_strike: Dictionary = {}
var stored_armor_loss := 0.0
var return_edge := ""
var thunder_shields: Array[float] = []
var thunder_shield_origins: Array[Dictionary] = []
var paralyzed_until := 0
var frozen_until := 0
var temporary_effects: Dictionary = {}
var pending_item_attacks: Dictionary = {}
var pending_attack_origins: Dictionary = {}
var body_element := "base.element.none"
var defense_element := "base.element.none"
var armor: float = 0.0
var toxin_stacks: int = 0
var toxin_immune_until_usec: int = 0
var toxin_next_tick_usec: int = 0
var toxin_version: int = 0
var toxin_source: Dictionary = {}
var armor_capacity_sources: Dictionary = {}
var armor_type_sources: Dictionary = {}
var armor_choice := ""
var armor_candidates: Array[String] = []
var armor_choice_required := false
var armor_type: String:
	get:
		return String(definition.get("innate_armor_type", "无甲")) if armor_type_sources.is_empty() else String(armor_type_sources.values()[0])
var cultivation_rank_id: String = ""
var _registry: ContentRegistry
var _defense_items_revision := -1
var _defense_items: Dictionary = {}
var _barrier_equipment_revision := -1
var _barrier_equipment_capacity := 0.0
var cultivation: Dictionary:
	get:
		return _registry.get_cultivation(cultivation_rank_id)
var max_hp_sources: Dictionary = {}
var defense_sources: Dictionary = {}
var defense: int:
	get:
		var total := 0
		for value in defense_sources.values():
			total += int(value)
		return total

func _init(raw: Dictionary, registry: ContentRegistry) -> void:
	_registry = registry
	definition = raw.duplicate(true)
	roots = raw.get("roots", CultivationGrowth.ELEMENTS).duplicate()
	cultivation_rank_id = raw.get("cultivation_rank", "")
	id = raw["id"]
	board = registry.get_board(raw.get("board_layout", ""))
	inventory = InventoryState.for_board(registry, board if board != null else BoardLayout.plain())
	reset_resources()

func technique_scale(element: String) -> float:
	return 1.0 if CultivationGrowth.has_root(roots, element) else 0.5

func set_cultivation_rank(rank_id: String) -> bool:
	if _registry.get_cultivation(rank_id).is_empty():
		return false
	cultivation_rank_id = rank_id
	if cultivation_rank_id == "base.cultivation.mortal": spirit = 0
	return true

func equip_definition_loadout() -> void:
	var index := 0
	for entry: Dictionary in definition.get("loadout", []):
		var instance_id := "run.%s.organ.%d" % [id, index]
		var added := inventory.add_item(instance_id, entry.item_id, Vector2i(entry.cell[0], entry.cell[1]))
		assert(added, "Registry-validated enemy loadout must fit")
		var item := _registry.item_for_entry(entry)
		armor_capacity_sources[instance_id] = item.armor_capacity
		index += 1
	var equipped_type := preload("res://scripts/simulation/armor_type_selection.gd").select(inventory.get_instances(), _registry)
	if not equipped_type.is_empty():
		armor_type_sources["loadout"] = equipped_type

# Presentation eligibility reads equipped definitions, not capacity granted by rank.
func has_defense_item(resource: String) -> bool:
	if _defense_items_revision == inventory.revision:
		return _defense_items.get(resource, false)
	_defense_items_revision = inventory.revision
	_defense_items = {"armor": false, "barrier": false}
	for entry: Dictionary in inventory.get_instances():
		var item := _registry.item_for_entry(entry)
		if item.armor_capacity > 0:
			_defense_items.armor = true
		if item.barrier_capacity > 0:
			_defense_items.barrier = true
		var equipment := EquipmentMechanics.config(item)
		if equipment.get("action") == "armor" or equipment.get("op") == "opening_armor":
			_defense_items.armor = true
		if equipment.get("action")=="barrier" or equipment.get("barrier_capacity",0)>0:
			_defense_items.barrier = true
		for effect: Dictionary in item.effects:
			if effect.get("effect") == "restore_armor" or effect.get("resource") == "armor":
				_defense_items.armor = true
			if effect.get("effect") == "barrier" or effect.get("opcode") == "weapon_barrier":
				_defense_items.barrier = true
	return _defense_items.get(resource, false)

func maximum(resource: String) -> int:
	if resource == "spirit" and cultivation_rank_id == "base.cultivation.mortal": return 0
	if resource == "armor":
		var total := int(definition.get("innate_armor_capacity", 0))
		for bonus in armor_capacity_sources.values():
			total += int(bonus)
		return total
	var value := int(definition["max_" + resource]) + (board.resource_bonus(resource) if board != null else 0)
	if resource=="spirit": value+=int(EquipmentMechanics.passive(self,"spirit_capacity"))
	for entry: Dictionary in inventory.get_instances():
		value += int(_registry.item_for_entry(entry).combat.get("resource_bonuses", {}).get(resource, 0))
	if resource == "hp":
		for bonus in max_hp_sources.values():
			value += int(bonus)
	return value

func reset_resources() -> void:
	combat_tracking = false
	combat_hp_loss = 0.0
	combat_statuses.clear()
	temporary_effects.clear()
	pending_item_attacks.clear()
	pending_attack_origins.clear()

	barrier = 0
	barrier_sources.clear()
	sword_screen.clear()
	weapon_enchantment.clear()
	mountain_guard.clear()
	mountain_strike.clear()
	stored_armor_loss = 0.0
	return_edge = ""
	thunder_shields.clear()
	thunder_shield_origins.clear()
	paralyzed_until = 0
	frozen_until = 0
	reset_toxin()
	max_hp_sources.clear()
	defense_sources.clear()
	armor_capacity_sources.clear()
	armor_type_sources.clear()
	armor = 0
	hp = maximum("hp")
	stamina = maximum("stamina")
	spirit = maximum("spirit")

func remove_armor_source(source_id: String) -> void:
	armor_capacity_sources.erase(source_id)
	armor_type_sources.erase(source_id)
	armor = minf(armor, maximum("armor"))

# 毒蚀 applications go through this gate; immunity uses combat time, not wall time.
func apply_toxin(stacks: int, at_usec: int, source: Dictionary = {}) -> bool:
	if stacks <= 0 or hp <= 0 or at_usec < toxin_immune_until_usec:
		return false
	if toxin_stacks == 0:
		toxin_version += 1
		toxin_next_tick_usec = at_usec + 1_000_000
		toxin_source = source.duplicate()
	elif toxin_source != source:
		# This legacy pool has no per-layer ownership. Never credit a mixed
		# pool to the last item, even if that item applies more layers later.
		toxin_source = {"side": source.side} if source.has("side") else {}
	toxin_stacks += stacks
	return true

func can_use_item(item: ItemData) -> bool:
	if item != null and not cultivation_rank_id.is_empty() and int(cultivation.get("order",0))<int(item.combat.get("required_use_realm_order",0)): return false
	if item != null and item.category == "book": return true
	if item != null and item.category == "spell": return test_spell_access or knowledge.knows_spell(item.combat)
	# Creatures without cultivation use innate attacks, not player equipment ranks.
	return item != null and (cultivation_rank_id.is_empty() or MapItemQuality.usable(item.quality, cultivation))

func reset_toxin() -> void:
	toxin_immune_until_usec = 0
	toxin_stacks = 0
	toxin_next_tick_usec = 0
	toxin_version += 1
	toxin_source.clear()

func cleanse_toxin(at_usec: int, immunity_usec: int) -> void:
	var until := maxi(toxin_immune_until_usec, at_usec + immunity_usec)
	reset_toxin()
	toxin_immune_until_usec = until
