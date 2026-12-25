extends "res://tests/fixtures/shop_test_base.gd"
const Model = preload("res://scripts/map/map_enhancement_model.gd")
const Transaction = preload("res://scripts/map/map_enhancement_transaction.gd")
const Warehouse = preload("res://scripts/map/map_warehouse_transfer.gd")
const DAGGER := "base.map_item.t01_0005"
const PATH := "res://artifacts/enhancement-execution/save.json"
var baseline: MapLoadoutState

func fixture(id: String, level := 0, material := "") -> MapLoadoutState:
	var state: MapLoadoutState = MapLoadoutStore.candidate(baseline).state
	var raw := state.snapshot()
	raw.placements = []
	raw.spirit_stones = 1000
	for i in 3:
		var uid := "enhance.test.%d" % i
		raw.owned_units[uid] = id
		if level > 0: raw.unit_enhancements[uid] = level
	if material.is_empty(): material = EquipmentEnhancement.recipe(id).material_options[0].material_id
	for i in 20: raw.owned_units["enhance.material.%d" % i] = material
	check(state.restore(raw).is_empty(), "fixture " + id)
	return state

func armor_slots() -> void:
	var armor := baseline.records.values().filter(func(r): return r.category == "armor")
	for main: Dictionary in armor:
		for other: Dictionary in armor:
			var eligible: bool = main.quality == other.quality and main.subcategory == other.subcategory
			check(Model.matches(main,other) == eligible, "slot and grade: " + main.name + " / " + other.name)
	for bad_slot in ["", "护具", "无效"]:
		var invalid := {"category":"armor","subcategory":bad_slot,"quality":"凡品"}
		check(not Model.matches(invalid,invalid), "reject undefined armor group")
	var bracer := "base.map_item.t01_0065"
	var thunder := "base.map_item.t01_0067"
	var greave := "base.map_item.t01_0069"
	var material: String = EquipmentEnhancement.recipe(bracer).material_options[0].material_id
	for level in [0,1]:
		var state := fixture(bracer,level)
		var raw := state.snapshot()
		raw.owned_units["enhance.test.1"] = greave
		check(state.restore(raw).is_empty(), "different slot fixture")
		var before := state.snapshot()
		var aux := ["enhance.test.1","enhance.test.2"] if level == 0 else ["enhance.test.1"]
		check(not Transaction.execute(state,"enhance.test.0",aux,material,level,PATH).is_empty() and before==state.snapshot(), "reject cross-slot without charging")
		raw.owned_units["enhance.test.1"] = thunder
		check(state.restore(raw).is_empty(), "same slot mixed resources")
		var main := Model.bag_units(state).filter(func(r): return r.unit_id=="enhance.test.0")[0] as Dictionary
		check(Model.matching_auxiliaries(state,main,"blacksmith").any(func(r):return r.unit_id=="enhance.test.1"), "picker includes barrier bracer")
		check(Transaction.execute(state,"enhance.test.0",aux,material,level,PATH).is_empty(), "accept same-slot auxiliary with different resource")
		var saved: MapLoadoutState = MapLoadoutStore.candidate(baseline).state
		check(MapLoadoutStore.load_into(saved,PATH).is_empty(), "reload armor transaction")
		var effective := saved.registry.item_for_entry(saved._unit("enhance.test.0",bracer))
		check(effective.armor_type.is_empty() and effective.armor_slot=="护具·臂" and effective.armor_capacity==[3,5][level] and effective.barrier_capacity==0, "enhanced bracer keeps resource, not auxiliary attributes")

