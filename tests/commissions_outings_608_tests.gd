extends SceneTree
## 6-08 regression tests: dual-commission cross-month / input / error style (A1),
## task detail & clinic scroll safe free (A2), mountain side controller guards (A3),
## quest tracker ignore_time_scale tween (A4), and battle return near MAX_DAY (B1).

const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")
const OUT := "res://artifacts/review-class6-08-fix/test-run/"
const STREET_POINT := "base.map.quyu.qingshizhen.point.n37"
const CLINIC_POINT := "base.map.quyu.qingshizhen.point.n32"
const OTHER_POINT := "base.map.quyu.qingshizhen.point.n17"

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func settle(frames := 4) -> void:
	for i in frames:
		await process_frame

func capture_1080p(filename: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await settle(6)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OUT + filename) == OK, "capture 1080p: " + filename)

func seed_commissions_fixture(state: MapLoadoutState) -> Dictionary:
	var raw := state.snapshot()
	raw.growth = CultivationGrowth.initial(1)
	for goal: Dictionary in QuestState.definition.objectives:
		raw.quests[QuestState.ID].counts[goal.id] = goal.required
	raw.quests[QuestState.ID].story = QuestStory.migrated({"counts": raw.quests[QuestState.ID].counts})
	raw.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	raw.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	raw.quests[MerchantRoadQuest.ID] = {"accepted_at":1,"updated_at":1,"accepted_location":RiverQuest.TOWN,"stage":"completed","active":"","line":0,"location":{},"reward_pending":false,"town_talk_done":true}
	raw.quests[RiverBountyQuest.ID] = RiverBountyQuest.initial()
	raw.quests[Patrol.ID] = Patrol.initial()
	raw.map_location = Patrol.board().duplicate(true)
	return raw

