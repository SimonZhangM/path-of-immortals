extends SceneTree
## Core regression for 5-05: MapClinicTreatment*, MapInnLodging*, MapFood, MapFoodChoiceDialog, and cross-class seams.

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

func _new_status(state: MapLoadoutState) -> MapPlayerStatus:
	var status := MapPlayerStatus.new()
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))
	var err := status.configure(state.registry, cfg)
	check(err.is_empty(), "fixture status configured (%s)" % err)
	status.apply_calendar(state.calendar)
	return status

func run() -> void:
	create_timer(40).timeout.connect(func():
		push_error("TIMEOUT: clinic_inn_food_505_tests")
		quit(2))
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)

	var state := _new_state()
	var status := _new_status(state)

	await _test_a1_signal_cleanup(state, status)
	_test_a2_clinic_and_lodging_logic(state, status)
	_test_a3_food_guards_and_deduction(state, status)
	await _test_a4_food_choice_dialog(state)

	await settle()
	print("CLINIC_INN_FOOD_505: %d checks; %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_a1_signal_cleanup(state: MapLoadoutState, status: MapPlayerStatus) -> void:
	var clinic_ev: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_clinic.json"))
	var inn_ev: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_inn.json"))

	var cview := MapClinicTreatmentView.new()
	cview.configure(clinic_ev.treatment, state, status)
	root.add_child(cview)
	await settle(2)
	check(state.changed.is_connected(cview._on_state_changed), "A1: clinic view connects state.changed")
	check(status.changed.is_connected(cview._on_state_changed), "A1: clinic view connects status.changed")
	var original_hp := int(status.maxima.hp)
	var original_current := float(status.resources.hp)
	status.maxima.hp = 10150
	for hp in [10000.12, 9999.99, 0.01]:
		status.set_resource("hp",hp)
		cview.refresh()
		await settle(2)
		for field in [cview.current_label,cview.after_label]:
			check(field.get_content_height() <= field.size.y and field.get_line_count()==1, "five-digit HP fits one line")
		check(cview.current_label.get_parsed_text().begins_with(EffectSystem.number_text(hp)), "treatment retains HP decimals")
		check(cview.gain_label.size.x<=160, "recovery fits original column")
	status.maxima.hp = original_hp
	status.set_resource("hp",original_current)
	cview.refresh()
	check(cview.current_label.get_theme_font_size("normal_font_size")==28, "small HP returns to normal font")
	root.remove_child(cview)
	check(not state.changed.is_connected(cview._on_state_changed), "A1: clinic view _exit_tree disconnects state.changed")
	check(not status.changed.is_connected(cview._on_state_changed), "A1: clinic view _exit_tree disconnects status.changed")
	var missing_img := cview._image("res://assets/does_not_exist_505.webp", Rect2(0, 0, 20, 20))
	check(missing_img.texture == null, "A1: clinic view _image tolerates missing texture")
	cview.free()

	var lview := MapInnLodgingView.new()
	lview.configure(inn_ev.lodging, state)
	root.add_child(lview)
	await settle(2)
	check(state.changed.is_connected(lview._on_state_changed), "A1: lodging view connects state.changed")
	root.remove_child(lview)
	check(not state.changed.is_connected(lview._on_state_changed), "A1: lodging view _exit_tree disconnects state.changed")
	lview.free()

func _test_a2_clinic_and_lodging_logic(state: MapLoadoutState, status: MapPlayerStatus) -> void:
	var clinic_ev: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_clinic.json"))
	var inn_ev: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_inn.json"))

	check(not MapClinicTreatment.preview(null, status, clinic_ev.treatment).error.is_empty(), "A2: clinic preview rejects null state")
	check(not MapClinicTreatment.preview(state, null, clinic_ev.treatment).error.is_empty(), "A2: clinic preview rejects null status")
	check(not MapInnLodging.preview(null, inn_ev.lodging, "base.lodging.qingshizhen.standard").error.is_empty(), "A2: lodging preview rejects null state")
	check(not MapInnLodging.stay(state, null, inn_ev.lodging, "base.lodging.qingshizhen.standard", "").error.is_empty(), "A2: lodging stay rejects null status")

	# Clinic atomic commit + rollback on unwritable save path.
	var snap := state.snapshot()
	snap.spirit_stones = 100
	check(state.restore(snap, true).is_empty(), "A2: seeded stones for clinic/inn")
	status.set_resource("hp", maxf(1.0, float(status.maxima.get("hp", 50)) - 20.0))
	var hp_before := float(status.resources.hp)
	var bad_clinic := MapClinicTreatment.treat(state, status, clinic_ev.treatment, "user://bad<path>?clinic.json")
	check(not bad_clinic.error.is_empty(), "A2: clinic unwritable path rejected")
	check(state.spirit_stones == 100 and is_equal_approx(float(status.resources.hp), hp_before), "A2: clinic write failure preserves stones and hp")

	var clinic_path := "user://clinic_505_save.json"
	var ok_clinic := MapClinicTreatment.treat(state, status, clinic_ev.treatment, clinic_path)
	check(ok_clinic.error.is_empty(), "A2: clinic treatment succeeds (%s)" % ok_clinic.error)
	check(state.spirit_stones == 100 - int(clinic_ev.treatment.supplies_fee), "A2: clinic charges exact supplies fee when consultation waived")
	check(is_equal_approx(float(status.resources.hp), float(status.maxima.hp)), "A2: clinic restores full hp")

	# Inn lodging advances 1 day, grants lodging_bonus, and expires prior 1-day food buff.
	var today := WorldCalendar.current_day(state.calendar)
	var fsnap := state.snapshot()
	fsnap.food_bonus = {"item_id": "base.food.qingcha", "start_day": today, "expires_day": today + 1}
	check(state.restore(fsnap, true).is_empty(), "A2: seeded 1-day food bonus before inn stay")
	check(MapFood.modifiers(state).has("accuracy"), "A2: active food bonus provides accuracy")

	var inn_path := "user://inn_505_save.json"
	var stay_res := MapInnLodging.stay(state, status, inn_ev.lodging, "base.lodging.qingshizhen.standard", inn_path)
	check(stay_res.error.is_empty(), "A2: inn lodging stay succeeds (%s)" % stay_res.error)
	check(WorldCalendar.current_day(state.calendar) == today + 1, "A2: inn lodging advances 1 day")
	check(state.cultivation_bonus_percent() >= 10, "A2: lodging bonus active after stay")
	check(status.food_modifiers.is_empty() and MapFood.modifiers(state).is_empty(), "A2: expired 1-day food modifier cleared after overnight stay")

func _test_a3_food_guards_and_deduction(state: MapLoadoutState, status: MapPlayerStatus) -> void:
	check(MapFood.modifiers(null).is_empty(), "A3: MapFood.modifiers tolerates null state")
	check(MapFood.carried_unit(null, "base.food.qingcha").is_empty(), "A3: MapFood.carried_unit tolerates null state")
	check(MapFood.recovery_text({}).is_empty(), "A3: MapFood.recovery_text tolerates empty record")
	check(not MapFood.apply_to_candidate(null, "base.food.qingcha", {}, status.maxima).is_empty(), "A3: apply_to_candidate rejects null candidate")

	# Only carried bag food is consumed; warehouse food stays untouched.
	var fstate := _new_state()
	var fstatus := _new_status(fstate)
	var snap := fstate.snapshot()
	snap.owned_units["food.bag.0"] = "base.food.qingcha"
	var wh_id: String = str(fstate.warehouse_rules.keys()[0])
	snap.owned_units["food.wh.0"] = "base.food.qingcha"
	if not snap.has("warehouses"): snap["warehouses"] = {}
	snap.warehouses[wh_id] = {"food.wh.0": "base.food.qingcha"}
	check(fstate.restore(snap, true).is_empty(), "A3: seeded bag and warehouse food")
	check(MapFood.carried_unit(fstate, "base.food.qingcha") == "food.bag.0", "A3: carried_unit ignores warehouse food")

	var preview := fstatus.preview_rest(50, 1, "test.rest")
	var apply_err := MapFood.apply_to_candidate(fstate, "base.food.qingcha", preview.result, fstatus.maxima)
	check(apply_err.is_empty(), "A3: apply_to_candidate consumes carried food (%s)" % apply_err)
	check(not fstate._owned.has("food.bag.0") and fstate._owned.has("food.wh.0"), "A3: bag food consumed, warehouse food preserved")
	check(MapFood.modifiers(fstate).has("accuracy"), "A3: qingcha grants 1-day accuracy bonus")

func _test_a4_food_choice_dialog(state: MapLoadoutState) -> void:
	# Avoid keeping the detached card dependency graph alive at SceneTree exit.
	var dlg = load("res://scripts/map/map_food_choice_dialog.gd").new()
	# Detached present_food / confirm / close must NOT crash on ItemTooltipHost.for_control(self).
	dlg.present_food(null, "")
	check(dlg.selected_id == "" and dlg.empty_label.visible, "A4: detached present_food tolerates null state")
	dlg.present_food(state, "")
	dlg.close()
	check(not dlg.visible, "A4: detached close succeeds cleanly")
	dlg.free()
	await settle(2)
