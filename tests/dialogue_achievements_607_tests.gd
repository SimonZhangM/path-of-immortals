extends SceneTree
## 6-07 regression tests: dialogue runtime (A1a/b/c), ancient tree achievements (A2a/b),
## Tudimiao mutual aid receipt & chronicle guards (A3/A4), and 7-peak view invariants (B3).

const Achievements = preload("res://scripts/core/game_achievements.gd")
const Aid = preload("res://scripts/map/tudimiao_mutual_aid.gd")
const ChroniclePage = preload("res://scripts/map/map_chronicle_page.gd")
const OUT := "res://artifacts/review-class6-07-fix/test-run/"
const GUSHU_POINT := "base.map.quyu.qingshizhen.point.n11"
const TUDIMIAO_POINT := "base.map.quyu.qingshizhen.point.n27"

const PEAKS := {
	"changqingfeng": "n22",
	"yunlanfeng": "n15",
	"bilanfeng": "n23",
	"liuyunfeng": "n13",
	"baicaofeng": "n27",
	"yunzhuanfeng": "n21",
	"lingqifeng": "n10",
}

var checks := 0
var failures := 0
var registry := ContentRegistry.new()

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

func fresh_state() -> MapLoadoutState:
	var reg := ContentRegistry.new()
	check(reg.load_base_content(), "fresh registry loads")
	var created := MapLoadoutStore.create_state(reg, reg.get_board("base.board.bag"))
	check(created.error.is_empty(), "create state: " + created.error)
	var s: MapLoadoutState = created.state
	check(MapLoadoutStore.load_into(s, "").is_empty(), "initialize state")
	s.is_test_save = false
	s.growth = CultivationGrowth.initial(1)
	s.achievements = Achievements.initial()
	return s

func build_fixture_library() -> NpcDialogueLibrary:
	var raw := {
		"id": "base.npc.test_607",
		"name": "测试人物",
		"portrait": "res://assets/ui-portrait-npc-suqinghe.webp",
		"portrait_frame": "res://assets/UI-portrait-putongren.webp",
		"welcome": "base.dialogue.test607.welcome",
		"address_rules": [
			{"text": "师兄", "requires_calendar_years_since": {"milestone": "base.story.test607.enroll", "min": 1}},
			{"text": "小友"}
		],
		"topics": [
			{"id": "talk", "label": "闲谈", "initial": ["base.dialogue.test607.talk.01"], "story": ["base.dialogue.test607.talk.year"], "revisits": []},
			{"id": "extra1", "label": "近况", "initial": ["base.dialogue.test607.extra1.01"], "story": [], "revisits": []},
			{"id": "extra2", "label": "传闻", "initial": ["base.dialogue.test607.extra2.01"], "story": [], "revisits": []}
		],
		"segments": {
			"base.dialogue.test607.welcome": {
				"topic": "welcome",
				"label": "初见",
				"retire_flags": ["base.story.test607.skip_welcome"],
				"lines": [
					{"speaker": "npc", "text": "{npc.address}你好。"},
					{"speaker": "npc", "text": "再次问候{npc.address}。"}
				]
			},
			"base.dialogue.test607.talk.01": {
				"topic": "talk",
				"label": "闲谈",
				"lines": [
					{"speaker": "npc", "text": "{npc.address}近来可好？"},
					{"speaker": "player", "text": "尚可。"}
				]
			},
			"base.dialogue.test607.talk.year": {
				"topic": "talk",
				"label": "一年之约",
				"requires_calendar_years_since": {"milestone": "base.story.test607.enroll", "min": 1},
				"lines": [
					{"speaker": "npc", "text": "转眼一年了，{npc.address}。"}
				]
			},
			"base.dialogue.test607.extra1.01": {
				"topic": "extra1",
				"label": "近况",
				"lines": [{"speaker": "npc", "text": "一切如常。"}]
			},
			"base.dialogue.test607.extra2.01": {
				"topic": "extra2",
				"label": "传闻",
				"lines": [{"speaker": "npc", "text": "山中无事。"}]
			}
		},
		"greetings": {
			"low_ratio": 0.4,
			"close_interval": 3,
			"ordinary": ["base.dialogue.test607.greet.ord"],
			"close": ["base.dialogue.test607.greet.close"],
			"phases": [],
			"treated": "base.dialogue.test607.greet.treated",
			"once": [
				{
					"entry": "base.dialogue.test607.greet.year_once",
					"requires_calendar_years_since": {"milestone": "base.story.test607.enroll", "min": 1}
				},
				{
					"entry": "base.dialogue.test607.greet.year_followup",
					"requires_calendar_years_since": {"milestone": "base.story.test607.enroll", "min": 1}
				}
			],
			"entries": {
				"base.dialogue.test607.greet.ord": {
					"lines": [{"speaker": "npc", "text": "今日安好。"}]
				},
				"base.dialogue.test607.greet.close": {
					"lines": [{"speaker": "npc", "text": "久违了，近来可好？"}]
				},
				"base.dialogue.test607.greet.treated": {
					"lines": [{"speaker": "npc", "text": "诊后记得静养。"}]
				},
				"base.dialogue.test607.greet.year_once": {
					"followup": "base.dialogue.test607.greet.year_followup",
					"lines": [{"speaker": "npc", "text": "满一年了。"}]
				},
				"base.dialogue.test607.greet.year_followup": {
					"lines": [{"speaker": "npc", "text": "后续问候也到了。"}]
				}
			}
		}
	}
	var lib := NpcDialogueLibrary.new()
	var err := lib.configure(raw)
	check(err.is_empty(), "fixture dialogue library loads: " + err)
	return lib

