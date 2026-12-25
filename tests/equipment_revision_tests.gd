extends SceneTree
## Focused checks for the confirmed 2026-11-18 item revisions; no player saves.
var checks := 0
var failures := 0
var registry := ContentRegistry.new()
const PREFIX := "base.map_item.expansion_"

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func actor() -> PartyMemberState:
	var raw := registry.get_character("base.character.chen_yu").duplicate(true)
	raw.max_hp = 500
	raw.max_stamina = 300
	raw.max_spirit = 300
	raw.cultivation_rank = "base.cultivation.qi_refining"
	var member := PartyMemberState.new(raw, registry)
	member.board = null
	member.reset_resources()
	member.inventory = InventoryState.new(registry, Vector2i(8, 8))
	return member

func battle(code: String, level: int) -> BattleSimulation:
	var player := actor()
	check(player.inventory.add_item("main", PREFIX + code, Vector2i.ZERO), "equip main")
	player.inventory._instances.main.units[0].enhancement_level = level
	check(player.inventory.add_item("keep", "base.map_item.t01_0005", Vector2i(7, 7)), "equip weapon")
	var enemy := actor()
	enemy.id = "test.enemy"
	enemy.definition.id = enemy.id
	enemy.definition.food_modifiers = {"evasion": 1.0}
	return BattleSimulation.new([player], [enemy], registry)

func run() -> void:
	check(registry.load_base_content(), "base registry")
	var loaded := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(), "catalog: " + loaded.error)
	if not loaded.error.is_empty(): quit(1); return
	registry = loaded.state.registry
	for stage in 3:
		var mirror := EquipmentEnhancement.item(registry.get_item(PREFIX + "mingmujing"), stage)
		check(is_equal_approx(mirror.combat.equipment_rules.accuracy, [.06, .08, .10][stage]), "mirror 6/8/10")
		check(ItemTooltip.effect_text(mirror).contains("提高%d个百分点" % [6, 8, 10][stage]), "mirror tooltip")
		check(ItemTooltip.effect_text(mirror).contains("同件只取最高值"), "mirror wording")
		var sim := battle("mingmujing", stage)
		check(sim.start(), "mirror start: " + sim.configuration_error)
		check(is_equal_approx(sim.equipment.accuracy("keep", 0), [.06, .08, .10][stage]), "actual weapon accuracy bonus")
		var player: PartyMemberState = sim.state.teams[0][0]
		check(player.inventory.add_item("second", PREFIX + "mingmujing", Vector2i(2, 0)), "second mirror")
		check(is_equal_approx(EquipmentMechanics.passive(player, "accuracy"), [.06, .08, .10][stage]), "same item keeps highest, never sums")

		var shield := EquipmentEnhancement.item(registry.get_item(PREFIX + "huijidun"), stage)
		check(not shield.combat.has("hit_chance"), "shield has no base hit field")
		check(not ItemTooltip.effect_text(shield).contains("90%") and not ItemTooltip.effect_text(shield).contains("暴击"), "shield tooltip removed clauses")
		sim = battle("huijidun", stage)
		check(sim.start(), "shield start: " + sim.configuration_error)
		player = sim.state.teams[0][0]
		var enemy: PartyMemberState = sim.state.teams[1][0]
		var at := shield.cooldown_usec + 100000
		for i in ceili(float(at) / 100000): sim.advance(.1)
		check(sim.state.item_runtime.main.prepared, "shield prepared")
		var before_hp := enemy.hp
		var before_stamina := player.stamina
		sim.t01.forced_rolls = [.9999, .0]
		sim.equipment.dispatch(player, "attacked", at, {"enemy": enemy})
		var expected_damage := float([10, 13, 17][stage]) * EffectSystem.armor_multiplier("钝击", enemy.armor_type)
		check(is_equal_approx(before_hp - enemy.hp, expected_damage), "shield direct noncritical damage despite evasion")
		check(sim.t01.forced_rolls.size() == 2, "shield consumes neither hit nor critical random rolls")
		check(player.stamina == before_stamina - [2,3,4][stage], "shield stage fee paid once")
		check(not sim.state.item_runtime.main.prepared, "shield restarts cooldown")
		var after_hp := enemy.hp
		sim.equipment.dispatch(player, "attacked", at, {"enemy": enemy})
		check(enemy.hp == after_hp and player.stamina == before_stamina - [2,3,4][stage], "unready shield cannot retaliate twice")

		var bottle := EquipmentEnhancement.item(registry.get_item(PREFIX + "chengluping"), stage)
		check(bottle.effects[0].effect == "restore_instant", "bottle full resource ceiling")
		check(not ItemTooltip.effect_text(bottle).contains("2/3"), "bottle tooltip has no fraction cap")
		sim = battle("chengluping", stage)
		check(sim.start(), "bottle start")
		player = sim.state.teams[0][0]
		player.hp = 400
		var before_spirit := player.spirit
		check(sim.t01.can_activate(player, bottle, 0) and sim.equipment.can_activate("main", 0), "bottle can heal above two thirds")
		sim.t01.activate("main", 0)
		check(player.hp == 400 + [6, 8, 10][stage], "bottle heals above two thirds")
		check(player.spirit == before_spirit - [1,2,2][stage], "bottle stage fee")
		player.hp = 499
		sim.t01.activate("main", 0)
		check(player.hp == 500, "bottle reaches full hp without overflow")
		check(not sim.equipment.can_activate("main", 0), "full bottle does not activate")
		var full_spirit := player.spirit
		for i in 81: sim.advance(.1)
		check(player.spirit == full_spirit, "scheduled full bottle does not pay")

	var capped_count := 0
	for id: String in registry._items:
		var item := registry.get_item(id)
		if item.combat.get("authored_description", false): continue
		for effect: Dictionary in item.effects:
			if effect.effect != "restore_capped": continue
			capped_count += 1
			var text := ItemTooltip.effect_text(item)
			check(text.contains("点%s，最多恢复至上限" % ItemTooltip.RESOURCES[effect.resource]), "cap names resource once after amount")
			check(not text.contains("向下取整") and not text.contains("该资源"), "cap wording concise")
	check(capped_count > 0, "generic capped tooltip covered")
	var capped_sim := battle("jiexipei", 0)
	check(capped_sim.start(), "capped item start")
	var capped_player: PartyMemberState = capped_sim.state.teams[0][0]
	capped_player.definition.max_stamina = 7
	capped_player.stamina = 0
	capped_sim.t01.activate("main", 0)
	check(capped_player.stamina == 4, "other resource caps still floor 7*2/3 to 4")
	var result := {"checks": checks, "failures": failures}
	DirAccess.make_dir_recursive_absolute("res://artifacts/equipment-revision-20261118")
	var file := FileAccess.open("res://artifacts/equipment-revision-20261118/runtime-result.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print("EQUIPMENT REVISION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
