extends "res://tests/equipment_revision_tests.gd"

func trio(ids: Array) -> PartyMemberState:
	var member := actor()
	for index in 3:
		check(member.inventory.add_item(["body","arm","leg"][index], ids[index], [Vector2i(1,1),Vector2i(0,1),Vector2i(0,2)][index]), "trio fits")
	return member

func check_duplicate_bodies() -> void:
	for first in [true, false]:
		var p := actor()
		for id in (["far", "near"] if first else ["near", "far"]):
			var cell := Vector2i(5, 4) if id == "far" else Vector2i(1, 1)
			check(p.inventory.add_item(id, "base.map_item.coarse_cloth_armor", cell), "duplicate body")
		check(p.inventory.add_item("arm", "base.map_item.t01_0014", Vector2i(0, 1)), "adjacent arm")
		check(p.inventory.add_item("leg", "base.map_item.t01_0015", Vector2i(0, 2)), "adjacent leg")
		var b := T01CombatRules.inventory_link_bonus(p.inventory, registry)
		check(b.capacity == 2 and b.stamina_recovery == {"near": 2}, "skip unlinked body regardless of insertion")
		check(p.inventory.add_item("arm2", "base.map_item.t01_0014", Vector2i(4, 4)), "second arm")
		check(p.inventory.add_item("leg2", "base.map_item.t01_0015", Vector2i(4, 5)), "second leg")
		b = T01CombatRules.inventory_link_bonus(p.inventory, registry)
		check(b.capacity == 2 and b.recovery == {"near": 1}, "only first linked body in board order")
		b = T01CombatRules.inventory_link_bonus(p.inventory, registry, "arm")
		check(b.capacity == 2 and b.recovery == {"far": 1}, "exclude removed arm before choosing")
	var pair := trio(["base.map_item.coarse_cloth_armor", "base.map_item.t01_0014", "base.map_item.t01_0015"])
	check(pair.inventory.add_item("water", "base.map_item.t01_0056", Vector2i(5, 1)), "second set")
	check(pair.inventory.add_item("arm2", "base.map_item.t01_0066", Vector2i(4, 1)), "water arm")
	check(pair.inventory.add_item("leg2", "base.map_item.t01_0070", Vector2i(4, 2)), "water leg")
	var both := T01CombatRules.inventory_link_bonus(pair.inventory, registry)
	check(both.capacity == 5 and both.recovery.size() == 2, "same lineage, distinct sets")

