extends "res://tests/save_actions_tests.gd"
## Focused 6-04 regression checks for A1-A6 defects and B1-B2 UX boundaries.
## Uses isolated temporary saves; never touches real user slots.

const HERB := "base.material.zhixuecao"
const ROOT_HERB := "base.material.qingtenggen"
const BOOK := "base.book.yinqijue"

func _capture_preview(preview_dir: String, label: String) -> void:
	if preview_dir.is_empty() or DisplayServer.get_name() == "headless": return
	await settle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(preview_dir + "/" + label + ".png") == OK, "save preview: " + label)

func _entry(state: MapLoadoutState) -> Dictionary:
	for e: Dictionary in QuestTracking.entries(state):
		if e.id == RiverQuest.ID: return e
	return {}

func _goal(entry: Dictionary, id: String) -> Dictionary:
	for o: Dictionary in entry.get("objectives", []):
		if o.get("id", "") == id: return o
	return {}

func _check_legacy_parcels(map: Node, pcl: Dictionary) -> void:
	var state: MapLoadoutState = map.loadout
	var rc = map.river_story_controller
	var working: String = map.inventory_save_path
	var original_path := directory+"parcels.json"
	map.travel.paused = false
	check(state.restore(pcl).is_empty() and MapLoadoutStore.save(state,original_path).is_empty(), "save pending book")
	var before := state.snapshot()
	var hash_before := FileAccess.get_sha256(original_path)
	map.inventory_save_path = directory+"missing/fail.json"
	map._saved_loadout_revision = -1
	await settle()
	check(is_instance_valid(rc.parcel_retry) and rc.parcel_retry.visible and "保存" in rc.parcel_retry.error_label.text, "failed automatic claim offers a retry")
	map.inventory_save_path = original_path
	rc.refresh()
	await settle()
	check(not rc.is_processing() and state.snapshot()==before and FileAccess.get_sha256(original_path)==hash_before and map._saved_loadout_revision==-1, "idle frames and refresh never retry on their own")
	rc.parcel_retry.confirmed.emit()
	await settle()
	check(not rc.parcel_retry.visible and RiverQuest.story(state).parcels.is_empty() and state.has_reward(RiverQuest.data.scenes.gift_book.reward.id), "retry collects exactly once")
	map._saved_loadout_revision = -1
	rc._claim_parcels()
	check(map._saved_loadout_revision==-1, "empty collection is not a save")

	# A failed second grant must also roll back the first grant.
	var high := pcl.duplicate(true)
	high.quests[RiverQuest.ID].done.append_array(["gift_board","closing"])
	high.quests[RiverQuest.ID].parcels.closing = RiverQuest.data.scenes.closing.reward.duplicate(true)
	high.spirit_stones = str(MapLoadoutState.MAX_INTEGER)
	check(state.restore(high).is_empty() and map._save_loadout(true).is_empty(), "save two pending parcels at the currency limit")
	hash_before = FileAccess.get_sha256(original_path)
	var point := RiverQuest.RIVER+".point.n04"
	check(state.visit_map_point(RiverQuest.RIVER,point), "new unsaved footprint")
	before = state.snapshot()
	rc._claim_parcels()
	check(rc.parcel_retry.visible and "灵石" in rc.parcel_retry.error_label.text and state.snapshot()==before and FileAccess.get_sha256(original_path)==hash_before, "grant error preserves both parcels and original save")
	rc.parcel_retry.cancelled.emit()
	rc.refresh()
	await settle()
	check(not map.event_state.is_active() and not map.travel.paused and not rc.parcel_retry.visible and map._saved_loadout_revision!=state.revision, "defer releases map and keeps unsaved changes")
	var disk: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(map._save_loadout().is_empty() and MapLoadoutStore.load_into(disk,original_path).is_empty() and point in disk.map_visited[RiverQuest.RIVER] and RiverQuest.story(disk).parcels.size()==2, "ordinary save persists the footprint without losing parcels")
	map.inventory_save_path = working

