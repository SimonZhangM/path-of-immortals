class_name LegacyCombatFixture
extends RefCounted

const ITEM_ID := "base.test.fire_sword"
const ARMOR_ID := "base.armor.iron_armor"
const CLAW_ID := "base.weapon.dog_claw"
const CLAW_INSTANCE := "run.enemy.0.claw"
const ENEMY_ID := "base.enemy.wild_dog"
const PARTY_IDS := [GameManager.PLAYER_ID, "base.character.role_2", "base.character.role_3"]
const STORAGE_IDS := ["base.weapon.qingfeng", "base.weapon.chixiao", "base.armor.xuantie", "base.armor.qinglin", "base.pill.huichun", "base.pill.yunling", "base.pill.yiqi"]

# Retain the historical V0.10 regression baseline explicitly. Real scenes use
# ContentRegistry and the default consumable-armor simulation, never this file.
class SampleRegistry extends ContentRegistry:
	func load_base_content() -> bool:
		if not super.load_base_content():
			return false
		_load_directory("res://tests/fixtures/battle_samples/items", "item")
		_load_directory("res://tests/fixtures/battle_samples/enemies", "enemy")
		_load_directory("res://tests/fixtures/battle_samples/characters", "character")
		return errors.is_empty()

class LegacyRegistry extends SampleRegistry:
	func load_base_content() -> bool:
		if not super.load_base_content():
			return false
		_load_directory("res://tests/fixtures/legacy_equipment", "item")
		if not errors.is_empty(): return false
		# Historical combat fixtures predate board resource bonuses.
		for board in _boards.values():
			board.resource_bonuses.clear()
		_traits.erase("base.trait.ward")
		return register_trait({"id": "base.trait.ward", "name": "护元", "kind": "passive", "cooldown": 0, "element": "base.element.earth", "effect": "defense", "value": 1, "description": "历史测试：为主角提供1点防御。"})

static func registry() -> ContentRegistry:
	return LegacyRegistry.new()

static func battle(allies: Array, enemies: Array, content: ContentRegistry, allies_support: Array = [], enemies_support: Array = []) -> BattleSimulation:
	return BattleSimulation.new(allies, enemies, content, allies_support, enemies_support, true)

static func configure(game: GameManager) -> void:
	game.registry = registry()
	if game.player_snapshot.is_empty():
		game.player_snapshot = {
			"character": JSON.parse_string(FileAccess.get_file_as_string("res://data/characters/chen_yu.json")),
			"companion_ids": PARTY_IDS.slice(1),
		}
	game.use_saved_loadout = false
	game.legacy_fixed_defense = true
	game.enemy_id = ENEMY_ID
	game.initial_enemy_equipment.assign([
		{"instance_id": CLAW_INSTANCE, "item_id": CLAW_ID, "cell": Vector2i(1, 1)}
	])
	game.initial_equipment.assign([
		{"instance_id": GameManager.SWORD_INSTANCE, "item_id": ITEM_ID, "cell": Vector2i.ZERO},
		{"instance_id": GameManager.ARMOR_INSTANCE, "item_id": ARMOR_ID, "cell": Vector2i(1, 1)}
	])
	game.initial_storage_ids.assign(STORAGE_IDS)

static func game() -> GameManager:
	var instance := GameManager.new()
	configure(instance)
	return instance
