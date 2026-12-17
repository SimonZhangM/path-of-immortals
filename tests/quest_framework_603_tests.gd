extends "res://tests/save_actions_tests.gd"
## Focused 6-03 regression checks for A1-A6 defects and B1-B4 UX boundaries.
## Uses isolated temporary saves; never touches real user slots.

const QuestSigns = preload("res://scripts/map/map_quest_signs.gd")
const N14 := "base.map.quyu.qingshizhen.point.n14"
const N03 := "base.map.quyu.qingshizhen.point.n03"

func _capture_preview(preview_dir: String, label: String) -> void:
	if preview_dir.is_empty() or DisplayServer.get_name() == "headless": return
	await settle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(preview_dir + "/" + label + ".png") == OK, "save preview: " + label)

func run() -> void:
	create_timer(75).timeout.connect(func(): push_error("6-03 regression timed out"); quit(2))
	var render_preview := "--render-preview" in OS.get_cmdline_user_args()
	var preview_dir := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--preview-dir="): preview_dir = arg.trim_prefix("--preview-dir=")
	directory = "res://artifacts/quest-framework-603/run-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	if not preview_dir.is_empty(): DirAccess.make_dir_recursive_absolute(preview_dir)
	Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "last.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false, "dialogue_speed": "instant", "dialogue_auto": false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)

	seed_quest_save(Slots.working_path(), QuestStory.data.home.map_id, 3)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = Slots.working_path()
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(), "town starts cleanly: " + map.startup_error)

	# --- A1: MapQuestStoryController must not overwrite prior startup_error ---
	var saved_err: String = map.startup_error
	map.startup_error = "injected_prior_startup_error"
	var probe_ctrl = load("res://scripts/map/map_quest_story_controller.gd").new()
	probe_ctrl.map = map
	probe_ctrl.model = HerbQuest
	map.add_child(probe_ctrl)
	check(map.startup_error == "injected_prior_startup_error", "A1: subsequent MapQuestStoryController preserves prior startup_error")
	check(not probe_ctrl.is_processing(), "A1: controller disables _process when prior startup_error exists")
	probe_ctrl.queue_free()
	map.startup_error = saved_err

	# --- A2: Multi-controller MapQuestSigns coordination, priority & Alt nameplate ---
	var points_node: Node = map.content.get_node("Points")
	var n14_point: MapRoutePoint = null
	for child: MapRoutePoint in points_node.get_children():
		if child.point_id == N14:
			n14_point = child
			break
	check(n14_point != null, "A2: found N14 route point")
	var orig_sign: Sprite2D = n14_point.get_node_or_null("Sign") as Sprite2D
	check(orig_sign != null, "A2: N14 has authored Sign")
	# Ensure N14 is revealed in tree so is_visible_in_tree() / Alt nameplate can be exercised.
	var prev_n14_visible := n14_point.visible
	n14_point.visible = true
	# Clear existing controller overlays on N14 to test clean multi-controller lifecycle.
	var prev_talk := int(map.loadout.quests[QuestState.ID].counts.talk)
	map.loadout.quests[QuestState.ID].counts.talk = 1
	map.quest_story_controller.refresh_signs()
	map.merchant_story_controller.refresh_signs()
	check(orig_sign.visible, "A2: baseline authored N14 sign visible before overlap test")
	var had_shared_overlay := n14_point.get_node_or_null("QuestSign") != null
	var base_motion_count: int = map.sign_motion.signs.size()
	var main_signs := QuestSigns.new()
	var side_signs := QuestSigns.new()
	main_signs.configure(points_node, map.sign_motion)
	side_signs.configure(points_node, map.sign_motion)
	var n14_arr: Array[String] = [N14]
	var empty_arr: Array[String] = []
	# Order 1: main first, then side joins -> red main wins; main leaves -> yellow stays, original stays hidden; side leaves -> original restores.
	main_signs.show_task_at(n14_arr, "main")
	side_signs.show_task_at(n14_arr, "side")
	var shared_overlay: Sprite2D = n14_point.get_node_or_null("QuestSign") as Sprite2D
	var quest_sign_children := 0
	for c in n14_point.get_children():
		if c is Sprite2D and (c.name == &"QuestSign" or bool(c.get_meta("quest_sign", false))):
			quest_sign_children += 1
	check(quest_sign_children == 1 and shared_overlay != null and shared_overlay.visible, "A2: single shared QuestSign created on overlapping point")
	check(not bool(shared_overlay.get_meta("optional", true)), "A2: main red sign takes priority over side yellow sign")
	check(not orig_sign.visible, "A2: authored sign hidden while overlapped")
	var expected_motion_count := base_motion_count if had_shared_overlay else base_motion_count + 1
	check(map.sign_motion.signs.size() == expected_motion_count, "A2: single MapSignMotion registration without double sway")
	main_signs.show_task_at(empty_arr, "main")
	check(shared_overlay.visible and bool(shared_overlay.get_meta("optional", false)), "A2: withdrawing main swaps shared sign in-place to yellow side sign")
	check(not orig_sign.visible, "A2: authored sign stays hidden while side sign still active")
	n14_point.show_location_name(true)
	check(n14_point._nameplate != null and n14_point._nameplate.visible, "A2: Alt nameplate remains visible on remaining side overlay")
	n14_point.show_location_name(false)
	side_signs.show_task_at(empty_arr, "side")
	check(not shared_overlay.visible and orig_sign.visible, "A2: withdrawing final overlay restores original Sign visibility (not poisoned false)")
	# Order 2: side first, then main upgrades yellow -> red in-place, then side leaves, then main leaves.
	side_signs.show_task_at(n14_arr, "side")
	check(shared_overlay.visible and bool(shared_overlay.get_meta("optional", false)), "A2: side-first displays yellow")
	main_signs.show_task_at(n14_arr, "main")
	check(shared_overlay.visible and not bool(shared_overlay.get_meta("optional", true)), "A2: joining main upgrades yellow to red in-place")
	side_signs.show_task_at(empty_arr, "side")
	check(shared_overlay.visible and not bool(shared_overlay.get_meta("optional", true)) and not orig_sign.visible, "A2: withdrawing side keeps red main active")
	main_signs.show_task_at(empty_arr, "main")
	check(not shared_overlay.visible and orig_sign.visible, "A2: withdrawing main restores original Sign visibility")
	n14_point.visible = prev_n14_visible
	map.loadout.quests[QuestState.ID].counts.talk = prev_talk
	map.quest_story_controller.refresh_signs()

	# --- B1: Tracker list_button disabled with tooltip before map_tasks unlocks ---
	var tracker_ctrl = map.quest_tracker_controller
	var tracker = tracker_ctrl.tracker
	map.loadout.map_shortcuts.unlocked.erase("base.map_shortcut.tasks")
	map.loadout.map_shortcuts_changed.emit()
	tracker_ctrl.set_shown(true)
	await create_timer(0.18).timeout
	check(tracker.visible and tracker.list_button.disabled, "B1: list_button disabled while map_tasks shortcut locked")
	check(tracker.list_button.mouse_default_cursor_shape == Control.CURSOR_ARROW, "B1: locked list_button uses arrow cursor")
	check(tracker.list_button.tooltip_text == "接取任务后解锁任务列表", "B1: locked list_button shows unlock tooltip")
	if render_preview: await _capture_preview(preview_dir, "b1_tracker_locked_1080p")

	# --- A3: set_shown / toggle_task sync map._saved_loadout_revision & fade-out locate ---
	check(map._saved_loadout_revision == map.loadout.revision, "A3: set_shown(true) syncs _saved_loadout_revision")
	# Compare locate() camera when fully hidden vs mid-fade-out (tracker.visible true, _shown false).
	tracker_ctrl.set_shown(false)
	check(map._saved_loadout_revision == map.loadout.revision, "A3: set_shown(false) syncs _saved_loadout_revision")
	var mid_entry: Dictionary = QuestTracking.entries(map.loadout)[0]
	check(tracker.visible and not tracker_ctrl._shown, "A3: tracker still fading out immediately after set_shown(false)")
	tracker_ctrl.locate(mid_entry)
	var mid_fade_pos: Vector2 = map.content.position
	await create_timer(0.18).timeout
	check(not tracker.visible, "A3: tracker hidden after fade completes")
	map.content.position = Vector2.ZERO
	tracker_ctrl.locate(mid_entry)
	check(map.content.position.is_equal_approx(mid_fade_pos), "A3: fading-out tracker does not shift locate() center")

	# Unlock map_tasks via real quest acceptance -> B1 button unlocks automatically.
	var snap: Dictionary = map.loadout.snapshot()
	snap.quests[QuestState.ID].counts.talk = 1
	check(map.loadout.restore(snap).is_empty(), "B1: restore talk=1 unlocks map_tasks")
	check(not tracker.list_button.disabled and tracker.list_button.tooltip_text.is_empty(), "B1: list_button unlocks automatically after quest accepted")
	check(tracker.list_button.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "B1: unlocked list_button restores hand cursor")

	# --- A5: advance() empty active safety & wake _idle_finished modal/inactive guards ---
	var sc = map.quest_story_controller
	check(QuestStory.story(map.loadout).active.is_empty(), "A5: active story is empty")
	sc.advance()
	# A5: advance() with empty active does not crash (engine errors fail the runner).
	map._open_system_menu()
	check(map.is_system_menu_open(), "A5: system menu opens before idle timeout race")
	sc.waiting_idle = true
	sc.occupy("wake", "quest_idle")
	sc._idle_finished()
	check(not map.dialogue.visible and sc.is_processing(), "A5: _idle_finished defers wake when system menu open")
	check(map.event_state.active_id.is_empty() and not map.travel.paused, "A5: _idle_finished releases quest_idle lock when deferred")
	map.system_menu_controller.close()
	sc.set_process(false)
	sc.waiting_idle = true
	map._location_active = false
	sc._idle_finished()
	check(not map.dialogue.visible, "A5: _idle_finished ignores inactive location")
	map._location_active = true

	# --- B2: Returning stage missing-herb bag hint in QuestState.display_entry & UI ---
	snap = map.loadout.snapshot()
	snap.quests[QuestState.ID].counts.talk = 1
	snap.quests[QuestState.ID].counts.visit = 1
	snap.quests[QuestState.ID].counts.kuaiye = 3
	snap.quests[QuestState.ID].counts.xilutai = 3
	snap.quests[QuestState.ID].counts.deliver = 0
	for uid: String in snap.owned_units.keys():
		if snap.owned_units[uid] in ["base.material.kuaiye", "base.material.xilutai"]:
			snap.owned_units.erase(uid)
	check(map.loadout.restore(snap).is_empty(), "B2: restore returning stage with 0 herbs in bag")
	var returning_entry: Dictionary = QuestTracking.entries(map.loadout)[0]
	var deliver_text := ""
	for obj: Dictionary in returning_entry.objectives:
		if obj.get("id", "") == "deliver": deliver_text = str(obj.text)
	check(deliver_text.contains("需携带苦艾叶 0/3、溪露苔 0/3"), "B2: returning display_entry shows 0/3 missing-herb hint: " + deliver_text)
	tracker_ctrl.set_shown(true)
	await create_timer(0.18).timeout
	var tracker_obj_label: Label = tracker.cards[0].find_child("CurrentObjectives", true, false)
	check(tracker_obj_label != null and tracker_obj_label.text.contains("需携带苦艾叶 0/3、溪露苔 0/3"), "B2: tracker displays missing-herb hint")
	if render_preview: await _capture_preview(preview_dir, "b2_tracker_missing_herbs_1080p")

	# Partial stock (2 kuaiye, 3 xilutai) -> still shows exact counts; full 3/3 -> clean text!
	check(map.loadout.add_reward({"id": "base.map_reward.test.603.kuaiye", "item_id": "base.material.kuaiye", "quantity": 2}).is_empty(), "B2: grant 2 kuaiye")
	check(map.loadout.add_reward({"id": "base.map_reward.test.603.xilutai", "item_id": "base.material.xilutai", "quantity": 3}).is_empty(), "B2: grant 3 xilutai")
	returning_entry = QuestTracking.entries(map.loadout)[0]
	for obj: Dictionary in returning_entry.objectives:
		if obj.get("id", "") == "deliver": deliver_text = str(obj.text)
	check(deliver_text.contains("需携带苦艾叶 2/3、溪露苔 3/3"), "B2: partial stock shows exact 2/3 & 3/3 hint: " + deliver_text)

	# --- A4, A6 & B4: TaskScreen detail body disabled hover, null guards, dynamic targets, category auto-preview ---
	map.set_task_open(true)
	await settle()
	var screen = map.task_screen
	var body = screen.detail_body
	var track_btn: TextureButton = body.footer_buttons[0]
	var map_btn: TextureButton = body.footer_buttons[1]
	var track_caption: Label = track_btn.get_node("Caption")
	var map_caption: Label = map_btn.get_node("Caption")
	check(track_btn.disabled and track_btn.mouse_default_cursor_shape == Control.CURSOR_ARROW, "A4: disabled track button uses arrow cursor")
	check(not map_btn.disabled and map_btn.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "A4: enabled map button uses hand cursor")
	track_btn.mouse_entered.emit()
	check(track_caption.get_theme_color("font_color") == Color("f4e6bd"), "A4: hovering disabled button does not darken caption")
	map_btn.mouse_entered.emit()
	check(map_caption.get_theme_color("font_color") == Color("241c0e"), "A4: hovering enabled button darkens caption")
	map_btn.mouse_exited.emit()
	check(map_caption.get_theme_color("font_color") == Color("f4e6bd"), "A4: exiting enabled button restores caption color")
	if render_preview: await _capture_preview(preview_dir, "b2_a4_task_detail_1080p")

	# A6: null item tooltip & unknown category icon safety
	check(body._reward_tooltip("base.item.missing_603_id") == null, "A6: _reward_tooltip returns null for unknown item_id")
	var unknown_cat_entry: Dictionary = returning_entry.duplicate(true)
	unknown_cat_entry.category = "unknown_603"
	screen._show_task_detail(unknown_cat_entry)
	check(screen.detail_header.icon.texture == null, "A6: unknown category icon falls back to null without crash")

	# Restore full 3/3 herbs and confirm B2 shortage hint clears cleanly
	check(map.loadout.add_reward({"id": "base.map_reward.test.603.kuaiye_3", "item_id": "base.material.kuaiye", "quantity": 1}).is_empty(), "B2: grant 3rd kuaiye")
	returning_entry = QuestTracking.entries(map.loadout)[0]
	for obj: Dictionary in returning_entry.objectives:
		if obj.get("id", "") == "deliver": deliver_text = str(obj.text)
	check(not deliver_text.contains("需携带"), "B2: full 3/3 herbs clears shortage hint: " + deliver_text)

	# A3: toggle_task syncs _saved_loadout_revision (with side quest accepted)
	var side_entry := returning_entry.duplicate(true)
	side_entry.id = "quest.test.side_b4"
	side_entry.title = "测试支线"
	side_entry.category = "side"
	screen.task_list.set_entries([returning_entry, side_entry])
	screen.sidebar.select_category("main")
	screen.task_list.select_task(QuestState.ID, true)
	var saved_mem: Dictionary = screen._last_selection.duplicate(true)
	# B4: switch to non-empty side category -> auto-previews side_entry without altering saved memory!
	screen.sidebar.select_category("side")
	await settle()
	check(screen.detail_header.visible and screen.detail_header.task_id == "quest.test.side_b4", "B4: switching to non-empty category auto-previews first task")
	check(screen.task_list.selected_task_id == "quest.test.side_b4", "B4: card selection highlights previewed task")
	check(screen._last_selection == saved_mem, "B4: auto-preview does not overwrite saved view memory")
	# Switching to empty category clears detail, returning to side restores previewed side task.
	screen.sidebar.select_category("commission")
	check(not screen.detail_header.visible, "B4: switching to empty category clears detail")
	screen.sidebar.select_category("side")
	check(screen.detail_header.visible and screen.detail_header.task_id == "quest.test.side_b4", "B4: returning from empty category restores selection")
	if render_preview: await _capture_preview(preview_dir, "b4_category_autopreview_1080p")

	# Also verify A3 toggle_task with real accepted side quest (OldBenchQuest)
	map.set_task_open(false)
	var old_bench_snap: Dictionary = map.loadout.snapshot()
	old_bench_snap.quests[OldBenchQuest.ID].visits = 2
	old_bench_snap.quests[OldBenchQuest.ID].offered = true
	old_bench_snap.quests[OldBenchQuest.ID].accepted_location = OldBenchQuest.data.accepted_location
	check(map.loadout.restore(old_bench_snap).is_empty(), "A3: accept real side quest fixture")
	map.set_task_open(true)
	await settle()
	tracker_ctrl.toggle_task(OldBenchQuest.ID)
	check(tracker_ctrl.last_error.is_empty() and map.loadout.quest_tracking.ids == [OldBenchQuest.ID], "A3: toggle_task tracks side quest")
	check(map._saved_loadout_revision == map.loadout.revision, "A3: toggle_task syncs _saved_loadout_revision")
	map.set_task_open(false)

	# --- A6 dynamic gathering target & B3 cooldown locate() on xiyuanyaopo ---
	map.deactivate_location()
	map.queue_free()
	await settle()

	var slope_save := directory + "slope.json"
	seed_quest_save(slope_save, "base.map.quyu.xiyuanyaopo", 1)
	var slope = load("res://scenes/maps/xiyuanyaopo.tscn").instantiate()
	slope.inventory_save_path = slope_save
	slope.defer_map_music = true
	slope.defer_optional_views = true
	root.add_child(slope)
	current_scene = slope
	await settle()
	slope.set_process(false)
	check(slope.startup_error.is_empty(), "B3: slope starts cleanly: " + slope.startup_error)
	var slope_snap: Dictionary = slope.loadout.snapshot()
	slope_snap.quests[QuestState.ID].counts.talk = 1
	slope_snap.quests[QuestState.ID].counts.visit = 1
	slope_snap.quests[QuestState.ID].counts.kuaiye = 0
	slope_snap.quests[QuestState.ID].counts.xilutai = 3
	slope.loadout.restore(slope_snap)
	slope.loadout.visit_map_point("base.map.quyu.qingshizhen", N03)
	slope.loadout.visit_map_point("base.map.quyu.qingshihewan", "base.map.quyu.qingshihewan.point.n01")
	slope.loadout.sync_map_shortcuts()
	# A6: dynamic gathering_item_id-only entry (no static targets) enables ViewMap via map_targets_checker
	slope.set_task_open(true)
	await settle()
	var dyn_entry := {
		"id": "quest.test.dyn_herb",
		"category": "side",
		"stage_id": "gathering",
		"objectives": [{"id": "dyn", "text": "采苦艾叶", "completed": false, "show_count": false, "gathering_item_id": "base.material.kuaiye", "targets": []}],
		"rewards": [],
		"people": [],
		"location": {}
	}
	check(QuestTracking.targets(dyn_entry).is_empty(), "A6: dynamic entry has no static targets")
	slope.task_screen.detail_body.show_entry(dyn_entry)
	check(not slope.task_screen.detail_body.footer_buttons[1].disabled, "A6: dynamic gathering_item_id enables ViewMap button")
	slope.set_task_open(false)

	# B3: Mark all local kuaiye gathering events depleted/on cooldown.
	for ev: Dictionary in slope.event_registry.events.values():
		if ev.get("type", "") == "gathering" and ev.get("item_id", "") == "base.material.kuaiye":
			slope.event_state.completed[ev.id] = true
	var kuaiye_local_only: Dictionary = QuestTracking.entries(slope.loadout)[0]
	check(slope.quest_tracker_controller._available_markers(kuaiye_local_only).is_empty(), "B3: all local kuaiye nodes depleted")
	slope.content.position = Vector2(9999, 9999)
	slope._clamp_position()
	var before_cam: Vector2 = slope.content.position
	slope.quest_tracker_controller.locate(kuaiye_local_only)
	check(not slope.is_world_map_open(), "B3: local-only cooldown locate stays on current map")
	var target_pt: Vector2 = slope.travel.node_positions["base.map.quyu.xiyuanyaopo.point.n07"]
	var target_pt2: Vector2 = slope.travel.node_positions["base.map.quyu.xiyuanyaopo.point.n12"]
	var on_screen: bool = slope.map_viewport.get_rect().has_point(slope.map_to_screen(target_pt)) or slope.map_viewport.get_rect().has_point(slope.map_to_screen(target_pt2))
	check(on_screen and not slope.content.position.is_equal_approx(before_cam), "B3: local-only cooldown locate centers on nearest node instead of silent noop")

	# B3 Case 2: local nodes on cooldown + remote map target available -> opens World Map highlighting remote target!
	var hybrid_entry := {
		"id": "quest.test.hybrid_cooldown",
		"category": "side",
		"stage_id": "gathering",
		"objectives": [{
			"id": "gather_both_maps",
			"text": "多图采药",
			"completed": false,
			"targets": [
				{"map_id": "base.map.quyu.xiyuanyaopo", "point_id": "base.map.quyu.xiyuanyaopo.point.n07"},
				{"map_id": "base.map.quyu.qingshihewan", "point_id": "base.map.quyu.qingshihewan.point.n31", "world_location_id": "base.world_location.qingshihewan"}
			]
		}]
	}
	slope.quest_tracker_controller.locate(hybrid_entry)
	check(slope.is_world_map_open(), "B3: local cooldown with remote targets opens world map")
	check(slope.world_map.quest_markers.has("base.world_location.qingshihewan"), "B3: world map highlights remote target region")
	slope.set_world_map_open(false)

	# B3 Case 3: explicit point_marker=false suppression must NOT redirect to world map
	var suppressed_entry := {
		"id": "quest.test.suppressed",
		"category": "side",
		"stage_id": "gathering",
		"objectives": [{
			"id": "suppressed_local",
			"text": "本图隐藏目标",
			"completed": false,
			"targets": [
				{"map_id": "base.map.quyu.xiyuanyaopo", "point_id": "base.map.quyu.xiyuanyaopo.point.n01", "point_marker": false},
				{"map_id": "base.map.quyu.qingshihewan", "point_id": "base.map.quyu.qingshihewan.point.n31", "world_location_id": "base.world_location.qingshihewan"}
			]
		}]
	}
	slope.quest_tracker_controller.locate(suppressed_entry)
	check(not slope.is_world_map_open(), "B3: explicit point_marker=false suppression still blocks world map redirect")

	Meta.stop()
	slope.deactivate_location()
	slope.queue_free()
	await settle()
	print("QUEST_FRAMEWORK_603: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
