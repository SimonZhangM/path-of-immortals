extends "res://tests/clinic_dialog_tests.gd"

const SaveSlots = preload("res://scripts/entry/save_slot_policy.gd")
const SaveCheckpoints = preload("res://scripts/entry/save_checkpoints.gd")

func run() -> void:
	if preload("res://tests/fixtures/isolated_save.gd").begin().is_empty():
		quit(1)
		return
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(2560,1440)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"clinic treatment starts: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	map.travel.current_node_id = CLINIC_POINT
	map.travel.map_position = map.travel.node_positions[CLINIC_POINT]
	map.travel.stop_at_current_node()
	map.travel.node_arrived.emit(CLINIC_POINT)
	var max_hp := float(map.player_status.maxima.hp)
	var injured_hp := max_hp - 20.0
	var stamina_before := maxf(1.0, float(map.player_status.maxima.stamina) - 21.0)
	var spirit_before := maxf(0.0, float(map.player_status.maxima.spirit) - 27.0)
	map.player_status.set_resource("hp", injured_hp)
	map.player_status.set_resource("stamina", stamina_before)
	map.player_status.set_resource("spirit", spirit_before)
	map.loadout.spirit_stones = 5
	await open_clinic(map)
	var dialog: MapClinicDialog = map.clinic_dialog
	var view := dialog.treatment_content
	var config: Dictionary = map.event_registry.events[CLINIC_EVENT].treatment
	if DisplayServer.get_name()!="headless":
		dialog.set_mode("treatment")
		await settle()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/clinic-treatment.png")
		check(view.payment_notes.visible and not view.message.visible,"injured preview displays centered payment notes")
		map.player_status.set_resource("hp", max_hp)
		await settle()
		check(view.message.visible and not view.payment_notes.visible and view.message.text=="气血已满，无需诊治。","full-hp message replaces payment notes")
		check(view.confirm_label.text=="无需诊治" and view.confirm_button.disabled,"full-hp button has no treatment action")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/clinic-treatment-full.png")
	else:
		await click(dialog.treatment_tab)
		var preview := MapClinicTreatment.preview(map.loadout,map.player_status,config)
		check(preview.current==injured_hp and preview.after==max_hp and preview.gain==20 and preview.fee==5,"actual hp/max and five-stone preview")
		check(view.fee_label.text=="5" and view.gain_label.text=="+20" and not view.confirm_button.disabled,"preview controls show real values")
		var original: Dictionary = map.loadout.snapshot()
		var resources: Dictionary = map.player_status.resources.duplicate(true)
		map.loadout.spirit_stones = 4
		view.refresh()
		check(view.confirm_button.disabled and not MapClinicTreatment.treat(map.loadout,map.player_status,config,"").error.is_empty(),"insufficient funds rejected")
		check(map.loadout.spirit_stones==4 and map.player_status.resources==resources,"insufficient funds preserve hp and currency")
		map.loadout.spirit_stones = 5
		var invalid_path := SaveSlots.auto_path.get_base_dir().path_join("missing/save.json")
		check(not MapClinicTreatment.treat(map.loadout,map.player_status,config,invalid_path).error.is_empty(),"save failure rejected")
		check(map.loadout.snapshot()==original and map.player_status.resources==resources,"failed save neither heals nor charges")
		var path := SaveSlots.auto_path.get_base_dir().path_join("clinic-treatment-%d.json" % Time.get_ticks_usec())
		map.inventory_save_path = path
		view.refresh()
		await click(view.confirm_button)
		check(map.player_status.resources.hp==max_hp and map.loadout.spirit_stones==0,"native confirm charges five and heals to max")
		check(map.player_status.resources.stamina==stamina_before and map.player_status.resources.spirit==spirit_before,"only hp restored")
		var expected := original.duplicate(true)
		expected.spirit_stones = 0
		expected.growth.resources.hp = CultivationGrowth.cents(max_hp)
		expected.narrative.flags["base.story.suqinghe.treatment_used"] = true
		expected.narrative.npcs["base.npc.suqinghe"].greeting.pending_treatment = true
		check(map.loadout.snapshot()==expected,"payment queues greeting without altering inventory calendar or formal dialogue")
		check(view.confirm_button.disabled and view.gain_label.text=="+0","full hp cannot pay again")
		check(view.confirm_label.text=="无需诊治" and view.message.text=="诊治完成，气血已恢复。" and view.message.get_theme_color("font_color")==MapClinicTreatmentView.RECOVERY and not view.payment_notes.visible,"B2 treatment completion shows green notice and disables button")
		await click(view.confirm_button)
		check(map.loadout.spirit_stones==0 and map.player_status.resources.hp==max_hp,"disabled button cannot charge again")
		map.player_status.set_resource("hp", max_hp - 1.0)
		map.loadout.spirit_stones = 5
		view.refresh()
		check(not view.confirm_button.disabled and view.confirm_label.text=="确认诊治" and view.payment_notes.visible and not view.message.visible,"injury restores normal treatment instructions and action")
		map.player_status.set_resource("hp", max_hp)
		map.loadout.spirit_stones = 0
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		check(saved.spirit_stones==0,"deduction persisted")
		check(not MapClinicTreatment.treat(map.loadout,map.player_status,config,path).error.is_empty() and map.loadout.spirit_stones==0,"repeat full-hp request cannot charge twice")
		for key in ["consultation_hp_per_stone","supplies_fee","resource","recovery_percent","duration_days"]:
			var invalid := config.duplicate(true)
			invalid[key] = "spirit" if key=="resource" else -1
			check(not MapClinicTreatment.configuration_error(invalid).is_empty(),"invalid treatment configuration rejected: "+key)
		await click(dialog.conversation_tab)
		check(not view.visible and dialog.backing.texture.atlas.resource_path.ends_with("tanchuang-tongyong-yiguan-chat.webp"),"conversation keeps original art and hides treatment")
		await click(dialog.treatment_tab)
		check(view.message.text=="气血已满，无需诊治。" and view.message.get_theme_color("font_color")==MapClinicTreatmentView.GOLD,"B2 returning to full-hp treatment tab shows gold full-hp notice")
		for cleanup in [path, path + ".bak"]:
			var abs_path := ProjectSettings.globalize_path(cleanup)
			if FileAccess.file_exists(abs_path): DirAccess.remove_absolute(abs_path)
		await verify_5_12_regressions(map, max_hp)
	map.queue_free()
	await settle()
	root.get_node("UiButtonAudio").player.stop()
	await create_timer(0.1).timeout
	print("CLINIC TREATMENT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func verify_5_12_regressions(map: Node, max_hp: float) -> void:
	var dialog: MapClinicDialog = map.clinic_dialog
	var view: MapClinicTreatmentView = dialog.treatment_content
	var config: Dictionary = map.event_registry.events[CLINIC_EVENT].treatment

	# A1: _clinic_dialogue_command no-op must NOT overwrite _saved_loadout_revision.
	map.loadout.revision += 1
	var unsaved_rev: int = map.loadout.revision
	map._saved_loadout_revision = unsaved_rev - 1
	map._clinic_dialogue_command("after_treatment", "")
	check(map._saved_loadout_revision == unsaved_rev - 1, "A1 clinic dialogue no-op preserves unsaved revision")

	# A3 / A5: RiverQuest.doctor_away & MountainSideQuests.outing_away block preview/treat with coral-red error & arrow cursor.
	var backup_snap: Dictionary = map.loadout.snapshot()
	map.player_status.set_resource("hp", max_hp - 20.0)
	map.loadout.spirit_stones = 10
	var r_story := RiverQuest.story(map.loadout)
	r_story.done.append("invite_doctor")
	view.refresh()
	check(RiverQuest.doctor_away(map.loadout) and view.message.text.contains("出诊") and view.message.get_theme_color("font_color") == MapClinicTreatmentView.ERROR_COLOR and view.confirm_button.disabled and view.confirm_button.mouse_default_cursor_shape == Control.CURSOR_ARROW, "A3/A5 doctor_away blocks treatment with coral-red text and arrow cursor")
	check(not MapClinicTreatment.treat(map.loadout, map.player_status, config, "").error.is_empty() and map.loadout.spirit_stones == 10, "A5 doctor_away rejects treat atomically")
	check(map.loadout.restore(backup_snap).is_empty(), "5-12 restore clean state after doctor_away")
	var m_story := MountainSideQuests.story(map.loadout, MountainSideQuests.QINGHE)
	m_story.outing_started = true
	view.refresh()
	check(MountainSideQuests.outing_away(map.loadout, MountainSideQuests.QINGHE) and view.message.text.contains("出游") and view.message.get_theme_color("font_color") == MapClinicTreatmentView.ERROR_COLOR and view.confirm_button.disabled and view.confirm_button.mouse_default_cursor_shape == Control.CURSOR_ARROW, "A3/A5 outing_away blocks treatment with coral-red text and arrow cursor")
	check(not MapClinicTreatment.treat(map.loadout, map.player_status, config, "").error.is_empty(), "A5 outing_away rejects treat atomically")
	check(map.loadout.restore(backup_snap).is_empty(), "5-12 restore clean state after outing_away")

	# A2: busy lock blocks closing clinic and mode switching.
	view.set_busy(true)
	dialog.sync_busy()
	check(dialog.is_busy() and dialog.leave_button.disabled and dialog.conversation_tab.disabled, "A2 busy disables clinic exit and tabs")
	map._close_clinic()
	dialog.set_mode("conversation")
	check(dialog.visible and dialog.mode == "treatment", "A2 busy blocks _close_clinic and set_mode")
	view.set_busy(false)
	dialog.sync_busy()

	# A3 / A5: Snapshot path rejection and save failure via real UI click show coral-red adaptive error atomically.
	var work_path := SaveSlots.working_path()
	var quick_path := SaveSlots.quick_path()
	var quick_abs := ProjectSettings.globalize_path(quick_path)
	check(not FileAccess.file_exists(work_path) and not FileAccess.file_exists(quick_path), "empty isolated checkpoint slots")
	var playtime := root.get_node_or_null("SavePlaytime")
	if playtime != null: playtime.set_process(false)
	map.player_status.set_resource("hp", max_hp - 20.0)
	map.loadout.spirit_stones = 10
	view.refresh()
	await settle()
	var pre_snap: Dictionary = map.loadout.snapshot()
	map.inventory_save_path = quick_path
	await click(view.confirm_button)
	check(map.loadout.snapshot() == pre_snap and map.player_status.resources.hp == max_hp - 20.0, "A5 snapshot path rejected atomically")
	var msg_font := view.message.get_theme_font("font")
	var msg_size := view.message.get_theme_font_size("font_size")
	var fit_h := msg_font.get_multiline_string_size(view.message.text, HORIZONTAL_ALIGNMENT_CENTER, view.message.size.x - 4.0, msg_size, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND | TextServer.BREAK_TRIM_EDGE_SPACES).y
	check(view.message.visible and view.message.text.contains("快照") and view.message.get_theme_color("font_color") == MapClinicTreatmentView.ERROR_COLOR and msg_size <= 16 and fit_h <= view.message.size.y, "A3 snapshot error displays coral-red text fitting 208x37 slot")
	map.inventory_save_path = SaveSlots.auto_path.get_base_dir().path_join("missing/5_12_fail.json")
	await click(view.confirm_button)
	check(map.loadout.snapshot() == pre_snap and view.message.text.contains("无法保存") and view.message.get_theme_color("font_color") == MapClinicTreatmentView.ERROR_COLOR, "A3 save failure displays coral-red text atomically")

	# B1 + B2: Working-path treatment commits, writes clinic_treatment quick save, and supports pending_quick retry + fresh registry reload.
	map.inventory_save_path = work_path
	await click(view.confirm_button)
	check(map.loadout.spirit_stones == 5 and map.player_status.resources.hp == max_hp, "B1 unblocked retry deducts 5 and heals to max")
	check(view.message.text == "诊治完成，气血已恢复。" and view.message.get_theme_color("font_color") == MapClinicTreatmentView.RECOVERY and view.confirm_button.disabled and view.confirm_button.mouse_default_cursor_shape == Control.CURSOR_ARROW, "B2/A3 treatment success shows green notice and arrow cursor")
	check(FileAccess.file_exists(quick_path), "B1 clinic treatment writes quick save checkpoint")
	var qraw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(quick_path))
	check(qraw.get("save_info", {}).get("checkpoint_reason", "") == "clinic_treatment" and int(qraw.get("spirit_stones", -1)) == 5 and int(qraw.get("growth", {}).get("resources", {}).get("hp", -1)) == CultivationGrowth.cents(max_hp), "B1 quick save records clinic_treatment reason, balance and healed hp")

	# Blocked quick-save -> commits main treatment and queues pending_quick -> retries cleanly once unblocked.
	map.player_status.set_resource("hp", max_hp - 40.0)
	view.refresh()
	await settle()
	var quick_tmp := quick_abs + ".tmp"
	DirAccess.make_dir_recursive_absolute(quick_tmp)
	SaveCheckpoints.cancel_pending_quick()
	await click(view.confirm_button)
	check(map.loadout.spirit_stones == 0 and map.player_status.resources.hp == max_hp, "B1 blocked quick-save still commits main treatment")
	check(SaveCheckpoints.pending_quick.get("save_info", {}).get("checkpoint_reason", "") == "clinic_treatment", "B1 blocked quick-save queues pending_quick")
	DirAccess.remove_absolute(quick_tmp)
	SaveCheckpoints.retry_pending(6.0, work_path, true)
	check(SaveCheckpoints.pending_quick.is_empty(), "B1 pending_quick retries cleanly once unblocked")
	qraw = JSON.parse_string(FileAccess.get_file_as_string(quick_path))
	check(int(qraw.get("spirit_stones", -1)) == 0, "B1 retried quick save has latest balance 0")

	# Fresh ContentRegistry reload matches committed state.
	var reg2 := ContentRegistry.new()
	check(reg2.load_base_content(), "A5 fresh reload registry")
	var reloaded: MapLoadoutState = MapLoadoutStore.create_state(reg2, reg2.get_board("base.board.bag")).state
	check(MapLoadoutStore.load_into(reloaded, work_path).is_empty() and reloaded.snapshot() == map.loadout.snapshot(), "A5 fresh registry reload matches committed clinic state")
