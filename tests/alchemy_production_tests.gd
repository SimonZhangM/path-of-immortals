extends "res://tests/price_rebalance_20261130_tests.gd"

const Alchemy = preload("res://scripts/map/map_alchemy.gd")
const OUT := "res://artifacts/alchemy-integration-20261201/"

func grant(state: MapLoadoutState, id: String, amount: int) -> void:
	var error := state.add_reward({"id":"base.map_reward.test_alchemy.%s.%d" % [id,state.revision],"item_id":id,"quantity":amount})
	check(error.is_empty(),"fixture grant "+id+": "+error)

func funded(state: MapLoadoutState, row: Dictionary, batches: int) -> MapLoadoutState:
	var copy: MapLoadoutState = MapLoadoutStore.candidate(state).state
	copy.spirit_stones = 100000
	grant(copy,row.id,1)
	for part: Dictionary in row.materials: grant(copy,part.item_id,int(part.quantity)*batches)
	return copy

func check_overfull_bag(empty: MapLoadoutState, row: Dictionary) -> void:
	var stocked := funded(empty, row, 1)
	var base := stocked.snapshot()
	var fillers := 0
	for record: Dictionary in empty.records.values():
		if record.category not in ["pill_recipe","plant","beast","mineral","pill"] or record.id == row.output_item_id or record.id in base.owned_units.values(): continue
		base.owned_units["filler."+record.id] = record.id
		fillers += 1
		if fillers == 40: break
	for remaining_kinds in 3:
		var raw := base.duplicate(true)
		for i in remaining_kinds:
			raw.owned_units["spare.%d" % i] = row.materials[i].item_id
		check(stocked.restore(raw).is_empty() and stocked.storage_used_slots()==43 and stocked.storage_capacity_limit()==40, "43 kinds before firing")
		var before := stocked.snapshot()
		var result := Alchemy.execute(stocked, row.id, 1, OUT+"overfull.json")
		if remaining_kinds == 2:
			check(not result.error.is_empty() and stocked.snapshot()==before, "net increase while overfull rejected atomically")
		else:
			check(result.error.is_empty() and result.get("produced",0)==3, "net decrease or equal count permits successful furnace "+str(remaining_kinds))
			check(stocked.storage_used_slots()==42+remaining_kinds, "final bag uses projected slots")
			check(stocked.spirit_stones==int(before.spirit_stones)-int(row.stone_cost), "furnace charged once")
			if result.error.is_empty():
				var loaded: MapLoadoutState = MapLoadoutStore.candidate(empty).state
				var load_error := MapLoadoutStore.load_into(loaded, OUT+"overfull.json")
				check(load_error.is_empty(), "overfull bag reloads: "+load_error)
				# JSON decodes numbers as floats, including the shortcut record version.
				check(JSON.parse_string(JSON.stringify(loaded.snapshot()))==JSON.parse_string(JSON.stringify(stocked.snapshot())), "overfull result and ledger reload together")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"registry loads")
	var made := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(made.error.is_empty(),"actual catalog loads: "+made.error)
	if not made.error.is_empty(): quit(1); return
	var state: MapLoadoutState = made.state
	state = MapLoadoutStore.candidate(state).state
	var empty := state.snapshot()
	empty.owned_units = {}
	empty.placements = []
	empty.unit_enhancements = {}
	check(state.restore(empty).is_empty(),"empty isolated test bag")
	check(Alchemy.validation_error(state.records).is_empty(),"22 authored recipes valid")
	check(Alchemy.recipes().size()==22,"22 recipes")
	check(Alchemy.owned_recipes(state).is_empty(),"no recipe secretly granted to existing state")
	var shop := MapShop.new()
	check(shop.load_catalog("res://data/shops/qingshizhen_alchemy.json",state).is_empty(),"actual alchemy shop loads")
	for row: Dictionary in Alchemy.recipes():
		var record: Dictionary = state.records[row.id]
		var base: int = 13 if row.variant!="常规方" else {"下品":7,"凡品":10,"良品":17}[record.quality]
		check(shop.buy_unit_price(row.id)==ceili(base*1.5) and shop.pricing.sell_unit_price(row.id)==floori(base*0.5),"normal recipe price "+row.name)
		check(record.pill_function==state.records[row.output_item_id].pill_function,"derived function "+row.name)
		check(not registry.get_item(row.id).is_consumable() and not state.inventory.add_item("recipe.test",row.id,Vector2i.ZERO),"recipe cannot equip "+row.name)
		check(record.flavor_description==row.description,"recipe prose "+row.name)
	var row: Dictionary = Alchemy.recipes()[0]
	check_overfull_bag(state, row)
	var crowded := funded(state,row,40)
	var crowded_snapshot := crowded.snapshot()
	for record: Dictionary in state.records.values():
		if crowded_snapshot.owned_units.values().has(record.id) or record.id==row.output_item_id or record.category not in ["pill_recipe","plant","beast","mineral","pill"]: continue
		crowded_snapshot.owned_units["capacity.test."+record.id]=record.id
		if crowded_snapshot.owned_units.values().reduce(func(unique: Array,id):
			if id not in unique: unique.append(id)
			return unique,[]).size()==40: break
	check(crowded.restore(crowded_snapshot,true).is_empty(),"fill bag to exactly forty kinds")
	crowded_snapshot=crowded.snapshot()
	check(not Alchemy.execute(crowded,row.id,20,"").error.is_empty(),"output overflow rejected")
	check(crowded.snapshot()==crowded_snapshot,"capacity failure atomic")
	var starved := funded(state,row,1)
	starved.spirit_stones=0
	check(not Alchemy.execute(starved,row.id,1,"").error.is_empty(),"insufficient funds")
	starved.spirit_stones=100
	starved.inventory.locked=true
	check(not Alchemy.execute(starved,row.id,1,"").error.is_empty(),"battle lock blocks crafting")
	var working := funded(state,row,20)
	var snapshot := working.snapshot()
	var rejected := Alchemy.execute(working,row.id,20,OUT+"missing/denied.json")
	check(not rejected.error.is_empty(),"save error propagated")
	check(working.snapshot()==snapshot,"save failure leaves materials money time achievements unchanged")
	for amount in [0,-1,1000]: check(not Alchemy.execute(working,row.id,amount,"").error.is_empty(),"invalid batches "+str(amount))
	check(not Alchemy.execute(working,"unknown",1,"").error.is_empty(),"unknown recipe rejected")
	var duplicate: MapLoadoutState = MapLoadoutStore.candidate(working).state
	var before := count(working,row.output_item_id)
	var day := WorldCalendar.current_day(working.calendar)
	var result := Alchemy.execute(working,row.id,20,OUT+"crafted.json")
	check(result.error.is_empty(),"actual craft saves: "+result.error)
	if not result.error.is_empty(): quit(1); return
	check(result.successes>0 and result.successes<20,"batch has independently successful and failed furnaces")
	check(result.produced==result.successes*int(row.base_yield),"only successful furnaces yield")
	check(count(working,row.output_item_id)==before+result.produced,"exact product credit")
	check(working.achievements.sets.brewed_kinds.keys()==[row.output_item_id],"one distinct product across multiple successful furnaces")
	check(count(working,row.id)==1,"recipe reusable")
	check(working.spirit_stones==100000-int(row.stone_cost)*20,"failed attempts also pay furnace fee")
	check(WorldCalendar.current_day(working.calendar)==day+20,"failed attempts also cost days")
	for part: Dictionary in row.materials: check(count(working,part.item_id)==count(state,part.item_id),"all attempts consume materials")
	var repeated := Alchemy.execute(duplicate,row.id,20,"")
	check(repeated.yields==result.yields,"retry uses deterministic rolls")
	var loaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(loaded,OUT+"crafted.json").is_empty(),"craft load")
	check(loaded.calendar==working.calendar and loaded.achievements==working.achievements and loaded.snapshot().owned_units==working.snapshot().owned_units,"craft survives reload")
	var no_recipe := funded(state,row,1)
	var next := no_recipe.snapshot()
	for id: String in next.owned_units.keys():
		if next.owned_units[id]==row.id: next.owned_units.erase(id)
	no_recipe.restore(next)
	check(not Alchemy.execute(no_recipe,row.id,1,"").error.is_empty(),"must own carried recipe")
	state.spirit_stones=100
	state.growth=CultivationGrowth.initial(0)
	state.cultivation_rank_id="base.cultivation.mortal"
	check(shop.purchase(state,row.id,1,"").is_empty(),"mortal buys lower recipe using transaction")
	check(state.spirit_stones==89,"recipe buy rounds seven to eleven")
	check(not shop.purchase(state,"base.pill_recipe.jinsuidan",1,"").is_empty(),"mortal purchase gate same as craft")
	var high := Alchemy.recipe("base.pill_recipe.jinsuidan")
	var high_state := funded(state,high,1)
	high_state.cultivation_rank_id="base.cultivation.mortal"
	check(not Alchemy.execute(high_state,high.id,1,"").error.is_empty(),"mortal cannot craft good grade")
	high_state.cultivation_rank_id="base.cultivation.qi_refining"
	high_state.growth=CultivationGrowth.initial(1)
	day=WorldCalendar.current_day(high_state.calendar)
	result=Alchemy.execute(high_state,high.id,1,"")
	check(result.error.is_empty() and WorldCalendar.current_day(high_state.calendar)==day+2,"qi craft good grade costs two days")
	var herbshop := MapShop.new()
	check(herbshop.load_catalog("res://data/shops/qingshizhen_herbalist.json",state).is_empty(),"new herb catalog")
	for id in ["base.material.jinwenjue","base.material.houtuling"]:
		check(herbshop.buy_unit_price(id)==6 and herbshop.available_quantity(state,id)==50,"new herb price stock "+id)
		check(id not in herbshop.definition.purchase_discount.item_ids,"new herb not apprenticeship discounted")
	print("ALCHEMY PRODUCTION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
