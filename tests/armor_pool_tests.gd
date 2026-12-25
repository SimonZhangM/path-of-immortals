extends SceneTree

var checks := 0
var failures := 0
const CLOTH := "base.map_item.coarse_cloth_armor"
const HELMET := "base.map_item.old_iron_helmet"
const SHIELD := "base.map_item.round_wood_shield"
const SWORD := "base.map_item.qingshi_short_sword"

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func _fixture(support := false, weapon := true) -> Dictionary:
	var registry: ContentRegistry = LegacyCombatFixture.SampleRegistry.new()
	_check(registry.load_base_content(), "base content loads")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	_check(created.error.is_empty(), "all canonical items register")
	var hero := PartyMemberState.new(registry.get_character(GameManager.PLAYER_ID), registry)
	var opponent := PartyMemberState.new(registry.get_enemy(GameManager.ENEMY_ID), registry)
	opponent.hp = 1000
	hero.inventory.add_item("cloth", CLOTH, Vector2i(0, 0))
	hero.inventory.add_item("helmet", HELMET, Vector2i(0, 2))
	hero.inventory.add_item("shield", SHIELD, Vector2i(1, 0))
	if weapon:
		hero.inventory.add_item("sword", SWORD, Vector2i(2, 0))
	var companions: Array = []
	if support:
		var companion_data := registry.get_character(LegacyCombatFixture.PARTY_IDS[1])
		companion_data.traits = ["base.trait.ward"]
		companions.append(CompanionState.new(companion_data, registry))
	var battle := BattleSimulation.new([hero], [opponent], registry, companions)
	return {"registry": registry, "hero": hero, "opponent": opponent, "battle": battle, "loadout": created.state}

func _hit(fixture: Dictionary, amount: int) -> Dictionary:
	return EffectSystem.new().apply({"trigger": "on_activate", "effect": "damage", "value": amount}, fixture.battle.state, fixture.hero, fixture.battle.state.time_usec, {"side": 1, "owner_name": "测试目标", "item_id": "base.organ.shanlang_claw", "stamina_cost": 0})

func _check_replacement(registry: ContentRegistry) -> void:
	var game := GameManager.new()
	game.registry = registry
	var hero := PartyMemberState.new(registry.get_character(GameManager.PLAYER_ID), registry)
	var dummy := PartyMemberState.new(registry.get_enemy("base.enemy.shilianmukui"), registry)
	dummy.equip_definition_loadout()
	game.party.append(hero)
	game.enemies.append(dummy)
	_check(hero.inventory.add_item("cloth", CLOTH, Vector2i.ZERO), "equip cloth before starting")
	for id: String in ["iron", "leather"]:
		var item := "base.map_item.t01_0011" if id == "iron" else "base.map_item.t01_0055"
		game.storage.put({"item_id": item, "units": [{"id": id, "uses_left": 0}]})
	game.restart()
	game.set_speed(1.0)
	game.start_battle()
	game._process(8.0)
	game.pause_battle()
	_check(game.set_adjustment(true) and hero.armor == 4, "cloth fills naturally before paused replacement")
	_check(game.equip("iron", 0, Vector2i.ZERO), "replace cloth directly with iron")
	_check(hero.armor == 5 and hero.maximum("armor") == 5, "retain four and cap first iron grant at five")
	_check(game.equip("cloth", 0, Vector2i.ZERO) and hero.armor == 4, "returning cloth clamps only to final capacity")
	_check(game.equip("leather", 0, Vector2i.ZERO) and hero.armor == 6.5, "light armor adds half its first recovery to retained armor")
	_check(game.equip("iron", 0, Vector2i.ZERO) and hero.armor == 5, "lower capacity clamps even when swapping back")
	_check(game.unequip(0, "iron") and hero.armor == 0, "a separate removal really drops the pool to zero")
	_check(game.equip("iron", 0, Vector2i.ZERO) and hero.armor == 0, "no refund or second grant on re-entry")
	game.free()

