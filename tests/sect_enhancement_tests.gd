extends "res://tests/map_shop_tests.gd"

const Model = preload("res://scripts/map/map_enhancement_model.gd")
const Transaction = preload("res://scripts/map/map_enhancement_transaction.gd")
const OUT := "res://artifacts/sect-enhancement-20261130/"
const ARTIFACT := "base.map_item.t01_0020"
const TALISMAN := "base.map_item.talisman_bifengfu"
var baseline: MapLoadoutState

func fixture(state: MapLoadoutState, id := ARTIFACT, stage := 0) -> void:
	var raw := state.snapshot()
	raw.placements = []
	raw.owned_units = {}
	raw.unit_enhancements = {}
	raw.spirit_stones = 1000
	for i in 4:
		raw.owned_units["sect.main.%d"%i] = id
		if stage > 0: raw.unit_enhancements["sect.main.%d"%i] = stage
	# A protected quest keeps its main identity but must never be sacrificed as auxiliary.
	if state.records[id].get("key_item",false):
		for i in [1,2,3]: raw.owned_units["sect.main.%d"%i] = ARTIFACT
	var recipe := EquipmentEnhancement.recipe(id)
	if not recipe.is_empty():
		for i in 30: raw.owned_units["sect.material.%d"%i] = recipe.material_options[0].material_id
	for key in state.records:
		if state.records[key].get("category","") in ["talisman","weapon","armor","throwable"]:
			raw.owned_units["scope."+key] = key
	check(state.restore(raw).is_empty(),"isolated mixed fixture "+id)

func capture(label: String) -> void:
	await settle()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+label+".png")

func atomic_boundaries() -> void:
	var state: MapLoadoutState = MapLoadoutStore.candidate(baseline).state
	fixture(state)
	var before := state.snapshot()
	var material: String = EquipmentEnhancement.recipe(ARTIFACT).material_options[0].material_id
	for service in ["blacksmith","unknown"]:
		check(not Transaction.execute(state,"sect.main.0",["sect.main.1","sect.main.2"],material,0,"",service).is_empty(),"artifact rejected by "+service)
		check(state.snapshot()==before,"wrong service consumes nothing")
	for id: String in state.records:
		if state.records[id].get("category","") not in ["weapon","armor","throwable"]: continue
		check(not Transaction.execute(state,"scope."+id,[],material,0,"","sect").is_empty(),"sect rejects "+id)
	check(state.snapshot()==before,"all excluded categories preserve inventory")
	for args in [["sect.main.0","sect.main.1"],["sect.main.1"],["sect.main.1","scope."+TALISMAN]]:
		check(not Transaction.execute(state,"sect.main.0",args,material,0,"","sect").is_empty(),"invalid auxiliaries rejected")
		check(state.snapshot()==before,"invalid auxiliaries atomic")
	check(not Transaction.execute(state,"sect.main.0",["sect.main.1","sect.main.2"],material,0,OUT+"missing/save.json","sect").is_empty(),"failed save rejected")
	check(state.snapshot()==before,"failed save does not debit")
	state.spirit_stones = 0
	before = state.snapshot()
	check(not Transaction.execute(state,"sect.main.0",["sect.main.1","sect.main.2"],material,0,"","sect").is_empty(),"insufficient stones rejected")
	check(state.snapshot()==before,"insufficient funds atomic")
	fixture(state,TALISMAN)
	before = state.snapshot()
	check(not Model.bag_units(state,false,"sect").is_empty(),"talisman selectable")
	check(not Transaction.execute(state,"sect.main.0",["sect.main.1","sect.main.2"],"",0,"","sect").is_empty(),"avoid talisman enhancement rejected")
	check(state.snapshot()==before,"avoid talisman consumes nothing")
	# All existing artifact recipes retain their actual stage, cost and save path.
	var artifact_count := 0
	for id: String in baseline.records:
		if baseline.records[id].get("category","") != "artifact" or not EquipmentEnhancement.available(id,1): continue
		for stage in [0,1]:
			fixture(state,id,stage)
			var recipe := EquipmentEnhancement.recipe(id)
			var aux := ["sect.main.1","sect.main.2"] if stage == 0 else ["sect.main.1"]
			var error := Transaction.execute(state,"sect.main.0",aux,recipe.material_options[0].material_id,stage,"","sect")
			check(error.is_empty(),"artifact stage "+id+"/"+str(stage)+": "+error)
			check(int(state.unit_enhancements.get("sect.main.0",0))==stage+1,"stage retained")
			check(state.spirit_stones==1000-int(recipe.stages[stage].fee),"authored artifact fee")
		artifact_count += 1
	print("SECT ARTIFACT RECIPES: ",artifact_count)

func choose_unit(panel: Control, id: String) -> void:
	await click(panel.plus_buttons[0] if panel.main_record.is_empty() else panel.refresh_buttons[0])
	var picker: Control = panel.picker
	check(picker.visible,"picker opens from main slot")
	var target: Button
	for button: Button in picker.buttons:
		if button.get_meta("unit_id")==id: target = button; break
	check(target!=null,"main unit available "+id)
	if target==null: panel.close_picker(); return
	# The requested unit is in the first visible row after category filtering.
	await click(target)
	await click(picker.confirm_button)
	check(not picker.visible and panel.main_record.get("unit_id","")==id,"confirm publishes local selection")

