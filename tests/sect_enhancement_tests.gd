extends "res://tests/fixtures/shop_test_base.gd"

const Model = preload("res://scripts/map/map_enhancement_model.gd")
const Transaction = preload("res://scripts/map/map_enhancement_transaction.gd")
const SaveSlots = preload("res://scripts/entry/save_slot_policy.gd")
const QinglanQuest = preload("res://scripts/quests/qinglan_departure_quest.gd")
const MountainQuests = preload("res://scripts/quests/mountain_side_quests.gd")
const RiverQuest = preload("res://scripts/quests/river_quest.gd")
const OUT := "res://artifacts/sect-enhancement-20261130/"
var save_directory := ""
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
		var aux_id := ARTIFACT
		var target_rec: Dictionary = state.records[id]
		for cand_id: String in state.records:
			var cand: Dictionary = state.records[cand_id]
			if cand_id != id and cand.get("category", "") == "artifact" and not cand.get("key_item", false) and cand.get("quality") == target_rec.get("quality") and cand.get("artifact_role") == target_rec.get("artifact_role"):
				aux_id = cand_id
				break
		for i in [1,2,3]: raw.owned_units["sect.main.%d"%i] = aux_id
	var recipe := EquipmentEnhancement.recipe(id)
	if not recipe.is_empty():
		for i in 30: raw.owned_units["sect.material.%d"%i] = recipe.material_options[0].material_id
	for key in state.records:
		if state.records[key].get("category","") in ["talisman","weapon","armor","throwable"]:
			raw.owned_units["scope."+key] = key
	check(state.restore(raw).is_empty(),"isolated mixed fixture "+id)

func capture(label: String) -> void:
	await settle()
	if DisplayServer.get_name() == "headless": return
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
	check(not Transaction.execute(state,"sect.main.0",["sect.main.1","sect.main.2"],material,0,save_directory+"missing/save.json","sect").is_empty(),"failed save rejected")
	check(state.snapshot()==before,"failed save does not debit")
	state.spirit_stones = 0
	before = state.snapshot()
	check(not Transaction.execute(state,"sect.main.0",["sect.main.1","sect.main.2"],material,0,"","sect").is_empty(),"insufficient stones rejected")
	check(state.snapshot()==before,"insufficient funds atomic")
	fixture(state,TALISMAN)
	before = state.snapshot()
	check(not Model.bag_units(state,false,"sect").is_empty(),"talisman selectable")
	check(not Transaction.execute(state,"sect.main.0",["sect.main.1"],"base.material.culingyu",0,"","sect",1).is_empty(),"talisman rejects auxiliary sacrifice")
	check(state.snapshot()==before,"rejected talisman auxiliary consumes nothing")
	check(Transaction.execute(state,"sect.main.0",[],"base.material.culingyu",0,"","sect",2).is_empty(),"bifengfu batch stage 0->1 commits")
	check(int(state.unit_enhancements.get("sect.main.0",0))==1 and state.spirit_stones==998,"bifengfu stage 1 retained with batch fee")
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
	map.defer_optional_views = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),label+" actual map loads")
	if not map.startup_error.is_empty(): map.queue_free(); return
	fixture(map.loadout)
	map.inventory_save_path = save_directory+label+"-save.json"
	map.travel.current_node_id = point
	map.travel.mode = "idle"
	check(map._try_start_event(point,"click",true),label+" shop opens")
	await settle()
	var dialog = map.shop_dialog
	var panel: Control = dialog.crafting_panel
	check(dialog.conversing and dialog.conversation_view.canvas.has_node("ShopCraftTab"),label+" fourth tab on conversation page")
	var talk = dialog.conversation_view
	check(talk.inner_frame.visible and talk.inner_frame.z_index>talk.illustration.z_index,label+" conversation frame over expanded image")
	check(talk.illustration.get_rect().is_equal_approx(Rect2(44,50,747 * talk.illustration.texture.get_size().aspect(),747)),label+" expanded conversation image")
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
	check(dialog.illustration.get_rect().is_equal_approx(Rect2(44,50,747 * dialog.illustration.texture.get_size().aspect(),747)),label+" illustration aligns to second rim")
	check(panel.picker.tabs.get_child_count()==3 and panel.picker.tabs.get_child(1).text=="法器" and panel.picker.tabs.get_child(2).text=="符箓",label+" service-specific filters")
	await click(panel.plus_buttons[0])
	await click(panel.picker.tabs.get_child(2))
	check(panel.picker.category=="talisman" and panel.picker.buttons.size()==29,label+" all 29 talismans available")
	await capture(label+"-talisman-picker")
	await click(panel.picker.buttons[0])
	await click(panel.picker.confirm_button)
	check(panel.main_record.id==TALISMAN and not panel.start_button.disabled and panel.start_label.text=="强化1张",label+" bifengfu batch enhancement now enabled")
	var bf_rows: Array = panel.model.preview(panel.main_record, panel.selected_material).rows
	check(bf_rows.size()==2 and bf_rows[0].before=="10" and bf_rows[0].after=="20" and bf_rows[1].before=="2" and bf_rows[1].after=="2",label+" bifengfu stage 0->1 previews 10->20s and 2->2 charges")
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
	if label == "qingshizhen": await verify_qingshizhen_substitute(map)
	elif label == "qinglanzong": await verify_qinglanzong_gate_and_persistence(map)
	map.queue_free()
	await settle()

