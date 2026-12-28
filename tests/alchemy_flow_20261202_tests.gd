extends "res://tests/fixtures/shop_test_base.gd"
## Actual map/controller/button flow using isolated fixtures and authored recipes.
const Alchemy = preload("res://scripts/map/map_alchemy.gd")
const OUT := "user://alchemy-flow-20261202/"
var rounds: Array = []
var cues := []

func grant(state: MapLoadoutState, id: String, amount: int) -> void:
	check(state.add_reward({"id":"base.map_reward.flow."+id,"item_id":id,"quantity":amount}).is_empty(),"fixture grant "+id)

func capture(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+label+".png")

func select_recipe(dialog, id: String) -> void:
	await click(dialog.alchemy_panel.choose_button)
	var picker = dialog.alchemy_picker
	check(picker.visible,"choose button opens picker")
	var index := -1
	for i in picker.filtered.size():
		if picker.filtered[i].id==id: index=i; break
	check(index>=0,"owned recipe available "+id)
	if index<0: return
	while picker.page<index/6: await click(picker.next_button)
	while picker.page>index/6: await click(picker.previous_button)
	await click(picker.cards[index%6])
	check(picker.selected_id==id,"card click selects "+id)
	if rounds.is_empty(): await capture("recipe-picker")
	await click(picker.confirm_button)
	check(not picker.visible and dialog.alchemy_panel.recipe.id==id,"confirm returns selected recipe")

func set_batches(panel: Control, amount: int) -> void:
	while panel.batches<amount: await click(panel.plus_button)
	while panel.batches>amount: await click(panel.minus_button)
	check(panel.batches==amount,"batch buttons reach "+str(amount))

func wait_for_result(dialog) -> void:
	var panel = dialog.alchemy_panel
	check(dialog.busy and panel.start_button.disabled and not panel.again_button.visible,"gathering locks the order before showing results")
	if rounds.is_empty():
		var serial: int = dialog.state.purchase_serial
		await click(panel.start_button)
		check(dialog.busy and serial == dialog.state.purchase_serial,"repeat click during gathering does not craft twice")
	while dialog.busy: await process_frame
	check(panel.again_button.visible and not panel.again_button.disabled and panel.again_button.modulate.a > 0.99,"retry available after result reveal")

func fixture_serial(row: Dictionary, day: int, batches: int, outcome: String, first_serial: int) -> int:
	# Select only a fixture's seed; retain authored chance and production algorithm.
	for serial in range(first_serial,first_serial+5000):
		var rng := RandomNumberGenerator.new()
		rng.seed=hash("alchemy:%s:%d:%d"%[row.id,serial+1,day])
		var successes := 0
		for i in batches:
			if rng.randf()<float(row.success_percent)/100.0:
				successes+=1
				rng.randf()
		if (outcome=="failure" and successes==0) or (outcome=="success" and successes==batches) or (outcome=="mixed" and successes>0 and successes<batches): return serial
	return -1