func run() -> void:
	create_timer(75).timeout.connect(func(): push_error("6-04 regression timed out"); quit(2))
	var render_preview := "--render-preview" in OS.get_cmdline_user_args()
	var preview_dir := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--preview-dir="): preview_dir = arg.trim_prefix("--preview-dir=")
	directory = "res://artifacts/river-shrine-604/run-%d/" % Time.get_ticks_usec()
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

	seed_quest_save(Slots.working_path(), RiverQuest.RIVER, 20, "female")
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = Slots.working_path()
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(), "river map starts cleanly: " + map.startup_error)
	var state: MapLoadoutState = map.loadout
	var rc = map.river_story_controller

	# --- A1: MapRiverStoryController._ready() preserves prior startup_error & disables _process ---
	map.startup_error = "injected_prior_604_error"
	var probe = load("res://scripts/map/map_river_story_controller.gd").new()
	probe.map = map
	map.add_child(probe)
	check(map.startup_error == "injected_prior_604_error", "A1: river controller preserves prior startup_error")
	check(not probe.is_processing(), "A1: river controller disables _process on prior startup_error")
	probe.queue_free()
	map.startup_error = ""

	# Prepare baseline with Quest 1 delivered and RiverQuest enabled
	var base := state.snapshot()
	for obj: Dictionary in QuestState.definition.objectives:
		base.quests[QuestState.ID].counts[obj.id] = obj.required
	base.quests[QuestState.ID].story = QuestStory.initial()
	base.quests[QuestState.ID].story.done = ["wake", "morning", "slope", "returning"]
	base.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	base.quests[RiverQuest.ID].done = ["traces"]
	base.quest_tracking = {"ids": [RiverQuest.ID], "shown": false}

	# --- A2: advance() during reward_pending must NOT re-enter present() / wipe error_label ---
	var rew := base.duplicate(true)
	rew.quests[RiverQuest.ID].active = "injured"
	rew.quests[RiverQuest.ID].line = 18
	rew.quests[RiverQuest.ID].reward_pending = true
	rew.quests[RiverQuest.ID].location = {"map_id": RiverQuest.RIVER, "point_id": RiverQuest.RIVER + ".point.n20"}
	check(state.restore(rew).is_empty(), "A2: restore reward_pending fixture")
	rc.present()
	check(map.reward_dialog.visible and not map.reward_dialog.shade.visible, "A2: non-dimmed reward_dialog open over dialogue")
	map.reward_dialog.error_label.text = "sentinel_save_error"
	map.dialogue.request_advance()
	check(map.reward_dialog.visible and map.reward_dialog.error_label.text == "sentinel_save_error", "A2: clicking dialogue behind reward popup does not reset reward_dialog or wipe error")
	map.reward_dialog.hide()
	map.dialogue.dismiss()
	map.event_state.active_id = ""
	map.event_state.phase = ""

	# --- A3: advance() save failure renders female_lines & narrative placeholders ---
	var med_scene: Dictionary = RiverQuest.data.scenes.medicine
	var female_keys: Array = med_scene.female_lines.keys()
	check(not female_keys.is_empty(), "A3: medicine scene has female_lines")
	var f_idx := int(female_keys[0])
	var med := base.duplicate(true)
	med.quests[RiverQuest.ID].done = ["traces", "injured", "detour", "entrance", "root", "courtyard_check", "mirror", "beasts_gone"]
	med.quests[RiverQuest.ID].active = "medicine"
	med.quests[RiverQuest.ID].line = f_idx
	med.quests[RiverQuest.ID].location = {"map_id": RiverQuest.RIVER, "point_id": RiverQuest.RIVER + ".point.n20"}
	check(state.restore(med).is_empty(), "A3: restore female medicine fixture")
	rc.present()
	var old_path: String = map.inventory_save_path
	map.inventory_save_path = directory + "missing/fail.json"
	rc.advance()
	map.inventory_save_path = old_path
	var expected_female := DialogueJournal.render_event_line(RiverQuest.event("medicine", state), f_idx, state.narrative)
	var shown_text: String = map.dialogue.text_label.get_parsed_text()
	check(shown_text==expected_female and map.dialogue.error_label.visible and map.dialogue.error_label.text.contains("保存"), "A3: advance() save failure keeps rendered female line plus error")
	map.dialogue.dismiss()
	map.event_state.active_id = ""
	map.event_state.phase = ""

	# --- A4: _claim_parcels syncs _saved_loadout_revision; try_exit blocks active event; choose preserves prompt on error ---
	var pcl := base.duplicate(true)
	pcl.quests[RiverQuest.ID].done = ["traces", "injured", "detour", "entrance", "root", "courtyard_check", "mirror", "beasts_gone", "medicine", "return_jade", "return_jade_reply", "invite_doctor", "pickup", "clinic_arrival", "gift_book"]
	pcl.quests[RiverQuest.ID].parcels = {"gift_book": RiverQuest.data.scenes.gift_book.reward.duplicate(true)}
	check(state.restore(pcl).is_empty(), "A4: restore legacy parcel fixture")
	map._saved_loadout_revision = -1
	rc._claim_parcels()
	check(RiverQuest.story(state).parcels.is_empty() and state.has_reward(RiverQuest.data.scenes.gift_book.reward.id), "A4: _claim_parcels claims legacy book parcel")
	check(map._saved_loadout_revision == map.loadout.revision, "A4: _claim_parcels syncs _saved_loadout_revision")
	await _check_legacy_parcels(map, pcl)
	# try_exit guard when another event is active
	map.event_state.active_id = "base.map_event.other"
	map.event_state.phase = "dialogue"
	check(not rc.try_exit(RiverQuest.data.scenes.blocked_exit.point_id), "A4: try_exit returns false when unrelated event is active")
	map.event_state.active_id = ""
	map.event_state.phase = ""
	# choose() guard when inactive & prompt preservation on error
	rc.choose("rescue")
	check(RiverQuest.story(state).active.is_empty(), "A4: choose() ignored when not in fox_choice")
	var fox := base.duplicate(true)
	fox.quests[RiverQuest.ID].done = ["traces", "injured", "detour", "entrance", "fox_notice"]
	fox.quests[RiverQuest.ID].active = "fox_choice"
	fox.quests[RiverQuest.ID].line = 0
	fox.quests[RiverQuest.ID].location = {"map_id": RiverQuest.SHRINE, "point_id": RiverQuest.SHRINE + ".point.n17"}
	check(state.restore(fox).is_empty(), "A4: restore fox_choice fixture")
	# Follow-up scenes capture the player's location, not the dialogue's.
	state.set_map_location(RiverQuest.SHRINE, fox.quests[RiverQuest.ID].location.point_id)
	rc.present()
	map.inventory_save_path = directory + "missing/fail.json"
	rc.choose("rescue")
	map.inventory_save_path = old_path
	var fox_prompt := DialogueJournal.render_event_line(RiverQuest.event("fox_choice", state), 0, state.narrative)
	check(map.dialogue.text_label.get_parsed_text()==fox_prompt and map.dialogue.error_label.visible and map.dialogue.error_label.text.contains("保存") and rc.choices.visible, "A4: save failure keeps original prompt, choices and separate error visible")
	check(map.travel.paused and RiverQuest.story(state).active=="fox_choice", "A4: failed choice retains dialogue ownership")
	# Retry through the controller. Completing fox_leave must release the map.
	rc.choose("leave")
	check(RiverQuest.story(state).active=="fox_leave", "A4: retry can still choose to leave")
	rc.advance()
	check(RiverQuest.story(state).active=="fox_leave" and RiverQuest.story(state).line==1, "A4: withdrawing the hand precedes the reassurance")
	rc.advance()
	check(RiverQuest.story(state).active.is_empty() and not RiverQuest.done(state,"fox_rescue") and not rc.choices.visible and not map.event_state.is_active() and not map.travel.paused, "A4: leaving releases the map without rescuing the fox")

	# --- A5: MapEventPicture safe when removed mid-preparation & MapDialogue frame change safe ---
	var pic := MapEventPicture.new()
	root.add_child(pic)
	var sample_frame: Texture2D = load("res://assets/map-event-picframe-ruyi.png")
	var sample_img: Texture2D = load("res://assets/map-event-2-3.webp")
	pic.configure(sample_frame, sample_img, [41.5, 43.5, 1590, 855.5])
	root.remove_child(pic)
	for i in 3: await process_frame
	pic.free()
	# A5: MapEventPicture detached mid-preparation causes no get_tree() null crash (engine errors fail the runner).
	# MapDialogue.present() when frame changes and illustration.texture is cleared before _install runs
	var ev_mirror := RiverQuest.event("mirror", state)
	map.dialogue.present(ev_mirror, ev_mirror.lines[4], ev_mirror.line_speakers[4], "illustration", 4)
	map.dialogue.picture.illustration.texture = null
	var alt_frame := (map.dialogue.picture.frame.texture as AtlasTexture).duplicate() as AtlasTexture
	alt_frame.region.size.x -= 2
	map.dialogue._textures[ev_mirror.id].illustration_frame = alt_frame
	map.dialogue.present(ev_mirror, ev_mirror.lines[6], ev_mirror.line_speakers[6], "illustration", 6)
	# A5: MapDialogue.present() uses target_image size safely even during deferred frame swap (engine errors fail the runner).
	map.dialogue.dismiss()
	if map.dialogue.picture._group_tween != null:
		map.dialogue.picture._group_tween.pause()
		map.dialogue.picture._group_tween.custom_step(MapEventPicture.FADE_OUT_SECONDS + 0.01)

	# --- A6: fox_release yellow QuestSign on qingshihewan N02 ---
	var fox_rel := base.duplicate(true)
	fox_rel.quests[RiverQuest.ID].done = ["traces", "injured", "detour", "entrance", "fox_notice", "fox_rescue", "root", "courtyard_check", "mirror", "beasts_gone"]
	check(state.restore(fox_rel).is_empty(), "A6: restore fox_rescued fixture on qingshihewan")
	var n02_point: MapRoutePoint = map.content.get_node("Points/N02")
	var n02_sign: Sprite2D = n02_point.get_node_or_null("QuestSign") as Sprite2D
	check(n02_sign != null and n02_sign.visible and bool(n02_sign.get_meta("optional", false)), "A6: qingshihewan N02 displays yellow optional QuestSign for pending fox_release")
	if render_preview:
		n02_point.visible = true
		map.content.position = map.map_viewport.size * 0.5 - n02_point.position * map.content.scale
		map._clamp_position()
		await _capture_preview(preview_dir, "a6_fox_release_sign_1080p")
	fox_rel.quests[RiverQuest.ID].done.append("fox_release")
	check(state.restore(fox_rel).is_empty(), "A6: mark fox_release done")
	check(not n02_sign.visible, "A6: N02 yellow QuestSign clears after fox_release")

	var visited := base.duplicate(true)
	visited.quests[RiverQuest.ID].done = ["traces", "injured", "detour"]
	check(state.restore(visited).is_empty(), "restore before entering the shrine")
	state.visit_map_point(RiverQuest.SHRINE,RiverQuest.SHRINE+".point.n23")
	check(RiverQuest.event("detour",state).lines[3]==RiverQuest.data.scenes.detour.visited_line and "陌生" not in _entry(state).introductions.detour, "previous shrine visits agree with the journal")

	# --- B1: Returning stage missing-herb states (both, blood only, root only, ready) ---
	var ret := base.duplicate(true)
	ret.quests[RiverQuest.ID].done = ["traces", "injured", "detour", "entrance", "root", "courtyard_check", "mirror", "beasts_gone"]
	for uid: String in ret.owned_units.keys():
		if ret.owned_units[uid] in [HERB, ROOT_HERB]: ret.owned_units.erase(uid)
	check(state.restore(ret).is_empty(), "B1: returning with 0 blood & 0 root")
	var e_both := _entry(state)
	check(not _goal(e_both, "zhixuecao").completed and not _goal(e_both, "root").completed, "B1: missing both marks both incomplete")
	check("还需备齐止血草与青藤根" in e_both.introductions.returning, "B1: intro reports missing both herbs")
	check(RiverQuest.gates(state, RiverQuest.SHRINE).points.is_empty() and not RiverQuest.exit_blocked(state, RiverQuest.SHRINE), "B1: missing root does not re-lock shrine gates or exit")

	# Missing ONLY root (has 2 blood herbs, 0 root)
	check(state.add_reward({"id": "base.map_reward.test.604.blood", "item_id": HERB, "quantity": 2}).is_empty(), "B1: grant 2 blood herbs")
	var e_root_miss := _entry(state)
	check(_goal(e_root_miss, "zhixuecao").completed and _goal(e_root_miss, "zhixuecao").current == 2 and _goal(e_root_miss, "zhixuecao").show_count, "B1/B2: pre-medicine blood herb keeps unclamped 2/1 count")
	check(not _goal(e_root_miss, "root").completed and _goal(e_root_miss, "root").current == 0 and _goal(e_root_miss, "root").show_count, "B1: missing root reverts root objective incomplete with 0/1")
	check("还需备齐青藤根" in e_root_miss.introductions.returning and "止血草" not in e_root_miss.introductions.returning, "B1: intro specifically notes missing qingtenggen")
	state.unlock_map_shortcut("base.map_shortcut.tasks")
	state.mark_map_shortcut_read("map_tasks")
	check(map._can_open_region_panel(), "B1: the map allows opening tasks after the choice")
	map.set_task_open(true)
	check(map.is_task_open() and is_instance_valid(map.task_screen.task_list), "B1: task list opened")
	if not map.is_task_open() or not is_instance_valid(map.task_screen.task_list):
		Meta.stop()
		map.deactivate_location()
		map.queue_free()
		await settle()
		quit(1)
		return
	map.task_screen.task_list.select_task(RiverQuest.ID)
	await settle()
	if render_preview: await _capture_preview(preview_dir, "b1_returning_missing_root_1080p")

	# Missing ONLY blood (0 blood, 1 root)
	var only_blood_miss := ret.duplicate(true)
	check(state.restore(only_blood_miss).is_empty(), "B1: reset 0/0")
	check(state.add_reward({"id": "base.map_reward.test.604.root", "item_id": ROOT_HERB, "quantity": 1}).is_empty(), "B1: grant 1 root")
	var e_blood_miss := _entry(state)
	check(not _goal(e_blood_miss, "zhixuecao").completed and _goal(e_blood_miss, "root").completed, "B1: missing blood only leaves root complete")
	check("还需备齐止血草，" in e_blood_miss.introductions.returning, "B1: intro specifically notes missing zhixuecao")

	# Both present -> ready intro
	check(state.add_reward({"id": "base.map_reward.test.604.blood2", "item_id": HERB, "quantity": 1}).is_empty(), "B1: grant 1 blood")
	var e_ready := _entry(state)
	check(_goal(e_ready, "zhixuecao").completed and _goal(e_ready, "root").completed, "B1: both present marks both complete")
	check("还需备齐" not in e_ready.introductions.returning, "B1: ready intro clears shortage text")

	var medicine_path := directory+"medicine.json"
	check(RiverQuest.command(state,medicine_path,"begin","medicine").is_empty() and MapLoadoutStore.load_into(state,medicine_path).is_empty(), "reload during treatment")
	var treating := _entry(state)
	for herb in ["zhixuecao","root"]:
		var goal := _goal(treating,herb)
		check(goal.completed and not goal.show_count and not goal.get("inline_count",false), "used last herb stays complete: "+herb)
	check(treating.active=="medicine" and "处理伤口" in treating.introductions.returning and QuestTracking.targets(treating).is_empty(), "no collection or travel during treatment")
	check(not RiverQuest.done(state,"medicine") and _goal(treating,"jade").is_empty() and _goal(treating,"doctor").is_empty(), "handover and clinic stay locked until the last line")

	# --- B2: After medicine delivered & herbs consumed (0 in bag), completed rows hide (0/1) suffix ---
	var deliv := ret.duplicate(true)
	deliv.quests[RiverQuest.ID].done.append("medicine")
	check(state.restore(deliv).is_empty(), "B2: restore post-medicine with 0 herbs left")
	var e_deliv := _entry(state)
	var g_blood := _goal(e_deliv, "zhixuecao")
	var g_root := _goal(e_deliv, "root")
	check(g_blood.completed and not g_blood.show_count and not g_blood.get("inline_count", false), "B2: post-medicine blood objective hides 0/1 count")
	check(g_root.completed and not g_root.show_count and not g_root.get("inline_count", false), "B2: post-medicine root objective hides 0/1 count")
	map.task_screen.task_list.select_task(RiverQuest.ID)
	await settle()
	var blood_label: Label = map.task_screen.detail_body.objective_rows.get_node("Objective_zhixuecao/ObjectiveText")
	var root_label: Label = map.task_screen.detail_body.objective_rows.get_node("Objective_root/ObjectiveText")
	check(blood_label.text == "备齐止血草" and root_label.text == "寻找青藤根", "B2: rendered task detail shows clean completed labels without (0/1)")
	if render_preview: await _capture_preview(preview_dir, "b2_delivered_clean_objectives_1080p")
	map.set_task_open(false)

	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("RIVER_SHRINE_604: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
