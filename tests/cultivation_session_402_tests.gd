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
	create_timer(30).timeout.connect(func(): quit(2))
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
	var d1 := MapCultivationDialog.new()
	d1.select_mode("balanced")
	d1.select_days(15)
	check(d1.selected_mode == "" and d1.selected_days == 10, "MapCultivationDialog ignores select calls before present")
	d1.free()

	var choice := MapTechniqueChoiceDialog.new()
	choice.present_techniques([], "")
	choice.present_techniques([], "")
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
	check(s.begin(event, "cultivation", 5, 0) and s.bind(state, status, "user://missing-402-dir/fail.json"), "bind fail-save session")
	var dlg := MapCultivationProgressDialog.new()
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
	var persist_calls := 0
	fin.persist_step = func(_next): persist_calls += 1; return ""
	check(fin.begin(event, "cultivation", 5, 0) and fin.bind(state, status, ""), "bind finish-stop session")
	fin.simulation.remaining_payment_cents = 1
	fin.set_paused(false, 0)
	fin.advance(10.0)
	check(fin.simulation.state.is_finished() and persist_calls <= 4, "finished simulation exits advance loop promptly (calls=%d)" % persist_calls)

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