func run_round(map: Node, spec: Array) -> void:
	var state: MapLoadoutState=map.loadout
	var dialog=map.shop_dialog
	var panel=dialog.alchemy_panel
	var row:=Alchemy.recipe(spec[0])
	var amount: int=spec[1]
	await select_recipe(dialog,row.id)
	await set_batches(panel,amount)
	check(panel.can_craft() and not panel.start_button.disabled,"funded round can craft")
	check(panel.material_ids[0]==row.materials[0].item_id,"first material left")
	check(panel.material_ids[2]==row.materials[-1].item_id,"last material right")
	check(panel.material_ids[1]==("" if row.materials.size()==2 else row.materials[1].item_id),"middle material slot")
	check(panel.total_cost.text==str(int(row.stone_cost)*amount),"total furnace cost preview")
	state.purchase_serial=fixture_serial(row,WorldCalendar.current_day(state.calendar),amount,spec[2],state.purchase_serial+100)
	check(state.purchase_serial>=100,"fixture can cover "+str(spec[2]))
	var before:=state.snapshot()
	var product_before:=count(state,row.output_item_id)
	var material_before: Dictionary={}
	for part: Dictionary in row.materials: material_before[part.item_id]=count(state,part.item_id)
	if rounds.is_empty() or row.materials.size()==3: await capture("preparation" if rounds.is_empty() else "preparation-three-materials-1440")
	cues.clear()
	await click(panel.start_button)
	check(cues.is_empty(), "no outcome sound during gathering")
	check(not panel.result.is_empty(),"start click publishes result")
	if panel.result.is_empty(): return
	await wait_for_result(dialog)
	var produced: int=panel.result.quantity
	check(cues == [(&"alchemy_success" if produced > 0 else &"alchemy_failure")], "one sound for the combined result")
	check(produced==0 if spec[2]=="failure" else produced>0,"expected outcome "+str(spec[2]))
	if spec[2]=="mixed": check(produced<int(row.base_yield)*amount,"batch includes failed furnaces")
	check(panel.result.completed==amount and panel.result.requested==amount,"result keeps full batch count")
	check(state.spirit_stones==before.spirit_stones-int(row.stone_cost)*amount,"exact wallet debit")
	check(WorldCalendar.current_day(state.calendar)==WorldCalendar.current_day(before.calendar)+int(row.days)*amount,"exact game days")
	for part: Dictionary in row.materials: check(count(state,part.item_id)==material_before[part.item_id]-int(part.quantity)*amount,"exact material debit "+part.item_id)
	check(count(state,row.output_item_id)==product_before+produced,"result equals bag product credit")
	check(count(state,row.id)==1,"recipe remains reusable")
	check(state.purchase_serial==int(before.purchase_serial)+1,"single production commit")
	check(panel.result_body.text.contains("未产出任何丹药") if produced==0 else panel.result_body.text.contains("×%d"%produced),"result text agrees with inventory")
	check(not panel.start_button.visible and panel.again_button.visible,"result swaps form controls")
	var loaded: MapLoadoutState=MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(loaded,map.inventory_save_path).is_empty(),"saved craft reloads")
	for key in ["owned_units","spirit_stones","purchase_serial","calendar","achievements"]: check(loaded.snapshot()[key]==state.snapshot()[key],"reload preserves "+key)
	if rounds.is_empty() or produced==0: await capture("failure" if produced==0 else "success")
	rounds.append({"recipe":row.name,"batches":amount,"outcome":spec[2],"produced":produced,"stones":int(row.stone_cost)*amount,"days":int(row.days)*amount})
	print("FLOW ROUND: "+JSON.stringify(rounds[-1]))
	var after:=state.snapshot()
	if rounds.size() in [2,5]:
		# Leave a failure and a success directly on the result, reusing this map.
		var event_id: String = map.event_state.active_id
		map._close_shop()
		var settings = root.get_node("GameSettings")
		settings.apply_values({"ui_particles":false}, false)
		map.event_state.phase="shop"
		map.event_state.active_id=event_id
		dialog.present(map.event_registry.events[event_id],map.shops[event_id],state)
		dialog.set_crafting()
		await settle()
		check(panel.choose_button.is_visible_in_tree() and panel.choose_button.modulate.a==1.0, "picker visible with ritual disabled")
		await select_recipe(dialog,row.id)
		check(panel.furnace.position==panel.FURNACE_RECT.position-panel.FRAME.position, "kiln at rest")
		check(panel.form_controls.all(func(c): return not c.visible or c.modulate.a==1.0), "no transparent controls on re-entry")
		check(panel.start_button.is_visible_in_tree() and not panel.start_button.disabled, "funded order visibly available")
		check(state.snapshot()==after, "reopening has no production side effects")
		settings.apply_values({"ui_particles":true}, false)
		return
	await click(panel.again_button)
	check(panel.result.is_empty() and panel.recipe.id==row.id and panel.batches==amount,"again preserves recipe/batches")
	check(panel.furnace.visible and panel.furnace.modulate.a == 1.0 and panel.material_holders[0].modulate.a == 1.0,"again restores the kiln and herbs")
	check(state.snapshot()==after,"again causes no additional deduction")
	if rounds.size()==1: await capture("again-preparation")

