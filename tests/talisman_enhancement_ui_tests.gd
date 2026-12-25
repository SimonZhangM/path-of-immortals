extends "res://tests/fixtures/shop_test_base.gd"

const Model = preload("res://scripts/map/map_enhancement_model.gd")
const Transaction = preload("res://scripts/map/map_enhancement_transaction.gd")
const SaveSlots = preload("res://scripts/entry/save_slot_policy.gd")
const SaveCheckpoints = preload("res://scripts/entry/save_checkpoints.gd")
const OUT := "res://artifacts/consumables-20261202/"
var save_directory := ""
const TAL := "base.map_item.talisman_"
const ART := "base.map_item.t01_0020"

func fixture(state: MapLoadoutState) -> void:
	var raw:=state.snapshot()
	raw.placements=[];raw.owned_units={};raw.unit_enhancements={};raw.warehouses={};raw.spirit_stones=1000
	for i in 25:raw.owned_units["paper.%02d"%i]=TAL+"chiyanfu"
	for i in 5:
		raw.owned_units["stage1.%d"%i]=TAL+"chiyanfu"
		raw.unit_enhancements["stage1.%d"%i]=1
	raw.owned_units["avoid"]=TAL+"bifengfu"
	for i in 6:
		raw.owned_units["jade0.%d"%i]="base.material.culingyu"
		raw.owned_units["jade1.%d"%i]="base.material.lingyu"
	for i in 3:
		raw.owned_units["artifact.%d"%i]=ART
	check(state.restore(raw).is_empty(),"mixed UI fixture restored")

func capture(label: String) -> void:
	await settle()
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+label+".png")

func choose(panel: Control, unit: String, category: int) -> void:
	await click(panel.plus_buttons[0] if panel.main_record.is_empty() else panel.refresh_buttons[0])
	await click(panel.picker.tabs.get_child(category))
	var target: Button
	for button: Button in panel.picker.buttons:
		if button.get_meta("unit_id")==unit:target=button;break
	check(target!=null,"picker exposes "+unit)
	if target==null:panel.close_picker();return
	await click(target)
	await click(panel.picker.confirm_button)
	check(panel.main_record.get("unit_id")==unit,"selected "+unit)

