extends "res://tests/inn_tabs_tests.gd"

const SaveSlots = preload("res://scripts/entry/save_slot_policy.gd")
const SaveCheckpoints = preload("res://scripts/entry/save_checkpoints.gd")

func transactions(map: Node) -> void:
	var config: Dictionary = map.event_registry.events[INN_EVENT].lodging
	var state: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	var status := MapPlayerStatus.new()
	check(status.configure(map.loadout.registry,JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))).is_empty(),"isolated status")
	state.spirit_stones = 200
	for key in status.resources: status.set_resource(key,1)
	var before := state.snapshot()
	var resources := status.resources.duplicate(true)
	var standard: String = config.rooms[0].id
	var premium: String = config.rooms[1].id
	var bad_path := SaveSlots.auto_path.get_base_dir().path_join("missing/save.json")
	check(not MapInnLodging.stay(state,status,config,standard,bad_path).error.is_empty(),"failed save refused")
	check(state.snapshot()==before and status.resources==resources,"failed save atomic")
	check(not MapInnLodging.stay(state,status,config,"missing","").error.is_empty(),"unknown room rejected")
	var day := WorldCalendar.current_day(state.calendar)
	var path := SaveSlots.auto_path.get_base_dir().path_join("inn-stay-isolated.json")
	check(MapInnLodging.stay(state,status,config,standard,path).error.is_empty(),"ordinary stay succeeds")
	check(state.spirit_stones==185 and WorldCalendar.current_day(state.calendar)==day+1,"15 stones and one day")
	for key in resources: check(status.resources[key]==status.maxima[key],"full recovery: "+key)
	check(state.cultivation_bonus_percent()==10 and state.cultivation_bonus_days()==10,"ordinary ten full days after waking")
	var reloaded: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	var reload_error := MapLoadoutStore.load_into(reloaded,path)
	check(reload_error.is_empty() and reloaded.lodging_bonus==state.lodging_bonus,"bonus persists on reload: "+reload_error)
	status.award_progression({"cultivation":5,"experience":2})
	check(is_equal_approx(status.cultivation_progress,5.5) and status.experience==2,"battle reward includes fractional bonus; experience unchanged")
	check(MapInnLodging.stay(state,status,config,premium,"").error.is_empty(),"full-health premium stay allowed")
	check(state.spirit_stones==155 and state.cultivation_bonus_percent()==20 and state.cultivation_bonus_days()==15,"premium replaces ordinary, not stacked")
	check(MapInnLodging.stay(state,status,config,standard,"").error.is_empty(),"ordinary replaces premium")
	check(state.cultivation_bonus_percent()==10 and state.cultivation_bonus_days()==10,"downgrade resets strength and expiry")
	check(state.advance_days(9,"test.inn").is_empty() and state.cultivation_bonus_percent()==10 and state.cultivation_bonus_days()==1,"bonus active before boundary")
	check(state.advance_days(1,"test.inn").is_empty() and state.cultivation_bonus_percent()==0 and state.cultivation_bonus_days()==0,"bonus expires at exact day")
	status.cultivation_bonus_percent = state.cultivation_bonus_percent()
	check(status.cultivation_gain(5)==5,"expired reward returns to base")
	for room: Dictionary in config.rooms:
		var fee := int(room.fee)
		state.spirit_stones = fee - 1
		before = state.snapshot()
		check(not MapInnLodging.stay(state,status,config,room.id,"").error.is_empty() and state.snapshot()==before,"one stone short: " + str(room.id))
		state.spirit_stones = fee
		check(MapInnLodging.stay(state,status,config,room.id,"").error.is_empty() and state.spirit_stones==0,"exact fee: " + str(room.id))
	var legacy := state.snapshot()
	legacy.erase("lodging_bonus")
	check(reloaded.restore(legacy).is_empty() and reloaded.cultivation_bonus_percent()==0,"legacy saves default no bonus")
	legacy.lodging_bonus = {"source_id":standard,"percent":10,"start_day":8,"expires_day":7}
	check(not reloaded.restore(legacy).is_empty(),"invalid bonus deadline rejected")

