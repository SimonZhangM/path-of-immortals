extends SceneTree

const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
const Files = preload("res://scripts/entry/save_file.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const Harvest = preload("res://scripts/map/map_encounter_harvest.gd")

var checks := 0
var failures := 0
var out_dir := ""

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func settle() -> void:
	for i in 6: await process_frame

func send_key(keycode: Key, echo := false, action_name := "") -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.echo = echo
	if not action_name.is_empty():
		var events := InputMap.action_get_events(action_name)
		for mapped in events:
			if mapped is InputEventKey:
				ev.keycode = mapped.keycode
				ev.physical_keycode = mapped.physical_keycode
				break
	root.push_input(ev, true)
	var up := ev.duplicate()
	up.pressed = false
	up.echo = false
	root.push_input(up, true)
	await settle()

func send_mouse(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = pos
		ev.global_position = pos
		ev.button_index = button
		ev.pressed = pressed
		root.push_input(ev, true)
	await settle()

func click(control: Control, button := MOUSE_BUTTON_LEFT) -> void:
	await send_mouse(control.get_global_rect().get_center(), button)

func stop_audio(node: Node) -> void:
	if node is AudioStreamPlayer:
		node.stop()
		node.stream = null
	for child in node.get_children(): stop_audio(child)

func dispose_map(map: Node) -> void:
	if map == null: return
	MapLoadoutStore.SaveMetadata.stop()
	if map.has_method("deactivate_location"): map.deactivate_location()
	stop_audio(map)
	map.queue_free()
	await settle()

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir + name + ".png")

func load_map(scene_path: String, save_path: String) -> Node:
	MapEventState.begin_session()
	var map = load(scene_path).instantiate()
	map.inventory_save_path = save_path
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "map starts cleanly: " + scene_path + " " + map.startup_error)
	return map

func place(map: Node, point_id: String) -> void:
	map.travel.stop_at_current_node()
	map.travel.current_node_id = point_id
	map.travel.map_position = map.travel.node_positions[point_id]
	map.travel.paused = false
	map._visit_exploration(point_id)
	map.player.present(map.travel)

func verify_render() -> void:
	out_dir = "res://artifacts/review-class6-02-fix/"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var save_path := out_dir + "render-tmp.json"
	# 1) B1: Qinglanzong home_rest with food selector + warehouse + start button at 1080p
	var sect := await load_map("res://scenes/maps/qinglanzong.tscn", save_path)
	if sect.startup_error.is_empty():
		var pt := "base.map.quyu.qinglanzong.point.n33"
		place(sect, pt)
		check(sect._try_start_event(pt, "click", true), "render: open qinglanzong home_rest")
		await settle()
		check(sect.rest_dialog.food_button.visible and not sect.rest_dialog.warehouse_hint.visible, "render: qinglanzong home_rest displays food bar instead of warehouse hint")
		await capture("b1_qinglanzong_home_rest_1080p")
		sect._cancel_rest()
	await dispose_map(sect)
	# 2) B3: Chest choice card displaying equipped weapon count (已有：1) at 1080p
	var river := await load_map("res://scenes/maps/qingshihewan.tscn", save_path)
	if river.startup_error.is_empty():
		var pt := "base.map.quyu.qingshihewan.point.n17"
		var ev: Dictionary = river.event_registry.events[river.event_registry.by_point[pt]]
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261213
		check(MapChestRewards.ensure_offer(river.loadout, ev, save_path, rng).is_empty(), "render: ensure weapon chest offer")
		var offered: Array = MapChestRewards.items(river.loadout, ev)
		var equip_id: String = offered[0]
		var snap: Dictionary = river.loadout.snapshot()
		for existing_uid in snap.owned_units.keys():
			if snap.owned_units[existing_uid] == equip_id:
				snap.owned_units.erase(existing_uid)
		var uid := "test.render.equipped.0"
		snap.owned_units[uid] = equip_id
		snap.placements = [{"instance_id": uid, "item_id": equip_id, "cell": [0, 0], "unit_ids": [uid]}]
		check(river.loadout.restore(snap).is_empty(), "render: equip offered weapon on board")
		place(river, pt)
		check(river._try_start_event(pt, "click", true), "render: open chest observation")
		river._open_chest()
		await settle()
		check(river.chest_dialog.cards[0].owned_quantity.text == "（已有：1）", "render: equipped item shows owned 1")
		await capture("b3_chest_equipped_owned_1080p")
		river._cancel_chest()
	await dispose_map(river)