func run() -> void:
	save_directory = preload("res://tests/fixtures/isolated_save.gd").begin()
	if save_directory.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"registry")
	baseline = MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag")).state
	atomic_boundaries()
	await map_flow("res://scenes/maps/qingshizhen.tscn","base.map.quyu.qingshizhen.point.n01","qingshizhen",Vector2i(1920,1080))
	save_directory = preload("res://tests/fixtures/isolated_save.gd").begin()
	if save_directory.is_empty():
		quit(1)
		return
	await map_flow("res://scenes/maps/qinglanzong.tscn","base.map.quyu.qinglanzong.point.n05","qinglanzong",Vector2i(2560,1440))
	await review_5_08_regressions()
	print("SECT ENHANCEMENT: %d checks, %d failures"%[checks,failures])
	baseline = null
	registry = null
	await settle()
	root.get_node("UiButtonAudio").player.stop()
	await create_timer(0.15).timeout
	quit.call_deferred(1 if failures else 0)

func review_5_08_regressions() -> void:
	# 1. Warm jade stages 0/1/2 live BattleSimulation & mortal key_item protection (warm_jade & guide stone).
	var sim_reg: ContentRegistry = ContentRegistry.new()
	check(sim_reg.load_base_content(), "5-08 sim registry")
	var created := MapLoadoutStore.create_state(sim_reg, sim_reg.get_board("base.board.bag"))
	check(created.error.is_empty(), "warm jade catalog: " + created.error)
	if not created.error.is_empty(): return
	var sim_state: MapLoadoutState = created.state
	var expected_wj := [[6000000, 4, 5], [5500000, 5, 6], [5000000, 6, 7]]
	for stage in 3:
		var ch: Dictionary = sim_state.registry.get_character("base.character.chen_yu").duplicate(true)
		ch.max_hp = 200; ch.max_stamina = 200; ch.max_spirit = 200
		var p := PartyMemberState.new(ch, sim_state.registry)
		p.inventory = InventoryState.new(sim_state.registry, Vector2i(4, 4))
		p.inventory.put(sim_state._unit("sim.wj", "base.map_item.warm_jade", {"sim.wj": stage}), Vector2i.ZERO)
		p.inventory.add_item("sim.w", "base.map_item.t01_0005", Vector2i(3, 0))
		var eraw: Dictionary = sim_state.registry.get_enemy(GameManager.ENEMY_ID).duplicate(true)
		eraw.max_hp = 100000
		var sim := BattleSimulation.new([p], [PartyMemberState.new(eraw, sim_state.registry)], sim_state.registry)
		check(sim.start(), "warm jade sim starts s%d" % stage)
		p.hp = 10; p.stamina = 10
		sim.advance(6.2, true)
		var evs := sim.drain_events().filter(func(e): return e.kind == "restore" and e.get("item_id", "") == "base.map_item.warm_jade")
		check(sim_state.registry.get_item("base.map_item.warm_jade", stage).cooldown_usec == expected_wj[stage][0], "warm jade s%d cooldown" % stage)
		check(evs.any(func(e): return e.resource == "hp" and int(e.value) == expected_wj[stage][1]), "warm jade s%d hp restore" % stage)
		check(evs.any(func(e): return e.resource == "stamina" and int(e.value) == expected_wj[stage][2]), "warm jade s%d stamina restore" % stage)

	# 2. Mortal protection on warm_jade (pre-return_jade) & training_guide_stone, plus preview layout/color (A1/A2/B1/B2).
	var m_state: MapLoadoutState = MapLoadoutStore.candidate(baseline).state
	var m_snap := m_state.snapshot()
	m_snap.growth = m_state._growth_for_rank("base.cultivation.mortal")
	m_snap.placements = []
	m_snap.owned_units = {
		"m.bag": "base.map_item.bag_board",
		"m.wj": "base.map_item.warm_jade",
		"m.yx": ARTIFACT,
		"m.tgs": "base.map_item.training_guide_stone",
		"m.qa1": "base.map_item.addition_qingaiyaonang",
		"m.qa2": "base.map_item.addition_qingaiyaonang",
		"m.hex": "base.map_item.expansion_hexigui",
		"m.clp": "base.map_item.expansion_chengluping",
		"m.hsz0": "base.map_item.t01_0089",
		"m.hsz1": "base.map_item.t01_0089",
	}
	m_snap.unit_enhancements = {"m.hsz1": 1}
	m_snap.spirit_stones = 300
	for i in 10: m_snap.owned_units["m.cly.%d" % i] = "base.material.culingyu"
	check(m_state.restore(m_snap, true).is_empty(), "mortal artifact fixture")
	check(m_state.records["base.map_item.warm_jade"].get("key_item", false) and m_state.records["base.map_item.training_guide_stone"].get("key_item", false), "mortal key_item flags active")
	var yx_rec: Dictionary = Model.bag_units(m_state, false, "sect").filter(func(r): return r.unit_id == "m.yx")[0]
	var qa_rec: Dictionary = Model.bag_units(m_state, false, "sect").filter(func(r): return r.unit_id == "m.qa1")[0]
	var tgs_rec: Dictionary = Model.bag_units(m_state, false, "sect").filter(func(r): return r.unit_id == "m.tgs")[0]
	check(not Model.matching_auxiliaries(m_state, yx_rec, "sect").any(func(r): return r.unit_id == "m.wj"), "pre-return warm jade excluded as aux")
	check(not Model.matching_auxiliaries(m_state, qa_rec, "sect").any(func(r): return r.unit_id == "m.tgs"), "mortal guide stone excluded as aux")
	check(Model.matching_auxiliaries(m_state, tgs_rec, "sect").size() == 2, "mortal guide stone matches qingaiyaonang aux")

	var panel_script = load("res://scripts/map/map_enhancement_panel.gd")
	var preview_panel = panel_script.new()
	preview_panel.size = Vector2(1474, 840)
	root.add_child(preview_panel)
	preview_panel.configure(m_state, "sect")
	await process_frame

	# A1/B1: long labels disable ellipsis trimming and wrap cleanly.
	for uid in ["m.hex", "m.clp", "m.tgs"]:
		preview_panel.open_picker(0)
		preview_panel._confirm_selection(Model.bag_units(m_state, false, "sect").filter(func(r): return r.unit_id == uid)[0])
		await process_frame
		for row_idx in range(1, preview_panel.attribute_rows.get_child_count()):
			var row_box: HBoxContainer = preview_panel.attribute_rows.get_child(row_idx)
			var title_lbl: Label = row_box.get_child(0)
			check(title_lbl.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, "no ellipsis truncation on " + uid + "/" + title_lbl.text)
			if title_lbl.text.length() > 6:
				check(title_lbl.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and title_lbl.get_visible_line_count() == title_lbl.get_line_count(), "long label fully visible wrapped " + title_lbl.text)

	# A2/B2: cost increase uses GOLD, unchanged row uses cream, positive upgrade uses ENOUGH.
	preview_panel.open_picker(0)
	preview_panel._confirm_selection(Model.bag_units(m_state, false, "sect").filter(func(r): return r.unit_id == "m.hsz0")[0])
	await process_frame
	for row_idx in range(1, preview_panel.attribute_rows.get_child_count()):
		var row_box: HBoxContainer = preview_panel.attribute_rows.get_child(row_idx)
		var lbl: String = row_box.get_child(0).text
		var col: Color = row_box.get_child(3).get_theme_color("font_color")
		if lbl == "每次触发灵力消耗": check(col == panel_script.GOLD, "hanshuizhu 0->1 spirit cost increase uses GOLD")
		else: check(col == panel_script.ENOUGH, "hanshuizhu 0->1 positive upgrade uses ENOUGH: " + lbl)
	preview_panel.open_picker(0)
	preview_panel._confirm_selection(Model.bag_units(m_state, false, "sect").filter(func(r): return r.unit_id == "m.hsz1")[0])
	await process_frame
	for row_idx in range(1, preview_panel.attribute_rows.get_child_count()):
		var row_box: HBoxContainer = preview_panel.attribute_rows.get_child(row_idx)
		var lbl: String = row_box.get_child(0).text
		var col: Color = row_box.get_child(3).get_theme_color("font_color")
		if lbl == "每次触发灵力消耗": check(col == Color("f8ecc8"), "hanshuizhu 1->2 unchanged spirit cost uses cream")
		else: check(col == panel_script.ENOUGH, "hanshuizhu 1->2 positive upgrade uses ENOUGH: " + lbl)
	preview_panel.queue_free()

