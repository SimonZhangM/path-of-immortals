extends "res://tests/price_rebalance_20261130_tests.gd"

const Alchemy = preload("res://scripts/map/map_alchemy.gd")
var save_directory := ""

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
		var result := Alchemy.execute(stocked, row.id, 1, save_directory+"overfull.json")
		check(result.error.is_empty() and result.get("produced",0)==3, "overfull bag receives furnace output "+str(remaining_kinds))
		check(stocked.storage_used_slots()==42+remaining_kinds, "final bag uses projected slots")
		check(stocked.spirit_stones==int(before.spirit_stones)-int(row.stone_cost), "furnace charged once")
		if result.error.is_empty():
			var loaded: MapLoadoutState = MapLoadoutStore.candidate(empty).state
			var load_error := MapLoadoutStore.load_into(loaded, save_directory+"overfull.json")
			check(load_error.is_empty(), "overfull bag reloads: "+load_error)
			check(loaded.snapshot()==stocked.snapshot(), "overfull result and ledger reload together")

func run() -> void:
	save_directory = preload("res://tests/fixtures/isolated_save.gd").begin()
	if save_directory.is_empty():
		quit(1)
		return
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
	var overflow_result := Alchemy.execute(crowded,row.id,20,"")
	check(overflow_result.error.is_empty() and overflow_result.produced>0,"full bag accepts successful furnace outputs")
	check(crowded.storage_over_capacity() and count(crowded,row.output_item_id)==overflow_result.produced,"all produced pills enter the overfull bag")
	var starved := funded(state,row,1)
	starved.spirit_stones=0
	check(not Alchemy.execute(starved,row.id,1,"").error.is_empty(),"insufficient funds")
	starved.spirit_stones=100
	starved.inventory.locked=true
	check(not Alchemy.execute(starved,row.id,1,"").error.is_empty(),"battle lock blocks crafting")
	var working := funded(state,row,20)
	var snapshot := working.snapshot()
	var rejected := Alchemy.execute(working,row.id,20,save_directory+"missing/denied.json")
	check(not rejected.error.is_empty(),"save error propagated")
	check(working.snapshot()==snapshot,"save failure leaves materials money time achievements unchanged")
	for amount in [0,-1,1000]: check(not Alchemy.execute(working,row.id,amount,"").error.is_empty(),"invalid batches "+str(amount))
	check(not Alchemy.execute(working,"unknown",1,"").error.is_empty(),"unknown recipe rejected")
	var duplicate: MapLoadoutState = MapLoadoutStore.candidate(working).state
	var before := count(working,row.output_item_id)
	var day := WorldCalendar.current_day(working.calendar)
	var result := Alchemy.execute(working,row.id,20,save_directory+"crafted.json")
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
	check(MapLoadoutStore.load_into(loaded,save_directory+"crafted.json").is_empty(),"craft load")
	check(loaded.calendar==working.calendar and loaded.achievements==working.achievements and loaded.snapshot().owned_units==working.snapshot().owned_units,"craft survives reload")
	var order_receipt := "alchemy:%d" % int(working.purchase_serial)
	var alchemy_receipt_keys: Array = working.achievements.receipts.keys().filter(func(k): return str(k).begins_with("alchemy:"))
	check(alchemy_receipt_keys==[order_receipt],"successful batch records a single order-level achievement receipt")
	var legacy_receipts_snap := working.snapshot()
	legacy_receipts_snap.achievements.receipts["alchemy:999999.0"] = true
	legacy_receipts_snap.achievements.receipts["alchemy:999999.1"] = true
	var legacy_loaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(legacy_loaded.restore(legacy_receipts_snap).is_empty(),"legacy per-furnace alchemy receipts remain valid on restore")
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
	# Claimed 丹火日熟 extra-pill bonus (non-recursive +1, counted in alchemy_pills) vs unclaimed 0%.
	var bonus_state := funded(state,row,50)
	bonus_state.achievements.counters.alchemy_pills = 5000
	check(is_equal_approx(MapLoadoutState.Achievements.alchemy_extra_chance(bonus_state.achievements,0.0),0.0),"unclaimed alchemy tiers grant 0% extra chance")
	for tier_idx in range(1,5):
		if tier_idx > 1:
			check(MapLoadoutState.Achievements.advance_tier(bonus_state,"base.achievement.alchemy.%d"%(tier_idx-1)).is_empty(),"advance alchemy tier")
		check(MapLoadoutState.Achievements.claim(bonus_state,"base.achievement.alchemy.%d"%tier_idx).is_empty(),"claim alchemy tier "+str(tier_idx))
	check(is_equal_approx(MapLoadoutState.Achievements.alchemy_extra_chance(bonus_state.achievements,0.0),0.10),"all four claimed tiers grant 10% extra chance")
	var bonus_res := Alchemy.execute(bonus_state,row.id,50,save_directory+"bonus.json")
	check(bonus_res.error.is_empty(),"claimed bonus craft succeeds: "+bonus_res.error)
	var extra_hits := 0
	var max_furnace := 0
	for y: int in bonus_res.yields:
		if y > max_furnace: max_furnace = y
		if y == int(row.base_yield)+1: extra_hits += 1
	check(extra_hits>0 and max_furnace==int(row.base_yield)+1,"claimed bonus yields non-recursive +1 on successful furnaces")
	check(bonus_res.produced==bonus_res.successes*int(row.base_yield)+extra_hits,"total produced includes bonus pills")
	check(int(bonus_state.achievements.counters.alchemy_pills)==5000+bonus_res.produced,"alchemy_pills counter credits actual produced including bonus")
	var bonus_keys: Array = bonus_state.achievements.receipts.keys().filter(func(k): return str(k).begins_with("alchemy:"))
	check(bonus_keys.size()==1,"50-batch order still records exactly one order-level receipt")
	# All-failed furnace must not credit brewed_kinds or alchemy_pills, while still charging all costs.
	var fail_state := funded(state,row,1)
	var fail_day := WorldCalendar.current_day(fail_state.calendar)
	var fail_serial := -1
	for ser in range(1,500):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("alchemy:%s:%d:%d" % [row.id,ser+1,fail_day])
		if rng.randf() >= float(row.success_percent)/100.0:
			fail_serial = ser
			break
	check(fail_serial>0,"found deterministic failure seed")
	fail_state.purchase_serial = fail_serial
	var fail_res := Alchemy.execute(fail_state,row.id,1,"")
	check(fail_res.error.is_empty() and fail_res.produced==0 and fail_res.successes==0,"failed furnace executes cleanly")
	check(fail_state.achievements.sets.brewed_kinds.is_empty() and int(fail_state.achievements.counters.alchemy_pills)==0,"failed furnace credits neither brewed_kinds nor alchemy_pills")
	check(fail_state.spirit_stones==100000-int(row.stone_cost) and WorldCalendar.current_day(fail_state.calendar)==fail_day+int(row.days) and Alchemy.bag_count(fail_state,row.materials[0].item_id)==0,"failed furnace still consumes stones days and materials")
	# Alternate recipe + standard recipe stack to the same pill ID and deduplicate brewed_kinds.
	var alt_state: MapLoadoutState = MapLoadoutStore.candidate(state).state
	alt_state.spirit_stones = 100000
	alt_state.cultivation_rank_id = "base.cultivation.qi_refining"
	alt_state.growth = CultivationGrowth.initial(1)
	var reg_row := Alchemy.recipe("base.pill_recipe.t01_0105")
	var alt_row := Alchemy.recipe("base.pill_recipe.t01_0105_alternate")
	for r_item in [reg_row,alt_row]:
		grant(alt_state,r_item.id,1)
		for part: Dictionary in r_item.materials: grant(alt_state,part.item_id,int(part.quantity)*10)
	var r_reg := Alchemy.execute(alt_state,reg_row.id,10,"")
	var r_alt := Alchemy.execute(alt_state,alt_row.id,10,"")
	check(r_reg.error.is_empty() and r_reg.produced>0 and r_alt.error.is_empty() and r_alt.produced>0,"regular and alternate recipes both produce")
	check(alt_state.achievements.sets.brewed_kinds.keys()==["base.map_item.t01_0105"] and count(alt_state,"base.map_item.t01_0105")==r_reg.produced+r_alt.produced,"alternate recipe stacks and deduplicates brewed_kinds")
	# Warehouse isolation: recipes or materials in warehouse cannot be used and are untouched.
	var wh_base: MapLoadoutState = MapLoadoutStore.candidate(state).state
	var wh_clean := wh_base.snapshot()
	wh_clean.owned_units = {}; wh_clean.placements = []; wh_clean.unit_enhancements = {}
	check(wh_base.restore(wh_clean).is_empty(),"warehouse fixture clean base")
	var wh_state := funded(wh_base,row,2)
	var wh_id: String = wh_state.warehouse_rules.keys()[0]
	check(wh_state.transfer_warehouse(wh_id,row.id,false,false,1).is_empty(),"deposit recipe to warehouse")
	check(Alchemy.owned_recipes(wh_state).is_empty() and Alchemy.execute(wh_state,row.id,1,"").error=="请先将这张丹方放入储物袋。","warehouse recipe blocked")
	check(wh_state.transfer_warehouse(wh_id,row.id,true,false,1).is_empty(),"withdraw recipe from warehouse")
	var mat0: String = row.materials[0].item_id
	var req0: int = int(row.materials[0].quantity)
	check(wh_state.transfer_warehouse(wh_id,mat0,false,false,req0+1).is_empty(),"deposit excess+1 material to warehouse")
	check(Alchemy.execute(wh_state,row.id,1,"").error.begins_with("材料不足："),"warehouse materials do not satisfy bag requirement")
	check(wh_state.transfer_warehouse(wh_id,mat0,true,false,1).is_empty(),"withdraw one unit so bag has exact requirement")
	check(Alchemy.execute(wh_state,row.id,1,"").error.is_empty() and wh_state.warehouses.get(wh_id,{}).size()==req0,"bag-only craft leaves warehouse materials untouched")
	# Working save + quick-save checkpoint + quick-save-only failure + snapshot slot rejection.
	var Checkpoints := preload("res://scripts/entry/save_checkpoints.gd")
	var Slots := preload("res://scripts/entry/save_slot_policy.gd")
	var ck_state := funded(state,row,3)
	var work_path := Slots.working_path()
	var quick_path := Slots.quick_path()
	check(MapLoadoutStore.save(ck_state,work_path).is_empty(),"seed isolated working save")
	var before_snap := ck_state.snapshot()
	var snap_reject := Alchemy.execute(ck_state,row.id,1,quick_path)
	check(not snap_reject.error.is_empty() and ck_state.snapshot()==before_snap,"snapshot save target rejected atomically")
	Checkpoints.cancel_pending_quick()
	check(Alchemy.execute(ck_state,row.id,1,work_path).error.is_empty() and FileAccess.file_exists(quick_path),"working craft writes quick checkpoint")
	var quick_raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(quick_path))
	check(quick_raw.get("save_info",{}).get("checkpoint_reason","")=="alchemy" and Checkpoints.pending_quick.is_empty(),"quick checkpoint records alchemy reason")
	var quick_abs := ProjectSettings.globalize_path(quick_path)
	check(DirAccess.remove_absolute(quick_abs) == OK and DirAccess.make_dir_absolute(quick_abs) == OK, "block isolated quick save")
	check(Alchemy.execute(ck_state,row.id,1,work_path).error.is_empty(),"quick-save-only failure does not fail committed craft")
	check(not Checkpoints.pending_quick.is_empty() and Checkpoints.pending_quick.save_info.checkpoint_reason=="alchemy","quick-save-only failure queues pending_quick with alchemy reason")
	DirAccess.remove_absolute(quick_abs)
	Checkpoints.cancel_pending_quick()
	# WorldCalendar.MAX_DAY overflow rejected atomically.
	var maxday_state := funded(state,row,2)
	var maxday_snap := maxday_state.snapshot()
	maxday_snap.calendar.elapsed_days = WorldCalendar.MAX_DAY - int(maxday_snap.calendar.start_day) - 1
	check(maxday_state.restore(maxday_snap).is_empty(),"seed near MAX_DAY")
	var maxday_before := maxday_state.snapshot()
	check(not Alchemy.execute(maxday_state,row.id,2,"").error.is_empty() and maxday_state.snapshot()==maxday_before,"MAX_DAY overflow rejected atomically")
	# Dynamic required realm error copy (order 1 -> 炼气期起, order 2 -> 筑基期起).
	var high_copy := high.duplicate(true)
	high_state.cultivation_rank_id = "base.cultivation.mortal"
	check(Alchemy.unavailable_reason(high_state,high_copy,1)=="炼气期起才可借炉炼制此丹。","order 1 realm prompt uses 炼气期")
	high_copy.required_realm_order = 2
	high_state.cultivation_rank_id = "base.cultivation.qi_refining"
	check(Alchemy.unavailable_reason(high_state,high_copy,1)=="筑基期起才可借炉炼制此丹。","order 2 realm prompt uses 筑基期 dynamically")
	print("ALCHEMY PRODUCTION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