func map_flow(scene_path: String, point: String, label: String, resolution: Vector2i) -> void:
	root.size = resolution
	var map = load(scene_path).instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),label+" actual map loads")
	if not map.startup_error.is_empty(): map.queue_free(); return
	fixture(map.loadout)
	map.inventory_save_path = OUT+label+"-save.json"
	map.travel.current_node_id = point
	map.travel.mode = "idle"
	check(map._try_start_event(point,"click",true),label+" shop opens")
	await settle()
	var dialog: MapShopDialog = map.shop_dialog
	var panel: Control = dialog.crafting_panel
	check(dialog.conversing and dialog.conversation_view.canvas.has_node("ShopCraftTab"),label+" fourth tab on conversation page")
	var talk: MapClinicDialog = dialog.conversation_view
	check(talk.inner_frame.visible and talk.inner_frame.z_index>talk.illustration.z_index,label+" conversation frame over expanded image")
	check(talk.illustration.get_meta("source_rect")==talk.HALL_ILLUSTRATION if talk.illustration.has_meta("source_rect") else talk.illustration.size==Vector2(536,744),label+" expanded conversation image")
	await capture(label+"-chat")
	await click(talk.canvas.get_node("ShopBuyTab"))
	check(not dialog.conversing and not dialog.crafting and not dialog.selling,label+" buying tab")
	check(not dialog.balance_row.get_global_rect().intersects(dialog.craft_tab.get_global_rect()),label+" wallet clear of fourth tab")
	await click(dialog.sell_button)
	check(dialog.selling,label+" selling tab")
	await click(dialog.buy_tab)
	check(not dialog.selling,label+" back to buying")
	await capture(label+"-business")
	await click(dialog.conversation_tab)
	check(dialog.conversing,label+" back to conversation")
	await click(talk.canvas.get_node("ShopCraftTab"))
	check(dialog.crafting and panel.visible and panel.service=="sect",label+" fourth tab opens sect enhancement")
	check(dialog.backing.texture.atlas.resource_path.ends_with("zongmenshangpu-qianghua.webp"),label+" dedicated enhancement background")
	check(dialog.inner_frame.visible and dialog.inner_frame.z_index>dialog.illustration.z_index,label+" inner frame overlays illustration")
	check(dialog.illustration.size==Vector2(536,744) and dialog.illustration.position==Vector2(46,52),label+" illustration aligns to second rim")
	check(panel.picker.tabs.get_child_count()==3 and panel.picker.tabs.get_child(1).text=="法器" and panel.picker.tabs.get_child(2).text=="符箓",label+" service-specific filters")
	await click(panel.plus_buttons[0])
	await click(panel.picker.tabs.get_child(2))
	check(panel.picker.category=="talisman" and panel.picker.buttons.size()==29,label+" all 29 talismans available")
	await capture(label+"-talisman-picker")
	await click(panel.picker.buttons[0])
	await click(panel.picker.confirm_button)
	check(panel.main_record.id==TALISMAN and panel.start_button.disabled and panel.start_label.text=="暂不强化",label+" avoid talisman visible but execution disabled")
	var before: Dictionary = map.loadout.snapshot()
	panel._on_start()
	check(map.loadout.snapshot()==before and not panel.animating,label+" pending talisman no mutation or success effect")
	await capture(label+"-talisman-pending")
	await choose_unit(panel,"sect.main.0")
	await click(panel.automatic_button)
	check(panel.auxiliaries.all(func(row): return not row.is_empty()),label+" same-role artifacts auto selected")
	var material: String = panel.selected_material
	var material_before := count(map.loadout,material)
	var wallet_before: int = map.loadout.spirit_stones
	var preview: Dictionary = panel.model.preview(panel.main_record,material)
	await capture(label+"-ready")
	await click(panel.start_button)
	check(dialog.busy and panel.animating and panel.effect.running,label+" shared effect starts after commit")
	await capture(label+"-effect")
	if panel.effect.running: await panel.effect.finished
	await settle()
	check(not dialog.busy and panel.result_record.get("enhancement_level",0)==1,label+" actual map commits artifact and shows result")
	check(map.loadout.spirit_stones==wallet_before-int(preview.fee) and count(map.loadout,material)==material_before-int(preview.material_count),label+" exact money and material debit")
	check(count(map.loadout,ARTIFACT)==2,label+" exactly two auxiliaries consumed")
	await capture(label+"-success")
	var restored: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	check(MapLoadoutStore.load_into(restored,map.inventory_save_path).is_empty() and restored.unit_enhancements==map.loadout.unit_enhancements,label+" saved artifact stage reloads")
	map._close_shop()
	check(not dialog.visible,label+" closes shop")
	map.queue_free()
	await settle()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"registry")
	baseline = MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag")).state
	atomic_boundaries()
	await map_flow("res://scenes/maps/qingshizhen.tscn","base.map.quyu.qingshizhen.point.n01","qingshizhen",Vector2i(1920,1080))
	await map_flow("res://scenes/maps/qinglanzong.tscn","base.map.quyu.qinglanzong.point.n05","qinglanzong",Vector2i(2560,1440))
	print("SECT ENHANCEMENT: %d checks, %d failures"%[checks,failures])
	baseline = null
	registry = null
	await settle()
	quit(1 if failures else 0)