func verify_headless() -> void:
	out_dir = "res://artifacts/review-class6-02-test/run-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(out_dir)
	Slots.auto_path = out_dir + "auto.json"
	Session.index_path = out_dir + "session.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "quick_save": true})
	var work_path := Slots.working_path()
	var work_abs := ProjectSettings.globalize_path(work_path)
	var quick_path := Slots.quick_path()
	var quick_abs := ProjectSettings.globalize_path(quick_path)
	DirAccess.make_dir_recursive_absolute(work_abs.get_base_dir())
	for stale in [work_abs, work_abs + ".bak", quick_abs, quick_abs + ".bak"]:
		if FileAccess.file_exists(stale): DirAccess.remove_absolute(stale)

	# --- A1 & B4 (encounter_harvest) on diecuifeng N30 ---
	var peak := await load_map("res://scenes/maps/diecuifeng.tscn", work_path)
	var n30_pt := "base.map.quyu.diecuifeng.point.n30"
	var n30_ev: Dictionary = peak.event_registry.events["base.map_event.diecuifeng.encounter_n30"]
	peak.loadout.encounter_cooldowns[n30_ev.id] = WorldCalendar.current_day(peak.loadout.calendar) + 20
	peak._sync_calendar(false)
	place(peak, n30_pt)
	check(peak._try_start_event(n30_pt, "click", true), "A1: open post-victory harvest reward")
	await settle()
	check(peak.event_state.phase == "reward" and peak.reward_dialog.visible, "A1: reward dialog shown")
	check(peak.reward_dialog.close_as_cancel and peak.reward_dialog.close_button.visible, "A1: harvest reward enables cancel close button")
	# Force save failure -> dialog stays open with error, and player can escape via X / Esc / outside right-click
	peak.inventory_save_path = out_dir + "missing-dir/fail.json"
	await click(peak.reward_dialog.accept_button)
	check(peak.reward_dialog.visible and not peak.reward_dialog.error_label.text.is_empty() and not peak.reward_dialog.accept_button.disabled, "A1: failed harvest claim keeps retryable error")
	await click(peak.reward_dialog.close_button)
	check(not peak.reward_dialog.visible and not peak.event_state.is_active() and not peak.travel.paused, "A1: close button exits failed harvest without deadlock")
	check(not Harvest.reward(peak.loadout, n30_ev).is_empty(), "A1: cancelled harvest stays pending")
	# Escape key exits harvest reward
	check(peak._try_start_event(n30_pt, "click", true), "A1: reopen harvest for Esc check")
	await settle()
	await send_key(KEY_ESCAPE)
	check(not peak.reward_dialog.visible and not peak.event_state.is_active(), "A1: Esc exits harvest reward")
	# Inside right-click does NOT close, outside right-click DOES close
	check(peak._try_start_event(n30_pt, "click", true), "A1: reopen harvest for right-click check")
	await settle()
	await click(peak.reward_dialog.backing, MOUSE_BUTTON_RIGHT)
	check(peak.reward_dialog.visible and peak.event_state.phase == "reward", "A1: inside right-click keeps harvest reward open")
	await send_mouse(Vector2(6, 6), MOUSE_BUTTON_RIGHT)
	check(not peak.reward_dialog.visible and not peak.event_state.is_active(), "A1: outside right-click exits harvest reward")
	# Real claim succeeds and writes quick checkpoint (B4)
	peak.inventory_save_path = work_path
	check(peak._try_start_event(n30_pt, "click", true), "B4: reopen harvest for real claim")
	await settle()
	await click(peak.reward_dialog.accept_button)
	check(not peak.reward_dialog.visible and not peak.event_state.is_active(), "B4: harvest claim closes reward")
	check(FileAccess.file_exists(quick_path) and Files.read(quick_path).get("save_info", {}).get("checkpoint_reason") == "encounter_harvest", "B4: encounter_harvest writes quick checkpoint")
	# Normal non-harvest reward dialog keeps close_as_cancel = false
	var sample_rec: Dictionary = peak.loadout.records["base.material.jinsuiguo"].duplicate(true)
	sample_rec.quantity = 1
	peak.reward_dialog.present(sample_rec, "草木")
	check(not peak.reward_dialog.close_as_cancel and not peak.reward_dialog.close_button.visible, "A1: ordinary story reward keeps close button hidden")
	peak.reward_dialog.hide()
	await dispose_map(peak)

	# --- A2, A3, A4, A5, A6, A7, B2, B3, B4(chest_claim, map_rest), B5 on qingshihewan ---
	var river := await load_map("res://scenes/maps/qingshihewan.tscn", work_path)
	# A2: _encounter_retreat_point safe when event_state == null
	var saved_es = river.event_state
	river.event_state = null
	var fallback_retreat: String = river._encounter_retreat_point()
	river.event_state = saved_es
	check(not fallback_retreat.is_empty(), "A2: _encounter_retreat_point works with null event_state")

	# A3 + B2: rest_dialog food_choice right-click & toggle-deselect
	var food_snap: Dictionary = river.loadout.snapshot()
	food_snap.owned_units["test.food.noodle.1"] = "base.food.luroumian"
	check(river.loadout.restore(food_snap).is_empty(), "seed food item for rest checks")
	var rest_pt := "base.map.quyu.qingshihewan.point.n05"
	place(river, rest_pt)
	check(river._try_start_event(rest_pt, "click", true), "A3: open rest dialog")
	await settle()
	await click(river.rest_dialog.food_button)
	check(river.rest_dialog.food_choice.visible, "A3: food_choice opens")
	# B2: click dish once selects, click again deselects
	var food_card: Control = river.rest_dialog.food_choice.cards[0]
	await click(food_card)
	check(river.rest_dialog.food_choice.selected_id == food_card.entry.id, "B2: first click selects dish")
	await click(food_card)
	check(river.rest_dialog.food_choice.selected_id.is_empty(), "B2: second click deselects dish")
	await click(food_card)
	check(river.rest_dialog.food_choice.selected_id == food_card.entry.id, "B2: third click reselects dish")
	# A3: right-click inside food_choice keeps it open; right-click outside food_choice but inside rest_dialog closes ONLY food_choice!
	await click(river.rest_dialog.food_choice.backing, MOUSE_BUTTON_RIGHT)
	check(river.rest_dialog.food_choice.visible and river.rest_dialog.visible, "A3: right-click inside food_choice keeps it open")
	var rest_rect: Rect2 = river.rest_dialog.canvas.get_global_rect()
	var fc_rect: Rect2 = river.rest_dialog.food_choice.backing.get_global_rect()
	var between_pt := Vector2(rest_rect.position.x + 24.0, rest_rect.position.y + 24.0)
	check(river.rest_dialog.contains_frame_point(between_pt) and not fc_rect.has_point(between_pt), "A3: test point lies inside rest frame and outside food_choice")
	await send_mouse(between_pt, MOUSE_BUTTON_RIGHT)
	check(not river.rest_dialog.food_choice.visible and river.rest_dialog.visible, "A3: right-click outside food_choice inside rest_dialog closes only food_choice")
	# Confirm toggling off actually clears selected_food_id in rest_dialog
	await click(river.rest_dialog.food_button)
	await click(river.rest_dialog.food_choice.cards[0])
	await click(river.rest_dialog.food_choice.confirm_button)
	check(river.rest_dialog.selected_food_id == "base.food.luroumian", "B2: confirm applies selected food")
	await click(river.rest_dialog.food_button)
	await click(river.rest_dialog.food_choice.cards[0])
	await click(river.rest_dialog.food_choice.confirm_button)
	check(river.rest_dialog.selected_food_id.is_empty(), "B2: toggle off and confirm clears selected food")
	# A5: rest_dialog busy cursor
	river.rest_dialog.set_busy(true)
	check(river.rest_dialog.start_button.mouse_default_cursor_shape == Control.CURSOR_ARROW and river.rest_dialog.later_button.mouse_default_cursor_shape == Control.CURSOR_ARROW and river.rest_dialog.food_button.mouse_default_cursor_shape == Control.CURSOR_ARROW, "A5: rest_dialog busy switches cursors to arrow")
	river.rest_dialog.set_busy(false)
	check(river.rest_dialog.start_button.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "A5: rest_dialog unbusy restores hand cursor")
	# B4: map_rest writes quick checkpoint
	await click(river.rest_dialog.start_button)
	check(not river.rest_dialog.visible and FileAccess.file_exists(quick_path) and Files.read(quick_path).get("save_info", {}).get("checkpoint_reason") == "map_rest", "B4: map_rest writes quick checkpoint")

	# A4 + A5 + A6 + A7 + B5(gathering_reward Enter/Space)
	var herb_pt := "base.map.quyu.qingshihewan.point.n04"
	var herb_ev: Dictionary = river.event_registry.events[river.event_registry.by_point[herb_pt]]
	# A6: MAX_DAY boundary pre-check on prepare()
	var cap_state: MapLoadoutState = MapLoadoutStore.candidate(river.loadout).state
	cap_state.calendar.elapsed_days = WorldCalendar.MAX_DAY - 20 - int(cap_state.calendar.start_day)
	var cap_before := cap_state.snapshot()
	var cap_err := MapGatheringRewards.prepare(cap_state, herb_ev, "base.gathering.quick", "", RandomNumberGenerator.new())
	check(cap_err == "采集恢复日期超出历法范围。" and cap_state.snapshot() == cap_before, "A6: prepare rejects MAX_DAY overflow atomically without spending days")
	# A7: candidate cloning preserves custom storage_capacity_rules & warehouse_rules
	var custom_state: MapLoadoutState = MapLoadoutStore.candidate(river.loadout).state
	custom_state.storage_capacity_rules = custom_state.storage_capacity_rules.duplicate(true)
	custom_state.storage_capacity_rules["test_marker"] = 777
	custom_state.warehouse_rules = custom_state.warehouse_rules.duplicate(true)
	custom_state.warehouse_rules["test_wh_marker"] = {"capacity": 99}
	var c1 := MapChestRewards._candidate(custom_state)
	check(c1.error.is_empty() and c1.state.storage_capacity_rules.get("test_marker") == 777 and c1.state.warehouse_rules.has("test_wh_marker"), "A7: MapChestRewards._candidate preserves capacity & warehouse rules")
	var c2 := custom_state.reward_candidate({"id": "base.map_reward.test.a7", "item_id": "base.material.zhixuecao", "quantity": 1})
	check(c2.error.is_empty() and c2.state.warehouse_rules.has("test_wh_marker"), "A7: reward_candidate preserves warehouse_rules")
	# A7: standalone MapTimeActions.rest syncs status calendar & expiring lodging bonus
	var iso_state: MapLoadoutState = MapLoadoutStore.candidate(river.loadout).state
	var iso_status := MapPlayerStatus.new()
	check(iso_status.configure(iso_state.registry, JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))).is_empty(), "A7: isolated status configure")
	var today := WorldCalendar.current_day(iso_state.calendar)
	check(iso_state.advance_days(9, "test.inn.elapsed").is_empty(), "advance to last day of a real room bonus")
	iso_state.lodging_bonus = {"source_id": "base.lodging.qingshizhen.standard", "percent": 10, "start_day": today, "expires_day": today + 10}
	iso_status.cultivation_bonus_percent = 10
	iso_status.apply_calendar(iso_state.calendar)
	var rest_ev: Dictionary = river.event_registry.events[river.event_registry.by_point[rest_pt]]
	check(MapTimeActions.rest(iso_state, iso_status, rest_ev, "").error.is_empty(), "A7: standalone MapTimeActions.rest succeeds")
	check(WorldCalendar.current_day(iso_status.calendar_record) == today + 10 and iso_status.cultivation_bonus_percent == 0, "A7: standalone rest syncs calendar_record and clears expired lodging bonus")

	# A4 + A5 + A7(multiplier span) + B5(gathering_reward Enter)
	place(river, herb_pt)
	check(river._try_start_event(herb_pt, "click", true), "A4: open gathering dialog")
	await settle()
	# A7: verify multiplier > 1 with extra_max - extra_min >= 2 uses range notation instead of "或"
	var orig_extra_max: int = river.gathering_dialog.options.methods[0].extra_max
	var orig_mult: Variant = river.gathering_dialog.options.event_yield_multipliers.get(herb_ev.id, null)
	river.gathering_dialog.options.event_yield_multipliers[herb_ev.id] = 2
	river.gathering_dialog.options.methods[0].extra_max = 2
	river.gathering_dialog.select_method(0)
	check(river.gathering_dialog.value_labels[1].get_parsed_text() == "0～4株", "A7: multiplier with span >= 2 shows range notation")
	river.gathering_dialog.options.methods[0].extra_max = orig_extra_max
	river.gathering_dialog.select_method(0)
	check(river.gathering_dialog.value_labels[1].get_parsed_text() == "0或2株", "A7: multiplier with span == 1 still shows binary notation")
	if orig_mult == null: river.gathering_dialog.options.event_yield_multipliers.erase(herb_ev.id)
	else: river.gathering_dialog.options.event_yield_multipliers[herb_ev.id] = orig_mult
	# A5: gathering_dialog busy cursor
	river.gathering_dialog.set_busy(true)
	check(river.gathering_dialog.later_button.mouse_default_cursor_shape == Control.CURSOR_ARROW and river.gathering_dialog.action_buttons[0].mouse_default_cursor_shape == Control.CURSOR_ARROW, "A5: gathering_dialog busy cursor is arrow")
	river.gathering_dialog.set_busy(false)
	# A4: echo Escape ignored; inventory hotkey I swallowed; non-echo Escape closes
	await send_key(KEY_ESCAPE, true)
	check(river.gathering_dialog.visible and river.event_state.phase == "gathering", "A4: echo Esc ignored in gathering dialog")
	await send_key(KEY_I, false, "map_inventory")
	check(river.gathering_dialog.visible and not river.is_inventory_open(), "A4: inventory shortcut swallowed during gathering dialog")
	await send_key(KEY_ESCAPE, false)
	check(not river.gathering_dialog.visible and not river.event_state.is_active(), "A4: non-echo Esc closes gathering dialog")
	# Prepare pending herb and test B5 (Enter confirms gathering_reward) + A4 (echo Esc & I swallowed)
	check(MapGatheringRewards.prepare(river.loadout, herb_ev, "base.gathering.quick", work_path, RandomNumberGenerator.new()).is_empty(), "B5: prepare pending herb")
	var herb_offer := MapGatheringRewards.pending(river.loadout, herb_ev)
	check(river._try_start_event(herb_pt, "click", true), "B5: open gathering_result")
	await settle()
	check(river.event_state.phase == "gathering_reward" and river.gathering_result.visible, "B5: gathering_result shown")
	await send_key(KEY_ESCAPE, true)
	check(river.gathering_result.visible and not river.loadout.has_reward(herb_offer.id), "A4: echo Esc ignored on gathering_result")
	await send_key(KEY_I, false, "map_inventory")
	check(river.gathering_result.visible and not river.is_inventory_open(), "A4: inventory shortcut swallowed on gathering_result")
	await send_key(KEY_ENTER, false)
	check(not river.gathering_result.visible and not river.event_state.is_active() and river.loadout.has_reward(herb_offer.id), "B5: Enter confirms and claims gathering_result")

	# B3 + A5(chest) + B4(chest_claim) + B5(chest_reward Esc & outside right-click)
	var c1_pt := "base.map.quyu.qingshihewan.point.n17"
	var c1_ev: Dictionary = river.event_registry.events[river.event_registry.by_point[c1_pt]]
	check(MapChestRewards.ensure_offer(river.loadout, c1_ev, work_path, RandomNumberGenerator.new()).is_empty(), "B3: ensure weapon chest offer")
	var offer1 := MapChestRewards.items(river.loadout, c1_ev)
	var eq_id: String = offer1[0]
	var eq_snap: Dictionary = river.loadout.snapshot()
	for existing_uid in eq_snap.owned_units.keys():
		if eq_snap.owned_units[existing_uid] == eq_id:
			eq_snap.owned_units.erase(existing_uid)
	eq_snap.owned_units["test.b3.equipped"] = eq_id
	eq_snap.placements = [{"instance_id": "test.b3.equipped", "item_id": eq_id, "cell": [0, 0], "unit_ids": ["test.b3.equipped"]}]
	check(river.loadout.restore(eq_snap).is_empty(), "B3: place offered weapon on board only")
	place(river, c1_pt)
	check(river._try_start_event(c1_pt, "click", true), "A5: open chest observation")
	await settle()
	river.chest_observation_dialog.set_busy(true)
	check(river.chest_observation_dialog.open_button.mouse_default_cursor_shape == Control.CURSOR_ARROW and river.chest_observation_dialog.later_button.mouse_default_cursor_shape == Control.CURSOR_ARROW, "A5: chest observation busy cursor is arrow")
	river.chest_observation_dialog.set_busy(false)
	river._open_chest()
	await settle()
	check(river.chest_dialog.open_button.disabled and river.chest_dialog.open_button.mouse_default_cursor_shape == Control.CURSOR_ARROW, "A5: chest choice button disabled before selection has arrow cursor")
	check(river.chest_dialog.cards[0].owned_quantity.text == "（已有：1）", "B3: equipped item counted as owned 1 on chest card")
	# Add one more copy to bag -> updates live to 2
	var eq_snap2: Dictionary = river.loadout.snapshot()
	eq_snap2.owned_units["test.b3.bagcopy"] = eq_id
	check(river.loadout.restore(eq_snap2).is_empty(), "B3: add second copy in bag")
	check(river.chest_dialog.cards[0].owned_quantity.text == "（已有：2）", "B3: equipped + bag counted as owned 2")
	river.chest_dialog.select_choice(0)
	check(not river.chest_dialog.open_button.disabled and river.chest_dialog.open_button.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "A5: chest choice button restores hand cursor on selection")
	river.chest_dialog.set_busy(true)
	check(river.chest_dialog.cards[0].mouse_default_cursor_shape == Control.CURSOR_ARROW, "A5: chest choice card cursor is arrow when busy")
	river.chest_dialog.set_busy(false)
	# Claim chest -> writes quick checkpoint (B4) and opens chest_reward -> Esc closes (B5)
	river._accept_chest()
	await settle()
	check(river.event_state.phase == "chest_reward" and river.reward_dialog.visible, "B5: chest claim opens chest_reward")
	check(Files.read(quick_path).get("save_info", {}).get("checkpoint_reason") == "chest_claim", "B4: chest_claim writes quick checkpoint")
	await send_key(KEY_ESCAPE, false)
	check(not river.reward_dialog.visible and not river.event_state.is_active(), "B5: Esc closes chest_reward")
	# Second chest: test outside right-click closes chest_reward (inside right-click does not) + blocked quick-save queues pending_quick (B4)
	var c2_pt := "base.map.quyu.qingshihewan.point.n06"
	place(river, c2_pt)
	check(river._try_start_event(c2_pt, "click", true), "B5: open second chest")
	river._open_chest()
	await settle()
	river.chest_dialog.select_choice(0)
	var quick_tmp := quick_abs + ".tmp"
	DirAccess.make_dir_recursive_absolute(quick_tmp)
	Checkpoints.cancel_pending_quick()
	river._accept_chest()
	await settle()
	check(river.event_state.phase == "chest_reward" and Checkpoints.pending_quick.get("save_info", {}).get("checkpoint_reason") == "chest_claim", "B4: blocked quick-save still commits chest_claim and queues pending_quick")
	DirAccess.remove_absolute(quick_tmp)
	Checkpoints.retry_pending(6.0, work_path, true)
	check(Checkpoints.pending_quick.is_empty(), "B4: pending chest_claim quick-save flushes cleanly")
	await click(river.reward_dialog.backing, MOUSE_BUTTON_RIGHT)
	check(river.reward_dialog.visible and river.event_state.phase == "chest_reward", "B5: inside right-click does not close chest_reward")
	await send_mouse(Vector2(6, 6), MOUSE_BUTTON_RIGHT)
	check(not river.reward_dialog.visible and not river.event_state.is_active(), "B5: outside right-click closes chest_reward")

	# A5: encounter_dialog busy cursor_provider & cursor shape
	var enc_pt := "base.map.quyu.qingshihewan.point.n30"
	place(river, enc_pt)
	check(river._try_start_event(enc_pt, "click", true), "A5: open encounter dialog")
	await settle()
	var card_hover: Callable = river.encounter_dialog.action_cards[1].get_meta("cursor_hover")
	var disabled_hover: Callable = river.encounter_dialog.action_cards[2].get_meta("cursor_hover")
	check(card_hover.call(Vector2.ZERO) == GameCursorManager.State.INTERACT, "A5: ready fight card cursor is INTERACT")
	check(disabled_hover.call(Vector2.ZERO) == GameCursorManager.State.FORBIDDEN, "A5: unavailable intimidate card cursor is FORBIDDEN")
	river.encounter_dialog.set_busy(true)
	check(card_hover.call(Vector2.ZERO) == GameCursorManager.State.NORMAL, "A5: busy encounter fight card cursor is NORMAL, not INTERACT")
	check(disabled_hover.call(Vector2.ZERO) == GameCursorManager.State.FORBIDDEN, "A5: busy unavailable card stays FORBIDDEN")
	check(river.encounter_dialog.action_cards[1].mouse_default_cursor_shape == Control.CURSOR_ARROW and river.encounter_dialog.later_button.mouse_default_cursor_shape == Control.CURSOR_ARROW, "A5: busy encounter controls use arrow cursor")
	river.encounter_dialog.set_busy(false)
	river._retreat_encounter()
	await dispose_map(river)

	# --- B1: qinglanzong_home_rest has allow_food: true and eats food on rest ---
	var sect := await load_map("res://scenes/maps/qinglanzong.tscn", work_path)
	var sect_pt := "base.map.quyu.qinglanzong.point.n33"
	var sect_ev: Dictionary = sect.event_registry.events["base.map_event.qinglanzong.home_rest"]
	check(sect_ev.get("allow_food", false) == true, "B1: qinglanzong_home_rest configures allow_food=true")
	var ssnap: Dictionary = sect.loadout.snapshot()
	for existing_uid in ssnap.owned_units.keys():
		if sect.loadout.records.get(ssnap.owned_units[existing_uid], {}).get("category") == "food":
			ssnap.owned_units.erase(existing_uid)
	ssnap.owned_units["test.sect.food.1"] = "base.food.qingcha"
	check(sect.loadout.restore(ssnap).is_empty(), "B1: seed timed food for qinglanzong rest")
	place(sect, sect_pt)
	check(sect._try_start_event(sect_pt, "click", true), "B1: open qinglanzong home_rest")
	await settle()
	check(sect.rest_dialog.food_button.visible and sect.rest_dialog.warehouse_button.visible and not sect.rest_dialog.warehouse_hint.visible, "B1: qinglanzong home_rest displays food bar and warehouse button together")
	await click(sect.rest_dialog.food_button)
	await click(sect.rest_dialog.food_choice.cards[0])
	await click(sect.rest_dialog.food_choice.confirm_button)
	check(sect.rest_dialog.selected_food_id == "base.food.qingcha", "B1: select food in qinglanzong home_rest")
	await click(sect.rest_dialog.start_button)
	check(not sect.rest_dialog.visible and not sect.loadout.snapshot().owned_units.has("test.sect.food.1"), "B1: resting in qinglanzong home_rest consumes selected food")
	check(not sect.player_status.food_modifiers.is_empty(), "B1: qinglanzong home_rest applies food modifier")
	await dispose_map(sect)

	# --- A5 & A7: MapInnLodgingView busy cursor & 1-room bounds guard ---
	var town := await load_map("res://scenes/maps/qingshizhen.tscn", work_path)
	var inn_ev: Dictionary = town.event_registry.events["base.map_event.qingshizhen.inn"]
	var view := MapInnLodgingView.new()
	root.add_child(view)
	view.configure(inn_ev.lodging, town.loadout)
	view.set_busy(true)
	check(view.room_buttons[0].mouse_default_cursor_shape == Control.CURSOR_ARROW and view.room_buttons[1].mouse_default_cursor_shape == Control.CURSOR_ARROW, "A5: inn room buttons use arrow cursor while busy")
	view.set_busy(false)
	check(view.room_buttons[0].mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "A5: inn room buttons restore hand cursor")
	# A7: 1-room config guard (does not crash with out-of-bounds if rooms.size() == 1)
	var one_room: Dictionary = inn_ev.lodging.duplicate(true)
	one_room.rooms = [one_room.rooms[0]]
	view.configure(one_room, town.loadout)
	check(view.room_buttons[0].visible or view.confirm_button.disabled, "A7: 1-room config does not crash")
	view.queue_free()
	await dispose_map(town)

func run() -> void:
	create_timer(90).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() == "headless":
		await verify_headless()
	else:
		await verify_render()
	await settle()
	print("MAP ACTIVITIES 6-02: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