func batch() -> void:
	var enabled := 0
	var deferred := 0
	var full := OS.get_environment("POI_CATALOG_FULL") == "1" or OS.get_environment("EXPANSION_ONLY") == "1" or OS.get_environment("ADDITIONS_ONLY") == "1"
	var exercised := {}
	for id: String in EquipmentEnhancement.config().recipes:
		# Consumable batches have separate no-auxiliary transaction coverage.
		if EquipmentEnhancement.recipe(id).get("mode")=="consumable_batch": continue
		if OS.get_environment("EXPANSION_ONLY")=="1" and not id.begins_with("base.map_item.expansion_"): continue
		if OS.get_environment("ADDITIONS_ONLY")=="1" and not id.begins_with("base.map_item.addition_") and id not in ["base.map_item.t01_0021","base.map_item.t01_0083","base.map_item.t01_0095","base.map_item.t01_0079"]: continue
		var recipe := EquipmentEnhancement.recipe(id)
		for option: Dictionary in recipe.material_options:
			check(baseline.records.has(option.material_id) and int(option.count_each_stage) > 0, "valid material " + id)
		if not recipe.stages[0].confirmed:
			deferred += 1
			var state := fixture(id)
			var before := state.snapshot()
			check(not Transaction.execute(state,"enhance.test.0",["enhance.test.1","enhance.test.2"],recipe.material_options[0].material_id,0,"").is_empty(), "deferred recipe rejected " + id)
			check(state.snapshot() == before, "deferred recipe never consumes " + id)
			continue
		enabled += 1
		var record: Dictionary = baseline.records[id]
		# Check every recipe. Repeat the two disk-backed transactions only when
		# the service, material rules or quest restrictions differ.
		var key := str([record.category, record.get("quality",""), record.get("key_item",false), recipe.material_options])
		if not full and exercised.has(key): continue
		exercised[key] = true
		if record.category == "artifact":
			var state := fixture(id)
			var before := state.snapshot()
			check(not Transaction.execute(state,"enhance.test.0",["enhance.test.1","enhance.test.2"],recipe.material_options[0].material_id,0,"").is_empty(), "artifact service unavailable " + id)
			check(state.snapshot() == before, "artifact refusal is atomic " + id)
			continue
		for level in [0, 1]:
			var state := fixture(id, level)
			var auxiliaries := ["enhance.test.1", "enhance.test.2"] if level == 0 else ["enhance.test.1"]
			# Quest guide can remain the main; use ordinary same-role auxiliaries only.
			if state.records[id].get("key_item", false):
				var raw := state.snapshot()
				# The guide's protection lifts at qi refining; its original identity survives.
				for uid: String in auxiliaries: raw.owned_units[uid] = "base.map_item.training_guide_stone"
				state.records = state.records.duplicate(true)
				state.records[id].key_item = false
				state.records[id].erase("quest_until_realm")
				state.records[id].erase("key_until_scene")
			var error := Transaction.execute(state,"enhance.test.0",auxiliaries,recipe.material_options[0].material_id,level,PATH)
			check(error.is_empty(), "execute " + id + " stage " + str(level+1) + ": " + error)
			if not error.is_empty(): continue
			check(state.unit_enhancements.get("enhance.test.0") == level+1, "retained main identity " + id)
			check(state.spirit_stones == 1000-int(recipe.stages[level].fee), "exact fee " + id)
			var owned: Dictionary = state.snapshot().owned_units
			check(auxiliaries.all(func(uid): return not owned.has(uid)), "exact auxiliary consumption " + id)
			var entry := state._unit("enhance.test.0",id)
			var effective := state.registry.item_for_entry(entry)
			var expected := EquipmentEnhancement.record(state.records[id],level+1)
			check(effective.cooldown_usec == roundi(expected.cooldown*1000000), "effective CD " + id)
			var base_cd := float(state.records[id].get("cooldown", 0))
			var required_cd: float = base_cd - [0.5, 1.0][level] if base_cd > 0 else 0.0
			check(effective.cooldown_usec == roundi(required_cd*1000000), "confirmed cumulative cooldown rule " + id)
			check(effective.effects == expected.effects and effective.armor_capacity == int(expected.get("armor_capacity",0)), "effective damage restoration armor " + id)
			check(effective.combat.get("equipment_rules",{})==expected.get("equipment_rules",{}),"effective conditional and event parameters "+id)
			check(effective.stamina_cost == float(expected.get("base_stamina_cost",0)), "effective cost " + id)
			check(effective.spirit_cost == float(expected.get("spirit_cost",0)), "effective spirit cost " + id)
			check(state.registry.get_item(id).combat.get("enhancement_level",0) == 0, "base definition unchanged " + id)
			var copy: MapLoadoutState = MapLoadoutStore.candidate(state).state
			var reload_error := MapLoadoutStore.load_into(copy,PATH)
			check(reload_error.is_empty() and copy.unit_enhancements == state.unit_enhancements, "save reload " + id + ": " + reload_error)
			check(copy.records[id].get("base_damage",0) == baseline.records[id].get("base_damage",0), "reload preserves base damage " + id)
	print("ENHANCEMENT: ", exercised.size(), " transaction groups, ", enabled, " enabled recipes")
	check(enabled == (27 if OS.get_environment("ADDITIONS_ONLY")=="1" else 51 if OS.get_environment("EXPANSION_ONLY")=="1" else 169) and deferred == 0, "available / deferred counts")