func _run() -> void:
	var f := _fixture()
	_check_replacement(f.registry)
	var hero: PartyMemberState = f.hero
	var battle: BattleSimulation = f.battle
	# Base cloth, iron helmet and round shield contribute 4 + 1 + 1.
	_check(hero.maximum("armor") == 6 and hero.armor == 0, "capacity alone grants no armor before combat")
	_check(hero.armor_type == "轻甲" and f.registry.get_item(HELMET).armor_type.is_empty() and f.registry.get_item(SHIELD).armor_type.is_empty(), "body alone determines armor type")
	battle.start()
	_check(hero.armor == 2.5, "light body halves all three grants")
	var initial_stamina := hero.stamina
	_hit(f,3)
	battle.advance(3.499)
	_check(hero.armor == 0, "no armor before first cooldown")
	battle.advance(0.001)
	_check(hero.armor == 3, "helmet and shield restore at 3.5s")
	_check(hero.stamina == initial_stamina, "armor gains do not consume stamina")
	battle.advance(0.5)
	_check(hero.armor == 5, "cloth restores two at 4s")
	battle.advance(3)
	_check(hero.armor == 6, "repeated gains clamp to capacity")
	hero.defense_sources["obsolete"] = 100
	var hp_before := hero.hp
	var hit := _hit(f, 5)
	_check(hero.armor == 1 and hero.hp == hp_before and hit.armor_absorbed == 5, "armor spent before health")
	hit = _hit(f, 5)
	_check(hero.armor == 0 and hero.hp == hp_before-4 and hit.value == 4, "overflow subtracts only remaining damage")
	hit = _hit(f, 5)
	_check(hero.hp == hp_before-9 and hit.value == 5, "obsolete fixed defense ignored")
	var restore := EffectSystem.new().restore(hero, "armor", 99, 0, {})
	_check(restore.value == 6 and hero.armor == 6, "restore reports actual capped gain")
	battle.detach("cloth")
	var cloth := hero.inventory.take("cloth")
	_check(hero.maximum("armor") == 2 and hero.armor == 2, "removing body clamps current armor")
	hero.inventory.put(cloth, Vector2i.ZERO)
	battle.attach(hero, 0, "cloth", true)
	_check(hero.maximum("armor") == 6 and hero.armor == 2, "reinsert cap does not grant free armor")
	battle.advance(6.999)
	_check(battle.state.item_runtime.cloth.activation_count == 0, "insertion waits 3s plus 4s cooldown")
	battle.advance(0.001)
	_check(battle.state.item_runtime.cloth.activation_count == 1, "reinserted armor activates after 7s")
	var old_activation: int = battle.state.item_runtime.shield.activation_count
	var old_due: int = battle.state.item_runtime.shield.next_activation_usec
	_check(hero.inventory.move_item("shield", Vector2i(1, 1)), "armor can be rearranged within board")
	_check(battle.state.item_runtime.shield.activation_count == old_activation and battle.state.item_runtime.shield.next_activation_usec == old_due, "moving does not reset armor cooldown")
	battle.clock.paused = true
	var before := hero.armor
	battle.advance(10)
	_check(hero.armor == before, "pause freezes armor rotation")
	var guarded := _fixture(true)
	guarded.battle.start()
	guarded.battle.advance(4)
	_hit(guarded,6)
	guarded.battle.advance(1)
	_check(guarded.hero.armor == 2 and guarded.hero.maximum("armor") == 6, "ward restores two at 5s without raising capacity")
	var trait_data: Dictionary = guarded.registry.get_trait("base.trait.ward")
	_check(trait_data.kind == "active" and trait_data.cooldown == 5 and trait_data.effect == "restore_armor" and trait_data.value == 2, "actual ward definition matches user instruction")
	var peaceful := _fixture(true, false)
	peaceful.battle.start()
	_check(peaceful.battle.state.result == "draw", "armor and armor-only support cannot cause infinite peaceful combat")
	# An old weapon-only version1 save preserves positions and gains new starter gear.
	var state: MapLoadoutState = f.loadout
	var old := {"version": 1, "board_id": "base.board.bag", "placements": [{"instance_id": "owned." + SWORD + ".0", "item_id": SWORD, "cell": [2, 0]}]}
	_check(state.restore(old).is_empty() and state.inventory.get_instances().size() == 1 and state.inventory.get_instances()[0].cell == Vector2i(2, 0), "old save retains the equipped sword position")
	_check(state.storage.quantities_by_item().get(HELMET,0) == 1, "migration grants the missing helmet once")
	for entry in state.storage.entries():
		if entry.item_id == HELMET:
			_check(state.place(state.drag_data("storage", entry.instance_id), Vector2i(2, 2)), "1x1 helmet fits last free row")
	var saved := state.snapshot()
	var other: MapLoadoutState = _fixture().loadout
	_check(other.restore(saved).is_empty() and other.snapshot() == saved, "armor placement round-trips through versioned snapshot")
	var invalid := {"id": "test.invalid.helmet", "name": "错误甲型", "type": "armor", "tags": [], "effects": [], "cooldown": 0, "size": [1, 1], "armor_slot": "头盔", "armor_type": "轻甲"}
	_check(not f.registry.register_item(invalid), "helmet cannot carry an armor type")
	print("ARMOR POOL RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
