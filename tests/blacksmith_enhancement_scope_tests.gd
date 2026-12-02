extends SceneTree

const Model = preload("res://scripts/map/map_enhancement_model.gd")
const Transaction = preload("res://scripts/map/map_enhancement_transaction.gd")
const Picker = preload("res://scripts/map/map_enhancement_picker.gd")
var checks := 0
var failures := 0
var base: MapLoadoutState

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func fixture(id: String, stage := 0) -> MapLoadoutState:
	var result: MapLoadoutState = MapLoadoutStore.candidate(base).state
	var raw := result.snapshot()
	raw.placements = []
	raw.owned_units = {}
	raw.unit_enhancements = {}
	raw.spirit_stones = 10000
	for i in 3:
		raw.owned_units["scope.%d"%i] = id
		if stage>0: raw.unit_enhancements["scope.%d"%i] = stage
	var recipe := EquipmentEnhancement.recipe(id)
	if not recipe.is_empty():
		for i in 100: raw.owned_units["material.%d"%i] = recipe.material_options[0].material_id
	check(result.restore(raw).is_empty(),"fixture "+id)
	return result

func run() -> void:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"registry")
	var made := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(made.error.is_empty(),"isolated state")
	base = made.state
	var ids: Dictionary = {}
	for id: String in base.records:
		var category: String = base.records[id].get("category","")
		if category in ["weapon","armor","artifact","throwable"] and not ids.has(category):
			if category=="throwable" or EquipmentEnhancement.available(id,1): ids[category] = id
	check(ids.size()==4,"four real categories available")
	for category: String in ids:
		var state := fixture(ids[category])
		for auxiliary in [false,true]:
			check(Model.bag_units(state,auxiliary).is_empty() if category=="artifact" else Model.bag_units(state,auxiliary).size()==3,"main and auxiliary scope "+category)
		if category=="artifact" or category=="throwable":
			var before := state.snapshot()
			var error := Transaction.execute(state,"scope.0",["scope.1","scope.2"],"",0,"")
			check(not error.is_empty() and state.snapshot()==before,"blocked or pending command is atomic "+category)
			if category=="artifact":
				check(error.contains("铁匠铺"),"explicit artifact rejection")
				var upgraded := fixture(ids[category],2)
				check(int(upgraded.unit_enhancements["scope.0"])==2 and EquipmentEnhancement.available(ids[category],2),"existing upgraded artifact and recipe preserved")
			continue
		for stage in [0,1]:
			state = fixture(ids[category],stage)
			var recipe := EquipmentEnhancement.recipe(ids[category])
			var aux := ["scope.1","scope.2"] if stage==0 else ["scope.1"]
			check(Transaction.execute(state,"scope.0",aux,recipe.material_options[0].material_id,stage,"").is_empty(),"authorized enhancement "+category)
			check(int(state.unit_enhancements.get("scope.0",0))==stage+1,"authorized stage gained")
	var raw := base.snapshot()
	raw.placements = []
	for category: String in ids: raw.owned_units["picker."+category] = ids[category]
	check(base.restore(raw).is_empty(),"picker mixed inventory")
	var rows := Model.bag_units(base)
	check(not rows.any(func(r): return r.category=="artifact"),"all hides artifacts")
	var picker := Picker.new()
	root.add_child(picker)
	picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	picker.present(rows,"选择主装备",true)
	for i in 3: await process_frame
	check(picker.tabs.get_child_count()==4 and picker.tabs.get_child(3).text=="暗器","category labels")
	var target: Button = picker.tabs.get_child(3)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = target.get_global_rect().get_center()
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame
	check(picker.category=="throwable" and not picker.buttons.is_empty(),"actual dark-weapon tab click")
	for button in picker.buttons:
		check(rows.any(func(r): return r.unit_id==button.get_meta("unit_id") and r.category=="throwable"),"filtered throwable only")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/blacksmith-enhancement-scope-20261129/picker.png")
	picker.queue_free()
	for i in 4: await process_frame
	print("BLACKSMITH SCOPE: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