func test_a1_dialogue_runtime() -> void:
	var lib := build_fixture_library()
	var id: String = lib.definition.id

	# A1a: legacy save with seen[seg]=1 but missing addresses[seg]
	var narrative := DialogueJournal.initial()
	narrative.npcs[id] = {
		"seen": {"base.dialogue.test607.welcome": 1},
		"done": [],
		"order": ["base.dialogue.test607.welcome"],
		"cursor": {"welcome": "base.dialogue.test607.welcome"},
		"selected": "welcome",
		"visits": {}
	}
	var legacy_view := DialogueJournal.view(narrative, lib, {}, 0)
	check(legacy_view.rows.size() == 1, "A1a: view tolerates missing legacy addresses without OOB")
	check(DialogueJournal.advance(narrative, lib, 0).is_empty(), "A1a: advance pads missing addresses")
	var npc: Dictionary = narrative.npcs[id]
	check(npc.addresses["base.dialogue.test607.welcome"].size() == 2, "A1a: addresses size matches seen count")
	check(npc.addresses["base.dialogue.test607.welcome"][0] == "" and npc.addresses["base.dialogue.test607.welcome"][1] == "小友", "A1a: padded empty slot + resolved current address")
	check(lib.journal_error(npc).is_empty(), "A1a: journal_error passes after backfill: " + lib.journal_error(npc))

	# A1b: retired welcome + pending_treatment must not softlock
	var ret_narrative := DialogueJournal.initial()
	ret_narrative.flags["base.story.test607.skip_welcome"] = true
	check(DialogueJournal.visit(ret_narrative, lib, 0).is_empty(), "A1b: visit with retired welcome")
	check(DialogueJournal.welcome_finished(ret_narrative, lib) and "base.dialogue.test607.welcome" not in ret_narrative.npcs[id].done, "A1b: welcome retired without being in done")
	DialogueGreetings.queue_treatment(ret_narrative, lib)
	var before_treat := DialogueJournal.view(ret_narrative, lib, {}, 0)
	check(before_treat.can_continue and before_treat.topics.is_empty(), "A1b: retired welcome exposes can_continue for pending_treatment")
	check(DialogueJournal.advance(ret_narrative, lib, 0).is_empty(), "A1b: advance consumes pending_treatment")
	check(ret_narrative.npcs[id].greeting.active == "base.dialogue.test607.greet.treated", "A1b: treatment greeting started")
	check(not ret_narrative.npcs[id].greeting.pending_treatment and ret_narrative.npcs[id].greeting.treatment_used, "A1b: pending_treatment cleared and marked used")
	var after_treat := DialogueJournal.view(ret_narrative, lib, {}, 0)
	check(not after_treat.topics.is_empty(), "A1b: topics unlock after single-line treatment greeting")
	check(DialogueJournal.select(ret_narrative, lib, "talk", 0, {}).is_empty(), "A1b: select topic succeeds without softlock")

	# A1c: day propagation into DialogueJournal, DialogueGreetings, NpcDialogueActions, and MapClinicDialog
	var s := fresh_state()
	var save_path := OUT + "a1c_dialogue.json"
	s.narrative.flags["base.story.test607.skip_welcome"] = true
	var enroll_day := WorldCalendar.current_day(s.calendar)
	s.narrative["milestone_days"] = {"base.story.test607.enroll": enroll_day}
	var visit_y0_err := NpcDialogueActions.command(s, lib, "visit", save_path)
	check(visit_y0_err.is_empty(), "A1c: visit on year 0: " + visit_y0_err)
	check(s.narrative.npcs[id].greeting.active == "base.dialogue.test607.greet.ord", "A1c: year-0 visit does not trigger year-1 greeting")
	var view_y0 := DialogueJournal.view(s.narrative, lib, s.map_visited, WorldCalendar.current_day(s.calendar))
	check(view_y0.topics[0].label == "闲谈", "A1c: year-0 view hides year-1 story segment")
	check(DialogueJournal.address(s.narrative, lib, enroll_day) == "小友", "A1c: year-0 address stays default")

	check(s.advance_days(WorldCalendar.DAYS_PER_YEAR, "test.607.year1").is_empty(), "A1c: advance calendar by 1 year")
	var visit_y1_err := NpcDialogueActions.command(s, lib, "visit", save_path)
	check(visit_y1_err.is_empty(), "A1c: visit on year 1: " + visit_y1_err)
	check(s.narrative.npcs[id].greeting.active == "base.dialogue.test607.greet.year_once", "A1c: year-1 visit activates calendar-gated greeting")
	var view_y1_greet := DialogueJournal.view(s.narrative, lib, s.map_visited, WorldCalendar.current_day(s.calendar))
	check(view_y1_greet.can_continue, "A1c: view exposes calendar-gated followup via day")
	check(NpcDialogueActions.command(s, lib, "advance", save_path).is_empty(), "A1c: advance enters calendar-gated followup")
	check(s.narrative.npcs[id].greeting.active == "base.dialogue.test607.greet.year_followup", "A1c: followup activated with day")
	var view_y1 := DialogueJournal.view(s.narrative, lib, s.map_visited, WorldCalendar.current_day(s.calendar))
	check(view_y1.topics.size() == 3 and view_y1.topics[0].label == "一年之约", "A1c: year-1 view exposes calendar-gated story segment")
	check(NpcDialogueActions.command(s, lib, "select", save_path, "talk").is_empty(), "A1c: select reveals year-1 segment")
	var revealed_view := DialogueJournal.view(s.narrative, lib, s.map_visited, WorldCalendar.current_day(s.calendar))
	check(revealed_view.rows.size() == 1 and revealed_view.rows[0].text == "转眼一年了，师兄。", "A1c: year-1 address_rules resolved with day")

	# Verify MapClinicDialog passes calendar day to DialogueJournal.view AND A4 detached scroll guard
	var detached_dialog := MapClinicDialog.new()
	detached_dialog._scroll_to_latest(0, 0)
	# A4: detached MapClinicDialog._scroll_to_latest does not crash (engine errors fail the runner).
	root.add_child(detached_dialog)
	var status := MapPlayerStatus.new()
	var status_err := status.configure(s.registry, {
		"character_id": "base.character.chen_yu",
		"cultivation_progress": 0,
		"cultivation_required": 500,
		"age": 15,
		"lifespan": 80,
		"spirit_stones": 0,
		"experience": 0
	})
	check(status_err.is_empty(), "A1c: status configured: " + status_err)
	detached_dialog.library = lib
	detached_dialog._loadout = s
	detached_dialog._status = status
	detached_dialog.refresh_dialogue()
	check(detached_dialog._view.topics.size() == 3 and detached_dialog._view.topics[0].label == "闲谈", "A1c: MapClinicDialog view uses calendar day (year-1 done, next is initial)")
	# Reset to check MapClinicDialog sees year-1 segment before completion
	var s2 := fresh_state()
	s2.narrative.flags["base.story.test607.skip_welcome"] = true
	s2.narrative["milestone_days"] = {"base.story.test607.enroll": WorldCalendar.current_day(s2.calendar)}
	check(s2.advance_days(WorldCalendar.DAYS_PER_YEAR, "test.607.year1.ui").is_empty(), "A1c: advance s2 calendar by 1 year")
	DialogueJournal.visit(s2.narrative, lib, WorldCalendar.current_day(s2.calendar))
	detached_dialog._loadout = s2
	detached_dialog.refresh_dialogue()
	check(detached_dialog._view.topics.size() == 3 and detached_dialog._view.topics[0].label == "一年之约", "A1c: MapClinicDialog.refresh_dialogue passes current day")
	# A4: immediately free while deferred _scroll_to_latest is queued
	detached_dialog.queue_free()
	await settle()
	# A4: MapClinicDialog freed with pending _scroll_to_latest produces no error (engine errors fail the runner).