func test_a1_and_a4_commissions_and_tracker() -> void:
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.arrival_point_id = STREET_POINT
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "town boots for 6-08: " + map.startup_error)
	if not map.startup_error.is_empty(): return

	var save_path := OUT + "town_608.json"
	var base := seed_commissions_fixture(map.loadout)
	check(map.loadout.restore(base).is_empty(), "restore dual-commission fixture")
	map.inventory_save_path = save_path
	check(MapLoadoutStore.save(map.loadout, save_path).is_empty(), "save initial fixture")
	var ctrl = map.river_bounty_controller

	# A1a: Stale Month-0 active patrol MUST NOT hijack Month-1 dual-commission menu
	var month0 := Patrol.month(map.loadout)
	check(Patrol.command(map.loadout, save_path, "begin", "notice").is_empty(), "A1a: begin Month-0 patrol notice")
	check(Patrol.story(map.loadout).active == "notice" and Patrol.story(map.loadout).cycle == month0, "A1a: Month-0 active patrol staged")
	# Simulate live calendar advance across month boundary WITHOUT restore()
	check(map.loadout.advance_days(30, "test.608.cross_month").is_empty(), "A1a: advance into Month 1 on live map")
	check(Patrol.month(map.loadout) == month0 + 1 and Patrol.story(map.loadout).active == "notice", "A1a: stale Month-0 active still in memory before restore")
	check(ctrl.try_arrival(STREET_POINT, false), "A1a: arrival at N37 triggers controller")
	check(ctrl.notice_choices.visible and ctrl.notice_choices.get_child_count() == 3, "A1a: stale Month-0 patrol does not hijack dual-commission menu")
	check(map.event_state.phase == "dialogue_paused", "A1c: dual-commission menu uses dialogue_paused phase")

	# A1c: Non-navigation key is consumed while notice_choices is visible; Right-Click leaves board cleanly
	var key_m := InputEventKey.new()
	key_m.pressed = true
	key_m.keycode = KEY_M
	check(ctrl.handle_choice_input(key_m), "A1c: non-nav key consumed while notice_choices visible")
	check(ctrl.notice_choices.visible, "A1c: non-nav key leaves menu open")

	# A1b + A1c: Right-Click triggers leave_board() which explicitly syncs month and defers both cleanly
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	rmb.pressed = true
	check(ctrl.handle_choice_input(rmb), "A1c: right-click consumed by notice_choices")
	check(not ctrl.notice_choices.visible and not map.event_state.is_active(), "A1c: right-click closes menu")
	check(RiverBountyQuest.story(map.loadout).notice_deferred, "A1b: bounty deferred on right-click leave")
	check(Patrol.story(map.loadout).notice_deferred and Patrol.story(map.loadout).cycle == month0 + 1, "A1b: patrol synced to Month 1 and deferred")
	var reload_check := MapLoadoutStore.candidate(map.loadout)
	check(reload_check.error.is_empty(), "A1b: cross-month leave_board state validates cleanly")

	# A1d: inline offer feedback uses warm coral 17px style on save error, and clears on success
	check(map.loadout.restore(base).is_empty(), "reset fixture for A1d")
	check(MapLoadoutStore.save(map.loadout, save_path).is_empty(), "save reset fixture")
	check(ctrl.try_arrival(STREET_POINT, false) and ctrl.notice_choices.visible, "A1d: reopen dual menu")
	ctrl.select_notice(0) # RiverBountyQuest
	while not RiverBountyQuest.story(map.loadout).choice_pending:
		map._advance_dialogue()
	check(ctrl.choices.visible, "A1d: two inline offer buttons visible")
	map.inventory_save_path = OUT + "missing/blocked_save.json"
	ctrl.choose(true)
	check(ctrl.choices.visible and not ctrl.choice_error.text.is_empty(), "A1d: failed save shows error")
	check(ctrl.choice_error.get_theme_color("font_color") == Color("ffb9a8"), "A1d: offer row error uses coral #ffb9a8")
	check(ctrl.choice_error.get_theme_font_size("font_size") == 17, "A1d: offer row error uses 17px font")
	await capture_1080p("a1d_commission_choice_error_1080p.png")
	map.inventory_save_path = save_path
	ctrl.choose(true)
	check(not ctrl.choices.visible and not ctrl.choice_error.visible and ctrl.choice_error.text.is_empty(), "A1d: accept hides both buttons and clears inline errors")
	while not RiverBountyQuest.story(map.loadout).active.is_empty():
		map._advance_dialogue()

	# A1d: Patrol reward_dialog binds card.loadout and mouse_filter
	check(Patrol.command(map.loadout, save_path, "begin", "notice").is_empty(), "A1d: start patrol notice")
	check(Patrol.command(map.loadout, save_path, "advance").is_empty(), "A1d: advance patrol notice")
	check(Patrol.command(map.loadout, save_path, "choose_yes").is_empty(), "A1d: accept patrol")
	check(Patrol.command(map.loadout, save_path, "advance").is_empty(), "A1d: finish patrol accepting")
	for i in 3:
		Patrol.record_victory(map.loadout, Patrol.data.eligible_events[i].event_id)
	check(MapLoadoutStore.save(map.loadout, save_path).is_empty(), "save 3 patrol victories")
	check(ctrl.try_arrival(STREET_POINT, false), "open patrol delivery")
	while not Patrol.story(map.loadout).reward_pending:
		map._advance_dialogue()
	check(map.reward_dialog.visible and map.reward_dialog.card != null, "A1d: patrol reward dialog open")
	check(map.reward_dialog.card.loadout == map.loadout and map.reward_dialog.card.mouse_filter == Control.MOUSE_FILTER_STOP, "A1d: patrol reward card bound to loadout")
	await capture_1080p("a1d_patrol_reward_1080p.png")
	map._accept_reward()
	check(not map.event_state.is_active(), "patrol reward settled")

	# A3a & A3b: MountainSideController deferral rendering & clinic_notice point check
	var outing_snap: Dictionary = map.loadout.snapshot()
	outing_snap.narrative.identity = {"surname": "林", "given_name": "溪", "full_name": "林溪", "gender": "female"}
	outing_snap.quests[HomecomingQuest.ID].accepted_location = HomecomingQuest.data.shop.map_id
	outing_snap.quests[HomecomingQuest.ID].letter_received = true
	outing_snap.quests[HomecomingQuest.ID].home_reunited = true
	outing_snap.quests[QinglanDepartureQuest.ID].accepted_location = QinglanDepartureQuest.data.accepted_location
	outing_snap.quests[QinglanDepartureQuest.ID].done = ["mother", "pharmacy", "clinic", "outpost"]
	outing_snap.quests[QinglanDepartureQuest.ID].token_received = true
	outing_snap.quests[MountainSideQuests.QINGHE] = MountainSideQuests.initial()
	outing_snap.quests[MountainSideQuests.QINGHE].accepted_location = MountainSideQuests.data.quests[MountainSideQuests.QINGHE].accepted_location
	outing_snap.quests[MountainSideQuests.QINGHE].outing_started = true
	outing_snap.quests[MountainSideQuests.QINGHE].done = ["invite"]
	outing_snap.map_location = {"map_id": RiverQuest.TOWN, "point_id": CLINIC_POINT}
	check(map.loadout.restore(outing_snap).is_empty(), "A3b: restore QINGHE outing_away fixture")
	var mctrl = map.mountain_side_controller
	# Even with map_location pointing at CLINIC_POINT, passing OTHER_POINT must NOT trigger clinic_notice!
	check(not mctrl.try_outing_arrival(OTHER_POINT, true), "A3b: non-clinic point does not falsely trigger clinic_notice")
	check(not mctrl.clinic_notice and not map.event_state.is_active(), "A3b: clinic_notice stays false on non-clinic point")
	# Passing actual CLINIC_POINT triggers clinic_notice even if map_location is elsewhere
	map.loadout.map_location = {"map_id": RiverQuest.TOWN, "point_id": OTHER_POINT}
	check(mctrl.try_outing_arrival(CLINIC_POINT, true), "A3b: actual clinic point triggers clinic_notice on click")
	check(mctrl.clinic_notice and map.event_state.is_active(), "A3b: clinic_notice active")
	mctrl.finish()

	# A3d: display_entry location fallback safe for all known maps
	var q_entry := MountainSideQuests.display_entry(map.loadout, QuestTracking.presentation.display_entries.filter(func(e): return e.id == MountainSideQuests.QINGHE)[0])
	check(q_entry.location.name == "青石镇", "A3d: display_entry resolves map name cleanly")

	# A4: Quest tracker visibility tween ignores Engine.time_scale
	map.dialogue.hide()
	map.activate_location()
	var tracker_ctrl = map.quest_tracker_controller
	check(tracker_ctrl.available(), "A4: tracker controller available on idle map")
	var want_shown: bool = not map.loadout.quest_tracking.shown
	Engine.time_scale = 0.05
	await process_frame
	var t0 := Time.get_ticks_msec()
	tracker_ctrl.set_shown(want_shown)
	if tracker_ctrl._reveal_tween != null and tracker_ctrl._reveal_tween.is_running():
		await tracker_ctrl._reveal_tween.finished
	var dt_ms := Time.get_ticks_msec() - t0
	Engine.time_scale = 1.0
	check(dt_ms < 1500 and tracker_ctrl.tracker.visible == want_shown and is_equal_approx(tracker_ctrl.tracker.modulate.a, 1.0 if want_shown else 0.0), "A4: tracker reveal tween finishes despite low Engine.time_scale (dt=%dms vis=%s alpha=%.3f)" % [dt_ms, str(tracker_ctrl.tracker.visible), tracker_ctrl.tracker.modulate.a])

	# A2: MapTaskDetailBody & MapClinicDialog freed before deferred process_frame produce zero engine errors
	var detail_body := preload("res://scripts/map/map_task_detail_body.gd").new()
	root.add_child(detail_body)
	detail_body.show_entry(q_entry)
	detail_body.free()
	var clinic_dlg := MapClinicDialog.new()
	root.add_child(clinic_dlg)
	clinic_dlg._scroll_to_latest(clinic_dlg._render_version, 0)
	clinic_dlg.free()
	await settle(3)
	# A2: freeing MapTaskDetailBody & MapClinicDialog with pending scroll produces zero engine errors (engine errors fail the runner).

	map.deactivate_location()
	map.queue_free()
	await settle()