func verify_qingshizhen_substitute(qs_map: Node) -> void:
	# 3. Qingshizhen N01: Xie away substitute (A3 cursor + enhancement) + post-return_jade warm_jade unlock.
	var qs_state: MapLoadoutState = qs_map.loadout
	var qs_snap := qs_state.snapshot()
	qs_snap.placements = []
	qs_snap.owned_units = {"s.bag": "base.map_item.bag_board", "s.wj": "base.map_item.warm_jade", "s.yx0": ARTIFACT, "s.yx1": ARTIFACT}
	qs_snap.unit_enhancements = {}
	qs_snap.spirit_stones = 300
	for i in 10: qs_snap.owned_units["s.cly.%d" % i] = "base.material.culingyu"
	qs_snap.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	qs_snap.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade"]
	qs_snap.quests[MountainQuests.NAME].accepted_location = MountainQuests.data.quests[MountainQuests.NAME].accepted_location
	qs_snap.quests[MountainQuests.NAME].done = ["intro", "help"]
	check(qs_state.restore(qs_snap, true).is_empty() and MountainQuests.xie_away(qs_state), "xie away substitute fixture")
	check(not qs_state.records["base.map_item.warm_jade"].get("key_item", false), "warm jade unlocks after return_jade")
	qs_map.inventory_save_path = SaveSlots.working_path()
	qs_map.travel.current_node_id = "base.map.quyu.qingshizhen.point.n01"
	qs_map.travel.mode = "idle"
	check(qs_map._try_start_event("base.map.quyu.qingshizhen.point.n01", "click", true), "substitute sect shop opens")
	await settle()
	var qs_dlg: MapShopDialog = qs_map.shop_dialog
	check(qs_dlg.conversation_view == null and qs_dlg.conversation_tab.disabled and qs_dlg.conversation_tab.mouse_default_cursor_shape == Control.CURSOR_ARROW, "A3 disabled talk tab uses arrow cursor")
	qs_dlg.set_crafting()
	await settle()
	var qs_panel: Control = qs_dlg.crafting_panel
	qs_panel.open_picker(0)
	qs_panel._confirm_selection(Model.bag_units(qs_state, false, "sect").filter(func(r): return r.unit_id == "s.yx0")[0])
	qs_panel.auto_select()
	check(qs_panel.auxiliaries.any(func(r): return r.get("unit_id", "") == "s.wj"), "unlocked warm jade selectable as auxiliary")
	qs_map._enhance_shop_item("s.yx0", [qs_panel.auxiliaries[0].unit_id, qs_panel.auxiliaries[1].unit_id], qs_panel.selected_material, 0, 1)
	if qs_panel.effect.running: await qs_panel.effect.finished
	await settle()
	check(qs_state.unit_enhancements.get("s.yx0") == 1 and qs_dlg.conversation_tab.disabled and qs_dlg.conversation_tab.mouse_default_cursor_shape == Control.CURSOR_ARROW, "substitute enhancement commits and keeps talk tab locked with arrow cursor")
	qs_map._close_shop()

