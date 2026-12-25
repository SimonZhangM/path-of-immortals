extends "res://tests/river_quest_tests.gd"

const NET_ID := "base.map_item.fishing_net"
const TOOLKIT_ID := "base.map_item.toolkit"
const HERB_ID := "base.material.zhixuecao"
const WarehouseTransfer = preload("res://scripts/map/map_warehouse_transfer.gd")

func _capture_preview(label: String) -> void:
	if OS.get_environment("SIDE_QUESTS_606_RENDER")!="1" or DisplayServer.get_name()=="headless": return
	var preview_dir := "res://artifacts/review-class6-06-fix/previews/"
	DirAccess.make_dir_recursive_absolute(preview_dir)
	await create_timer(0.65).timeout
	await settle()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(preview_dir+label+".png")

func _erase_item_from_bag(snapshot: Dictionary, item_id: String) -> void:
	var to_remove: Array[String] = []
	for unit_id: String in snapshot.owned_units:
		if snapshot.owned_units[unit_id]==item_id:
			to_remove.append(unit_id)
	for unit_id: String in to_remove:
		snapshot.owned_units.erase(unit_id)
		if snapshot.has("storage_order"): snapshot.storage_order.erase(unit_id)

func check_away(model: GDScript, action: String) -> void:
	var remote: MapLoadoutState = MapLoadoutStore.candidate(state).state
	remote.set_map_location(RiverQuest.TOWN,RiverQuest.TOWN+".point.n02")
	var before := remote.snapshot()
	var hash_before := FileAccess.get_sha256(path)
	check(model.command(remote,path,action)!="" and remote.snapshot()==before and FileAccess.get_sha256(path)==hash_before, "reject offsite "+model.ID+" "+action)

