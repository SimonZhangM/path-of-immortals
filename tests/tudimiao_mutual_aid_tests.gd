extends "res://tests/tudimiao_ui_tests.gd"

const Aid = preload("res://scripts/map/tudimiao_mutual_aid.gd")
const SaveSlots = preload("res://scripts/entry/save_slot_policy.gd")
const SaveCheckpoints = preload("res://scripts/entry/save_checkpoints.gd")
const OUT := "res://artifacts/tudimiao-integration-20261126/"

func capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + filename + ".png")

func set_material(state: MapLoadoutState, item: String, amount: int) -> void:
	var raw := state.snapshot()
	for id: String in raw.owned_units.keys():
		if raw.owned_units[id] == item: raw.owned_units.erase(id)
	for i in amount: raw.owned_units["test.aid.%s.%d" % [item, i]] = item
	check(state.restore(raw).is_empty(), "prepare inventory " + item)

func count_item(state: MapLoadoutState, item: String) -> int:
	return state.carried_owned().values().count(item)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path = OUT + "session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.arrival_point_id = POINT
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "town starts")
	if not map.startup_error.is_empty(): quit(1); return
	var state: MapLoadoutState = map.loadout
	var first: Dictionary = Aid.entries[0]
	var herb: String = first.requirements[0].item_id
	set_material(state, herb, 0)
	check(not map._start_registered_event(POINT, "arrival", true), "pass-through does not open shrine")
	check(map._start_registered_event(POINT, "click", true), "node click opens shrine")
	var panel = map.service_panel
	var controller = map.mutual_aid_controller
	check(controller.index == 0 and controller.choice == -1, "initial month defaults first entry, no preselection")
	check(panel.delivery_button.disabled, "empty bag cannot deliver")
	check(panel.requirement_marks[0].texture.resource_path.ends_with("-no.webp"), "missing material uses no image")
	for amount in [3, 4, 5]:
		set_material(state, herb, amount)
		check(panel.requirement_labels[0].text.contains("已有：%d" % amount), "actual count refreshes")
		check(panel.requirement_marks[0].texture.resource_path.ends_with("-yes.webp" if amount >= 4 else "-no.webp"), "threshold marker")
		check(panel.delivery_button.disabled, "sufficient materials still require chosen gift")
	await capture("unselected-1920")
	await click(panel.reward_buttons[0])
	check(not panel.delivery_button.disabled and controller.choice == 0, "native click selects gift and enables delivery")
	await capture("eligible-1920")
	var before := state.snapshot().duplicate(true)
	var failed := Aid.deliver(state, OUT + "missing/fail.json", 0, 0, controller.batch)
	check(not failed.error.is_empty() and before == state.snapshot(), "save failure is atomic and retryable")
	check(not Aid.deliver(state, "", 0, -1, controller.batch).error.is_empty(), "reject missing choice")
	check(not Aid.deliver(state, "", 0, 9, controller.batch).error.is_empty(), "reject invalid choice")
	check(not Aid.deliver(state, "", -1, 0, controller.batch).error.is_empty(), "reject invalid entry")
	state.inventory.locked = true
	check(not Aid.deliver(state, "", 0, 0, controller.batch).error.is_empty(), "locked inventory cannot exchange")
	state.inventory.locked = false
	# A full bag can trade when consuming its last herb stack frees the reward slot.
	var net := MapLoadoutStore.candidate(state)
	set_material(net.state, herb, 4)
	set_material(net.state, first.rewards[1].item_id, 0)
	net.state.bag_capacity = net.state.storage_used_slots()
	net.state.storage_capacity_rules = {"starting_capacity": 100, "test_capacity_override": 0}
	check(Aid.deliver(net.state, "", 0, 1, controller.batch).error.is_empty(), "capacity uses net result after removing last material stack")
	var full := MapLoadoutStore.candidate(state)
	set_material(full.state, herb, 5)
	set_material(full.state, first.rewards[1].item_id, 0)
	full.state.bag_capacity = full.state.storage_used_slots()
	full.state.storage_capacity_rules = {"starting_capacity": 100, "test_capacity_override": 0}
	check(Aid.deliver(full.state, "", 0, 1, controller.batch).error.is_empty(), "exchange grants a new reward kind into the full bag")
	check(full.state.storage_over_capacity() and count_item(full.state, herb)==1 and count_item(full.state, first.rewards[1].item_id)==first.rewards[1].quantity, "overfull exchange charges four herbs and delivers selected reward")
	map.inventory_save_path = OUT + "exchange.json"
	var pill: String = first.rewards[0].item_id
	var talisman: String = first.rewards[1].item_id
	var old_pills := count_item(state, pill)
	var old_talismans := count_item(state, talisman)
	await click(panel.delivery_button)
	check(count_item(state, herb) == 1 and count_item(state, pill) == old_pills + 2, "delivery removes four and grants two pills")
	check(count_item(state, talisman) == old_talismans, "unchosen gift not granted")
	check(controller.receipt.visible and panel.delivered and panel.delivery_button.disabled, "committed receipt and completion shown")
	check(controller.receipt.change_cards.size() == 2, "one receipt displays both changes")
	check(controller.receipt.change_cards[0].quantity_label.text == "−4" and controller.receipt.change_cards[1].quantity_label.text == "+2", "signed quantities correct")
	await capture("receipt-1920")
	var after := state.snapshot().duplicate(true)
	check(not Aid.deliver(state, "", 0, 0, controller.batch).error.is_empty() and state.snapshot() == after, "duplicate transaction cannot grant twice")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	map._input(escape)
	check(not controller.receipt.visible and panel.visible, "escape dismisses receipt only")
	check(state.snapshot() == after, "confirmation never settles twice")
	var loaded := MapLoadoutStore.candidate(state)
	check(MapLoadoutStore.load_into(loaded.state, map.inventory_save_path).is_empty(), "saved file reload")
	check(Aid.view(loaded.state, 0, -1).completed and Aid.view(loaded.state, 0, -1).choice == 0, "month receipt and choice persist")
	map._close_service_panel()
	check(map._start_registered_event(POINT, "click", true) and panel.delivered, "reopen retains delivered state")
	await click(panel.entry_buttons[1])
	check(controller.index == 1 and controller.choice == -1, "switch clears gift choice")
	var second: Dictionary = Aid.entries[1]
	set_material(state, second.requirements[0].item_id, 2)
	set_material(state, second.requirements[1].item_id, 1)
	controller.select_reward(1)
	check(panel.delivery_button.disabled and panel.requirement_marks[0].texture.resource_path.ends_with("-yes.webp") and panel.requirement_marks[1].texture.resource_path.ends_with("-no.webp"), "mixed materials checked separately")
	set_material(state, second.requirements[1].item_id, 2)
	await capture("road-1920")
	await click(panel.delivery_button)
	check(controller.receipt.change_cards.size() == 3, "two costs and one gift shown together")
	check(controller.receipt.change_cards[2].quantity_label.text == "+1", "talisman quantity one")
	await capture("road-receipt-1920")
	await click(controller.receipt.accept_button)
	controller.select_entry(1)
	var third: Dictionary = Aid.entries[2]
	set_material(state, third.requirements[0].item_id, 4)
	await click(panel.reward_buttons[1])
	await click(panel.delivery_button)
	check(Aid.view(state, 2, -1).completed and count_item(state, third.requirements[0].item_id) == 0, "third request accepts exact four and grants talisman")
	controller.dismiss_receipt()
	var batch: int = controller.batch
	check(state.achievements.sets.aid_months.size()==1,"three deliveries in one month count once")
	check(state.advance_days(30, "test.aid.month").is_empty(), "advance calendar month")
	check(not Aid.deliver(state, "", 2, 1, batch).error.is_empty(), "stale monthly request rejected")
	controller.refresh()
	check(controller.index == 0 and controller.choice == -1 and not panel.delivered, "new month resets selection and completion display")
	set_material(state, herb, 4)
	controller.select_reward(1)
	check(Aid.deliver(state, "", 0, 1, controller.batch).error.is_empty(), "new month can complete same entry again")
	check(Aid.view(state, 0, -1).choice == 1, "new month records other reward")
	check(state.achievements.sets.aid_months.size()==2,"next month counts as another month")
	# Warehouse units must not be counted or consumed.
	var isolated := MapLoadoutStore.candidate(state)
	var raw: Dictionary = isolated.state.snapshot()
	var warehouse: String = isolated.state.warehouse_rules.keys()[0]
	raw.warehouses = {warehouse: {"test.warehouse.herb": herb}}
	raw.owned_units["test.warehouse.herb"] = herb
	check(isolated.state.restore(raw).is_empty(), "warehouse fixture loads")
	check(Aid.available_units(isolated.state, herb).size() == 0, "warehouse excluded from eligibility")
	var equipped_one := false
	for stack: Dictionary in isolated.state.storage.entries():
		if stack.item_id == pill:
			equipped_one = isolated.state.equip_random(stack.instance_id, 1)
			break
	check(equipped_one, "prepare an equipped pill unit")
	for equipped: Dictionary in isolated.state.inventory.get_instances():
		for unit: Dictionary in equipped.units:
			check(unit.id not in Aid.available_units(isolated.state, equipped.item_id), "equipped units excluded")
	# An older snapshot without any mutual-aid receipt remains compatible.
	raw = state.snapshot()
	for key: String in raw.granted_rewards.keys():
		if key.begins_with("base.map_reward.tudimiao."): raw.granted_rewards.erase(key)
	check(isolated.state.restore(raw).is_empty() and not Aid.view(isolated.state, 0, -1).completed, "legacy save without aid receipts supported")
	for id in ["prayer", "memories", "mutual_aid"]:
		await click(panel.tabs[id])
		check(panel.delivery_button.visible == (id == "mutual_aid"), "tab visibility " + id)
		check(panel.reward_buttons[0].visible == (id == "mutual_aid"), "reward visibility " + id)
	# Third note and all authored text stay within the original paper boundaries.
	controller.select_entry(2)
	await settle()
	await capture("night-1920")
	for control: Control in panel.aid_controls:
		if control is Label: check(not control.text.contains("每月初一更新"), "removed monthly progress caption")
		if control is Label and control.autowrap_mode != TextServer.AUTOWRAP_OFF:
			check(control.get_line_count() <= 3 and control.size.x <= 601, "note wraps within paper")
	controller.select_entry(1)
	root.size = Vector2i(2560, 1440)
	await settle()
	await capture("completed-2560")
	for suffix in ["yes", "no"]:
		check((load("res://assets/tanchuang-qingshizhen-tudimiao-xianglihuji-%s.webp" % suffix) as Texture2D).get_image().has_mipmaps(), "marker mipmaps " + suffix)
	await verify_5_10_regressions(map)
	map.queue_free()
	await settle()
	print("TUDIMIAO MUTUAL AID: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func verify_5_10_regressions(map: Node) -> void:
	root.size = Vector2i(1920, 1080)
	await settle()
	var state: MapLoadoutState = map.loadout
	var panel = map.service_panel
	var controller = map.mutual_aid_controller
	var first: Dictionary = Aid.entries[0]
	var herb: String = first.requirements[0].item_id
	var rew_talisman: String = first.rewards[1].item_id

	# Advance to a clean fresh month, prepare unsorted herb unit IDs & exact full bag capacity.
	check(state.advance_days(30, "test.5_10.month").is_empty(), "5-10 advance fresh month")
	var snap := state.snapshot()
	for id: String in snap.owned_units.keys():
		if snap.owned_units[id] in [herb, rew_talisman]: snap.owned_units.erase(id)
	for id: String in ["z.9", "z.1", "z.5", "z.2", "z.0"]:
		snap.owned_units[id] = herb
	snap.new_game_version = 1
	snap.is_test_save = false
	check(state.restore(snap, true).is_empty(), "5-10 unsorted herb fixture")
	var exact_cap := state.storage_used_slots()
	snap = state.snapshot()
	snap.bag_capacity = exact_cap
	check(state.restore(snap, true).is_empty(), "5-10 exact full bag fixture")
	check(not state.storage_over_capacity() and map.travel.running_allowed, "full bag at exact cap still allows running")

	# A4: available_units returns deterministic sorted order; key_item excluded.
	var units := Aid.available_units(state, herb)
	check(units == ["z.0", "z.1", "z.2", "z.5", "z.9"], "A4 available_units sorted deterministically")
	var saved_rec: Dictionary = state.records[herb].duplicate(true)
	state.records[herb]["key_item"] = true
	check(Aid.available_units(state, herb).is_empty(), "key_item excluded from available_units")
	state.records[herb] = saved_rec

	# A1/B2: aid_error hidden by default, stays hidden across tab switches while empty, and does not overlap gift_heading.
	controller.refresh()
	await settle()
	check(not panel.aid_error.visible and not panel.aid_error.get_rect().intersects(panel.gift_heading.get_rect()), "A1/B2 aid_error hidden by default and clear of gift_heading")
	panel.select_category("prayer")
	panel.select_category("mutual_aid")
	check(not panel.aid_error.visible, "empty aid_error stays hidden after tab switch")

	# Save failure & snapshot rejection show coral-red aid_error without losing choice/index.
	controller.select_reward(1)
	await settle()
	map.inventory_save_path = OUT + "missing/5_10_fail.json"
	controller.deliver()
	await settle()
	check(panel.aid_error.visible and panel.aid_error.text.contains("无法保存") and panel.aid_error.get_theme_color("font_color") == Color("ef8e85"), "A1/B2 save failure shows visible coral-red aid_error")
	check(controller.index == 0 and controller.choice == 1, "save failure retains entry and gift selection")
	var pre_snap := state.snapshot()
	map.inventory_save_path = SaveSlots.quick_path()
	controller.deliver()
	await settle()
	check(panel.aid_error.visible and panel.aid_error.text.contains("快照") and state.snapshot() == pre_snap, "snapshot path rejected atomically")

	# B1: real working save retries cleanly -> full bag overflows -> running flips false -> quick_save written -> exact unit consumption!
	var work_path := SaveSlots.working_path()
	var quick_abs := ProjectSettings.globalize_path(SaveSlots.quick_path())
	DirAccess.make_dir_recursive_absolute(quick_abs.get_base_dir())
	if FileAccess.file_exists(quick_abs): DirAccess.remove_absolute(quick_abs)
	map.inventory_save_path = work_path
	controller.deliver()
	await settle()
	check(not panel.aid_error.visible and controller.is_receipt_open(), "unblocked retry succeeds and opens receipt")
	check(Aid.available_units(state, herb) == ["z.9"], "A4 deterministic consumption keeps only z.9")
	check(state.storage_over_capacity() and not map.travel.running_allowed, "over-capacity mutual aid immediately disables map running")
	check(FileAccess.file_exists(SaveSlots.quick_path()), "B1 mutual aid writes quick save checkpoint")
	var qraw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSlots.quick_path()))
	check(qraw.get("save_info", {}).get("checkpoint_reason", "") == "tudimiao_mutual_aid", "B1 quick save records tudimiao_mutual_aid reason")

	# A3: completed entry reward buttons switch cursor to CURSOR_ARROW.
	check(panel.reward_buttons[0].disabled and panel.reward_buttons[0].mouse_default_cursor_shape == Control.CURSOR_ARROW and panel.reward_buttons[1].mouse_default_cursor_shape == Control.CURSOR_ARROW, "A3 completed reward cards use arrow cursor")

	# A2: right-click inside shrine (outside receipt) and Enter key dismiss receipt while keeping shrine open.
	var rclick := InputEventMouseButton.new()
	rclick.position = Vector2(360, 300)
	rclick.button_index = MOUSE_BUTTON_RIGHT
	rclick.pressed = true
	map._input(rclick)
	await settle()
	check(not controller.is_receipt_open() and panel.visible, "A2 right-click outside receipt inside shrine dismisses receipt only")

	# Re-open receipt on entry 1 (with blocked quick-save -> pending_quick retry) and test Enter dismissal + _close_service_panel cleanup.
	controller.select_entry(1)
	set_material(state, Aid.entries[1].requirements[0].item_id, 2)
	set_material(state, Aid.entries[1].requirements[1].item_id, 2)
	controller.select_reward(0)
	var quick_tmp := quick_abs + ".tmp"
	DirAccess.make_dir_recursive_absolute(quick_tmp)
	SaveCheckpoints.cancel_pending_quick()
	controller.deliver()
	await settle()
	check(controller.is_receipt_open() and SaveCheckpoints.pending_quick.get("save_info", {}).get("checkpoint_reason", "") == "tudimiao_mutual_aid", "B1 blocked quick-save commits main exchange and queues pending_quick")
	DirAccess.remove_absolute(quick_tmp)
	SaveCheckpoints.retry_pending(6.0, work_path, true)
	check(SaveCheckpoints.pending_quick.is_empty(), "B1 pending_quick retries cleanly once unblocked")
	var enter_ev := InputEventKey.new()
	enter_ev.keycode = KEY_ENTER
	enter_ev.pressed = true
	map._input(enter_ev)
	await settle()
	check(not controller.is_receipt_open() and panel.visible, "A2 Enter dismisses receipt only")

	# Fresh ContentRegistry reload equals committed state.
	var reg2 := ContentRegistry.new()
	check(reg2.load_base_content(), "5-10 fresh reload registry")
	var reloaded: MapLoadoutState = MapLoadoutStore.create_state(reg2, reg2.get_board("base.board.bag")).state
	check(MapLoadoutStore.load_into(reloaded, work_path).is_empty() and reloaded.snapshot() == state.snapshot(), "5-10 fresh registry reload matches committed state")

	# A2: _close_service_panel also dismisses an open receipt.
	controller.receipt.show()
	map._close_service_panel()
	check(not controller.is_receipt_open() and not panel.visible, "A2 closing service panel dismisses receipt")