func map_flow(scene: String, point: String, label: String, resolution: Vector2i) -> void:
	root.size=resolution
	var map=load(scene).instantiate()
	map.inventory_save_path="";map.defer_map_music=true
	map.defer_optional_views = true
	root.add_child(map);map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),label+" actual map startup")
	if not map.startup_error.is_empty():map.queue_free();return
	fixture(map.loadout)
	map.inventory_save_path=save_directory+label+"-ui-save.json"
	map.travel.current_node_id=point;map.travel.mode="idle"
	check(map._try_start_event(point,"click",true),label+" shop opened")
	await settle()
	var dialog: MapShopDialog=map.shop_dialog
	var panel: Control=dialog.crafting_panel
	await click(dialog.conversation_view.canvas.get_node("ShopCraftTab"))
	check(dialog.crafting and panel.visible and panel.service=="sect",label+" enhancement tab")
	await choose(panel,"avoid",2)
	check(not panel.start_button.disabled and panel.start_label.text=="强化1张" and panel.batch_quantity.editable and panel.selected_material=="base.material.culingyu","bifengfu stage 0->1 is now batch-enhanceable")
	check(panel.batch_label.get_theme_stylebox("normal") is StyleBoxFlat,"batch label covers baked artwork icon")
	var bf_p0: Dictionary = panel.model.preview(panel.main_record, panel.selected_material)
	check(bf_p0.rows.size()==2 and bf_p0.rows[0].before=="10" and bf_p0.rows[0].after=="20" and bf_p0.rows[1].before=="2" and bf_p0.rows[1].after=="2","bifengfu stage 0->1 previews 10->20s and 2->2 charges")
	await click(panel.start_button)
	if panel.effect.running: await panel.effect.finished
	await settle()
	check(panel.result_record.get("id")==TAL+"bifengfu" and panel.result_record.get("enhancement_level")==1 and panel.result_record.get("batch_count")==1,"bifengfu stage 0->1 commits")
	await choose(panel,"avoid",2)
	var bf_p1: Dictionary = panel.model.preview(panel.main_record, panel.selected_material)
	check(panel.selected_material=="base.material.lingyu" and bf_p1.rows[0].before=="20" and bf_p1.rows[0].after=="20" and bf_p1.rows[1].before=="2" and bf_p1.rows[1].after=="3","bifengfu stage 1->2 switches jade and previews 20->20s and 2->3 charges")
	await click(panel.start_button)
	if panel.effect.running: await panel.effect.finished
	await settle()
	check(panel.result_record.get("id")==TAL+"bifengfu" and panel.result_record.get("enhancement_level")==2 and panel.result_record.get("batch_count")==1,"bifengfu stage 1->2 commits")
	await choose(panel,"avoid",2)
	check(panel.start_button.disabled and panel.start_label.text=="已完成强化" and not panel.batch_quantity.editable and panel.material_name.text=="无需材料" and panel.material_button.disabled,"maxed bifengfu disables batch input and hides pending material wording")
	await choose(panel,"paper.00",2)
	check(panel.picker.buttons.size()==3,"same-stage papers grouped in picker")
	check(panel.batch_quantity.value==20 and panel.batch_quantity.max_value==20,"new selection defaults to available batch after single paper")
	check(panel.batch_quantity.visible and not panel.automatic_button.visible,"batch quantity replaces auxiliary selector")
	check(panel.selected_material=="base.material.culingyu" and panel.material_quantity.text.contains("需求1"),"first stage jade and per-batch count")
	# Exercise the actual editable quantity field through focused keyboard input.
	var edit: LineEdit=panel.batch_quantity.get_line_edit()
	await click(edit)
	edit.select_all()
	for code in [KEY_7,KEY_ENTER]:
		var key:=InputEventKey.new();key.keycode=code;key.unicode=55 if code==KEY_7 else 0;key.pressed=true
		root.push_input(key,true)
	await settle()
	check(panel.batch_quantity.value==7 and panel.start_label.text=="强化7张","quantity edit updates pending action")
	await capture(label+"-batch-ready")
	await click(panel.start_button)
	check(panel.animating and dialog.busy,"batch commit starts shared animation")
	if panel.effect.running:await panel.effect.finished
	await settle()
	check(panel.main_record.is_empty() and panel.result_record.get("batch_count")==7 and panel.result_record.get("enhancement_level")==1,"result keeps seven papers and clears input")
	check(not map.loadout.achievements.sets.enhanced_kinds.has(TAL+"chiyanfu"),"first stage earns no enhancement achievement for chiyanfu")
	check(count(map.loadout,TAL+"chiyanfu")==30 and map.loadout.spirit_stones==994,"paper quantity retained and exact batch fee")
	check(Model.batch_units(map.loadout,{"id":TAL+"chiyanfu","enhancement_level":0}).size()==18,"unselected base papers untouched")
	await capture(label+"-batch-result")
	await choose(panel,"paper.00",2)
	check(panel.batch_quantity.value==12 and panel.selected_material=="base.material.lingyu","second stage sees twelve papers and switches jade")
	await click(panel.start_button)
	if panel.effect.running:await panel.effect.finished
	await settle()
	check(panel.result_record.get("enhancement_level")==2 and panel.result_record.get("batch_count")==12,"second stage commits selected batch")
	await choose(panel,"paper.00",2)
	check(panel.start_button.disabled and panel.start_label.text=="已完成强化","maximum stage cannot repeat")
	check(not panel.batch_quantity.editable and panel.material_name.text=="无需材料" and panel.material_button.disabled,"maxed talisman disables batch input and hides pending material wording")
	await choose(panel,"artifact.0",1)
	check(not panel.batch_quantity.visible and panel.automatic_button.visible,"artifact uses original auxiliary mode")
	await click(panel.automatic_button)
	check(panel.auxiliaries.all(func(r):return not r.is_empty()),"artifact selects two original auxiliaries")
	await click(panel.start_button)
	if panel.effect.running:await panel.effect.finished
	await settle()
	check(panel.result_record.get("enhancement_level")==1 and count(map.loadout,ART)==1,"ordinary artifact enhancement still commits")
	var restored: MapLoadoutState=MapLoadoutStore.candidate(map.loadout).state
	check(MapLoadoutStore.load_into(restored,map.inventory_save_path).is_empty() and restored.unit_enhancements==map.loadout.unit_enhancements,"map transaction persistence matches UI")
	check(restored.achievements.sets.enhanced_kinds.has(TAL+"chiyanfu") and restored.achievements.sets.enhanced_kinds.has(TAL+"bifengfu") and restored.achievements.sets.enhanced_kinds.size()==2,"reloaded ledger credits chiyanfu and bifengfu kinds once each")
	map._close_shop()
	if label == "qingshi": await verify_5_09_regressions(map)
	map.queue_free();await settle()

