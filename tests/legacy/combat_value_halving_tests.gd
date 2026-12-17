extends SceneTree

var registry: ContentRegistry = LegacyCombatFixture.SampleRegistry.new()
var checks := 0
var failures := 0
const Model = preload("res://scripts/map/map_enhancement_model.gd")

func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func fixture(item_id: String) -> BattleSimulation:
	var raw := registry.get_character("base.character.chen_yu").duplicate(true)
	raw.max_hp = 200; raw.max_stamina = 200; raw.max_spirit = 200
	var player := PartyMemberState.new(raw, registry)
	player.inventory = InventoryState.new(registry, Vector2i(4,4))
	check(player.inventory.add_item("scaled.item", item_id, Vector2i.ZERO), "equip " + item_id)
	check(player.inventory.add_item("keep.active", "base.map_item.t01_0005", Vector2i(3,0)), "weapon keeps recovery fixture active")
	var enemy_raw := registry.get_enemy("base.enemy.wild_dog").duplicate(true)
	enemy_raw.max_hp = 100000
	var enemy := PartyMemberState.new(enemy_raw, registry)
	return BattleSimulation.new([player], [enemy], registry)

func run() -> void:
	check(registry.load_base_content(), "load registry: " + str(registry.errors))
	if not registry.errors.is_empty(): quit(1); return
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "load authoritative catalog: " + created.error)
	if not created.error.is_empty(): quit(1); return
	var state: MapLoadoutState = created.state
	check(MapLoadoutStore.load_into(state, "").is_empty(), "initialize isolated growth")
	var source: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/inventory_items.json"))
	for record: Dictionary in source:
		var item := state.registry.get_item(record.id)
		if item == null: continue
		check(item.stamina_cost == record.get("base_stamina_cost",0), "runtime stamina " + record.id)
		check(item.spirit_cost == record.get("spirit_cost",0), "runtime spirit " + record.id)
		check(item.effects == record.get("effects",[]), "runtime effects " + record.id)
		check(item.armor_capacity == record.get("armor_capacity",0), "runtime armor " + record.id)
	registry = state.registry
	for row: Array in [
		["biyetengling",72,21,14,9], ["xiwenlingyuan",80,20,12,8],
		["taibeishiling",92,32,28,28], ["lanlinglingsun",68,12,30,6],
		["qingfenglingtang",68,42,24,7], ["yanbilingyuan_huguo",104,55,36,46],
		["yanbilingyuan_shouxue",120,63,40,53]]:
		var enemy := PartyMemberState.new(registry.get_enemy("base.enemy."+row[0]),registry)
		enemy.equip_definition_loadout()
		var opponent := PartyMemberState.new(registry.get_character("base.character.chen_yu"),registry)
		var sim := BattleSimulation.new([opponent],[enemy],registry)
		check(sim.start(), "enemy starts " + row[0])
		check(enemy.hp == row[1] and enemy.stamina == row[2] and enemy.spirit == row[3], "effective enemy resources including organ bonuses " + row[0])
		check(enemy.maximum("armor") == row[4] and enemy.armor == row[4], "enemy armor " + row[0])
		var before_hp := opponent.hp
		sim.advance(12.0, true)
		check(opponent.hp < before_hp or sim.state.is_finished(), "enemy actions remain executable " + row[0])
	var armor_sim := fixture("base.map_item.t01_0011")
	var armor_owner: PartyMemberState = armor_sim.state.teams[0][0]
	check(armor_sim.start() and armor_owner.maximum("armor") == 5 and armor_owner.armor == 0, "iron armor begins empty at reduced capacity")
	armor_sim.advance(9.0, true)
	check(armor_owner.armor == 3, "9 seconds restores rounded half of five")
	armor_sim.advance(9.0, true)
	check(armor_owner.armor == 5, "armor restoration respects reduced cap")
	var warm_sim := fixture("base.map_item.warm_jade")
	var warm_owner: PartyMemberState = warm_sim.state.teams[0][0]
	check(warm_sim.start(), "warm jade starts")
	warm_owner.hp = 10; warm_owner.stamina = 10
	warm_sim.advance(6.0, true)
	var restores: Array = warm_sim.drain_events().filter(func(e): return e.kind == "restore" and e.get("item_id","") == "base.map_item.warm_jade")
	check(restores.any(func(e):return e.resource == "hp" and e.value == 3), "warm jade actually heals three")
	check(restores.any(func(e):return e.resource == "stamina" and e.value == 4), "warm jade actually restores four stamina")
	var training := CultivationTraining.new(PartyMemberState.new(registry.get_character("base.character.chen_yu"),registry),registry)
	var trainee: PartyMemberState = training.state.teams[0][0]
	check(trainee.inventory.add_item("guide","base.map_item.training_guide_stone",Vector2i.ZERO),"equip guide")
	# Rebuild so the scheduler sees the new inventory before start.
	training = CultivationTraining.new(trainee, registry)
	training.use_actual_resource_payments = true
	check(training.start(), "training starts")
	training.advance(3.0,true)
	check(training.take_payments().any(func(e): return e.item_id == "base.map_item.training_guide_stone" and e.stamina == 2), "training uses reduced actual payment")
	var spells: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cultivation_library.json"))
	for spell: Dictionary in spells.spells:
		check(registry.get_item(spell.id).spirit_cost == spell.spirit_cost, "spell cost loaded " + spell.id)
	var model := Model.new()
	for row: Array in [["t01_0005",2,3,5],["hunting_bow",7,10,13],["t01_0006",12,15,19]]:
		var record: Dictionary = state.records["base.map_item."+row[0]].duplicate(true)
		var preview := model.preview(record)
		check(preview.rows[0].before == str(row[1]) and preview.rows[0].after == str(row[2]), "first preview " + row[0])
		record.enhancement_level = 1
		check(model.preview(record).rows[0].after == str(row[3]), "second preview " + row[0])
	var mortal: Dictionary = state.records["base.map_item.t01_0040"]
	check(mortal.base_damage == 4 and model.preview(mortal).rows[0].after == "待良品", "higher quality base halves while enhancement stays deferred")
	var saved := MapLoadoutStore.save(state, "user://halving-check.json")
	check(saved.is_empty(), "save isolated inventory")
	var reloaded := MapLoadoutStore.candidate(state)
	check(reloaded.error.is_empty(), "isolated reload candidate: " + reloaded.error)
	if reloaded.error.is_empty():
		check(MapLoadoutStore.load_into(reloaded.state,"user://halving-check.json").is_empty(), "reload isolated inventory")
		check(reloaded.state.records["base.map_item.t01_0040"].base_damage == 4, "save reload does not halve twice")
	print("VALUE HALVING: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