func run() -> void:
	root.get_node("UiButtonAudio").cue_played.connect(func(kind): cues.append(kind))
	# Eight full production rounds plus same-map re-entry on slower renderers.
	create_timer(90).timeout.connect(func(): quit(2))
	root.get_node("GameSettings").apply_values({"background_pause":false})
	DirAccess.make_dir_recursive_absolute(OUT)
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1920,1080)
	var map: Node=load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path=""
	map.defer_map_music=true
	root.add_child(map)
	await settle()
	check(map.startup_error.is_empty(),"actual town startup: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	var state: MapLoadoutState=map.loadout
	var empty:=state.snapshot()
	empty.owned_units={}; empty.placements=[]; empty.unit_enhancements={}
	empty.bag_capacity=100;empty.bag_capacity_version=MapLoadoutState.BAG_CAPACITY_VERSION
	check(state.restore(empty).is_empty(),"isolated empty bag")
	state.spirit_stones=10000
	state.cultivation_rank_id="base.cultivation.qi_refining"
	state.growth=CultivationGrowth.initial(1)
	var event_id:="base.map_event.qingshizhen.alchemy"
	map.event_state.phase="shop";map.event_state.active_id=event_id
	map.inventory_save_path=OUT+"working.json"
	var dialog=map.shop_dialog
	dialog.present(map.event_registry.events[event_id],map.shops[event_id],state)
	await settle()
	await click(dialog.craft_tab)
	# Warehouse-only recipe must never appear in the carried-bag recipe picker.
	var wh_id: String = state.warehouse_rules.keys()[0]
	var hemo_id := "base.pill_recipe.hemostatic_pill"
	check(map.shops[event_id].purchase(state,hemo_id,1,map.inventory_save_path).is_empty(),"buy hemostatic recipe for warehouse check")
	check(state.transfer_warehouse(wh_id,hemo_id,false,false,1).is_empty(),"deposit recipe to warehouse")
	await click(dialog.alchemy_panel.choose_button)
	check(dialog.alchemy_picker.visible and dialog.alchemy_picker.filtered.is_empty() and dialog.alchemy_picker.confirm_button.disabled,"warehouse-only recipe cannot be chosen in picker")
	await click(dialog.alchemy_picker.cancel_button)
	check(not dialog.alchemy_picker.visible and dialog.crafting,"cancel returns to alchemy")
	check(state.transfer_warehouse(wh_id,hemo_id,true,false,1).is_empty(),"withdraw hemostatic recipe back to bag")
	# Purchase remaining recipes through the authoritative shop transaction into this isolated bag.
	for row: Dictionary in Alchemy.recipes():
		if row.id != hemo_id: check(map.shops[event_id].purchase(state,row.id,1,map.inventory_save_path).is_empty(),"fixture buys "+row.name)
	var materials: Dictionary={}
	for row: Dictionary in Alchemy.recipes():
		for part: Dictionary in row.materials: materials[part.item_id]=true
	for id: String in materials: grant(state,id,30)
	var specs := [
		["base.pill_recipe.hemostatic_pill",1,"success"],
		["base.pill_recipe.hemostatic_pill",1,"failure"],
		["base.pill_recipe.hemostatic_pill",5,"mixed"],
		["base.pill_recipe.jinsuidan",2,"success"],
		["base.pill_recipe.hemostatic_pill",2,"success"],
	]
	for spec: Array in specs:
		if rounds.size()==3:
			root.size=Vector2i(2560,1440)
			await settle()
		await run_round(map,spec)
	check(rounds.size()==5,"five complete UI production rounds")
	var panel=dialog.alchemy_panel
	await set_batches(panel,1)
	var money:=state.spirit_stones
	state.spirit_stones=0;panel.refresh()
	var blocked:=state.snapshot()
	check(panel.start_button.disabled,"insufficient money disables start")
	await click(panel.start_button)
	check(state.snapshot()==blocked and panel.result.is_empty(),"insufficient money click has no side effects")
	await capture("insufficient-money")
	state.spirit_stones=money
	panel.batches=999;panel.refresh()
	blocked=state.snapshot()
	check(panel.start_button.disabled,"insufficient materials disables start")
	await click(panel.start_button)
	check(state.snapshot()==blocked and panel.result.is_empty(),"insufficient materials click has no side effects")
	await capture("insufficient-materials")
	panel.batches=1;panel.refresh()
	await click(panel.choose_button)
	await click(dialog.alchemy_picker.filters[3])
	check(dialog.alchemy_picker.filtered.size()==2,"category filter selects two cleansing recipes")
	check(dialog.alchemy_picker.card_frames[0].visible and not dialog.alchemy_picker.card_frames[2].visible,"empty recipe slots hide frames")
	await capture("filtered-picker-1440")
	await click(dialog.alchemy_picker.cards[1])
	await click(dialog.alchemy_picker.confirm_button)
	check(panel.recipe.category=="净化解厄","filtered selection confirms correctly")
	# End with an overfull bag. The last units of each ingredient make room for a new product.
	var row := Alchemy.recipe(panel.recipe.id)
	var overfull := state.snapshot()
	var needed := {}
	for part: Dictionary in row.materials: needed[part.item_id] = int(part.quantity)
	for unit_id: String in overfull.owned_units.keys():
		var item_id: String = overfull.owned_units[unit_id]
		if item_id == row.output_item_id:
			overfull.owned_units.erase(unit_id)
		elif needed.has(item_id):
			if needed[item_id] == 0: overfull.owned_units.erase(unit_id)
			else: needed[item_id] -= 1
	check(state.restore(overfull).is_empty(),"prepare exact ingredients for one furnace")
	var starting_slots := state.storage_used_slots()
	overfull = state.snapshot()
	overfull.bag_capacity = starting_slots - 2
	check(state.restore(overfull).is_empty() and state.storage_used_slots()>state.storage_capacity_limit(),"loaded bag starts above capacity")
	await run_round(map,[row.id,1,"success"])
	check(rounds.size()==6 and state.storage_used_slots()==starting_slots-row.materials.size()+1,"overfull UI order finishes with fewer kinds")
	# 2026-12-09 rule: already-overfull bag with leftover materials can still gain a new pill kind.
	var hemo_row := Alchemy.recipe("base.pill_recipe.hemostatic_pill")
	var inc_snap := state.snapshot()
	for uid: String in inc_snap.owned_units.keys():
		if inc_snap.owned_units[uid] == hemo_row.output_item_id: inc_snap.owned_units.erase(uid)
	check(state.restore(inc_snap).is_empty(),"clear hemostatic pills for overfull net-increase check")
	for part: Dictionary in hemo_row.materials:
		check(state.add_reward({"id":"base.map_reward.flow_inc.%s.%d"%[part.item_id,state.revision],"item_id":part.item_id,"quantity":int(part.quantity)*4}).is_empty(),"stock excess herbs for overfull increase")
	var inc_start := state.storage_used_slots()
	inc_snap = state.snapshot()
	inc_snap.bag_capacity = inc_start - 1
	check(state.restore(inc_snap).is_empty() and state.storage_over_capacity() and not map.travel.running_allowed,"overfull bag starts over capacity with running blocked")
	await run_round(map,[hemo_row.id,1,"success"])
	check(state.storage_used_slots()==inc_start+1 and not map.travel.running_allowed,"overfull UI craft with leftover herbs adds new pill kind and keeps running blocked")
	# Multi-batch all-failure (3 batches, all fail): failure page, 0 pills, 3 days synced to calendar readout.
	await run_round(map,[hemo_row.id,3,"failure"])
	check(map.calendar_readout.tooltip_text==WorldCalendar.date_text(state.calendar,true),"calendar readout synced after 3-batch all-failure")
	# Return via 再次炼制: immediate re-verification when remaining resources cannot afford retained batches,
	# followed by second craft save-failure atomic rollback + visible error, and clean retry.
	var r3_snap := state.snapshot()
	for uid: String in r3_snap.owned_units.keys():
		if r3_snap.owned_units[uid] in ["base.material.zhixuecao","base.material.baisuihua"]: r3_snap.owned_units.erase(uid)
	r3_snap.spirit_stones = 3
	check(state.restore(r3_snap).is_empty(),"seed exact 3-stone budget for retry check")
	check(state.add_reward({"id":"base.map_reward.flow_retry.zxc.%d"%state.revision,"item_id":"base.material.zhixuecao","quantity":6}).is_empty(),"grant 6 zhixuecao")
	check(state.add_reward({"id":"base.map_reward.flow_retry.bsh.%d"%state.revision,"item_id":"base.material.baisuihua","quantity":3}).is_empty(),"grant 3 baisuihua")
	await select_recipe(dialog,hemo_row.id)
	await set_batches(panel,2)
	await click(panel.start_button)
	check(not panel.result.is_empty(),"retry flow round 1 commits")
	await wait_for_result(dialog)
	var after_r1 := state.snapshot()
	var disk_r1 := FileAccess.get_file_as_string(map.inventory_save_path)
	await click(panel.again_button)
	check(panel.result.is_empty() and panel.batches==2 and state.snapshot()==after_r1,"again retains batches=2 with zero deduction")
	check(panel.start_button.disabled and panel.total_cost.get_theme_color("font_color")==panel.SHORT,"again immediately re-verifies shortfall and highlights total cost red")
	await click(panel.minus_button)
	check(panel.batches==1 and not panel.start_button.disabled,"decrementing batches to affordable re-enables start")
	var good_path: String = map.inventory_save_path
	map.inventory_save_path = OUT + "missing_dir/fail_second.json"
	await click(panel.start_button)
	check(state.snapshot()==after_r1 and FileAccess.get_file_as_string(good_path)==disk_r1,"second craft save failure causes zero deduction and keeps disk save intact")
	check(not dialog.busy and panel.start_button.visible,"save failure skips the animation and releases controls")
	check(panel.result.is_empty() and panel.error_label.is_visible_in_tree(),"second craft save failure shows visible alchemy error banner")
	map.inventory_save_path = good_path
	await click(panel.start_button)
	check(not panel.result.is_empty() and not panel.error_label.visible and state.purchase_serial==int(after_r1.purchase_serial)+1,"retry with valid save path commits second order cleanly")
	await wait_for_result(dialog)
	# Selling the last recipe copy while result screen is active disables crafting immediately on 再次炼制.
	await click(dialog.sell_button)
	check(dialog.backing.material == null and not dialog._alchemy_ritual.is_processing(),"trading restores the shop backdrop and stops the ritual")
	await click(dialog.filters.pill_recipe)
	var hemo_slot := -1
	while hemo_slot < 0:
		hemo_slot = dialog._visible_products.find_custom(func(r): return r.item_id==hemo_row.id)
		if hemo_slot >= 0 or dialog.next_button.disabled: break
		await click(dialog.next_button)
	check(hemo_slot>=0,"found hemostatic recipe on sell tab")
	if hemo_slot >= 0:
		await click(dialog.slots[hemo_slot])
		await click(dialog.buy_button)
		check(count(state,hemo_row.id)==0,"sold last hemostatic recipe copy")
	await click(dialog.craft_tab)
	check(not panel.result.is_empty(),"result screen preserved across tab switch")
	check(not dialog.busy and panel.again_button.modulate.a == 1.0 and not panel.furnace.visible,"returning to a result does not replay the ritual")
	await click(panel.again_button)
	check(panel.result.is_empty() and panel.start_button.disabled and panel.start_button.tooltip_text=="请先将这张丹方放入储物袋。","returning after selling recipe immediately disables start")
	var file:=FileAccess.open(OUT+"rounds.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"rounds":rounds,"checks":checks,"failures":failures},"\t"));file.close()
	map.deactivate_location();map.queue_free();await settle()
	print("ALCHEMY FLOW: %d checks, %d failures, %d complete rounds"%[checks,failures,rounds.size()])
	quit.call_deferred(1 if failures else 0)