func test_b1_battle_return_near_max_day() -> void:
	var reg := ContentRegistry.new()
	check(reg.load_base_content(), "B1: registry loads")
	var created := MapLoadoutStore.create_state(reg, reg.get_board("base.board.bag"))
	check(created.error.is_empty(), "B1: create state")
	var s: MapLoadoutState = created.state
	check(MapLoadoutStore.load_into(s, "").is_empty(), "B1: init state")
	var snap := s.snapshot()
	snap.calendar.elapsed_days = WorldCalendar.MAX_DAY - int(snap.calendar.start_day) - 3
	check(s.restore(snap).is_empty(), "B1: restore near MAX_DAY fixture")
	var battle_save := OUT + "b1_max_day.json"
	check(MapLoadoutStore.save(s, battle_save).is_empty(), "B1: save near MAX_DAY fixture")

	var status := MapPlayerStatus.new()
	check(status.configure(s.registry, {"character_id": "base.character.chen_yu", "cultivation_progress": 0, "cultivation_required": 500, "age": 15, "lifespan": 80, "spirit_stones": 0, "experience": 0}).is_empty(), "B1: configure status")
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = battle_save
	game.player_snapshot = status.battle_snapshot()
	game.enemy_id = "base.enemy.chisong_liaozhu"
	root.add_child(game)
	game.set_process(false)
	check(game.startup_error.is_empty(), "B1: battle startup: " + game.startup_error)
	if not game.startup_error.is_empty():
		game.queue_free()
		return

	var ev_reg := MapEventRegistry.new()
	var cliff_raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshihewan_cliff_encounter.json"))
	check(ev_reg.configure([cliff_raw], [cliff_raw.point_id]).is_empty(), "B1: configure cliff encounter event")
	var ev_state := MapEventState.new(ev_reg, {}, {})
	check(ev_state.try_start(cliff_raw.point_id, cliff_raw.point_id, true, "click"), "B1: start cliff encounter")

	var flow = load("res://scripts/map/map_battle_return.gd").new()
	flow.manager = game
	flow.player_status = status
	flow.events = ev_state
	flow.event_id = cliff_raw.id
	flow.point_id = cliff_raw.point_id
	flow.save_path = battle_save
	game.add_child(flow)
	game.start_battle()
	game.simulation._finish("victory", 10_000_000)
	flow._record_result()
	check(flow.reward_error.is_empty(), "B1: victory near MAX_DAY settles without calendar overflow error: " + flow.reward_error)
	check(int(game._durable_snapshot.encounter_cooldowns.get(cliff_raw.id, -1)) == WorldCalendar.MAX_DAY + 17, "B1: full 20-day cooldown from MAX_DAY minus three")
	var reloaded := MapLoadoutStore.candidate(s)
	check(reloaded.error.is_empty() and MapLoadoutStore.load_into(reloaded.state, battle_save).is_empty(), "B1: saved MAX_DAY battle settlement reloads cleanly")
	check(int(reloaded.state.encounter_cooldowns.get(cliff_raw.id, -1)) == WorldCalendar.MAX_DAY + 17, "B1: full cooldown retained after reload")

	var last := reloaded.state.snapshot() as Dictionary
	last.calendar.elapsed_days += 3
	last.encounter_cooldowns[cliff_raw.id] = WorldCalendar.MAX_DAY + 20
	check(s.restore(JSON.parse_string(JSON.stringify(last))).is_empty(), "last day's full deadline loads")
	check(s.encounter_cooldowns[cliff_raw.id] is int and WorldCalendar.current_day(s.calendar) == WorldCalendar.MAX_DAY, "integer deadline, unchanged calendar limit")
	var before := s.snapshot()
	last.encounter_cooldowns[cliff_raw.id] += 1
	check(not s.restore(last).is_empty() and s.snapshot() == before, "one day beyond legal window rejected atomically")
	last.encounter_cooldowns[cliff_raw.id] = WorldCalendar.MAX_DAY
	check(s.restore(last).is_empty() and s.encounter_cooldowns[cliff_raw.id] == WorldCalendar.MAX_DAY, "old capped deadline remains unchanged")
	var old_id := "base.map_event.qingshihewan.cliff_encounter"
	var migrated := MapRespawnRules.migrate(0, WorldCalendar.MAX_DAY - 15, {old_id:WorldCalendar.MAX_DAY}, {})
	check(migrated.error.is_empty() and migrated.encounters[old_id] == WorldCalendar.MAX_DAY + 5, "legacy 15-day cooldown upgrades to full 20 days")
	game.queue_free()
	await settle()

func run() -> void:
	preload("res://tests/fixtures/legacy_patrol.gd").enable()
	create_timer(90, true, false, true).timeout.connect(func():
		push_error("TIMEOUT")
		quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path = OUT + "session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false, "dialogue_speed": "instant", "dialogue_auto": false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)

	await test_a1_and_a4_commissions_and_tracker()
	await test_b1_battle_return_near_max_day()

	print("COMMISSIONS & OUTINGS 6-08: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
