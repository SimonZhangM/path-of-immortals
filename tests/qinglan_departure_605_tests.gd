extends "res://tests/qingheyuan_tests.gd"
## Class 6-05 regression suite covering A1-A6, B1 and B2 fixes.

const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const SECT := "base.map.quyu.qinglanzong"
const PUPPET := SECT + ".point.n31"
const REST := SECT + ".point.n32"
const ROOT_STONE := SECT + ".point.n30"
const HALL := SECT + ".point.n07"
const HOUSE := SECT + ".point.n33"
const MOTHER_POINT := "base.map.quyu.baishacun.point.n05"

func _make_stage_fixture(base: Dictionary, done_steps: Array, roots: Array = ["metal", "wood", "water"]) -> Dictionary:
	var raw := base.duplicate(true)
	var saved := Departure.initial()
	saved.accepted_location = Departure.data.accepted_location
	saved.done = done_steps.duplicate()
	saved.token_received = "outpost" in done_steps
	raw.quests[Departure.ID] = saved
	raw.growth = CultivationGrowth.initial(1)
	raw.growth.roots = roots.duplicate()
	return raw

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/review-class6-05-fix/logs/reg605-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/session.json"
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false, "dialogue_speed": "instant", "dialogue_auto": false, "quick_save": false, "auto_save": false})
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)

	# === A1: _event(scene) passes map.loadout in occupy() and save-error retry ===
	var sect := await boot("qinglanzong", ROOT_STONE)
	current_scene = sect
	if not sect.startup_error.is_empty(): quit(1); return
	sect.activate_location()
	var pre_root := _make_stage_fixture(sect.loadout.snapshot(), ["mother", "pharmacy", "clinic", "outpost", "mountain_gate", "gate", "reunion"], ["metal", "wood", "water"])
	check(sect.loadout.restore(pre_root).is_empty(), "A1 root fixture valid")
	place(sect, ROOT_STONE)
	var real_save: String = sect.inventory_save_path
	check(sect.qinglan_departure_controller.try_arrival(ROOT_STONE), "A1 root_test starts")
	var snap_event: Dictionary = sect.event_state.active_event()
	check(snap_event.get("illustration", {}).get("root_display", {}).get("elements", []).size() == 3, "A1 occupy snapshot carries populated root_display elements")
	check(not str(snap_event.get("lines", [])).contains("{实际属性列表}"), "A1 occupy snapshot has substituted root attributes")
	for _i in 5: sect._advance_dialogue()
	check(Departure.story(sect.loadout).line == 5, "A1 reached root attribute line 5")
	sect.inventory_save_path = output + "/missing/fail.json"
	sect._advance_dialogue()
	var err_text: String = sect.dialogue.text_label.get_parsed_text()
	check(not err_text.contains("{实际属性列表}") and err_text.contains("金") and err_text.contains("木") and err_text.contains("水"), "A1 save-error retry substitutes actual roots instead of raw placeholder")
	sect.inventory_save_path = real_save
	for _w1 in 40:
		if Departure.story(sect.loadout).active.is_empty(): break
		sect._advance_dialogue()

	# A1 trial_passed excellent_line on error retry
	var pre_pass := _make_stage_fixture(sect.loadout.snapshot(), ["mother", "pharmacy", "clinic", "outpost", "mountain_gate", "gate", "reunion", "root_test", "trial_intro", "trial_battle"])
	pre_pass.narrative.flags[Departure.EXCELLENT_FACT] = true
	check(sect.loadout.restore(pre_pass).is_empty(), "A1 excellent trial fixture valid")
	place(sect, PUPPET)
	check(sect.qinglan_departure_controller.try_arrival(PUPPET), "A1 trial_passed starts")
	sect._advance_dialogue()
	check(Departure.story(sect.loadout).line == 1, "A1 at excellent evaluation line 1")
	sect.inventory_save_path = output + "/missing/fail.json"
	sect._advance_dialogue()
	var pass_err_text: String = sect.dialogue.text_label.get_parsed_text()
	check(pass_err_text.contains("四十五秒之内"), "A1 save-error retry preserves excellent_line")
	sect.inventory_save_path = real_save
	for _w1 in 40:
		if Departure.story(sect.loadout).active.is_empty(): break
		sect._advance_dialogue()

	# === B2: N32 & R34 stay visible and usable across Stage 1 (registration) and Stage 2 (residence) ===
	var stage1 := Departure.access_stage(sect.loadout, SECT)
	check(stage1.get("until", "") == "registration", "B2 entered Stage 1 after trial_passed")
	check(REST in stage1.points and (SECT + ".route.r34") in stage1.routes and REST in stage1.service_points, "B2 Stage 1 config keeps N32 and R34 open")
	check(not sect.travel.hidden_points.has(REST) and not sect.travel.blocked_routes.has(SECT + ".route.r34"), "B2 Stage 1 runtime map does not hide N32 or block R34")
	check(Departure.service_allowed(sect.loadout, REST) and MapEventRegistry.is_unlocked(sect.loadout, sect.event_registry.events["base.map_event.qinglanzong.rest_n32"]), "B2 Stage 1 keeps N32 rest service unlocked")
	if DisplayServer.get_name() != "headless":
		var prev_dir := "res://artifacts/review-class6-05-fix/previews"
		DirAccess.make_dir_recursive_absolute(prev_dir)
		sect._locate_player()
		await settle()
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(prev_dir + "/b2_stage1_n32_visible_1080p.png") == OK, "B2 preview captured")
	var stage2_raw := _make_stage_fixture(sect.loadout.snapshot(), ["mother", "pharmacy", "clinic", "outpost", "mountain_gate", "gate", "reunion", "root_test", "trial_intro", "trial_battle", "trial_passed", "registration"])
	check(sect.loadout.restore(stage2_raw).is_empty(), "B2 Stage 2 fixture valid")
	var stage2 := Departure.access_stage(sect.loadout, SECT)
	check(stage2.get("until", "") == "residence", "B2 entered Stage 2 after registration")
	check(REST in stage2.points and (SECT + ".route.r34") in stage2.routes and REST in stage2.service_points, "B2 Stage 2 config keeps N32 and R34 open")
	check(not sect.travel.hidden_points.has(REST) and not sect.travel.blocked_routes.has(SECT + ".route.r34"), "B2 Stage 2 runtime map does not hide N32 or block R34")
	check(Departure.service_allowed(sect.loadout, REST), "B2 Stage 2 keeps N32 rest service unlocked")

	# === A5: In-memory restore of legacy mid-route reunion with blocked destination clamps to corridor ===
	for reverse: bool in [false, true]:
		var leg := _make_stage_fixture(sect.loadout.snapshot(), ["mother", "pharmacy", "clinic", "outpost", "mountain_gate", "gate"])
		var q: Dictionary = leg.quests[Departure.ID]
		q.active = "reunion"
		q.line = 3
		q.location = {"map_id": SECT, "point_id": SECT + (".point.n03" if reverse else ".point.n01")}
		leg.map_location = q.location.duplicate()
		q.route_resume = {"route_id": SECT + ".route.r01", "from": q.location.point_id, "to": SECT + (".point.n01" if reverse else ".point.n03"), "progress": 0.41366863, "destination": SECT + ".point.n04", "pending_destination": SECT + ".point.n07"}
		check(sect.loadout.restore(leg).is_empty(), "A5 legacy reunion snapshot restores")
		sect.qinglan_departure_controller.route_restored = false
		check(sect.qinglan_departure_controller.try_arrival(q.location.point_id), "A5 try_arrival resumes blocked legacy destination")
		var expected_target := SECT + (".point.n01" if reverse else ".point.n30")
		check(sect.travel.destination_id == expected_target and sect.travel.pending_destination_id.is_empty(), "A5 clamped legacy destination to corridor endpoint")
		for _s in 30:
			if Departure.story(sect.loadout).active.is_empty(): break
			sect._advance_dialogue()
		check(Departure.story(sect.loadout).active.is_empty(), "A5 legacy reunion advances to completion")

	# === A4: introduce_training syncs map._saved_loadout_revision ===
	var post_all := _make_stage_fixture(sect.loadout.snapshot(), ["mother", "pharmacy", "clinic", "outpost", "mountain_gate", "gate", "reunion", "root_test", "trial_intro", "trial_battle", "trial_passed", "registration", "residence", "letters"])
	post_all.quests[Departure.ID].visited_peaks = Departure.data.exploration.peaks.map(func(pk: Dictionary): return pk.id)
	post_all.narrative.flags.erase(Departure.TRAINING_SEEN)
	check(sect.loadout.restore(post_all).is_empty(), "A4 post-prologue training fixture valid")
	Departure.sync_membership_flags(sect.loadout)
	place(sect, PUPPET)
	check(sect.qinglan_departure_controller.try_arrival(PUPPET, true), "A4 first training click opens dialog")
	check(sect.loadout.narrative.flags.get(Departure.TRAINING_SEEN, false), "A4 TRAINING_SEEN persisted")
	check(sect._saved_loadout_revision == sect.loadout.revision, "A4 _saved_loadout_revision synced after introduce_training")
	sect._retreat_encounter()

	# === B1: Free-practice training retreat awards primary book practice and renders caption ===
	var lib: CultivationLibrary = sect.loadout.registry.library
	var book_id := ""
	for candidate_book: String in lib.books:
		var book: Dictionary = lib.books[candidate_book]
		if int(book.get("required_realm_order", 1)) <= 1:
			book_id = candidate_book
			break
	check(not book_id.is_empty(), "B1 found eligible book in library")
	if not book_id.is_empty():
		var book_name: String = lib.books[book_id].name
		check(sect.loadout.knowledge.admit(lib, book_id), "B1 admitted primary book: " + book_id)
		sect.loadout.knowledge.primary_book_id = book_id
		var practice_before: float = sect.loadout.knowledge.practice_value(book_id)
		var growth_before: int = int(sect.loadout.growth.progress)
		check(MapLoadoutStore.save(sect.loadout, save_path).is_empty(), "B1 saved training fixture")
		sect._saved_loadout_revision = sect.loadout.revision
		check(sect.qinglan_departure_controller.try_arrival(PUPPET, true), "B1 open training encounter")
		sect._start_encounter_battle()
		await create_timer(2.4).timeout
		var battle := current_scene
		check(battle != sect and battle.has_node("MapBattleReturn"), "B1 entered free practice battle")
		if battle != sect and battle.has_node("MapBattleReturn"):
			var gm: GameManager = battle.get_node("GameManager")
			var ui = battle.get_node("MainUI")
			var flow = battle.get_node("MapBattleReturn")
			gm.set_process(false)
			gm.start_battle()
			# Light armor takes 80% blunt damage. Four full 10% tiers earn 8 points.
			check(gm.enemies[0].maximum("hp") == 500 and gm.enemies[0].hp == 500, "B1 full-health practice dummy")
			gm.simulation.t01.damage(gm.party[0], gm.enemies[0], 250.0, "钝击", "none", gm.simulation.state.time_usec, {"label": "练功测试"}, false, {})
			check(gm.enemies[0].hp == 300, "B1 250 blunt removes 200 actual HP")
			check(gm.request_retreat(), "B1 retreat accepted immediately in free practice")
			check(flow.reward_error.is_empty(), "B1 training retreat settles cleanly: " + flow.reward_error)
			var summary := "本次练功获得修为 8 点。"
			var caption := "《%s》修炼度 +8.0" % book_name
			check(gm.loot_summary == summary, "B1 loot_summary retains cultivation line")
			check(gm.loot_practice_caption == caption, "B1 exact primary practice: " + gm.loot_practice_caption)
			ui._refresh()
			check(ui._retreat_dialog.visible and ui._loot_label.text.contains(summary) and ui._loot_label.text.contains(caption), "B1 shared result dialog displays both cultivation and primary book practice")
			var return_error: String = await flow.return_to_map()
			check(return_error.is_empty(), "B1 training return saves successfully: " + return_error)
			await settle()
			check(current_scene == sect, "B1 returned to retained sect map")
			check(int(sect.loadout.growth.progress) == growth_before + 800, "B1 cultivation credited")
			check(sect.loadout.knowledge.practice_value(book_id) == practice_before + 8.0, "B1 primary book practice credited once")
	# Capture base snapshot for A3 before freeing sect (saves an extra map boot)
	var base_sect_snap: Dictionary = sect.loadout.snapshot()
	sect.deactivate_location()
	sect.queue_free()
	current_scene = null
	await settle()

	# === A3: Loading a read-only manual snapshot with legacy reunion does NOT overwrite snapshot ===
	var old_auto_path: String = MapLoadoutStore.SaveSlots.auto_path
	MapLoadoutStore.SaveSlots.auto_path = output + "/inventory_loadout.json"
	var slot_path: String = output + "/manual_reunion_slot.json"
	var snap_raw := _make_stage_fixture(base_sect_snap, ["mother", "pharmacy", "clinic", "outpost", "mountain_gate", "gate"])
	snap_raw.quests[Departure.ID].active = "reunion"
	snap_raw.quests[Departure.ID].line = 2
	snap_raw.quests[Departure.ID].location = {"map_id": SECT, "point_id": SECT + ".point.n01"}
	snap_raw.map_location = {"map_id": SECT, "point_id": SECT + ".point.n01"}
	if not snap_raw.has("map_visited"): snap_raw.map_visited = {}
	if not snap_raw.map_visited.has(SECT): snap_raw.map_visited[SECT] = []
	if (SECT + ".point.n01") not in snap_raw.map_visited[SECT]: snap_raw.map_visited[SECT].append(SECT + ".point.n01")
	snap_raw.quests[Departure.ID].route_resume = {"route_id": SECT + ".route.r01", "from": SECT + ".point.n01", "to": SECT + ".point.n03", "progress": 0.41366863, "destination": SECT + ".point.n04", "pending_destination": ""}
	var manual_snap := snap_raw.duplicate(true)
	manual_snap.save_info = {"save_kind": "manual", "slot": 1, "label": "legacy_reunion_manual"}
	var sf := FileAccess.open(slot_path, FileAccess.WRITE)
	sf.store_string(JSON.stringify(manual_snap, "\t"))
	sf.close()
	check(MapLoadoutStore.SaveSlots.is_snapshot(slot_path), "A3 manual slot recognized as read-only snapshot")
	var before_bytes := FileAccess.get_file_as_bytes(slot_path)
	var loaded_snap = load("res://scenes/maps/qinglanzong.tscn").instantiate()
	loaded_snap.inventory_save_path = slot_path
	loaded_snap.defer_map_music = true
	loaded_snap.defer_location_save = true
	loaded_snap.defer_optional_views = true
	root.add_child(loaded_snap)
	await settle()
	check(loaded_snap.startup_error.is_empty(), "A3 snapshot with legacy reunion boots cleanly without snapshot-write error: " + loaded_snap.startup_error)
	check(FileAccess.get_file_as_bytes(slot_path) == before_bytes, "A3 read-only manual snapshot bytes untouched on disk")
	check(loaded_snap.inventory_save_path == MapLoadoutStore.SaveSlots.working_path(), "A3 adopted working session path")
	var migrated_resume: Dictionary = Departure.story(loaded_snap.loadout).route_resume
	check(migrated_resume.get("to") == SECT + ".point.n30" and migrated_resume.get("destination") == SECT + ".point.n30", "A3 migrated reunion trip persisted in adopted working state")
	loaded_snap.deactivate_location()
	loaded_snap.queue_free()
	await settle()
	MapLoadoutStore.SaveSlots.auto_path = old_auto_path
	MapLoadoutStore.GameSaveSession.clear_selection()

	# Also verify working autosave load syncs _saved_loadout_revision after restore_reunion_trip
	var work_reunion_path: String = output + "/working_reunion.json"
	var wf := FileAccess.open(work_reunion_path, FileAccess.WRITE)
	wf.store_string(JSON.stringify(snap_raw, "\t"))
	wf.close()
	var loaded_work = load("res://scenes/maps/qinglanzong.tscn").instantiate()
	loaded_work.inventory_save_path = work_reunion_path
	loaded_work.defer_map_music = true
	loaded_work.defer_location_save = true
	loaded_work.defer_optional_views = true
	root.add_child(loaded_work)
	await settle()
	check(loaded_work.startup_error.is_empty(), "A3 working autosave legacy reunion boots cleanly: " + loaded_work.startup_error)
	var work_story: Dictionary = Departure.story(loaded_work.loadout)
	check(work_story.route_resume.get("to") == SECT + ".point.n30" and work_story.route_resume.get("destination") == SECT + ".point.n30", "A3 working autosave migrated reunion trip: " + str(work_story.route_resume))
	check(loaded_work._saved_loadout_revision == loaded_work.loadout.revision, "A3 working autosave syncs _saved_loadout_revision after migration (%d vs %d, loc=%s)" % [loaded_work._saved_loadout_revision, loaded_work.loadout.revision, str(loaded_work.loadout.map_location)])
	loaded_work.deactivate_location()
	loaded_work.queue_free()
	await settle()

	# === A2 & A6: Mother reward_pending dialogue click guard & storage_notice error styling ===
	MapLoadoutStore.GameSaveSession.clear_selection()
	var village := await boot("baishacun", MOTHER_POINT)
	current_scene = village
	if not village.startup_error.is_empty(): quit(1); return
	village.activate_location()
	var mother_raw: Dictionary = village.loadout.snapshot()
	for goal: Dictionary in QuestState.definition.objectives: mother_raw.quests[QuestState.ID].counts[goal.id] = goal.required
	mother_raw.quests[QuestState.ID].story = QuestStory.migrated({"counts": mother_raw.quests[QuestState.ID].counts})
	mother_raw.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	mother_raw.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	mother_raw.quests[HomecomingQuest.ID] = HomecomingQuest.initial()
	mother_raw.quests[HomecomingQuest.ID].accepted_location = HomecomingQuest.data.shop.map_id
	mother_raw.quests[HomecomingQuest.ID].letter_received = true
	mother_raw.quests[HomecomingQuest.ID].home_reunited = true
	mother_raw.quests[HomecomingQuest.ID].guidance_completed = true
	mother_raw.narrative.flags[HomecomingQuest.FIRST_QI_FLAG] = true
	mother_raw.narrative.flags[HomecomingQuest.PREPARATION_FLAG] = true
	mother_raw.narrative.flags[HomecomingQuest.COMPLETED_FLAG] = true
	mother_raw.growth = CultivationGrowth.initial(1)
	var m_story := Departure.initial()
	m_story.accepted_location = Departure.data.accepted_location
	m_story.active = "mother"
	m_story.line = int(Departure.data.scenes.mother.reward_after_line)
	m_story.reward_pending = true
	m_story.location = Departure.data.locations.mother.duplicate(true)
	mother_raw.quests[Departure.ID] = m_story
	var m_restore_err: String = village.loadout.restore(mother_raw)
	check(m_restore_err.is_empty(), "A2 mother reward_pending fixture valid: " + m_restore_err)
	if not m_restore_err.is_empty():
		village.deactivate_location()
		village.queue_free()
		current_scene = null
		quit(1)
		return
	place(village, MOTHER_POINT)
	village.qinglan_departure_controller.present()
	check(village.reward_dialog.visible and village.dialogue.visible, "A2 reward card and paused dialogue both visible")
	village.reward_dialog.error_label.text = "测试写入失败"
	village.reward_dialog.accept_button.disabled = true
	village._advance_dialogue()
	check(village.reward_dialog.error_label.text == "测试写入失败" and village.reward_dialog.accept_button.disabled, "A2 dialogue click during reward_pending does not reset reward_dialog or wipe error")
	village.reward_dialog.accept_button.disabled = false
	village.qinglan_departure_controller.accept_reward()
	check(not village.reward_dialog.visible and not Departure.story(village.loadout).reward_pending, "A2 reward accepts cleanly")

	# Advance to storage_notice line (line 30) and trigger save error -> check A6 error styling
	var notice_line := int(Departure.data.scenes.mother.storage_upgrade.after_line) + 1
	for _w3 in 40:
		if Departure.story(village.loadout).line >= notice_line: break
		village._advance_dialogue()
	var ctrl = village.qinglan_departure_controller
	check(ctrl.storage_notice != null and ctrl.storage_notice.visible, "A6 storage_notice opened at line " + str(notice_line))
	var prev_village_path: String = village.inventory_save_path
	village.inventory_save_path = output + "/missing/fail.json"
	ctrl.advance()
	check(ctrl.storage_notice.visible and not ctrl.storage_notice.error_label.text.is_empty(), "A6 storage_notice remains visible with error on save failure")
	check(ctrl.storage_notice.error_label.get_theme_font_size("font_size") == 17, "A6 storage_notice error uses 17px font")
	check(ctrl.storage_notice.error_label.get_theme_color("font_color") == Color("ffb9a8"), "A6 storage_notice error uses #ffb9a8 error color")
	if DisplayServer.get_name() != "headless":
		var prev_dir := "res://artifacts/review-class6-05-fix/previews"
		DirAccess.make_dir_recursive_absolute(prev_dir)
		await settle()
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(prev_dir + "/a6_storage_notice_error_1080p.png") == OK, "A6 preview captured")
	village.inventory_save_path = prev_village_path
	ctrl.advance()
	check(not ctrl.storage_notice.visible, "A6 storage_notice advances cleanly after retry")
	root.get_node("MapPresentation").music.stop()
	village.deactivate_location()
	village.queue_free()
	current_scene = null
	await settle()

	await create_timer(0.25).timeout
	print("QINGLAN_605: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