func test_a4_chronicle_page() -> void:
	var page := ChroniclePage.new()
	root.add_child(page)
	page.set_entries([
		{"id": "c0", "title": "零收获", "phase": "序章", "completed_age": 16, "gains": [], "gain_icons": [], "summary": "无收获测试。", "memo": "留念零。"},
		{"id": "c1", "title": "单收获", "phase": "序章", "completed_age": 16, "gains": ["单条收获"], "gain_icons": [], "summary": "一条收获测试。", "memo": "留念一。"},
		{"id": "c2", "title": "双收获", "phase": "序章", "completed_age": 16, "gains": ["收获甲", "收获乙"], "gain_icons": [], "summary": "两条收获测试。", "memo": "留念二。"}
	])
	check(not page.gains_separator.visible and not page.gain_groups[0].visible and not page.gain_groups[1].visible, "A4: 0 gains hides both groups and separator")
	page.select_entry(1)
	check(not page.gains_separator.visible and page.gain_groups[0].visible and not page.gain_groups[1].visible and page.gain_labels[0].text == "单条收获", "A4: 1 gain shows first group only and hides separator")
	page.select_entry(2)
	check(page.gains_separator.visible and page.gain_groups[0].visible and page.gain_groups[1].visible and page.gain_labels[1].text == "收获乙", "A4: 2 gains shows both groups and separator")
	page.queue_free()
	await settle()

