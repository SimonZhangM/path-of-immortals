extends "res://tests/map_shop_tests.gd"

const Model = preload("res://scripts/map/map_enhancement_model.gd")
const OUT := "res://artifacts/consumables-20261202/"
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
	for i in 3:
		raw.owned_units["jade0.%d"%i]="base.material.culingyu"
		raw.owned_units["jade1.%d"%i]="base.material.lingyu"
		raw.owned_units["artifact.%d"%i]=ART
	check(state.restore(raw).is_empty(),"mixed UI fixture restored")

func capture(label: String) -> void:
	await settle()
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
	root.add_child(map);map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),label+" actual map startup")
	if not map.startup_error.is_empty():map.queue_free();return
	fixture(map.loadout)
	map.inventory_save_path=OUT+label+"-ui-save.json"
	map.travel.current_node_id=point;map.travel.mode="idle"
	check(map._try_start_event(point,"click",true),label+" shop opened")
	await settle()
	var dialog: MapShopDialog=map.shop_dialog
	var panel: Control=dialog.crafting_panel
	await click(dialog.conversation_view.canvas.get_node("ShopCraftTab"))
	check(dialog.crafting and panel.visible and panel.service=="sect",label+" enhancement tab")
	await choose(panel,"avoid",2)
	check(panel.start_button.disabled and panel.start_label.text=="暂不强化","avoid remains explicitly unavailable")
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
	check(map.loadout.achievements.sets.enhanced_kinds.is_empty(),"first stage earns no enhancement achievement")
	check(count(map.loadout,TAL+"chiyanfu")==30 and map.loadout.spirit_stones==998,"paper quantity retained and exact batch fee")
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
	check(restored.achievements.sets.enhanced_kinds.keys()==[TAL+"chiyanfu"],"reloaded ledger credits one kind for the twelve second-stage papers")
	map._close_shop();map.queue_free();await settle()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_node("GameSettings").apply_values({"background_pause":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED;root.content_scale_size=Vector2i.ZERO
	await map_flow("res://scenes/maps/qingshizhen.tscn","base.map.quyu.qingshizhen.point.n01","qingshi",Vector2i(1920,1080))
	await map_flow("res://scenes/maps/qinglanzong.tscn","base.map.quyu.qinglanzong.point.n05","qinglan",Vector2i(2560,1440))
	print("TALISMAN ENHANCEMENT UI: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
