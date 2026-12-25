extends "res://tests/qingheyuan_tests.gd"
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const Files = preload("res://scripts/entry/save_file.gd")
const SECT := "base.map.quyu.qinglanzong"
const POINT := SECT+".point.n31"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/shilianmukui-20261122"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/session-%d.json"%Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1920,1080)
	var map := await boot("qinglanzong",POINT)
	current_scene = map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	var raw: Dictionary = map.loadout.snapshot()
	var saved := Departure.initial()
	saved.accepted_location = Departure.data.accepted_location
	saved.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test"]
	saved.token_received = true
	raw.quests[Departure.ID] = saved
	check(map.loadout.restore(raw).is_empty(),"legacy pre-trial snapshot restores")
	for entry: Dictionary in map.loadout.storage.entries():
		if entry.item_id=="base.map_item.qingshi_short_sword":
			check(map.loadout.equip_random(entry.instance_id),"test weapon equipped")
			break
	place(map,POINT)
	check(not Departure.battle_ready(map.loadout),"battle locked before explanation")
	map.qinglan_departure_controller.try_arrival(POINT)
	while not Departure.story(map.loadout).active.is_empty(): map._advance_dialogue()
	check(Departure.battle_ready(map.loadout) and not map.event_state.is_active(),"intro returns control without starting combat")
	var objectives: Array = QuestTracking.objectives(Departure.display_entry(map.loadout,{}))
	check(objectives.size()==1 and objectives[0].id=="trial_battle" and not objectives[0].text.contains("待开放"),"tracking points to the available trial once")
	check(not map.qinglan_departure_controller.try_arrival(POINT),"no automatic battle on arrival")
	check(map.qinglan_departure_controller.try_arrival(POINT,true),"click opens explicit choice")
	await capture("01-trial-choice")
	map.qinglan_departure_controller.finish()
	check(not map.travel.paused and Departure.battle_ready(map.loadout),"preparation dismissal permits retry")
	map.qinglan_departure_controller.try_arrival(POINT,true)
	# Failed entry keeps a reviewable retry choice and never changes quest progress.
	var path: String = map.inventory_save_path
	map.inventory_save_path = output+"/missing/failure.json"
	map._saved_loadout_revision = -1
	map.qinglan_departure_controller.start_trial()
	await create_timer(MapEventPicture.FADE_OUT_SECONDS+0.1).timeout
	await settle()
	check(map.qinglan_departure_controller.choices.visible and Departure.battle_ready(map.loadout),"failed save does not start or complete trial")
	map.inventory_save_path = path
	map.qinglan_departure_controller.start_trial()
	await create_timer(2.8).timeout
	var battle := current_scene
	check(battle!=map and battle.has_node("MapBattleReturn"),"actual battle opened")
	if battle==map: quit(1); return
	var manager: GameManager = battle.get_node("GameManager")
	var flow = battle.get_node("MapBattleReturn")
	manager.set_process(false)
	check(manager.startup_error.is_empty(),"battle valid: "+manager.startup_error)
	var enemy: PartyMemberState = manager.enemies[0]
	check(enemy.hp==500 and enemy.stamina==0 and enemy.spirit==0,"500 / 0 / 0 actual resources")
	check(enemy.armor_type=="轻甲" and enemy.maximum("armor")==0 and enemy.defense_element=="base.element.none","light armor type from wooden body, zero armor capacity")
	check(enemy.board.grid_size==Vector2i(4,4) and enemy.inventory.get_instances().size()==8,"4x4 eight-component layout")
	for i in 4:
		check(enemy.board.x_lines[i+1]-enemy.board.x_lines[i]==225 and enemy.board.y_lines[i+1]-enemy.board.y_lines[i]==225,"equal square cell "+str(i))
	check(MapEventRegistry.new().configure([Departure.data.battle],[POINT]).is_empty(),"trial event schema valid")
	var occupied := 0
	for item: Dictionary in enemy.inventory.get_instances():
		var definition := manager.registry.get_item(item.item_id)
		occupied += definition.grid_size.x*definition.grid_size.y
		check(definition.effects.is_empty() and definition.cooldown_usec==0 and definition.armor_capacity==0,"inert "+definition.id)
		check(ResourceLoader.exists(definition.icon_path),"art "+definition.id)
	check(occupied==16,"all sixteen cells occupied without overlap")
	check(manager.simulation.state.phase==GameState.Phase.PREPARATION,"requires explicit combat start")
	await capture("02-battle-preparation")
	manager.start_battle()
	var hp_before: float = manager.party[0].hp
	manager.simulation.advance(1.0)
	check(manager.party[0].hp==hp_before,"passive dummy causes no damage")
	for item: Dictionary in enemy.inventory.get_instances():
		check(int(manager.simulation.state.item_runtime.get(item.instance_id,{}).get("activation_count",0))==0,"no component activations")
	check(manager.request_retreat() and manager.simulation.state.finish_reason=="retreat","retreat command ends dummy battle immediately")
	flow._record_result()
	var ui = battle.get_node("MainUI")
	ui._refresh()
	check(ui._retreat_dialog.visible and ui._result_heading.text=="战斗失败" and ui._status.text=="战斗失败","assessment retreat shows battle failure")
	await capture("05-retreat-result")
	check("trial_battle" not in manager._durable_snapshot.quests[Departure.ID].done,"retreat never counts as success")
	check((await flow.return_to_map()).is_empty(),"retreat returns")
	await settle()
	check(map.travel.current_node_id==POINT and not map.travel.paused,"retreat remains at assessment with free movement")
	check(map.qinglan_departure_controller.try_arrival(POINT,true),"retry available")
	map.qinglan_departure_controller.start_trial()
	await create_timer(2.8).timeout
	battle = current_scene
	if battle==map: check(false,"retry starts"); quit(1); return
	manager = battle.get_node("GameManager")
	flow = battle.get_node("MapBattleReturn")
	manager.set_process(false)
	manager.start_battle()
	manager.simulation.advance(65.0)
	flow._record_result()
	check(manager.simulation.state.finish_reason=="timeout" and manager.simulation.state.finished_at_usec==60_000_000,"real trial times out at sixty seconds")
	ui = battle.get_node("MainUI")
	ui._refresh()
	check(ui._result_heading.text=="考核失败" and ui._status.text=="考核失败" and ui._loot_label.text.contains("调整阵盘"),"timeout screen explains assessment failure and retry")
	await capture("04-trial-timeout")
	# Reject only the retained map restore, after the timeout and landing commit.
	var bag_id := "base.map_item.bag_board"
	var bag_record: Dictionary = map.loadout.records[bag_id]
	map.loadout.records.erase(bag_id)
	check((await flow.return_to_map()) == "持有单位引用未知物品。" and current_scene == battle and not flow._returning, "timeout can retry after retained map rejects its landing")
	map.loadout.records[bag_id] = bag_record
	var saved_landing := Files.read(path)
	var saved_trial: Dictionary = saved_landing.quests[Departure.ID]
	check(saved_landing.map_location.point_id == POINT and saved_trial.active == "trial_retry" and saved_trial.trial_needs_rest, "timeout guidance and N31 already committed before map recovery")
	check((await flow.return_to_map()).is_empty(),"timeout returns to original node")
	await settle()
	var retried := Files.read(path)
	check(retried.quests[Departure.ID] == saved_trial and retried.growth.resources == saved_landing.growth.resources and map.travel.current_node_id == POINT, "timeout retry keeps identical saved quest, resources and landing")
	for key: String in retried.growth.resources:
		check(retried.growth.resources[key] == CultivationGrowth.cents(map.player_status.resources[key]), "recovered trial map agrees with the file: " + key)
	check(Departure.story(map.loadout).active=="trial_retry" and "trial_battle" not in Departure.story(map.loadout).done,"timeout starts advice without granting success")
	check(Departure.needs_trial_rest(map.loadout) and QuestTracking.objectives(Departure.display_entry(map.loadout,{}))[0].targets[0].point_id==Departure.data.trial_rest_location.point_id,"real timeout return points to rest node")
	while not Departure.story(map.loadout).active.is_empty(): map._advance_dialogue()
	check(Departure.battle_ready(map.loadout),"rest and adjust advice leaves retry available")
	map.qinglan_departure_controller.try_arrival(POINT,true)
	map.qinglan_departure_controller.start_trial()
	await create_timer(2.8).timeout
	battle = current_scene
	if battle==map: check(false,"retry after timeout starts"); quit(1); return
	manager = battle.get_node("GameManager")
	flow = battle.get_node("MapBattleReturn")
	manager.set_process(false)
	manager.start_battle()
	# Exercise real damage and normal result detection, not a fabricated victory flag.
	for i in 2:
		manager.simulation.t01.damage(manager.party[0],manager.enemies[0],250.0,"钝击","none",0,{"label":"测试攻击"},false,{})
	manager.simulation.advance(0.1)
	check(manager.enemies[0].hp==0 and manager.simulation.state.result=="victory","500 real damage produces authoritative victory")
	var original_enemy_id: String = manager.enemies[0].definition.id
	manager.enemies[0].definition.id = "base.enemy.huiji_shanlang"
	var mismatch: String = flow._award_victory()
	manager.enemies[0].definition.id = original_enemy_id
	check(not mismatch.is_empty() and "trial_battle" not in manager._durable_snapshot.quests[Departure.ID].done, "substitute cannot pass the timed trial")
	flow.save_path = output+"/missing/victory.json"
	flow._record_result()
	check(not flow.reward_error.is_empty() and "trial_battle" not in manager._durable_snapshot.quests[Departure.ID].done,"failed result save does not publish success")
	flow.save_path = path
	flow._record_result()
	check(flow.reward_error.is_empty() and "trial_battle" in manager._durable_snapshot.quests[Departure.ID].done,"victory commits progress")
	ui = battle.get_node("MainUI")
	ui._refresh()
	check(not ui._retreat_dialog.visible and ui.victory_banner.visible and ui._status.text=="战斗胜利","assessment success uses the victory banner")
	ui.victory_banner.dismiss()
	check(ui.victory_rewards.visible and manager.loot_summary.contains("木傀考核通过"),"assessment continues to victory rewards")
	await capture("06-victory-result")
	manager.request_battle_review()
	check(ui.replay_active and not ui.victory_rewards.visible,"assessment rewards open victory replay")
	var committed := manager._durable_snapshot.duplicate(true)
	flow._record_result()
	check(manager._durable_snapshot==committed and manager.loot_item_ids.is_empty(),"idempotent victory, no invented drops")
	check((await flow.return_to_map()).is_empty(),"victory returns")
	await settle()
	check(Departure.story(map.loadout).active=="trial_passed","post-victory story begins")
	check(not Departure.needs_trial_rest(map.loadout),"victory clears pending rest guidance")
	check(Departure.event("trial_passed",map.loadout).lines[1].contains("考得漂亮"),"fast victory receives examiner praise")
	map._advance_dialogue()
	await capture("03-trial-passed")
	map.deactivate_location()
	map.queue_free()
	await settle()
	map = await boot("qinglanzong")
	current_scene = map
	map.activate_location()
	await settle()
	check(Departure.story(map.loadout).active=="trial_passed" and Departure.story(map.loadout).line==1,"disk reload resumes result dialogue")
	check(Departure.event("trial_passed",map.loadout).lines[1].contains("考得漂亮"),"praise survives disk reload")
	while not Departure.story(map.loadout).active.is_empty(): map._advance_dialogue()
	check(not Departure.battle_ready(map.loadout) and map.qinglan_departure_controller.try_arrival(POINT,true),"after admission the node offers a replay")
	check(map.qinglan_departure_controller.fight_button.text=="再次挑战","replay is distinct from the admission exam")
	map.qinglan_departure_controller.finish()
	check(Departure.display_entry(map.loadout,{}).stage_id=="trial_cleared","task panel reflects actual success")
	objectives = QuestTracking.objectives(Departure.display_entry(map.loadout,{}))
	check(objectives.size()==1 and objectives[0].id=="registration","completed trial leaves clear registration guidance")
	var result := {"checks":checks,"failures":failures}
	FileAccess.open(output+"/validation.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("PUPPET "+JSON.stringify(result))
	map.deactivate_location()
	map.queue_free()
	quit(1 if failures else 0)