func capture_1080p(filename: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await settle(6)
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(OUT + filename)
	check(err == OK, "capture 1080p: " + filename)

func click(control: Control) -> void:
	var pos := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion, true)
	await settle(2)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = pos
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		root.push_input(ev, true)
		await settle(2)

func press_key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await settle(2)

func test_a2_and_a3_town_ui() -> void:
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.arrival_point_id = GUSHU_POINT
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "town boots for A2/A3: " + map.startup_error)
	if not map.startup_error.is_empty(): return

	var sample := fresh_state().snapshot()
	sample.achievements.counters.training_usec = 60 * 60000000
	sample.achievements.counters.kills = 200
	var aid_row: Dictionary = Aid.entries[0]
	for req: Dictionary in aid_row.requirements:
		for k in int(req.quantity):
			sample.owned_units["aid607.%s.%d" % [req.item_id, k]] = req.item_id
	check(map.loadout.restore(sample).is_empty(), "restore town A2/A3 fixture")
	var town_save := OUT + "town_607.json"
	map.inventory_save_path = town_save
	check(MapLoadoutStore.save(map.loadout, town_save).is_empty(), "save initial town fixture")
	map._saved_loadout_revision = map.loadout.revision

	# A2a + A2b: Achievement controller revision sync, error color, busy close guard, ignore_time_scale tween
	check(map._try_start_event(GUSHU_POINT, "click", true), "open gushu achievement panel")
	await settle()
	var panel = map.achievement_panel
	check(panel != null and panel.visible, "achievement panel visible")
	check(panel.error_label.get_theme_color("font_color") == Color("ffb9a8"), "A2b: achievement error label uses warm coral #ffb9a8")

	# Busy close guard: leave button, right-click outside frame, Escape, direct _close_achievement_panel
	panel.busy = true
	panel.leave_button.pressed.emit()
	await settle(2)
	check(panel.visible and map.event_state.phase == "achievement_panel", "A2b: busy blocks leave_button close")
	var outside_right := InputEventMouseButton.new()
	outside_right.button_index = MOUSE_BUTTON_RIGHT
	outside_right.pressed = true
	outside_right.position = Vector2(5, 5)
	panel._gui_input(outside_right)
	await settle(2)
	check(panel.visible and map.event_state.phase == "achievement_panel", "A2b: busy blocks panel right-click close")
	await press_key(KEY_ESCAPE)
	check(panel.visible and map.event_state.phase == "achievement_panel", "A2b: busy blocks Escape close")
	map._close_achievement_panel()
	check(panel.visible and map.event_state.phase == "achievement_panel", "A2b: busy blocks _close_achievement_panel")
	panel.busy = false

	# Trigger failed save to inspect error color visually in 1080p
	map.inventory_save_path = OUT + "missing/cannot_save.json"
	var training_card = panel.cards["base.achievement.training.1"]
	await click(training_card.ready_button)
	check(not panel.error_label.text.is_empty(), "A2b: failed claim populates error_label")
	await capture_1080p("a2b_achievement_error_1080p.png")

	# Restore save path, test claim revision sync + ignore_time_scale tween
	map.inventory_save_path = town_save
	Engine.time_scale = 0.05
	await click(training_card.ready_button)
	check(map._saved_loadout_revision == map.loadout.revision, "A2a: claim syncs _saved_loadout_revision")
	check(training_card.animating, "A2b: claim starts fade tween")
	# At 0.05x time_scale, a normal 0.55s tween would take 11s; ignore_time_scale finishes within 0.75s wall time
	await create_timer(0.75, true, false, true).timeout
	Engine.time_scale = 1.0
	check(not training_card.animating and training_card.completed_image.visible, "A2b: card tween ignores Engine.time_scale")

	# Advance tier syncs _saved_loadout_revision
	await click(training_card.completed_button)
	await settle()
	check(panel.cards.has("base.achievement.training.2"), "A2a: tier advanced to 2")
	check(map._saved_loadout_revision == map.loadout.revision, "A2a: advance_tier syncs _saved_loadout_revision")

	# Close achievement panel and test advance() recovery revision sync
	map._close_achievement_panel()
	await settle()
	map.activate_location()
	check(not panel.visible and not map.event_state.is_active(), "achievement panel closes when idle")
	check(map.achievement_controller.claim(map, "base.achievement.vitality.1").is_empty(), "claim vitality.1 for recovery")
	check(map._saved_loadout_revision == map.loadout.revision, "A2a: controller.claim syncs revision")
	map.player_status.achievements = map.loadout.achievements
	map.player_status.apply_growth(map.loadout.growth)
	map.loadout.growth.resources.hp = int(map.player_status.maxima.hp) * 100 - 10
	check(MapLoadoutStore.save(map.loadout, town_save).is_empty(), "persist injured hp")
	map._saved_loadout_revision = map.loadout.revision
	var hp_before: int = map.loadout.growth.resources.hp
	map.achievement_controller.advance(map, 0.5)
	map.achievement_controller.advance(map, 0.5)
	check(map.loadout.growth.resources.hp > hp_before, "A2a: recovery tick heals hp")
	check(map._saved_loadout_revision == map.loadout.revision, "A2a: recovery advance syncs _saved_loadout_revision")

	# A3: Tudimiao mutual aid receipt loadout binding & tab-switch dismissal
	map.travel.current_node_id = TUDIMIAO_POINT
	map.travel.map_position = map.travel.node_positions[TUDIMIAO_POINT]
	map.travel.stop_at_current_node()
	check(map._try_start_event(TUDIMIAO_POINT, "click", true), "open tudimiao service panel")
	await settle()
	var service = map.service_panel
	var aid_ctrl = map.mutual_aid_controller
	aid_ctrl.select_reward(0)
	aid_ctrl.deliver()
	await settle()
	check(aid_ctrl.is_receipt_open(), "A3: mutual aid delivery opens receipt")
	check(aid_ctrl.receipt.change_cards.size() > 0, "A3: receipt has change_cards")
	for tile in aid_ctrl.receipt.change_cards:
		check(tile.loadout == map.loadout, "A3: receipt tile bound to map.loadout")
	await capture_1080p("a3_mutual_aid_receipt_1080p.png")
	service.select_category("prayer")
	await settle(2)
	check(not aid_ctrl.is_receipt_open(), "A3: switching off mutual_aid tab dismisses receipt")
	map._close_service_panel()
	await settle()

	map.deactivate_location()
	map.queue_free()
	await settle()

