extends "res://tests/equipment_revision_tests.gd"

func trio(ids: Array) -> PartyMemberState:
	var member := actor()
	for index in 3:
		check(member.inventory.add_item(["body","arm","leg"][index], ids[index], [Vector2i(1,1),Vector2i(0,1),Vector2i(0,2)][index]), "trio fits")
	return member

func run() -> void:
	check(registry.load_base_content(), "base registry")
	var loaded := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(), "catalog")
	if not loaded.error.is_empty(): quit(1); return
	registry = loaded.state.registry
	var families := [
		[["coarse_cloth_armor","t01_0056"],["t01_0014","t01_0066"],["t01_0015","t01_0070"]],
		[["t01_0011","t01_0057"],["t01_0016","t01_0065"],["t01_0017","t01_0069"]],
		[["t01_0059"],["t01_0067"],["t01_0080"]]]
	var accepted := 0
	var rejected := 0
	for family in families.size():
		for b: String in families[family][0]:
			for a: String in families[family][1]:
				for l: String in families[family][2]:
					var ids := ["base.map_item."+b,"base.map_item."+a,"base.map_item."+l]
					var member := trio(ids)
					var base := registry.get_item(ids[0])
					var valid := base.quality == registry.get_item(ids[1]).quality and base.quality == registry.get_item(ids[2]).quality
					var enemy := actor()
					enemy.id = "link.enemy"
					enemy.definition.id = enemy.id
					var sim := BattleSimulation.new([member],[enemy],registry)
					check(sim.start(), "battle startup")
					var bonus := sim.t01.link_bonus(member)
					var amount := (2 if base.quality == "下品" else 3) if family == 0 else (3 if base.quality == "下品" else 4) if family == 1 else 3
					var recovery := 2 if family == 1 else 1
					if valid:
						accepted += 1
						check(bonus["barrier_capacity" if family == 2 else "capacity"] == amount, "same quality capacity")
						check(bonus["barrier_recovery" if family == 2 else "recovery"].get("body",0) == recovery, "same quality body bonus")
					else:
						rejected += 1
						check(bonus.capacity == 0 and bonus.barrier_capacity == 0 and bonus.recovery.is_empty() and bonus.barrier_recovery.is_empty() and bonus.stamina_recovery.is_empty(), "mixed quality grants no bonus")
					member.armor = 0
					member.barrier = 0
					member.stamina = 40
					sim.t01._activate("body",0)
					check(is_equal_approx(member.barrier if family == 2 else member.armor, base.effects[0].value + (recovery if valid else 0)), "actual periodic protection follows quality rule")
					check(member.stamina == 40 + (2 if valid and b == "coarse_cloth_armor" else 0), "mixed quality cannot gain cloth stamina")
	check(accepted == 5 and rejected == 12, "all 17 combinations covered")
	var member := trio(["base.map_item.t01_0056","base.map_item.t01_0014","base.map_item.t01_0070"])
	check(member.inventory.add_item("valid_arm","base.map_item.t01_0066",Vector2i(2,1)), "same quality alternative")
	member.inventory._instances.body.units[0].enhancement_level = 2
	var bonus := T01CombatRules.inventory_link_bonus(member.inventory,registry)
	check(bonus.capacity == 3 and bonus.recovery.get("body",0) == 1, "wrong quality first arm does not hide valid arm; enhancement levels may differ")
	check(T01CombatRules.inventory_link_bonus(member.inventory,registry,"valid_arm").capacity == 0, "removing only valid arm removes link")
	check(member.inventory.move_item("valid_arm",Vector2i(5,5)), "move valid arm away")
	check(T01CombatRules.inventory_link_bonus(member.inventory,registry).capacity == 0, "same quality still requires adjacency")
	print("ARMOR LINK QUALITY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