func run() -> void:
	create_timer(50).timeout.connect(func():
		print("TIMEOUT_REACHED checks=%d failures=%d"%[checks,failures])
		quit(2))
	directory = "res://artifacts/review-class6-06-fix/test-run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)

	# 1. B1: Key-item invariants (fishing_net & toolkit) + FishingNetQuest missing-net recovery
	await switch_to("baishacun",14)
	check(state.add_reward(FishingNetQuest.data.net_reward).is_empty(),"grant fishing_net for invariant check")
	check(state.add_reward(OldBenchQuest.data.tools_reward).is_empty(),"grant toolkit for invariant check")
	var shop_probe := MapShop.new()
	for key_id: String in [NET_ID, TOOLKIT_ID]:
		var item_def := state.registry.get_item(key_id)
		check(state.is_key_item(key_id) and item_def.is_key_item(),"key item flag set: "+key_id)
		check("关键物品" in item_def.tags,"key item tag set: "+key_id)
		check(not item_def.key_equipment_allowed() and not state.inventory.equipment_allowed(item_def),"cannot equip on board: "+key_id)
		check(not shop_probe._sale_allowed(state,key_id),"cannot sell key item: "+key_id)
		check(not state.warehouse_deposit_error(key_id).is_empty(),"warehouse_deposit_error rejects: "+key_id)
		var transfer_error: String = WarehouseTransfer.execute(state,"base.warehouse.qingshizhen",key_id,false,path,false,1)
		check(not transfer_error.is_empty(),"warehouse transfer blocks deposit: "+key_id)
		check(state.carried_owned().values().count(key_id)==1,"key item stays in bag after blocked deposit: "+key_id)

	# Legacy save: net_received=true, net missing from bag -> begin("returning") shows dismissable notice, never locks
	var net_missing := state.snapshot()
	_erase_item_from_bag(net_missing, NET_ID)
	net_missing.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	net_missing.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	net_missing.quests[HomecomingQuest.ID].accepted_location = HomecomingQuest.data.shop.map_id
	net_missing.quests[HomecomingQuest.ID].letter_received = true
	net_missing.quests[HomecomingQuest.ID].home_reunited = true
	net_missing.quests[FishingNetQuest.ID].accepted_location = FishingNetQuest.data.accepted_location
	net_missing.quests[FishingNetQuest.ID].net_received = true
	net_missing.quests[FishingNetQuest.ID].net_returned = false
	net_missing.quests[FishingNetQuest.ID].completed = false
	net_missing.map_location = FishingNetQuest.data.dock.duplicate(true)
	var net_err := state.restore(net_missing)
	check(net_err.is_empty(),"restore legacy missing-net fixture: "+net_err)
	if not net_err.is_empty(): quit(1); return
	check(MapLoadoutStore.save(state,path).is_empty(),"save legacy missing-net fixture")
	check(not FishingNetQuest.command(state,path,"begin","returning").is_empty(),"direct begin returning rejected when net missing")
	map.fishing_net_story_controller.begin("returning")
	check(FishingNetQuest.story(state).active.is_empty(),"begin missing net does not persist active returning")
	check(is_instance_valid(map.fishing_net_story_controller.recovery_dialog) and map.fishing_net_story_controller.recovery_dialog.visible,"missing net opens dismissable recovery notice")
	check(map.fishing_net_story_controller.recovery_dialog.message.text=="请将渔网放回行囊，再交给许伯。","missing net notice copy exact")
	map._advance_dialogue()
	check(map.fishing_net_story_controller.recovery_dialog.visible,"advance while recovery notice open does not bypass")
	map.fishing_net_story_controller.recovery_dialog.confirmed.emit()
	check(not map.fishing_net_story_controller.recovery_dialog.visible and not map.event_state.is_active() and not map.travel.paused,"confirming missing-net notice restores free travel")

	# Legacy save ALREADY stuck in returning reward_pending without net -> reward_dialog offers 返回取网 escape
	var net_pending := state.snapshot()
	net_pending.quests[FishingNetQuest.ID].active = "returning"
	net_pending.quests[FishingNetQuest.ID].line = 0
	net_pending.quests[FishingNetQuest.ID].location = FishingNetQuest.data.dock.duplicate(true)
	net_pending.quests[FishingNetQuest.ID].reward_pending = true
	check(state.restore(net_pending).is_empty(),"restore legacy stuck net reward_pending fixture")
	check_away(FishingNetQuest,"return_for_net")
	map.fishing_net_story_controller.present()
	check(map.reward_dialog.visible,"stuck net handover presents reward dialog")
	check(map.reward_dialog.accept_button.get_node("AcceptCaption").text=="返回取网","stuck net handover changes button to 返回取网")
	check(map.reward_dialog.error_label.text=="请将渔网放回行囊，再交给许伯。","stuck net handover displays missing-net error")
	await _capture_preview("b1_fishing_net_return_1080p")
	map._accept_reward()
	check(not map.reward_dialog.visible and FishingNetQuest.story(state).active.is_empty() and not FishingNetQuest.story(state).reward_pending,"clicking 返回取网 clears stuck returning state")
	check(not map.event_state.is_active() and not map.travel.paused,"after 返回取网 map travel resumes")

	# 2. A5 + B1: HerbQuest clinic treatment-tab error visibility, is_busy guard & legacy reward_pending recovery
	await switch_to("qingshizhen",32)
	var herb_fix := state.snapshot()
	for target: Dictionary in QuestState.definition.objectives: herb_fix.quests[QuestState.ID].counts[target.id] = target.required
	herb_fix.quests[QuestState.ID].story = QuestStory.migrated({"counts":herb_fix.quests[QuestState.ID].counts})
	herb_fix.quests[HerbQuest.ID].accepted_location = HerbQuest.data.accepted_location
	herb_fix.quests[HerbQuest.ID].completed = false
	herb_fix.spirit_stones = MapLoadoutState.MAX_INTEGER
	check(state.restore(herb_fix).is_empty(),"restore clinic herb fixture")
	for i in 3:
		check(state.add_reward({"id":"base.map_reward.test_zhixue_%d"%i,"item_id":HERB_ID,"quantity":1}).is_empty(),"grant zhixuecao #%d"%i)
	map._ensure_event_views()
	map.event_state.active_id = HerbQuest.data.clinic_event
	map.event_state._active_snapshot = map.event_registry.events[HerbQuest.data.clinic_event]
	map.event_state.phase = "clinic"
	map.travel.paused = true
	map._present_event_progress()
	map.clinic_dialog.set_mode("treatment")
	check(map.clinic_dialog.mode=="treatment" and not map.clinic_dialog.dialogue_note.visible,"clinic in treatment tab hides dialogue_note initially")
	# is_busy guard
	map.clinic_dialog.treatment_content.set_busy(true)
	map.clinic_dialog.sync_busy()
	map._begin_herb_delivery()
	check(map.event_state.phase=="clinic" and map.clinic_dialog.mode=="treatment","busy clinic blocks _begin_herb_delivery")
	map.clinic_dialog.treatment_content.set_busy(false)
	map.clinic_dialog.sync_busy()
	# delivery_error on treatment tab switches to conversation tab so note is visible
	map._begin_herb_delivery()
	check(map.event_state.phase=="clinic" and map.clinic_dialog.mode=="conversation","delivery_error switches clinic from treatment to conversation tab")
	check(map.clinic_dialog.dialogue_note.visible and not map.clinic_dialog.dialogue_note.text.is_empty(),"delivery_error text is visible to player")
	map._close_clinic()

	# HerbQuest legacy reward_pending with <3 herbs -> 返回补药 escape
	var herb_stuck := state.snapshot()
	_erase_item_from_bag(herb_stuck, HERB_ID)
	herb_stuck.spirit_stones = 10
	herb_stuck.quests[HerbQuest.ID].active = "delivery"
	herb_stuck.quests[HerbQuest.ID].line = HerbQuest.data.scenes.delivery.lines.size()-1
	herb_stuck.quests[HerbQuest.ID].location = HerbQuest.data.clinic.duplicate(true)
	herb_stuck.quests[HerbQuest.ID].reward_pending = true
	check(state.restore(herb_stuck).is_empty(),"restore legacy herb delivery reward_pending with 0 herbs")
	map.herb_story_controller.present()
	check(map.reward_dialog.visible and map.reward_dialog.accept_button.get_node("AcceptCaption").text=="返回补药","missing herb reward_pending shows 返回补药 button")
	check(map.reward_dialog.error_label.text.contains("止血草"),"missing herb reward_pending shows herb requirement error")
	map._accept_reward()
	check(not map.reward_dialog.visible and HerbQuest.story(state).active.is_empty() and not HerbQuest.story(state).reward_pending,"clicking 返回补药 clears stuck herb delivery")
	check(not map.event_state.is_active() and not map.travel.paused,"after 返回补药 map travel resumes")

	# 3. A1 + A2 + B1: MapOldBenchStoryController
	var bench_fix := state.snapshot()
	bench_fix.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	bench_fix.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	bench_fix.quests[MerchantRoadQuest.ID].accepted_location = "base.map.quyu.qingshizhen"
	bench_fix.quests[MerchantRoadQuest.ID].stage = "completed"
	bench_fix.quests[MerchantRoadQuest.ID].town_talk_done = true
	bench_fix.quests[OldBenchQuest.ID] = OldBenchQuest.initial()
	bench_fix.quests[OldBenchQuest.ID].active = "intro"
	bench_fix.quests[OldBenchQuest.ID].line = OldBenchQuest.data.scenes.intro.lines.size()-1
	bench_fix.quests[OldBenchQuest.ID].location = OldBenchQuest.data.tree.duplicate(true)
	bench_fix.quests[OldBenchQuest.ID].choice_pending = true
	bench_fix.map_location = OldBenchQuest.data.tree.duplicate(true)
	var bench_err := state.restore(bench_fix)
	check(bench_err.is_empty(),"restore old bench choice_pending fixture: "+bench_err)
	if not bench_err.is_empty(): quit(1); return
	check_away(OldBenchQuest,"choose_yes")
	map.old_bench_story_controller.present()
	check(is_instance_valid(map.old_bench_story_controller.choices) and map.old_bench_story_controller.choices.visible,"old bench offer row opens")
	map.inventory_save_path = directory+"missing/fail.json"
	map.old_bench_story_controller.choose(true)
	var err_lbl: Label = map.old_bench_story_controller.choice_error
	check(not err_lbl.text.is_empty(),"choose save error populates error_label")
	check(err_lbl.get_theme_font_size("font_size")==17,"A1: choose error uses 17px error style")
	check(err_lbl.get_theme_color("font_color")==Color("ffb9a8"),"A1: choose error uses #ffb9a8 color")
	map.inventory_save_path = path
	map.old_bench_story_controller.finish()

	# A1: advance() during reward_pending must NOT re-open reward_dialog or wipe error/disabled state
	var bench_rp := state.snapshot()
	bench_rp.quests[OldBenchQuest.ID].accepted_location = OldBenchQuest.data.accepted_location
	bench_rp.quests[OldBenchQuest.ID].active = "collect"
	bench_rp.quests[OldBenchQuest.ID].line = 5
	bench_rp.quests[OldBenchQuest.ID].location = OldBenchQuest.data.smith.duplicate(true)
	bench_rp.map_location = OldBenchQuest.data.smith.duplicate(true)
	bench_rp.quests[OldBenchQuest.ID].choice_pending = false
	bench_rp.quests[OldBenchQuest.ID].reward_pending = true
	bench_rp.quests[OldBenchQuest.ID].tools_received = false
	check(state.restore(bench_rp).is_empty(),"restore old bench collect reward_pending fixture")
	map.old_bench_story_controller.present()
	map.reward_dialog.error_label.text = "保留报错"
	map.reward_dialog.accept_button.disabled = true
	map._advance_dialogue()
	check(map.reward_dialog.error_label.text=="保留报错" and map.reward_dialog.accept_button.disabled,"A1: clicking dialogue under reward_pending preserves reward_dialog error and lock")
	map.reward_dialog.hide()
	map.old_bench_story_controller.finish()

	# A2: repair mid-dialogue missing tool recovery clears persisted active="repair"
	var bench_repair := state.snapshot()
	_erase_item_from_bag(bench_repair, TOOLKIT_ID)
	bench_repair.quests[OldBenchQuest.ID].accepted_location = OldBenchQuest.data.accepted_location
	bench_repair.quests[OldBenchQuest.ID].tools_received = true
	bench_repair.quests[OldBenchQuest.ID].iron_used = false
	bench_repair.quests[OldBenchQuest.ID].repaired = false
	bench_repair.quests[OldBenchQuest.ID].tools_returned = false
	bench_repair.quests[OldBenchQuest.ID].active = "repair"
	bench_repair.quests[OldBenchQuest.ID].line = 0
	bench_repair.quests[OldBenchQuest.ID].location = OldBenchQuest.data.tree.duplicate(true)
	bench_repair.quests[OldBenchQuest.ID].reward_pending = false
	bench_repair.quests[OldBenchQuest.ID].choice_pending = false
	bench_repair.map_location = OldBenchQuest.data.tree.duplicate(true)
	check(state.restore(bench_repair).is_empty(),"restore old bench repair missing-tool fixture")
	check(MapLoadoutStore.save(state,path).is_empty(),"save repair missing-tool fixture")
	map.old_bench_story_controller.present()
	map._advance_dialogue()
	check(is_instance_valid(map.old_bench_story_controller.recovery_dialog) and map.old_bench_story_controller.recovery_dialog.visible,"repair missing tool opens recovery_dialog")
	map.old_bench_story_controller.recovery_dialog.confirmed.emit()
	check(OldBenchQuest.story(state).active.is_empty(),"A2: confirming repair recovery clears saved.active in memory")
	check(not map.old_bench_story_controller.recovery_dialog.visible and not map.event_state.is_active(),"A2: confirming repair recovery closes dialog and releases map")
	var reloaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(reloaded,path).is_empty(),"reload disk after repair recovery")
	check(OldBenchQuest.story(reloaded).active.is_empty(),"A2: repair recovery persisted cleared active on disk")

	# B1: OldBench returning reward_pending without toolkit -> 返回取物 escape
	var bench_ret := state.snapshot()
	bench_ret.quests[OldBenchQuest.ID].iron_used = true
	bench_ret.quests[OldBenchQuest.ID].repaired = true
	bench_ret.quests[OldBenchQuest.ID].tools_returned = false
	bench_ret.quests[OldBenchQuest.ID].active = "returning"
	bench_ret.quests[OldBenchQuest.ID].line = 0
	bench_ret.quests[OldBenchQuest.ID].location = OldBenchQuest.data.smith.duplicate(true)
	bench_ret.map_location = OldBenchQuest.data.smith.duplicate(true)
	bench_ret.quests[OldBenchQuest.ID].reward_pending = true
	check(state.restore(bench_ret).is_empty(),"restore old bench returning reward_pending missing-tool fixture")
	check_away(OldBenchQuest,"cancel_missing_tool")
	map.old_bench_story_controller.present()
	check(map.reward_dialog.visible and map.reward_dialog.accept_button.get_node("AcceptCaption").text=="返回取物","old bench missing toolkit shows 返回取物")
	map._accept_reward()
	check(not map.reward_dialog.visible and OldBenchQuest.story(state).active.is_empty(),"clicking 返回取物 clears stuck old bench returning")

	# A1: finish() hides recovery_dialog if open
	map.old_bench_story_controller._show_recovery("测试提示")
	check(map.old_bench_story_controller.recovery_dialog.visible,"recovery_dialog shown")
	map.old_bench_story_controller.finish()
	check(not map.old_bench_story_controller.recovery_dialog.visible,"A1: finish() hides recovery_dialog")

	# 4. A3: MapDeerRestController battle_error in-memory recovery & revision sync
	await switch_to("diecuifeng",9)
	var deer_fix := state.snapshot()
	deer_fix.quests[DeerRestQuest.ID].stage = "battle"
	deer_fix.quests[DeerRestQuest.ID].accepted_location = DeerRestQuest.data.accepted_location
	deer_fix.quests[DeerRestQuest.ID].active = "decision"
	deer_fix.quests[DeerRestQuest.ID].line = 0
	deer_fix.quests[DeerRestQuest.ID].location = DeerRestQuest.data.tree.duplicate(true)
	deer_fix.quests[DeerRestQuest.ID].choice_pending = true
	deer_fix.quests[DeerRestQuest.ID].battle_started = false
	deer_fix.map_location = DeerRestQuest.data.tree.duplicate(true)
	check(state.restore(deer_fix).is_empty(),"restore deer decision fixture")
	map.deer_rest_controller.present()
	var decision_prompt := DialogueJournal.render_event_line(DeerRestQuest.event("decision"),0,state.narrative)
	# choose save failure keeps decision prompt alongside error
	map.inventory_save_path = directory+"missing/fail.json"
	map.deer_rest_controller.choose("fight")
	check(map.deer_rest_controller.choices.visible,"A3: choose save error keeps choices visible")
	check(map.dialogue.text_label.get_parsed_text()==decision_prompt and map.dialogue.error_label.visible and map.dialogue.error_label.text.contains("保存"),"A3: choose save error preserves decision prompt")
	# Normal fight commits and syncs _saved_loadout_revision
	map.inventory_save_path = path
	map.deer_rest_controller.choose("fight")
	check(map._saved_loadout_revision==state.revision,"A3: choose(fight) syncs _saved_loadout_revision")
	# Simulate battle start failure while disk is unwritable -> battle_error restores choices purely in memory
	map.inventory_save_path = directory+"missing/fail.json"
	map.deer_rest_controller.battle_error("战前存档失败，请重试。")
	check(map.deer_rest_controller.choices.visible,"A3: battle_error restores choices even when disk is unwritable")
	check(not map.deer_rest_controller.fight_button.disabled and not map.deer_rest_controller.leave_button.disabled,"A3: battle_error re-enables both choice buttons")
	check(map.dialogue.text_label.get_parsed_text()==decision_prompt and map.dialogue.error_label.visible and map.dialogue.error_label.text=="战前存档失败，请重试。","A3: battle_error preserves both prompt and retry message")
	await _capture_preview("a3_deer_battle_error_1080p")
	map._advance_dialogue()
	check(map.deer_rest_controller.choices.visible,"A3: clicking dialogue during battle_error choices does not dismiss choices")
	map.deer_rest_controller.choose("leave")
	check(not map.deer_rest_controller.choices.visible and not map.event_state.is_active() and not map.travel.paused,"A3: choosing leave after battle_error exits cleanly without disk write")
	map.inventory_save_path = path

	# Showing a pending reward restores its cursor without claiming an unsaved arrival.
	var deer_rp := state.snapshot()
	deer_rp.quests[DeerRestQuest.ID].stage = "cleared"
	deer_rp.quests[DeerRestQuest.ID].battle_started = true
	deer_rp.quests[DeerRestQuest.ID].active = "clear"
	deer_rp.quests[DeerRestQuest.ID].line = DeerRestQuest.data.scenes.clear.lines.size()-1
	deer_rp.quests[DeerRestQuest.ID].location = DeerRestQuest.data.tree.duplicate(true)
	deer_rp.quests[DeerRestQuest.ID].choice_pending = false
	deer_rp.quests[DeerRestQuest.ID].reward_pending = true
	check(state.restore(deer_rp).is_empty(),"restore deer reward_pending fixture")
	check_away(DeerRestQuest,"accept")
	map._saved_loadout_revision = -1
	map.event_state.line_index = 0
	map.deer_rest_controller.present()
	check(map.event_state.line_index==DeerRestQuest.data.scenes.clear.lines.size()-1,"A3: deer reward_pending syncs line_index")
	check(map._saved_loadout_revision==-1,"deer reward presentation does not acknowledge a save")
	check(map._save_loadout().is_empty() and map._saved_loadout_revision==state.revision,"ordinary retry saves pending state")
	map.reward_dialog.hide()
	map.deer_rest_controller.finish()

	# 5. A4: MerchantRoadQuest cooldown near MAX_DAY & null sign_motion safety
	await switch_to("qingshihewan",12)
	var merch_fix := state.snapshot()
	merch_fix.calendar.elapsed_days = WorldCalendar.MAX_DAY - int(merch_fix.calendar.start_day) - 3
	merch_fix.calendar.erase("last_action")
	merch_fix.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	merch_fix.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	merch_fix.quests[MerchantRoadQuest.ID] = MerchantRoadQuest.initial()
	merch_fix.quests[MerchantRoadQuest.ID].accepted_location = "base.map.quyu.qingshizhen"
	merch_fix.quests[MerchantRoadQuest.ID].stage = "battle"
	var merch_err := state.restore(merch_fix)
	check(merch_err.is_empty(),"restore near-MAX_DAY merchant battle fixture: "+merch_err)
	MerchantRoadQuest.record_victory(state, MerchantRoadQuest.data.battle.id)
	var cooldown_day := int(state.encounter_cooldowns.get(MerchantRoadQuest.data.ordinary_encounter_id, -1))
	check(cooldown_day==WorldCalendar.MAX_DAY+17,"A4: full 20-day cooldown even near MAX_DAY (got %d)"%cooldown_day)
	check(MapLoadoutStore.save(state,path).is_empty(),"A4: victory state near MAX_DAY saves cleanly")

	# Null sign_motion safety in MapMerchantStoryController.show_battle()
	var saved_motion = map.sign_motion
	map.sign_motion = null
	map.merchant_story_controller.show_battle()
	check(map.event_state.phase=="encounter" and map.event_state.active_id==MerchantRoadQuest.data.battle.id,"A4: show_battle works cleanly when sign_motion is null")
	map.sign_motion = saved_motion
	map._retreat_encounter()

	print("SIDE_QUESTS_606: %d checks, %d failures" % [checks,failures])
	map.deactivate_location()
	map.free()
	quit(1 if failures else 0)
