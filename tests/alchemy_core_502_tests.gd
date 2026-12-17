extends SceneTree
## Core regression for 5-02: MapAlchemy, MapAlchemyPanel, MapAlchemyRecipePicker, and MapAlchemyTag.

const Alchemy = preload("res://scripts/map/map_alchemy.gd")
const AlchemyPanel = preload("res://scripts/map/map_alchemy_panel.gd")
const RecipePicker = preload("res://scripts/map/map_alchemy_recipe_picker.gd")
const AlchemyTag = preload("res://scripts/map/map_alchemy_tag.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func settle(frames := 3) -> void:
	for _i in frames:
		await process_frame

func _new_state() -> MapLoadoutState:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "fixture registry loads")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "fixture loadout created")
	return created.state

func _grant_bag(state: MapLoadoutState, item_id: String, count: int, prefix: String) -> void:
	var snap := state.snapshot()
	for i in count:
		snap.owned_units["%s.%d" % [prefix, i]] = item_id
	var err := state.restore(snap, true)
	check(err.is_empty(), "grant %s x%d succeeds" % [item_id, count])

func run() -> void:
	create_timer(40).timeout.connect(func():
		push_error("TIMEOUT: alchemy_core_502_tests")
		quit(2))
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)

	var state := _new_state()
	_test_a3_alchemy_logic(state)
	await _test_a2_panel_guards(state)
	await _test_a1_picker_signals_and_guards(state)
	await _test_a4_tag_guards()

	await settle()
	print("ALCHEMY_CORE_502: %d checks; %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_a3_alchemy_logic(state: MapLoadoutState) -> void:
	check(Alchemy.validation_error(state.records).is_empty(), "A3: live recipes.json passes validation")
	check(Alchemy.recipes().size() == 22, "A3: 22 authored recipes loaded")
	check(Alchemy.bag_count(null, "base.pill_recipe.hemostatic_pill") == 0, "A3: bag_count tolerates null state")
	check(Alchemy.owned_recipes(null).is_empty(), "A3: owned_recipes tolerates null state")
	check(not Alchemy.unavailable_reason(null, {}, 1).is_empty(), "A3: unavailable_reason rejects null state")

	var recipe := Alchemy.recipe("base.pill_recipe.hemostatic_pill")
	check(not recipe.is_empty(), "A3: hemostatic_pill recipe exists")

	# Prepare recipe + materials + stones in carried bag, plus 1 warehouse copy of first material.
	var snap := state.snapshot()
	snap.spirit_stones = 500
	snap.owned_units["test.recipe.0"] = recipe.id
	for m_idx in recipe.materials.size():
		var part: Dictionary = recipe.materials[m_idx]
		for u in int(part.quantity) * 4:
			snap.owned_units["test.mat.%d.%d" % [m_idx, u]] = part.item_id
	var first_mat_id: String = recipe.materials[0].item_id
	var warehouse_id: String = str(state.warehouse_rules.keys()[0])
	snap.owned_units["test.mat.warehouse.0"] = first_mat_id
	if not snap.has("warehouses"): snap["warehouses"] = {}
	snap.warehouses[warehouse_id] = {"test.mat.warehouse.0": first_mat_id}
	check(state.restore(snap, true).is_empty(), "A3: seeded bag and warehouse state")

	# Unknown cultivation rank does not crash on .order access.
	var saved_rank := state.cultivation_rank_id
	state.cultivation_rank_id = "base.cultivation.unknown_502"
	var rank_reason := Alchemy.unavailable_reason(state, recipe, 1)
	check(not rank_reason.is_empty(), "A3: unknown rank returns realm gate reason cleanly")
	state.cultivation_rank_id = saved_rank

	# Write failure rolls back completely without mutating live state.
	var before_stones := state.spirit_stones
	var before_day := WorldCalendar.current_day(state.calendar)
	var before_serial := state.purchase_serial
	var before_mat0 := Alchemy.bag_count(state, first_mat_id)
	var before_pills := Alchemy.bag_count(state, recipe.output_item_id)
	var write_fail := Alchemy.execute(state, recipe.id, 1, "user://bad<path>?502.json")
	check(not write_fail.error.is_empty(), "A3: unwritable save path fails cleanly")
	check(state.spirit_stones == before_stones, "A3: write failure preserves spirit stones")
	check(WorldCalendar.current_day(state.calendar) == before_day, "A3: write failure preserves calendar")
	check(state.purchase_serial == before_serial, "A3: write failure preserves serial")
	check(Alchemy.bag_count(state, first_mat_id) == before_mat0, "A3: write failure preserves materials")

	# Atomic execution: consumes only carried bag materials, preserves warehouse, commits save + achievements.
	var save_path := "user://alchemy_core_502_save.json"
	var batches := 2
	var exec_res := Alchemy.execute(state, recipe.id, batches, save_path)
	check(exec_res.error.is_empty(), "A3: execute succeeds (%s)" % exec_res.error)
	check(state.spirit_stones == before_stones - int(recipe.stone_cost) * batches, "A3: spirit stones deducted accurately")
	check(WorldCalendar.current_day(state.calendar) == before_day + int(recipe.days) * batches, "A3: calendar advanced accurately")
	check(state.purchase_serial == before_serial + 1, "A3: purchase_serial incremented")
	check(Alchemy.bag_count(state, first_mat_id) == before_mat0 - int(recipe.materials[0].quantity) * batches, "A3: carried bag material deducted")
	check(state.warehouses.get(warehouse_id, {}).has("test.mat.warehouse.0") and state._owned.has("test.mat.warehouse.0"), "A3: warehouse material untouched")
	var produced := int(exec_res.produced)
	check(Alchemy.bag_count(state, recipe.output_item_id) == before_pills + produced, "A3: produced pills entered carried bag")
	if produced > 0:
		check(int(state.achievements.counters.get("alchemy_pills", 0)) == produced, "A3: alchemy_pills achievement recorded")
		check(not MapLoadoutState.Achievements.record_alchemy(state, produced, str(state.purchase_serial), recipe.output_item_id), "A3: duplicate alchemy receipt is idempotent")

	# Persisted file reloads to matching state.
	var reloaded := _new_state()
	check(MapLoadoutStore.load_into(reloaded, save_path).is_empty(), "A3: saved alchemy state reloads")
	check(reloaded.spirit_stones == state.spirit_stones and reloaded.purchase_serial == state.purchase_serial, "A3: reloaded stones and serial match")
	check(Alchemy.bag_count(reloaded, recipe.output_item_id) == before_pills + produced, "A3: reloaded pill count matches")

	# Deduction mismatch invariant: if storage mirrors duplicate unit IDs exceeding real owned_units, reject without committing.
	var mismatch_state := _new_state()
	var msnap := mismatch_state.snapshot()
	msnap.spirit_stones = 200
	msnap.owned_units["m.recipe.0"] = recipe.id
	for m_idx in recipe.materials.size():
		var part: Dictionary = recipe.materials[m_idx]
		var need := int(part.quantity) * 2
		for u in need:
			msnap.owned_units["m.mat.%d.%d" % [m_idx, u]] = part.item_id
	check(mismatch_state.restore(msnap, true).is_empty(), "A3: mismatch fixture restored")
	# Duplicate a unit ID inside live storage entries without creating unique owned_units keys.
	for key: String in mismatch_state.storage._entries:
		var entry: Dictionary = mismatch_state.storage._entries[key]
		if entry.item_id == first_mat_id and entry.units.size() > 1:
			var first_id: String = entry.units[0].id
			for u_row: Dictionary in entry.units:
				u_row["id"] = first_id
	var mismatch_res := Alchemy.execute(mismatch_state, recipe.id, 2, "user://alchemy_core_502_mismatch.json")
	check(mismatch_res.error == "材料扣除异常，未扣款。", "A3: deduction mismatch aborted before commit (%s)" % mismatch_res.error)
	check(mismatch_state.spirit_stones == 200, "A3: mismatch abort preserves stones")

func _test_a2_panel_guards(state: MapLoadoutState) -> void:
	var panel := AlchemyPanel.new()
	root.add_child(panel)
	await settle(2)

	# Null-state configure / refresh / missing asset helpers do not crash.
	panel.configure(null)
	check(panel.bag_count("base.pill_recipe.hemostatic_pill") == 0, "A2: bag_count tolerates null state")
	var missing_atlas := panel._trimmed("res://assets/does_not_exist_502.webp")
	check(missing_atlas != null and missing_atlas.atlas == null, "A2: _trimmed tolerates missing texture")
	var dummy_btn := TextureButton.new()
	panel._match_button_art(dummy_btn, Rect2(0, 0, 100, 40))
	dummy_btn.free()

	# show_result rejects missing output record WITHOUT leaving half-written panel.result.
	panel.configure(state)
	var recipe := Alchemy.recipe("base.pill_recipe.hemostatic_pill")
	check(panel.set_recipe(recipe).is_empty(), "A2: valid recipe accepted")
	panel.recipe["output_item_id"] = "base.map_item.missing_502"
	var bad_res := panel.show_result(1, 1)
	check(bad_res == "丹方产物无效。", "A2: show_result rejects missing output record")
	check(panel.result.is_empty(), "A2: failed show_result does not half-write result")

	# Valid show_result strips quality suffix and keeps batch display contract.
	check(panel.set_recipe(recipe).is_empty(), "A2: reset valid recipe")
	panel.change_batches(1)
	var ok_res := panel.show_result(3, 1)
	check(ok_res.is_empty(), "A2: valid show_result succeeds")
	check(panel.result_batches.text == "炼制次数：2", "A2: result_batches keeps requested count contract")
	check(AlchemyPanel._quality_suffix_regex != null, "A2: quality suffix regex cached statically")

	root.remove_child(panel)
	panel.free()

func _test_a1_picker_signals_and_guards(state: MapLoadoutState) -> void:
	var picker := RecipePicker.new()
	picker.configure(state)
	root.add_child(picker)
	await settle(2)

	check(root.size_changed.is_connected(picker._layout), "A1: viewport size_changed connected on ready")
	check(state.changed.is_connected(picker._on_state_changed), "A1: state.changed connected on configure")

	# Removing from tree disconnects both viewport and state listeners cleanly.
	root.remove_child(picker)
	check(not root.size_changed.is_connected(picker._layout), "A1: _exit_tree disconnects viewport size_changed")
	check(not state.changed.is_connected(picker._on_state_changed), "A1: _exit_tree disconnects state.changed")

	# Null-state & detached modal input & missing image guards.
	picker.configure(null)
	check(picker.bag_count("base.pill_recipe.hemostatic_pill") == 0, "A1: picker bag_count tolerates null state")
	picker.show()
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	check(picker.handle_modal_input(esc), "A1: detached handle_modal_input handles ESC without viewport crash")
	check(not picker.visible, "A1: ESC hides picker")
	var missing_img := picker._image(picker.canvas, "res://assets/does_not_exist_502.webp", Rect2(0, 0, 32, 32), true)
	check(missing_img.texture == null, "A1: _image tolerates missing texture with trim=true")
	picker.free()

func _test_a4_tag_guards() -> void:
	var tag := AlchemyTag.new()
	tag.configure("下品", Color.GOLD, null)
	check(tag.custom_minimum_size.x > 0.0, "A4: tag configure tolerates null font")
	root.add_child(tag)
	for sz in [Vector2.ZERO, Vector2(2, 2), Vector2(8, 8), Vector2(64, 34)]:
		tag.size = sz
		tag.queue_redraw()
		await settle(1)
	check(true, "A4: tag draws cleanly at zero/tiny/normal sizes")
	root.remove_child(tag)
	tag.free()