func run() -> void:
	if preload("res://tests/fixtures/isolated_save.gd").begin().is_empty():
		quit(1)
		return
	create_timer(55).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(2560,1440)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"startup: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	if DisplayServer.get_name()=="headless": transactions(map)
	map.loadout.spirit_stones = 200
	map.loadout.changed.emit()
	map.travel.current_node_id = INN_POINT
	map.travel.map_position = map.travel.node_positions[INN_POINT]
	map.travel.stop_at_current_node()
	check(map._start_registered_event(INN_POINT,"click",true),"open registered inn event")
	await settle()
	if not map.inn_dialog.visible:
		check(false,"lodging fixture failed to open inn")
		quit(1)
		return
	var dialog: MapInnDialog = map.inn_dialog
	var view := dialog.lodging_content
	check(dialog.title_label.text=="清石客栈" and not dialog.description_label.text.is_empty(),"reference title and description")
	if DisplayServer.get_name()=="headless": await click(dialog.lodging_tab)
	else: dialog.set_mode("lodging")
	await settle()
	for index in 2:
		if DisplayServer.get_name()=="headless": await click(view.room_buttons[index])
		else: view.select_room(map.event_registry.events[INN_EVENT].lodging.rooms[index].id)
		await settle()
		check(view.room_title.text==["普通客房","高级客房"][index],"selected room title")
		check(view.fee_label.text==["费用：15灵石","费用：30灵石"][index],"actual fee shown")
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/inn-lodging-%d.png" % index)
	if DisplayServer.get_name()=="headless":
		map.player_status.set_resource("hp",1)
		var day := WorldCalendar.current_day(map.loadout.calendar)
		await click(view.confirm_button)
		check(map.loadout.spirit_stones==170 and WorldCalendar.current_day(map.loadout.calendar)==day+1,"actual UI buys one premium night")
		check(map.player_status.resources.hp==map.player_status.maxima.hp and map.player_status.cultivation_bonus_percent==20,"UI recovery and reward rate synchronized")
		check(map.inventory_screen.cultivation_bonus_value.text=="+20%","sidebar updates immediately")
		map.loadout.advance_days(15,"test.expiry")
		map.loadout.changed.emit()
		check(map.inventory_screen.cultivation_bonus_value.text=="+0%" and map.player_status.cultivation_bonus_percent==0,"sidebar and award rate expire together")
		await verify_5_11_regressions(map)
	else:
		MapInnLodging.stay(map.loadout,map.player_status,map.event_registry.events[INN_EVENT].lodging,view.selected_room,"")
		map._close_inn()
		map.set_inventory_open(true)
		await settle()
		check(map.inventory_screen.cultivation_bonus_value.text=="+20%","render sidebar uses live bonus")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/inn-lodging-sidebar.png")
	map.queue_free()
	await settle()
	root.get_node("UiButtonAudio").player.stop()
	await create_timer(0.1).timeout
	print("INN LODGING: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func verify_5_11_regressions(map: Node) -> void:
	var config: Dictionary = map.event_registry.events[INN_EVENT].lodging
	var standard: String = config.rooms[0].id
	var premium: String = config.rooms[1].id
	var view: MapInnLodgingView = map.inn_dialog.lodging_content

	# A4: configuration_error rejects malformed configs; cultivation_bonus_days ignores future start_day; standalone stay clears expired food_modifiers.
	var bad_cfg := config.duplicate(true)
	bad_cfg.duration_days = 2
	check(not MapInnLodging.configuration_error(bad_cfg).is_empty(), "5-11 invalid duration_days rejected")
	var isolated: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	var iso_status := MapPlayerStatus.new()
	check(iso_status.configure(map.loadout.registry, JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))).is_empty(), "5-11 isolated status")
	var today := WorldCalendar.current_day(isolated.calendar)
	isolated.lodging_bonus = {"source_id": standard, "percent": 10, "start_day": today + 2, "expires_day": today + 12}
	check(isolated.cultivation_bonus_percent() == 0 and isolated.cultivation_bonus_days() == 0, "A4 future start_day bonus reports 0% and 0 days")
	check(not MapLoadoutStore.candidate(isolated).error.is_empty(), "future bonus cannot be committed")
	isolated.lodging_bonus = {}
	var meal_id := ""
	for id: String in isolated.records:
		var rec: Dictionary = isolated.records[id]
		if rec.get("category") == "food" and rec.get("food", {}).get("bonus_stat", "") != "":
			meal_id = id
			break
	check(not meal_id.is_empty(), "5-11 found timed food fixture")
	isolated.food_bonus = {"item_id": meal_id, "start_day": today, "expires_day": today + 1}
	iso_status.food_modifiers = MapFood.modifiers(isolated)
	check(not iso_status.food_modifiers.is_empty(), "5-11 timed food buff active before inn stay")
	isolated.spirit_stones = 100
	check(MapInnLodging.stay(isolated, iso_status, config, standard, "").error.is_empty(), "A4 standalone stay succeeds")
	check(iso_status.food_modifiers.is_empty(), "A4 standalone stay clears expired one-day food_modifiers")

	# A5: WorldCalendar.MAX_DAY boundary (MAX_DAY-11 allows standard / rejects premium; MAX_DAY-10 rejects standard).
	var boundary: MapLoadoutState = MapLoadoutStore.candidate(map.loadout).state
	boundary.spirit_stones = 100
	boundary.calendar.elapsed_days = WorldCalendar.MAX_DAY - 11 - int(boundary.calendar.start_day)
	boundary.calendar.erase("last_action")
	check(MapInnLodging.preview(boundary, config, standard).error.is_empty(), "A5 MAX_DAY-11 allows standard room")
	check(MapInnLodging.preview(boundary, config, premium).error == "日期已超出可用范围。", "A5 MAX_DAY-11 rejects premium room")
	var b_before := boundary.snapshot()
	check(not MapInnLodging.stay(boundary, iso_status, config, premium, "").error.is_empty() and boundary.snapshot() == b_before, "A5 MAX_DAY-11 premium stay atomic")
	boundary.calendar.elapsed_days = WorldCalendar.MAX_DAY - 10 - int(boundary.calendar.start_day)
	check(MapInnLodging.preview(boundary, config, standard).error == "日期已超出可用范围。", "A5 MAX_DAY-10 rejects standard room")

	# A3 / A5: Snapshot path and unwritable path reject atomically in UI with coral-red error & preserved room selection.
	var work_path := SaveSlots.working_path()
	var quick_path := SaveSlots.quick_path()
	var quick_abs := ProjectSettings.globalize_path(quick_path)
	check(not FileAccess.file_exists(work_path) and not FileAccess.file_exists(quick_path), "empty isolated checkpoint slots")
	map.loadout.spirit_stones = 15
	map.loadout.changed.emit()
	view.select_room(standard)
	await settle()
	var snap_before: Dictionary = map.loadout.snapshot()
	map.inventory_save_path = quick_path
	await click(view.confirm_button)
	check(map.loadout.snapshot() == snap_before and view.selected_room == standard, "A5 snapshot path rejected atomically with selection kept")
	check(view.message.text.contains("快照") and view.message.get_theme_color("font_color") == MapInnLodgingView.ERROR_COLOR, "A3 snapshot error shows coral-red text")
	map.inventory_save_path = SaveSlots.auto_path.get_base_dir().path_join("missing/5_11_fail.json")
	await click(view.confirm_button)
	check(map.loadout.snapshot() == snap_before and view.message.text.contains("无法保存") and view.message.get_theme_color("font_color") == MapInnLodgingView.ERROR_COLOR, "A3 save failure shows coral-red text atomically")

	# A1 + A3 + B1: Exact-fee 15-stone stay succeeds -> keeps green success notice, disables button with arrow cursor, writes inn_lodging quick save!
	map.player_status.set_resource("hp", 1)
	map.player_status.set_resource("stamina", 1)
	map.inventory_save_path = work_path
	await click(view.confirm_button)
	check(map.loadout.spirit_stones == 0 and map.player_status.resources.hp == map.player_status.maxima.hp and map.player_status.resources.stamina == map.player_status.maxima.stamina, "A1 exact-fee stay deducts stones and restores full resources")
	check(view.message.text == "已歇息一晚，三项状态已恢复。" and view.message.get_theme_color("font_color") == MapInnLodgingView.GREEN, "A1 exact-fee stay preserves green success notice instead of insufficient-stones overwrite")
	check(view.confirm_button.disabled and view.confirm_button.mouse_default_cursor_shape == Control.CURSOR_ARROW, "A3 disabled confirm button switches to arrow cursor")
	check(FileAccess.file_exists(quick_path), "B1 inn stay writes quick save checkpoint")
	var qraw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(quick_path))
	check(qraw.get("save_info", {}).get("checkpoint_reason", "") == "inn_lodging" and int(qraw.get("lodging_bonus", {}).get("percent", 0)) == 10, "B1 quick save records inn_lodging reason and 10% bonus")
	check(int(qraw.get("growth", {}).get("resources", {}).get("hp", -1)) == CultivationGrowth.cents(map.player_status.maxima.hp), "A5 quick save persists recovered growth hp")

	# Switching room now displays insufficient stones in coral-red.
	view.select_room(premium)
	await settle()
	check(view.message.text == "灵石不足，需要30灵石。" and view.message.get_theme_color("font_color") == MapInnLodgingView.ERROR_COLOR, "A3 switching room with 0 stones shows coral-red shortfall")

	# B1 blocked quick-save -> pending_quick retry + B2 active lodging bonus hint & sidebar tooltip + fresh ContentRegistry reload.
	map.loadout.spirit_stones = 100
	map.loadout.changed.emit()
	await settle()
	check(view.message.text == "当前：修为+10%（剩10天），住宿将替换" and view.message.get_theme_color("font_color") == MapInnLodgingView.GOLD, "B2 active 10% lodging bonus shown in default hint")
	check(not view.confirm_button.disabled and view.confirm_button.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "A3 enabled confirm button restores hand cursor")
	var quick_tmp := quick_abs + ".tmp"
	DirAccess.make_dir_recursive_absolute(quick_tmp)
	var playtime := root.get_node_or_null("SavePlaytime")
	if playtime != null: playtime.set_process(false)
	SaveCheckpoints.cancel_pending_quick()
	await click(view.confirm_button)
	check(map.loadout.spirit_stones == 70 and map.loadout.cultivation_bonus_percent() == 20 and map.loadout.cultivation_bonus_days() == 15, "B1 blocked quick-save still commits premium stay")
	check(SaveCheckpoints.pending_quick.get("save_info", {}).get("checkpoint_reason", "") == "inn_lodging", "B1 blocked quick-save queues pending_quick")
	DirAccess.remove_absolute(quick_tmp)
	SaveCheckpoints.retry_pending(6.0, work_path, true)
	check(SaveCheckpoints.pending_quick.is_empty(), "B1 pending_quick retries cleanly once unblocked")
	qraw = JSON.parse_string(FileAccess.get_file_as_string(quick_path))
	check(int(qraw.get("lodging_bonus", {}).get("percent", 0)) == 20, "B1 retried quick save has 20% premium bonus")
	view.select_room(standard)
	await settle()
	check(view.message.text == "当前：修为+20%（剩15天），住宿将替换", "B2 switching to standard room warns current +20% (15 days) will be replaced")
	check(map.inventory_screen.cultivation_bonus_label != null and map.inventory_screen.cultivation_bonus_label.meaning.contains("+20%（剩余15天）"), "B2 sidebar cultivation tooltip shows active lodging remaining days")
	var reg2 := ContentRegistry.new()
	check(reg2.load_base_content(), "A5 fresh reload registry")
	var reloaded: MapLoadoutState = MapLoadoutStore.create_state(reg2, reg2.get_board("base.board.bag")).state
	check(MapLoadoutStore.load_into(reloaded, work_path).is_empty() and reloaded.snapshot() == map.loadout.snapshot(), "A5 fresh registry reload matches committed inn state")
	map.loadout.advance_days(15, "test.5_11.expire")
	map.loadout.changed.emit()
	await settle()
	check(view.message.text == "住宿后时间推进至次日", "B2 expired lodging bonus reverts lodging hint to default")
	check(map.inventory_screen.cultivation_bonus_label.meaning == "修为收益的额外加成，住宿加成也适用于战斗胜利修为。", "B2 expired lodging bonus reverts sidebar tooltip to base text")
