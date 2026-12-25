extends SceneTree

const EVENT_PATH := "res://data/map_events/qingshihewan_cultivation_n32.json"
const GUIDE := "base.map_item.training_guide_stone"
const METAL_BOOK := "base.cultivation_book.metal_01"

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func run() -> void:
	if preload("res://tests/fixtures/isolated_save.gd").begin().is_empty():
		quit(1)
		return
	create_timer(60).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "registry loads: " + str(registry.errors))
	if not registry.errors.is_empty():
		quit(1)
		return
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EVENT_PATH))
	var status_cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))

	_test_unbound_and_dialog_guards(event)
	await _test_session_fixes(registry, event, status_cfg)
	await _test_map_commits()

	print("CULTIVATION SESSION 402: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_unbound_and_dialog_guards(event: Dictionary) -> void:
	var s := MapCultivationSession.new()
	check(is_zero_approx(s.seconds_until_day_end()), "unbound seconds_until_day_end is 0")
	check(s.daily_cap() == 0, "unbound daily_cap is 0")
	check(s.breakthrough_preview() == "" and not s.breakthrough(), "unbound breakthrough guards")
	check(not s.bind(null, null, "") and not s.error.is_empty(), "bind(null, null) fails with error")

	# status() with missing stage_two or zero interval does not crash.
	var bare := event.duplicate(true)
	bare.erase("stage_two")
	check(s.begin(bare, "cultivation", 5, 0), "begin bare event")
	s.started = true
	s.paused = false
	check(s.status("cultivation") == "", "status guards missing stage_two")
	var zero_iv := event.duplicate(true)
	zero_iv.stage_two.status_interval_days = 0
	check(s.begin(zero_iv, "cultivation", 5, 0), "begin zero interval event")
	s.started = true
	s.paused = false
	check(not s.status("cultivation").is_empty(), "status guards zero interval without division by zero")

	# select_books when started=true and loadout=null must not crash.
	check(s.begin(event, "balanced", 5, 0), "begin balanced unbound")
	s.started = true
	s.set_available_techniques([{"id": METAL_BOOK, "name": "test"}])
	s.selected_ids = [METAL_BOOK]
	check(s.select_books([METAL_BOOK]), "select_books safe when loadout is null")

	# Dialog guards before present() and off-tree.
	# Load UI scripts after SceneTree startup, so the standalone test runner
	# does not retain the entire inventory/dialogue preload graph at shutdown.
	var d1 = load("res://scripts/map/map_cultivation_dialog.gd").new()
	d1.select_mode("balanced")
	d1.select_days(15)
	check(d1.selected_mode == "" and d1.selected_days == 10, "MapCultivationDialog ignores select calls before present")
	d1.free()

	var empty_records: Array[Dictionary] = []
	var choice = load("res://scripts/map/map_technique_choice_dialog.gd").new()
	choice.present_techniques(empty_records, "")
	choice.present_techniques(empty_records, "")
	check(choice.cards.is_empty(), "MapTechniqueChoiceDialog present_techniques safe off-tree")
	choice.free()

	# MapPlayerStatus.apply_growth guards empty / out-of-bounds growth.
	var status := MapPlayerStatus.new()
	status.apply_growth({})
	status.apply_growth({"realm": 99, "layer": 0})
	check(status.cultivation_rank_id == "", "apply_growth ignores empty/invalid growth safely")

func _test_session_fixes(registry: ContentRegistry, event: Dictionary, status_cfg: Dictionary) -> void:
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(made.error.is_empty(), "create MapLoadoutState")
	if not made.error.is_empty(): return
	var state: MapLoadoutState = made.state
	var status := MapPlayerStatus.new()
	check(status.configure(registry, status_cfg).is_empty(), "configure MapPlayerStatus")
	check(MapLoadoutStore.load_into(state, "").is_empty(), "init default growth")

	# Prepare qi_refining state with guide stone and admitted primary book.
	var raw := state.snapshot()
	raw.board_id = "base.board.bag"
	raw.growth = CultivationGrowth.initial(1)
	raw.growth.resources = {"hp": 10000, "stamina": 8000, "spirit": 10000}
	raw.growth.roots = ["metal"]
	raw.owned_units = {
		"test.guide": GUIDE,
		"test.book": METAL_BOOK,
	}
	raw.placements = [{"instance_id": "test.guide", "item_id": GUIDE, "cell": [0, 0], "unit_ids": ["test.guide"]}]
	raw.unit_enhancements = {}
	raw.learning = {"version": 1, "learned": {METAL_BOOK: {"level": 0, "admitted": true, "branches": {}}}, "practice": {}, "primary_book_id": METAL_BOOK}
	var restore_err := state.restore(raw)
	check(restore_err.is_empty(), "restore 402 fixture: " + restore_err)
	status.apply_growth(state.growth)
	status.apply_board(state.board)

	for mode in ["technique", "cultivation", "empty", "breakthrough"]:
		var fixture := raw.duplicate(true)
		if mode=="empty": fixture.placements = []
		check(state.restore(fixture).is_empty(), "fresh practice fixture "+mode)
		status.apply_growth(state.growth)
		status.apply_board(state.board)
		var session := MapCultivationSession.new()
		session.direct_resource_cultivation = mode=="breakthrough"
		check(session.begin(event,"technique" if mode=="technique" else "cultivation",5,0) and session.bind(state,status,""), "practice mode "+mode)
		session.set_paused(false,0)
		session.advance(3.0,true)
		check(session.error.is_empty() and state.growth.day_usec>0, "practice ran "+mode)
		if mode=="technique": check(session.gains.get(METAL_BOOK,0)>0 and session.cultivation_gain==0, "book-only credit")
		check(state.narrative.flags.get(MapCultivationSession.STARTED_FLAG,false)==(mode in ["technique","cultivation"]), "only credited ordinary practice counts "+mode)
		check(not state.narrative.flags.get("base.story.luhuaizhen.knows_cultivation",false) and not state.narrative.flags.get("base.story.xieyunshu.knows_cultivation",false),"practice does not inform either NPC")
	check(state.restore(raw).is_empty(), "reset practice fixture")
	status.apply_growth(state.growth)
	status.apply_board(state.board)

	# 1. bind() failure in balanced mode with eligible primary book must NOT wipe session.error.
	var saved_stones := state.spirit_stones
	state.spirit_stones = -1
	var fail_bind := MapCultivationSession.new()
	check(fail_bind.begin(event, "balanced", 5, 0), "begin balanced for bind error test")
	var ok := fail_bind.bind(state, status, "")
	check(not ok and not fail_bind.error.is_empty(), "bind failure preserves error even with eligible primary: " + fail_bind.error)
	state.spirit_stones = saved_stones

	# 2. Failed save emits changed and updates MapCultivationProgressDialog immediately.
	var s := MapCultivationSession.new()
	check(s.begin(event, "cultivation", 5, 0) and s.bind(state, status, MapLoadoutStore.SaveSlots.auto_path.get_base_dir().path_join("missing/fail.json")), "bind fail-save session")
	var dlg = load("res://scripts/map/map_cultivation_progress_dialog.gd").new()
	root.add_child(dlg)
	dlg.present(s)
	var changes := [0]
	s.changed.connect(func(): changes[0] += 1)
	s.set_paused(false, 0)
	changes[0] = 0
	s.advance(3.0)
	check(changes[0] > 0 and s.paused and not s.error.is_empty(), "failed commit emits changed and pauses with error")
	check(dlg.heading.text == "修炼暂停" and dlg.cultivation_status.text == s.error, "progress dialog reflects failed commit immediately")

	# 3. _exit_tree() disconnects session.changed cleanly.
	check(s.changed.is_connected(dlg.refresh), "dialog connected to session.changed")
	root.remove_child(dlg)
	check(not s.changed.is_connected(dlg.refresh), "dialog disconnects session.changed on _exit_tree")
	dlg.free()

	# 4. Sub-microsecond midnight boundary with calendar_day_seconds=10.0 never hangs and crosses cleanly.
	var edge_raw := raw.duplicate(true)
	edge_raw.growth.day_usec = 59999999
	check(state.restore(edge_raw).is_empty(), "restore sub-usec midnight fixture")
	status.apply_growth(state.growth)
	var edge := MapCultivationSession.new()
	edge.calendar_day_seconds = 10.0
	check(edge.begin(event, "cultivation", 5, 0) and edge.bind(state, status, ""), "bind midnight edge session")
	edge.set_paused(false, 0)
	var t0 := Time.get_ticks_msec()
	edge.advance(1.0)
	var elapsed_ms := Time.get_ticks_msec() - t0
	check(edge.error.is_empty() and edge.elapsed_days == 1 and elapsed_ms < 2000, "sub-usec midnight crosses cleanly without spinning (%dms)" % elapsed_ms)

	# 5. Finished training simulation stops advance loop early without extra saves.
	check(state.restore(raw).is_empty(), "restore fixture for finish early-stop")
	status.apply_growth(state.growth)
	var fin := MapCultivationSession.new()
	fin.direct_resource_cultivation = true
	fin.enforce_daily_cap = false
	var persist_calls := [0]
	fin.persist_step = func(_next): persist_calls[0] += 1; return ""
	check(fin.begin(event, "cultivation", 5, 0) and fin.bind(state, status, ""), "bind finish-stop session")
	fin.simulation.remaining_payment_cents = 1
	fin.set_paused(false, 0)
	fin.advance(10.0)
	check(fin.simulation.state.is_finished() and persist_calls[0] == 3, "finished simulation exits advance loop promptly (calls=%d)" % persist_calls[0])

	# 6. Board switch during cultivation inventory adjustment refreshes t01 equipment cleanly.
	check(state.restore(raw).is_empty(), "restore fixture for board switch")
	status.apply_growth(state.growth)
	status.apply_board(state.board)
	var bswitch := MapCultivationSession.new()
	check(bswitch.begin(event, "cultivation", 5, 0) and bswitch.bind(state, status, ""), "bind board-switch session")
	bswitch.suspend("inventory", true, 0)
	var qi_board_id := ""
	for id: String in state.records:
		if state.records[id].get("category") == "board" and state.records[id].get("board_layout", "") != state.board.id and state.records[id].get("required_cultivation", "") == "base.cultivation.qi_refining":
			qi_board_id = id
			break
	if not qi_board_id.is_empty():
		var b_raw := state.snapshot()
		b_raw.owned_units["test.board.switch"] = qi_board_id
		check(state.restore(b_raw).is_empty(), "grant qi board")
		var select_err := state.select_board(qi_board_id)
		check(select_err.is_empty(), "select new board during cultivation adjustment: " + select_err)
		status.apply_board(state.board)
		bswitch.suspend("inventory", false, 0)
		var member: PartyMemberState = bswitch.simulation.state.teams[0][0]
		check(member.board.id == state.board.id and bswitch.simulation.configuration_error.is_empty(), "board switch refreshed simulation member board and t01 cleanly")
	await process_frame

const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const WATER_BOOK := "base.cultivation_book.water_02"

func _disk_time(path: String) -> int:
	if not FileAccess.file_exists(path): return -1
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	return int(saved.growth.day_usec)

func _block_write(path: String, block: bool) -> void:
	var temp := ProjectSettings.globalize_path(path + ".tmp")
	var result := DirAccess.make_dir_absolute(temp) if block else DirAccess.remove_absolute(temp)
	check(result == OK, "toggle isolated working-file fault")

func _start_site(map, raw: Dictionary, both := false) -> MapCultivationSession:
	var issue: String = map.loadout.restore(raw)
	check(issue.is_empty(), "restore fresh map fixture: " + issue)
	var point: String = map.event_registry.events["base.map_event.qingshihewan.cultivation_n32"].point_id
	map.travel.current_node_id = point
	check(map._start_registered_event(point, "arrival", true), "N32 opens from map")
	map._request_cultivation("balanced", 5)
	if both: check(map.cultivation_session.select_books([METAL_BOOK, WATER_BOOK]), "prepare two books for last day")
	map._toggle_cultivation_pause()
	return map.cultivation_session

func _test_map_commits() -> void:
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.defer_optional_views = true
	map.defer_map_music = true
	map.inventory_save_path = ""
	root.add_child(map)
	map.set_process(false)
	for i in 4: await process_frame
	check(map.startup_error.is_empty(), "map starts: " + map.startup_error)
	if not map.startup_error.is_empty():
		map.queue_free()
		return
	check(Slots.auto_path.get_base_dir() == MapLoadoutStore.GameSaveSession.index_path.get_base_dir() and Slots.auto_path != Slots.AUTO_PATH, "working files and resume index use isolated test slots")
	var path := Slots.working_path()
	var quick := Slots.quick_path()
	map.inventory_save_path = path
	var state: MapLoadoutState = map.loadout
	var raw := state.snapshot()
	raw.narrative.flags[RiverQuest.CULTIVATION_UNLOCKED_FLAG] = true
	raw.board_id = "base.board.bag"
	raw.growth = CultivationGrowth.initial(1)
	raw.growth.resources = {"hp":10000, "stamina":8000, "spirit":10000}
	raw.growth.roots = ["metal", "water"]
	raw.owned_units = {"guide":GUIDE, "metal":METAL_BOOK, "water":WATER_BOOK}
	raw.placements = [{"instance_id":"guide", "item_id":GUIDE, "cell":[0,0]}]
	raw.unit_enhancements = {}
	raw.learning = {"version":1, "learned":{}, "practice":{}, "primary_book_id":METAL_BOOK}
	for id in [METAL_BOOK, WATER_BOOK]:
		raw.learning.learned[id] = {"level":0, "admitted":true, "branches":{}}

	# Failed third second contains a real payment. Resume must not run that second twice.
	var s := _start_site(map, raw)
	var panel = map.cultivation_progress_dialog
	var payments := []
	s.presentation_events.connect(func(events):
		for entry in events:
			if entry.kind == "cultivation_gained": payments.append(entry.at_usec))
	s.advance(0.50)
	check(not state.narrative.flags.get(MapCultivationSession.STARTED_FLAG,false), "no credit before the first payment")
	var committed := state.snapshot()
	var digest := FileAccess.get_sha256(path)
	_block_write(path, true)
	s.advance(0.25)
	check(s.paused and not s.error.is_empty() and payments.is_empty(), "failed payment stays unpublished")
	map._toggle_cultivation_pause()
	check(s.paused and state.snapshot() == committed and FileAccess.get_sha256(path) == digest, "failed retry preserves disk and memory")
	_block_write(path, false)
	map._toggle_cultivation_pause()
	check(not s.paused and s.error.is_empty() and _disk_time(path) == 3000000, "retry commits the pending second")
	s.advance(0.75)
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(state.narrative.flags.get(MapCultivationSession.STARTED_FLAG,false) and disk.narrative.flags.get(MapCultivationSession.STARTED_FLAG,false), "retry commits the practice fact with actual progress")
	check(payments == [3000000,6000000] and s.simulation.state.time_usec == 6000000, "cooldown and events survive retry")
	check(state.growth.resources.stamina == 7600 and state.growth.budget == 40 and s.cultivation_gain == 24 and s.gains[METAL_BOOK] == 24, "two charges, two balanced awards")
	check(map._saved_loadout_revision == state.revision, "map observes ordinary working-file revision")
	# First inventory open can initialize shortcuts. Check a subsequent no-op separately.
	map._open_cultivation_inventory()
	map.set_inventory_open(false)
	s.advance(0.50)
	var backup := FileAccess.get_sha256(path + ".bak")
	_block_write(path, true)
	map._open_cultivation_inventory()
	map.set_inventory_open(false)
	check(not map.is_inventory_open() and panel.visible and s.suspensions.is_empty(), "unchanged adjustment closes without a write")
	_block_write(path, false)
	check(backup == FileAccess.get_sha256(path + ".bak") and _disk_time(path + ".bak") == 7000000, "previous backup remains distinct")

	# Every exit route must stop before hiding the error or releasing the map.
	s.advance(0.10)
	_block_write(path, true)
	map._open_cultivation_techniques()
	check(not panel.technique_choice.visible and panel.visible and s.suspensions.is_empty(), "failed tail blocks book picker")
	map._open_cultivation_inventory()
	check(not map.is_inventory_open() and panel.visible and s.suspensions.is_empty(), "failed tail blocks board")
	map._close_cultivation()
	check(map.event_state.phase == "cultivation" and s.active and s.paused and map.travel.paused and panel.visible and panel.cultivation_status.text == s.error, "failed tail retains map lock and visible message")
	check(_disk_time(path) == 8000000 and not FileAccess.file_exists(quick), "tail not prematurely committed")
	_block_write(path, false)
	map._close_cultivation()
	check(not s.active and not panel.visible and not map.travel.paused and map.event_state.phase.is_empty(), "finish succeeds on retry")
	check(_disk_time(path) == 8400000 and _disk_time(quick) == 8400000, "working and quick both include exactly one tail")

	s = _start_site(map, raw)
	s.advance(0.75)
	map._open_cultivation_techniques()
	var none: Array[String] = []
	map._confirm_cultivation_books(none)
	map._toggle_cultivation_pause()
	check(s.paused and s.waiting_for_books and s.error.is_empty() and panel.technique_status.text.contains("请先选择"), "validation hint separate from failed save")
	map._close_cultivation()
	check(_disk_time(quick) == 3000000 and _disk_time(path) == 3000000, "hint never blocks completion checkpoint")

	# Reach a real midnight from saved partial time. The last payment still belongs to today.
	raw.growth.day_usec = 57000000
	s = _start_site(map, raw)
	s.advance(0.25)
	map._open_cultivation_techniques()
	var water: Array[String] = [WATER_BOOK]
	map._confirm_cultivation_books(water)
	s.view_next_book()
	check(s.selected_technique_id == METAL_BOOK and s.pending_ids == water and panel.technique_slot_caption.text.contains("次日"), "today remains on screen with tomorrow marked")
	s.advance(0.25)
	_block_write(path, true)
	s.advance(0.25)
	check(s.paused and s.elapsed_days == 0 and s.selected_technique_id == METAL_BOOK and s.gains.is_empty(), "failure at midnight keeps today's selection")
	_block_write(path, false)
	map._toggle_cultivation_pause()
	check(s.elapsed_days == 1 and s.selected_technique_id == WATER_BOOK and s.pending_ids.is_empty() and s.gains[METAL_BOOK] == 12 and not s.gains.has(WATER_BOOK), "midnight commits before display switches")
	s.advance(0.75)
	check(s.gains[WATER_BOOK] == 12 and s.displayed_gain() == 0.12, "tomorrow's first payment displayed")
	map._close_cultivation()

	# Position this short fixture on the last scheduled day. No replacement after completion.
	s = _start_site(map, raw, true)
	s.elapsed_days = 4
	s.advance(0.25)
	check(not s.select_books(water) and s.pending_ids.is_empty(), "no misleading switch scheduled beyond the final day")
	check(panel.day_label.text == "4.9/5天" and not panel.pause_button.disabled, "last seconds never round up to completion")
	s.advance(0.50)
	check(panel.day_label.text == "5/5天" and panel.pause_button.disabled and panel.technique_slot.disabled and panel.board_button.disabled, "full duration freezes controls")
	map._open_cultivation_techniques()
	check(not panel.technique_choice.visible and not s.select_books(water), "full duration blocks reopening and direct changes")
	s.view_next_book()
	check(s.selected_technique_id == WATER_BOOK and s.displayed_gain() == 0.12 and s.gains[METAL_BOOK] == 12, "completed gains still rotate")
	map._close_cultivation()

	# A changed listener can make an independent edit before restore returns.
	raw.growth.day_usec = 0
	s = _start_site(map, raw)
	state.changed.connect(func(): state.revision += 1, CONNECT_ONE_SHOT)
	s.advance(0.25)
	check(map._saved_loadout_revision != state.revision, "a newer change stays dirty after step_saved")
	check(map._save_loadout().is_empty() and map._saved_loadout_revision == state.revision, "newer revision still saves normally")
	_block_write(path, true)
	s.advance(0.25)
	_block_write(path, false)
	state.spirit_stones += 1
	state.revision += 1
	var newer := state.snapshot()
	map._toggle_cultivation_pause()
	check(s.paused and state.snapshot() == newer and _disk_time(path) == 1000000, "stale retry never overwrites newer edits")
	map._close_cultivation()
	check(not s.active and not panel.visible, "rejected stale step cannot trap player")
	map.queue_free()
	for i in 3: await process_frame