func test_b3_seven_peaks() -> void:
	var map = load("res://scenes/maps/qinglanzong.tscn").instantiate()
	map.inventory_save_path = ""
	map.arrival_point_id = "base.map.quyu.qinglanzong.point.n15"
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "B3: qinglanzong boots cleanly: " + map.startup_error)
	if not map.startup_error.is_empty(): return

	var completed_before: Dictionary = map.event_state.completed.duplicate(true)
	var day_before := WorldCalendar.current_day(map.loadout.calendar)
	var rev_before: int = map.loadout.revision

	# Verify validation rejects malformed peak marker configurations
	var yunlan_raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qinglanzong_yunlanfeng_view.json"))
	var reg := MapEventRegistry.new()
	for variant in ["missing_text", "bad_rect", "ambiguous", "bad_plate"]:
		var bad := yunlan_raw.duplicate(true)
		match variant:
			"missing_text": bad.presentation.markers[0].inspect.description = ""
			"bad_rect": bad.presentation.markers[0].button_rect = [1960, 0, 50, 50]
			"ambiguous": bad.presentation.markers[0].rest = {}
			"bad_plate": bad.presentation.markers[0].plate_rect = [0, -1, 200, 50]
		check(not reg.configure([bad], [yunlan_raw.point_id]).is_empty(), "B3: registry rejects invalid peak marker " + variant)

	for peak: String in PEAKS:
		var point: String = "base.map.quyu.qinglanzong.point." + PEAKS[peak]
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qinglanzong_" + peak + "_view.json"))
		check(raw.point_id == point and map.event_registry.by_point.get(point, "") == raw.id, "B3: peak registered at expected point " + peak)
		var bg := load(raw.presentation.background) as Texture2D
		check(bg != null and bg.get_image().has_mipmaps(), "B3: peak background loads with mipmaps " + peak)
		map.travel.current_node_id = point
		map.travel.map_position = map.travel.node_positions[point]
		map.travel.stop_at_current_node()
		check(not map._try_start_event(point, "click", false), "B3: travelling cannot open peak " + peak)
		check(map._try_start_event(point, "click", true), "B3: standing on node opens peak " + peak)
		await settle(2)
		var view: Control = map.location_view
		check(map.event_state.phase == "location_view" and view.visible and map.travel.paused, "B3: peak opens paused location_view " + peak)
		var first_marker: Dictionary = raw.presentation.markers[0]
		await click(view.marker_buttons[first_marker.id])
		check(view.detail_layer.visible and view.detail_body.text == first_marker.inspect.description, "B3: marker opens detail copy " + peak)
		# Clicking parent return while detail open must not close peak
		await click(view.return_button)
		check(view.detail_layer.visible and view.visible, "B3: detail overlay blocks parent return " + peak)
		if peak == "yunlanfeng":
			await capture_1080p("b3_peak_view_detail_1080p.png")
		await press_key(KEY_ESCAPE)
		check(not view.detail_layer.visible and view.visible and map.event_state.phase == "location_view", "B3: first Escape closes detail only " + peak)
		await press_key(KEY_ESCAPE)
		check(not view.visible and not map.event_state.is_active() and not map.travel.paused, "B3: second Escape closes peak " + peak)

	# Verify right-click also pops detail then scene on lingqifeng
	var lq_point := "base.map.quyu.qinglanzong.point.n10"
	map.travel.current_node_id = lq_point
	map.travel.map_position = map.travel.node_positions[lq_point]
	map.travel.stop_at_current_node()
	check(map._try_start_event(lq_point, "click", true), "B3: reopen lingqifeng for right-click check")
	await settle(2)
	await click(map.location_view.marker_buttons.values()[0])
	for step in 2:
		for down in [true, false]:
			var rmb := InputEventMouseButton.new()
			rmb.button_index = MOUSE_BUTTON_RIGHT
			rmb.pressed = down
			Input.parse_input_event(rmb)
			await settle(2)
		check(map.location_view.visible == (step == 0) and not map.location_view.detail_layer.visible, "B3: right-click closes one layer step " + str(step))

	check(WorldCalendar.current_day(map.loadout.calendar) == day_before and map.loadout.revision == rev_before and map.event_state.completed == completed_before, "B3: all 7 peak inspections leave calendar/revision/completed untouched")
	map.deactivate_location()
	map.queue_free()
	await settle()

func run() -> void:
	create_timer(90, true, false, true).timeout.connect(func():
		push_error("TIMEOUT")
		quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path = OUT + "session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false, "dialogue_speed": "instant", "dialogue_auto": false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)

	await test_a1_dialogue_runtime()
	await test_a4_chronicle_page()
	await test_a2_and_a3_town_ui()
	await test_b3_seven_peaks()

	print("DIALOGUE & ACHIEVEMENTS 6-07: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