func verify_5_09_regressions(map: Node) -> void:
	var state: MapLoadoutState = map.loadout
	var raw := state.snapshot()
	raw.placements = []
	raw.owned_units = {"r.bag": "base.map_item.bag_board"}
	raw.unit_enhancements = {}
	raw.warehouses = {}
	raw.spirit_stones = 500
	for i in 25: raw.owned_units["r0.%02d" % i] = TAL + "chiyanfu"
	for i in 3: raw.owned_units["r_board.%d" % i] = TAL + "chiyanfu"
	raw.placements = [{"instance_id": "r_board.0", "item_id": TAL + "chiyanfu", "cell": [0, 0], "unit_ids": ["r_board.0", "r_board.1", "r_board.2"]}]
	var wh_id: String = state.warehouse_rules.keys()[0]
	raw.warehouses[wh_id] = {}
	for i in 4:
		raw.owned_units["r_wh.%d" % i] = TAL + "chiyanfu"
		raw.warehouses[wh_id]["r_wh.%d" % i] = TAL + "chiyanfu"
	raw.owned_units["r.avoid"] = TAL + "bifengfu"
	for i in 5:
		raw.owned_units["r.cly.%d" % i] = "base.material.culingyu"
		raw.owned_units["r.ly.%d" % i] = "base.material.lingyu"
	check(state.restore(raw, true).is_empty(), "5-09 isolated regression fixture")

	# Selected unit sits first in batch_units; board & warehouse units excluded.
	var mid_units := Model.batch_units(state, {"id": TAL + "chiyanfu", "enhancement_level": 0, "unit_id": "r0.12"})
	check(mid_units.size() == 25 and mid_units[0] == "r0.12" and not ("r_board.0" in mid_units) and not ("r_wh.0" in mid_units), "batch_units prioritizes selected and excludes board/warehouse")
	# A4: wrong-stage material returns material error; bifengfu commits 0->1->2 via sect batch.
	check(Transaction.execute(state, "r0.00", [], "base.material.lingyu", 0, "", "sect", 1) == "请选择一种适用材料。", "A4 wrong stage material reports material error")
	check(Transaction.execute(state, "r.avoid", [], "base.material.culingyu", 0, "", "sect", 1).is_empty() and Transaction.execute(state, "r.avoid", [], "base.material.lingyu", 1, "", "sect", 1).is_empty(), "bifengfu commits stage 0->1->2 via sect batch")
	check(state.unit_enhancements.get("r.avoid") == 2, "bifengfu reaches stage 2")

	map.travel.current_node_id = "base.map.quyu.qingshizhen.point.n01"
	map.travel.mode = "idle"
	check(map._try_start_event("base.map.quyu.qingshizhen.point.n01", "click", true), "5-09 shop reopens")
	await settle()
	var dlg: MapShopDialog = map.shop_dialog
	dlg.set_crafting()
	await settle()
	var panel: Control = dlg.crafting_panel
	await choose(panel, "r0.00", 2)
	var edit: LineEdit = panel.batch_quantity.get_line_edit()

	# B1 live preview while typing without Enter + A1 modal focus release.
	await click(edit)
	edit.select_all()
	var k5 := InputEventKey.new(); k5.keycode = KEY_5; k5.unicode = 53; k5.pressed = true
	root.push_input(k5, true)
	await settle()
	check(panel.start_label.text == "强化5张" and panel.main_record.get("batch_count") == 5, "B1 typing updates start label and slot live")
	await click(panel.material_button)
	check(panel.picker.visible and not edit.has_focus() and panel.batch_quantity.value == 5, "A1 opening material picker commits and releases focus")
	panel.close_picker()
	await settle()

	# A1 no-Enter direct submit on blocked save: submits typed 6 (not 20) and keeps red error visible!
	await click(edit)
	edit.select_all()
	var k6 := InputEventKey.new(); k6.keycode = KEY_6; k6.unicode = 54; k6.pressed = true
	root.push_input(k6, true)
	await settle()
	var pre_block := state.snapshot()
	map.inventory_save_path = save_directory + "missing/blocked.json"
	await click(panel.start_button)
	await settle()
	check(panel.last_quantity == 6 and panel.batch_quantity.value == 6 and not edit.has_focus(), "A1 no-Enter direct click commits typed quantity 6")
	check(panel.status_label.visible and panel.status_label.text.contains("无法保存"), "A1 blocked save error stays visible and unswallowed")
	check(panel.main_record.get("unit_id") == "r0.00" and state.snapshot() == pre_block, "blocked batch write preserves selection and state")

	# Unblock -> retry directly without re-selecting -> writes working save + talisman_enhance quick save!
	var work_path := SaveSlots.working_path()
	var quick_abs := ProjectSettings.globalize_path(SaveSlots.quick_path())
	check(not FileAccess.file_exists(SaveSlots.quick_path()), "empty isolated quick slot")
	map.inventory_save_path = work_path
	await click(panel.start_button)
	if panel.effect.running: await panel.effect.finished
	await settle()
	check(Model.batch_units(state, {"id": TAL + "chiyanfu", "enhancement_level": 1}).size() == 6, "unblocked retry upgrades exactly 6 papers")
	check(panel.result_record.get("batch_count") == 6 and panel.status_label.text == "强化成功：6张", "result slot and status match committed batch 6")
	check(state.inventory.get_instance("r_board.0").units.all(func(u): return int(u.get("enhancement_level", 0)) == 0), "board stack remains unreplaced stage 0")
	var qraw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSlots.quick_path()))
	check(qraw.get("save_info", {}).get("checkpoint_reason", "") == "talisman_enhance", "batch writes talisman_enhance quick checkpoint")
	var reg2 := ContentRegistry.new()
	check(reg2.load_base_content(), "fresh reload registry")
	var reloaded: MapLoadoutState = MapLoadoutStore.create_state(reg2, reg2.get_board("base.board.bag")).state
	check(MapLoadoutStore.load_into(reloaded, work_path).is_empty() and reloaded.snapshot() == state.snapshot(), "fresh reload equals committed talisman batch")

	# Blocked quick-save still commits working save and retries pending_quick cleanly.
	var quick_tmp := quick_abs + ".tmp"
	DirAccess.make_dir_recursive_absolute(quick_tmp)
	SaveCheckpoints.cancel_pending_quick()
	check(Transaction.execute(state, "r0.06", [], "base.material.culingyu", 0, work_path, "sect", 2).is_empty(), "blocked quick-save does not fail main batch")
	check(SaveCheckpoints.pending_quick.get("save_info", {}).get("checkpoint_reason", "") == "talisman_enhance", "pending_quick stores talisman_enhance")
	DirAccess.remove_absolute(quick_tmp)
	SaveCheckpoints.retry_pending(6.0, work_path, true)
	check(SaveCheckpoints.pending_quick.is_empty(), "pending_quick retries cleanly once unblocked")
	map._close_shop()

func run() -> void:
	save_directory = preload("res://tests/fixtures/isolated_save.gd").begin()
	if save_directory.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_node("GameSettings").apply_values({"background_pause":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED;root.content_scale_size=Vector2i.ZERO
	await map_flow("res://scenes/maps/qingshizhen.tscn","base.map.quyu.qingshizhen.point.n01","qingshi",Vector2i(1920,1080))
	await map_flow("res://scenes/maps/qinglanzong.tscn","base.map.quyu.qinglanzong.point.n05","qinglan",Vector2i(2560,1440))
	print("TALISMAN ENHANCEMENT UI: %d checks, %d failures"%[checks,failures])
	root.get_node("UiButtonAudio").player.stop()
	await create_timer(0.15).timeout
	quit.call_deferred(1 if failures else 0)