func run() -> void:
	check(registry.load_base_content(), "base registry")
	var loaded := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(), "catalog")
	if not loaded.error.is_empty(): quit(1); return
	registry = loaded.state.registry
	check_duplicate_bodies()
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
					sim.t01.activate("body",0)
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
	check_body_only_links()
	check_enhanced_cloth()
	check_leather_and_cloud()
	check_element_sets()
	print("ARMOR LINK QUALITY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check_element_sets() -> void:
	const A := "base.map_item.addition_"
	var sets := [
		[[A+"jinluyi", A+"jinluhubi", A+"jinluhutui"], [4,5.5,7], [5,6,7], "反锋", 2],
		[[A+"dieyanjia", A+"dieyanhubi", A+"dieyanjingjia"], [10,13,17], [6,7,9], "坚韧", 2],
		[[A+"tingyupao", PREFIX+"tingyuxiu", A+"yuwenhutui"], [0,0,0], [9,11,13], "润脉", 2],
		[[A+"liufengfayi", A+"liufenghuxiu", A+"liufenglv"], [0,0,0], [5,6,7], "轻灵", 2],
		[[A+"liaohuoyi", "base.map_item.t01_0079", A+"liaohuohutui"], [5.5,7,9], [7,8,10], "附炎", 3]]
	for row: Array in sets:
		for level in 3:
			var player := trio(row[0])
			player.definition.cultivation_layer = 10
			for slot in ["body", "arm", "leg"]:
				player.inventory._instances[slot].units[0].enhancement_level = level
			var enemy := actor()
			enemy.id = "sets.enemy"
			enemy.definition.id = enemy.id
			var sim := BattleSimulation.new([player], [enemy], registry)
			sim.time_limit_usec = 10_000_000 # Keep an armor-only battle running through the sleeve cooldown.
			var label := "%s +%d" % [row[0][0], level]
			check(sim.start(), label + " starts")
			var opening_barrier: int = 0
			if row[0][0] == A+"tingyupao": opening_barrier = row[2][level]
			if row[0][0] == A+"liufengfayi": opening_barrier = row[2][level] + 2 + level
			check(player.armor == row[1][level] and player.barrier == opening_barrier and sim.t01.layers(player,row[3]) == 0, label + " opening")
			sim.cultivation.spend_barrier(player,opening_barrier)
			player.armor = 0
			player.spirit = 0
			var spirit := player.spirit
			sim.t01.activate("body", 0)
			check(sim.t01.layers(player,row[3]) == row[4], label + " combined status")
			if row[0][0] == A+"tingyupao":
				check(player.barrier == row[2][level] and player.spirit == 0, label + " robe grants barrier without spirit")
				check(sim.t01.link_bonus(player).barrier_capacity == 8 and T01CombatRules.barrier_capacity(player) == 20 + [28,33,41][level], label + " set capacity")
				check(player.maximum("spirit") == player.definition.max_spirit + [8,10,12][level], label + " battle spirit capacity")
				sim.equipment.dispatch(player, "spell", 4_000_000, {})
				check(player.barrier == row[2][level]+3+level and player.spirit == 0, label + " sleeve grants separately without spirit")
				check(sim.t01.layers(player, "润脉") == 2, label + " sleeve does not duplicate robe buff")
				check(T01CombatRules.inventory_link_bonus(player.inventory, registry, "leg").barrier_capacity == 0, label + " missing leg removes bonus")
			elif row[0][0] == A+"liufengfayi":
				check(player.barrier == row[2][level] and player.spirit == 0, label + " wind barrier without spirit")
				check(is_equal_approx(EquipmentMechanics.passive(player,"evasion"), [.02,.03,.04][level]), label + " evasion")
				player.barrier = T01CombatRules.barrier_capacity(player)
				check(not sim.equipment.can_activate("arm", 0) and sim.equipment.can_activate("body", 0), label + " full barrier blocks only sleeve")
				for tick in 41 - level * 5: sim.advance(.1)
				check(player.spirit == 0 and sim.state.item_runtime.arm.activation_count == 0, label + " full barrier skips sleeve")
				player.barrier -= 5
				sim._wake_items(sim.state.time_usec)
				sim.advance(.1)
				check(player.spirit == 0 and sim.state.item_runtime.arm.activation_count == 1, label + " ready sleeve triggers after barrier loss")
			else:
				check(player.armor == row[2][level] and player.spirit == spirit, label + " body armor")

func check_enhanced_cloth() -> void:
	var player := trio(["base.map_item.coarse_cloth_armor","base.map_item.t01_0014","base.map_item.t01_0015"])
	player.inventory._instances.body.units[0].enhancement_level = 2
	var enemy := actor()
	enemy.id = "cloth.enemy"
	enemy.definition.id = enemy.id
	var sim := BattleSimulation.new([player], [enemy], registry)
	player.stamina = 40
	check(sim.start() and player.armor == 3.5 and player.stamina == 40, "cloth +2 opening: body 2.5, limbs 0.5 each, no stamina")
	player.armor = 0
	sim.t01.activate("body", 0)
	check(player.armor == 5 and player.stamina == 42, "cloth +2 linked body restores 5 armor and 2 stamina")

func check_body_only_links() -> void:
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/inventory_items.json"))
	var sets := 0
	for body: Dictionary in catalog:
		if body.get("subcategory") != "身甲" or not body.has("lineage"): continue
		var parts := {}
		for part: Dictionary in catalog:
			if part.get("lineage") == body.lineage and part.quality == body.quality:
				parts[part.subcategory] = part.id
		if not parts.has_all(["护具·臂", "护具·腿"]): continue
		var member := trio([body.id, parts["护具·臂"], parts["护具·腿"]])
		var bonus := T01CombatRules.inventory_link_bonus(member.inventory,registry)
		var removed := T01CombatRules.inventory_link_bonus(member.inventory,registry,"body")
		check(bonus.capacity + bonus.barrier_capacity > 0 and removed.capacity + removed.barrier_capacity == 0, body.name + " capacity needs the body")
		for key in ["recovery", "barrier_recovery", "stamina_recovery", "periodic_status", "reactive_status"]:
			check((bonus[key].is_empty() or bonus[key].keys() == ["body"]) and removed[key].is_empty(), body.name + " body only: " + key)
		sets += 1
	check(sets == 15, "all fifteen armor sets")

func check_leather_and_cloud() -> void:
	var parts := ["t01_0060", "t01_0072", "t01_0064", "t01_0068"]
	for i in parts.size():
		for j in range(i+1, parts.size()):
			var player := actor()
			check(player.inventory.add_item("body","base.map_item.t01_0055", Vector2i.ZERO), "leather body")
			check(player.inventory.add_item("a","base.map_item."+parts[i],Vector2i(1,0)), "adjacent first part")
			check(player.inventory.add_item("b","base.map_item."+parts[j],Vector2i(6,6)), "remote second part")
			check(T01CombatRules.inventory_link_bonus(player.inventory,registry).capacity == 0, "remote leather part excluded")
			check(player.inventory.move_item("b", Vector2i(1,2)) and T01CombatRules.inventory_link_bonus(player.inventory,registry).capacity == 0, "diagonal excluded")
			check(player.inventory.move_item("b", Vector2i(1,1)), "second part beside lower body cell")
			var bonus := T01CombatRules.inventory_link_bonus(player.inventory,registry)
			check(bonus.capacity == 3 and bonus.recovery.body == 1 and bonus.stamina_recovery.body == 3, "any distinct leather pair")
			check(T01CombatRules.inventory_link_bonus(player.inventory,registry,"body").capacity == 0, "leather requires body")
	var duplicate := trio(["base.map_item.t01_0055","base.map_item.t01_0064","base.map_item.t01_0064"])
	check(T01CombatRules.inventory_link_bonus(duplicate.inventory,registry).capacity == 0, "duplicates are not different parts")
	for level in 3:
		var player := trio(["base.map_item.addition_xingyunjia","base.map_item.addition_xingyunhubi",PREFIX+"xingyunhutui"])
		# Qi refining layer one can hold only one stack of the two-stack set effect.
		player.definition.cultivation_layer = 2
		for entry: Dictionary in player.inventory.get_instances():
			player.inventory._instances[entry.instance_id].units[0].enhancement_level = level
		var enemy := actor()
		check(enemy.inventory.add_item("enemy.weapon", "base.map_item.t01_0005", Vector2i.ZERO), "keep cloud fixture in battle")
		enemy.id = "cloud.enemy"
		enemy.definition.id = enemy.id
		var sim := BattleSimulation.new([player], [enemy], registry)
		check(sim.start() and sim.state.phase == GameState.Phase.BATTLE, "cloud set stays in battle")
		check(player.armor == [5.5, 6.5, 8.0][level], "cloud linked body and arm each grant half, passive legs grant none")
		check(sim.t01.link_bonus(player).capacity == 10 and sim.t01.layers(player,"轻灵") == 0, "cloud capacity without early buff")
		check(is_equal_approx(EquipmentMechanics.passive(player,"evasion"), [.04,.05,.06][level]), "enhanced cloud evasion")
		player.armor = 0
		sim.t01.activate("body", 0)
		check(player.armor == [9,10,12][level], "cloud body periodic armor remains full")
		check(sim.t01.layers(player,"轻灵") == 2, "cloud body periodic agility bonus")
		check(player.inventory.move_item("leg",Vector2i(6,6)) and sim.t01.link_bonus(player).capacity == 0, "cloud requires adjacency")