func verify_qinglanzong_gate_and_persistence(ql_map: Node) -> void:
	# 4. Qinglanzong N05: QinglanDepartureQuest arrival gate + working save + quick-save checkpoint + enhanced_kinds.
	var ql_state: MapLoadoutState = ql_map.loadout
	var ql_save := SaveSlots.working_path()
	ql_map.inventory_save_path = ql_save
	var g_snap := ql_state.snapshot()
	g_snap.quests[QinglanQuest.ID].accepted_location = QinglanQuest.data.accepted_location
	g_snap.quests[QinglanQuest.ID].token_received = true
	g_snap.quests[QinglanQuest.ID].done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate"]
	check(ql_state.restore(g_snap, true).is_empty(), "qinglanzong gated fixture")
	ql_map.travel.current_node_id = "base.map.quyu.qinglanzong.point.n05"
	ql_map.travel.mode = "idle"
	check(not QinglanQuest.point_allowed(ql_state, "base.map.quyu.qinglanzong", "base.map.quyu.qinglanzong.point.n05") and not QinglanQuest.service_allowed(ql_state, "base.map.quyu.qinglanzong.point.n05") and not ql_map._try_start_event("base.map.quyu.qinglanzong.point.n05", "click", true), "qinglanzong N05 blocked before residence")
	var o_snap := ql_state.snapshot()
	o_snap.quests[QinglanQuest.ID].done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed","registration","residence"]
	o_snap.placements = []
	o_snap.owned_units = {"q.bag": "base.map_item.bag_board", "q.tgs": "base.map_item.training_guide_stone", "q.qa1": "base.map_item.addition_qingaiyaonang", "q.qa2": "base.map_item.addition_qingaiyaonang", "q.qa3": "base.map_item.addition_qingaiyaonang"}
	o_snap.unit_enhancements = {"q.qa3": 1}
	o_snap.spirit_stones = 300
	for i in 10: o_snap.owned_units["q.cly.%d" % i] = "base.material.culingyu"
	check(ql_state.restore(o_snap, true).is_empty() and ql_map._try_start_event("base.map.quyu.qinglanzong.point.n05", "click", true), "qinglanzong N05 opens after residence")
	await settle()
	check(not FileAccess.file_exists(SaveSlots.quick_path()), "fresh checkpoint before sect enhancement")
	check(Transaction.execute(ql_state, "q.tgs", ["q.qa1", "q.qa2"], "base.material.culingyu", 0, ql_save, "sect").is_empty(), "qinglanzong stage 0->1 commits")
	check(not ql_state.achievements.get("sets", {}).get("enhanced_kinds", {}).has("base.map_item.training_guide_stone"), "stage 0->1 does not credit enhanced_kinds")
	check(Transaction.execute(ql_state, "q.tgs", ["q.qa3"], "base.material.culingyu", 1, ql_save, "sect").is_empty(), "qinglanzong stage 1->2 commits")
	check(ql_state.achievements.get("sets", {}).get("enhanced_kinds", {}).has("base.map_item.training_guide_stone"), "stage 1->2 credits enhanced_kinds")
	var qraw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSlots.quick_path()))
	check(qraw.get("save_info", {}).get("checkpoint_reason", "") == "equipment_enhance", "sect enhancement writes equipment_enhance quick checkpoint")
	var reg2 := ContentRegistry.new()
	check(reg2.load_base_content(), "fresh reload registry")
	var reloaded: MapLoadoutState = MapLoadoutStore.create_state(reg2, reg2.get_board("base.board.bag")).state
	check(MapLoadoutStore.load_into(reloaded, ql_save).is_empty() and reloaded.snapshot() == ql_state.snapshot(), "qinglanzong working save reloads identically")
	ql_map._close_shop()