func invalid_and_lifecycle() -> void:
	var state := fixture(DAGGER)
	var material: String = EquipmentEnhancement.recipe(DAGGER).material_options[0].material_id
	var before := state.snapshot()
	for args: Array in [["enhance.test.0",["enhance.test.0","enhance.test.1"],material,0], ["enhance.test.0",["enhance.test.1","enhance.test.1"],material,0], ["enhance.test.0",["enhance.test.1"],material,0], ["enhance.test.0",["enhance.test.1","enhance.test.2"],"base.material.shupi",0], ["enhance.test.0",["enhance.test.1","enhance.test.2"],material,1]]:
		check(not Transaction.execute(state,args[0],args[1],args[2],args[3],"").is_empty(), "reject invalid command")
		check(state.snapshot() == before, "invalid command atomic")
	check(not Transaction.execute(state,"enhance.test.0",["enhance.test.1","enhance.test.2"],material,0,"res://artifacts/no-enhancement-directory/save.json").is_empty(), "failed save rejected")
	check(state.snapshot() == before, "failed save costs nothing")
	state.inventory.locked = true
	check(not Transaction.execute(state,"enhance.test.0",["enhance.test.1","enhance.test.2"],material,0,"").is_empty(), "battle lock refuses enhancement")
	state.inventory.locked = false
	var scarce := state.snapshot()
	for uid: String in scarce.owned_units.keys():
		if scarce.owned_units[uid] == material: scarce.owned_units.erase(uid)
	scarce.owned_units["scarce.ore"] = material
	for i in 8: scarce.owned_units["other.ore.%d" % i] = "base.material.jingtiekuang"
	check(state.restore(scarce).is_empty(), "scarce selected material fixture")
	before = state.snapshot()
	check(not Transaction.execute(state,"enhance.test.0",["enhance.test.1","enhance.test.2"],material,0,"").is_empty() and state.snapshot()==before, "cannot mix alternative ores")
	check(Transaction.execute(state,"enhance.test.0",["enhance.test.1","enhance.test.2"],"base.material.jingtiekuang",0,"").is_empty(), "one sufficient alternative works")
	var special: String = EquipmentEnhancement.recipe(DAGGER).material_options[-1].material_id
	state = fixture(DAGGER, 0, special)
	var special_before := count(state, special)
	check(Transaction.execute(state,"enhance.test.0",["enhance.test.1","enhance.test.2"],special,0,"").is_empty() and count(state,special)==special_before-1, "special drop route consumes exactly one")
	state = fixture(DAGGER)
	var mismatch := state.snapshot()
	mismatch.unit_enhancements["enhance.test.1"] = 1
	check(state.restore(mismatch).is_empty(), "mixed auxiliary stages fixture")
	before = state.snapshot()
	check(not Transaction.execute(state,"enhance.test.0",["enhance.test.1","enhance.test.2"],material,0,"").is_empty() and state.snapshot()==before, "mixed auxiliary stages rejected")
	state = fixture("base.map_item.training_guide_stone")
	state.records = state.records.duplicate(true)
	state.records["base.map_item.training_guide_stone"].key_item = true
	check(not Model.bag_units(state).any(func(r):return r.unit_id=="enhance.test.0") and not Model.bag_units(state,true).any(func(r):return r.id=="base.map_item.training_guide_stone"), "artifact guide excluded from blacksmith main and auxiliary choices")
	state = fixture(DAGGER)
	state.spirit_stones = 0
	before = state.snapshot()
	check(not Transaction.execute(state,"enhance.test.0",["enhance.test.1","enhance.test.2"],material,0,"").is_empty() and state.snapshot()==before, "insufficient fee atomic")
	state = fixture(DAGGER)
	var raw := state.snapshot()
	for i in range(3,6): raw.owned_units["enhance.test.%d" % i] = DAGGER
	check(state.restore(raw).is_empty(), "six zero-stage copies")
	for offset in [0,3]:
		check(Transaction.execute(state,"enhance.test.%d" % offset,["enhance.test.%d" % (offset+1),"enhance.test.%d" % (offset+2)],material,0,PATH).is_empty(), "first stage group")
	check(Transaction.execute(state,"enhance.test.0",["enhance.test.3"],material,1,PATH).is_empty(), "second stage consumes one same-stage copy")
	check(state.unit_enhancements.get("enhance.test.0") == 2 and not state.unit_enhancements.has("enhance.test.3"), "consumed metadata removed")
	before = state.snapshot()
	check(not Transaction.execute(state,"enhance.test.0",[],material,2,PATH).is_empty() and state.snapshot()==before, "max stage atomic")
	var groups := state.storage_records().filter(func(r): return r.id == DAGGER)
	check(groups.size() >= 2 and groups.any(func(r): return r.enhancement_level == 2) and groups.any(func(r): return r.enhancement_level == 0), "same name separate stages")
	var catalog := MapInventoryCatalog.new()
	catalog.configure(JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json")))
	check(catalog.replace_entries(state.storage_records()).is_empty(), "stage groups accepted by UI catalog")
	var warehouse_id: String = state.warehouse_rules.keys()[0]
	check(Warehouse.execute(state,warehouse_id,"enhance.test.0",false,PATH,false,1).is_empty(), "stage-specific warehouse deposit")
	check(state.warehouses[warehouse_id].has("enhance.test.0") and state.unit_enhancements["enhance.test.0"]==2, "warehouse retains stage")
	check(Warehouse.execute(state,warehouse_id,"enhance.test.0",true,PATH,false,1).is_empty(), "stage-specific warehouse withdrawal")
	var storage_id := ""
	for entry: Dictionary in state.storage.entries():
		if entry.item_id == DAGGER and EquipmentEnhancement.level(entry)==2: storage_id = entry.instance_id
	check(state.equip_random(storage_id), "equip enhanced copy")
	var placed := state.inventory.get_instance("enhance.test.0")
	check(not placed.is_empty() and EquipmentEnhancement.level(placed)==2, "board retains stage")
	check(state.take_back(state.drag_data("board","enhance.test.0")), "return enhanced copy to bag")
	var shop := MapShop.new()
	check(shop.load_catalog("res://data/shops/qingshizhen_blacksmith.json",state).is_empty(), "shop loads")
	check(shop.sale_items(state).any(func(r): return r.get("enhancement_level",0)==2), "sale shelf exposes separate stage")
	check(shop.sell(state,DAGGER,1,PATH,"enhance.test.0").is_empty(), "sell selected enhanced copy")
	check(not state.snapshot().owned_units.has("enhance.test.0") and not state.unit_enhancements.has("enhance.test.0"), "sale deletes only selected unit and its stage")
	var legacy := state.snapshot()
	legacy.erase("unit_enhancements")
	check(state.restore(legacy).is_empty() and state.unit_enhancements.is_empty(), "old saves default to zero")
	before = state.snapshot()
	for bad: Variant in [-1,3,0.5,"1"]:
		raw = before.duplicate(true)
		raw.unit_enhancements = {raw.owned_units.keys()[0]:bad}
		check(not state.restore(raw).is_empty() and state.snapshot()==before, "invalid stage save atomic")

func simulate() -> void:
	for id: String in [DAGGER,"base.map_item.coarse_cloth_armor","base.map_item.warm_jade","base.map_item.training_guide_stone"]:
		var state := fixture(id)
		var character := state.registry.get_character("base.character.chen_yu").duplicate(true)
		character.max_hp=200; character.max_stamina=200; character.max_spirit=200
		var player := PartyMemberState.new(character,state.registry)
		player.inventory = InventoryState.new(state.registry,Vector2i(4,4))
		var entry := state._unit("sim.enhanced",id,{"sim.enhanced":2})
		check(not player.inventory.put(entry,Vector2i.ZERO).is_empty(), "simulation equip upgraded")
		if id != DAGGER: player.inventory.add_item("sim.weapon",DAGGER,Vector2i(3,0))
		var enemy_raw := state.registry.get_enemy(GameManager.ENEMY_ID).duplicate(true)
		enemy_raw.max_hp=100000
		var enemy := PartyMemberState.new(enemy_raw,state.registry)
		var sim := CultivationTraining.new(player,state.registry) if id.ends_with("training_guide_stone") else BattleSimulation.new([player],[enemy],state.registry)
		if sim is CultivationTraining: sim.use_actual_resource_payments=true
		check(sim.start(), "simulation starts " + id)
		check(sim._definitions["sim.enhanced"].cooldown_usec == state.registry.get_item(id,2).cooldown_usec, "simulation receives effective CD")
		player.hp=10; player.stamina=20
		if id.ends_with("coarse_cloth_armor"):
			check(player.armor_capacity_sources.get("sim.enhanced")==6, "actual armor capacity six")
		sim.advance(7.0,true)
		if sim is CultivationTraining:
			check(sim.take_payments().any(func(e):return e.instance_id=="sim.enhanced" and e.stamina==4), "training pays upgraded guide cost")
		else:
			var events := sim.drain_events()
			if id.ends_with("warm_jade"):
				check(events.any(func(e):return e.kind=="restore" and e.get("item_id","")==id and e.resource=="hp" and e.value==6), "actual warm jade upgraded healing")
			elif id == DAGGER:
				check(sim._definitions["sim.enhanced"].effects[0].value==5 and enemy.hp<100000, "actual upgraded weapon attack")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	create_timer(55).timeout.connect(func(): quit(2))
	var registry: ContentRegistry = ContentRegistry.new()
	check(registry.load_base_content(), "base content")
	var created := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "catalog " + created.error)
	if not created.error.is_empty(): quit(1); return
	baseline = created.state
	check(MapLoadoutStore.load_into(baseline,"").is_empty(), "isolated growth")
	if OS.get_environment("ENHANCEMENT_GUIDE_ONLY") == "1":
		guide_progression()
		print("ENHANCEMENT GUIDE: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	if OS.get_environment("EXPANSION_ONLY")!="1" and OS.get_environment("ADDITIONS_ONLY")!="1":
		armor_slots()
	batch()
	if OS.get_environment("EXPANSION_ONLY")=="1" or OS.get_environment("ADDITIONS_ONLY")=="1":
		print("FOCUSED ENHANCEMENT: %d checks, %d failures"%[checks,failures])
		quit(1 if failures else 0)
		return
	invalid_and_lifecycle()
	simulate()
	print("ENHANCEMENT EXECUTION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func guide_progression() -> void:
	var guide := "base.map_item.training_guide_stone"
	for stage in 3:
		var state := fixture(guide, stage)
		var expected: int = [2, 3, 4][stage]
		var item := state.registry.get_item(guide, stage)
		check(item.stamina_cost == expected, "guide stage %d has expected stamina cost" % stage)
		check(item.combat.description.contains("消耗%d体力" % expected), "guide description matches stage cost")
		check(item.cooldown_usec == roundi([3.0, 2.5, 2.0][stage] * 1000000), "guide stage cooldown")
		var player := PartyMemberState.new(state.registry.get_character("base.character.chen_yu"), state.registry)
		player.inventory = InventoryState.new(state.registry, Vector2i(4, 4))
		var entry := state._unit("guide.sim", guide, {"guide.sim": stage})
		check(not player.inventory.put(entry, Vector2i.ZERO).is_empty(), "equip guide stage %d" % stage)
		var simulation := CultivationTraining.new(player, state.registry)
		simulation.use_actual_resource_payments = true
		check(simulation.start(), "guide training starts")
		player.stamina = 20
		simulation.advance(3.1, true)
		check(simulation.take_payments().any(func(payment): return payment.instance_id == "guide.sim" and payment.stamina == expected), "training actually pays expected guide stage cost")
		check(MapLoadoutStore.save(state, PATH).is_empty(), "guide stage saves")
		var reloaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
		check(MapLoadoutStore.load_into(reloaded, PATH).is_empty() and reloaded.registry.item_for_entry(reloaded._unit("enhance.test.0", guide)).stamina_cost == expected, "guide stage reload uses current cost")
