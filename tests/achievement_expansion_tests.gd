extends "res://tests/achievement_tests.gd"
const D = preload("res://scripts/quests/qinglan_departure_quest.gd")
const AchievementPanel = preload("res://scripts/map/map_achievement_panel.gd")
const EXP_OUT := "res://artifacts/achievement-expansion-20261127/"
const TRIAL := "base.achievement.trial.1"
var map

func settle() -> void:
	for i in 5: await process_frame

func find_tier(s, id: String) -> Dictionary:
	for row: Dictionary in A.view(s).entries:
		for t: Dictionary in row.tiers:
			if t.id==id: return t
	return {}

func expansion_model() -> void:
	state=fresh()
	var view := A.view(state)
	check(view.entries.size()==20 and view.total==47,"20 visible series, 47 published tiers")
	check(view.entries.filter(func(r): return not r.tiers[0].available).size()==2,"two fully future series visible")
	for id in ["mastery","bosses"]:
		for n in range(1,4):
			var t := find_tier(state,"base.achievement.%s.%d"%[id,n])
			check(not t.is_empty() and not t.available and not t.ready,"future tier is visible but not eligible")
	check(not find_tier(state,"base.achievement.pill_variety.3").available,"twentieth pill is a visible future tier")
	check(find_tier(state,"base.achievement.species.3").available and find_tier(state,"base.achievement.species.4").is_empty(), "20 species available, 40 hidden")
	for id in ["dungeons","volumes"]:
		check(find_tier(state,"base.achievement."+id+".1").is_empty(),"other future series stays hidden")
	var before := state.snapshot()
	for id in ["mastery","bosses"]:
		check(not A.claim(state,"base.achievement."+id+".1").is_empty() and state.snapshot()==before,"future claim cannot mutate state")
	check(A.validation_error().is_empty() and D.configuration_error().is_empty(),"catalog and replay copy validate")
	var bad := A.catalog().duplicate(true)
	bad.entries[0].preview="yes"
	check(not A.validation_error(bad).is_empty(),"invalid preview marker rejected")
	# Test the exact simulation-time boundary without changing combat timings.
	A.record_battle(state,"slow",[registry.get_enemy("base.enemy.shilianmukui")],true,45_000_001)
	check(not find_tier(state,TRIAL).ready,"one microsecond over45 is not excellent")
	A.record_battle(state,"exact",[registry.get_enemy("base.enemy.shilianmukui")],true,45_000_000)
	check(find_tier(state,TRIAL).ready and A.bonuses(state.achievements).crit_bp==0,"exact45 qualifies but grants nothing automatically")
	check(A.claim(state,TRIAL).is_empty() and A.bonuses(state.achievements).crit_bp==50,"explicit trial claim adds0.5pp crit")
	before=state.snapshot()
	check(not A.claim(state,TRIAL).is_empty() and state.snapshot()==before,"trial cannot be claimed twice")
	check(state.achievements.counters.kills==0 and state.achievements.counters.flawless_kills==0,"trial never counts as monster or flawless kill")
	state=fresh()
	state.quests[D.ID].done=["trial_battle"]
	check(not find_tier(state,TRIAL).ready,"old ordinary pass does not imply excellent")
	state.narrative.flags[D.EXCELLENT_FACT]=true
	check(find_tier(state,TRIAL).ready and state.achievements.trial_best_usec==0,"legacy excellent fact qualifies without fabricated elapsed time")
	state.is_test_save=true
	check(find_tier(state,TRIAL).ready and A.claim(state,TRIAL).is_empty(),"test save can collect recorded legacy award")

func trial_fixture() -> MapLoadoutState:
	var s := fresh()
	var raw := s.snapshot()
	raw.growth=CultivationGrowth.initial(1)
	raw.growth.resources={"hp":7000,"stamina":10000,"spirit":10000}
	raw.placements=[]
	raw.owned_units["replay.sword"]="base.map_item.qingshi_short_sword"
	var story := D.initial()
	story.accepted_location=D.data.accepted_location
	story.token_received=true
	story.done=["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed"]
	raw.quests[D.ID]=story
	raw.narrative.flags.erase(D.EXCELLENT_FACT)
	raw.map_location=D.data.locations.trial_intro.duplicate(true)
	check(s.restore(raw).is_empty(),"post-trial ordinary save restores")
	s.storage.take_one("replay.sword")
	check(s.inventory.add_item("replay.sword","base.map_item.qingshi_short_sword",Vector2i.ZERO),"trial has an affordable attack")
	return s

func click(button: Control) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position=button.get_global_rect().get_center()
	root.push_input(motion,true)
	await settle()
	for pressed in [true,false]:
		var input := InputEventMouseButton.new()
		input.position=motion.position
		input.button_index=MOUSE_BUTTON_LEFT
		input.pressed=pressed
		root.push_input(input,true)
		await settle()

func replay_battle(seconds: float, win: bool, fail_save := false, retreat_damage := -1) -> void:
	var controller = map.qinglan_departure_controller
	check(map._try_start_event(D.data.battle.point_id,"click",true),"deliberate node click opens repeat trial")
	await settle()
	var story_before: Dictionary=D.story(map.loadout).duplicate(true)
	var tracking_before: Dictionary=map.loadout.quest_tracking.duplicate(true)
	var old_best: int=map.loadout.achievements.trial_best_usec
	var old_progress: int=map.loadout.growth.progress
	var expected_gain := 0
	var old_layer: int = map.loadout.growth.layer
	var target := CultivationGrowth.target(map.loadout.growth)
	if "letters" in story_before.done:
		if win: expected_gain = 20
		elif retreat_damage >= 0: expected_gain = 2 * floori(retreat_damage / 50.0)
		var dialog: MapEncounterDialog=map.encounter_dialog
		check(dialog.visible and dialog.heading.text=="木傀练功" and dialog.rank_label.text=="炼气级","training dialog opens after prologue")
		if not dialog.visible: return
		check(dialog.action_descriptions[0].text=="以后再来" and dialog.enemy_description.text.contains("不限时"),"free practice copy")
		check(dialog.backing.texture.atlas.resource_path==D.data.trial_rules.training_background and dialog.training_summary.visible,"dedicated training background and rewards")
		check(dialog.retreat_button.visible and dialog.fight_button.visible and not dialog.intimidate_button.visible and not dialog.action_cards[2].visible and not dialog.disabled_masks[2].visible,"only bypass and fight appear")
		check(dialog.location_illustration.texture.resource_path=="res://assets/battle-qinglanzong-01-n31-v2.png","approved portrait illustration")
		check(dialog.armor_label.text=="轻甲" and dialog.attack_labels.all(func(label): return label.text.is_empty()),"wooden body supplies light armor type and no attacks")
		if win and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(EXP_OUT+"n31-encounter.png")==OK,"capture integrated encounter")
		await click(dialog.action_cards[1])
		await click(dialog.fight_button)
	else:
		check(controller.fight_button.text=="再次挑战" and controller.choices.visible,"original choice before the end of the prologue")
		await click(controller.fight_button)
	await create_timer(2.8).timeout
	var battle := current_scene
	check(battle!=map and battle.has_node("MapBattleReturn"),"repeat button launches actual battle")
	if battle==map: return
	var game: GameManager=battle.get_node("GameManager")
	var ui=battle.get_node("MainUI")
	check(ui.get_node("BattleBackground").texture.resource_path=="res://assets/battle-qinglanzong-shilianmukui-v2.png","approved landscape loaded normally")
	check(ui.game_audio._battle_track.resource_path=="res://assets/battle-qinglanzong.mp3" and ui.game_audio.music.playing and not ui.game_audio.music.stream.loop,"sect music plays with managed repeat")
	game.set_process(false)
	if fail_save and retreat_damage > 0:
		game.set_adjustment(true)
		var board: Dictionary = game.storage.entries().filter(func(row): return row.item_id == "base.map_item.qinglan_board_2")[0]
		var issue := game.board_change_error(board.instance_id)
		check(issue.is_empty() and game.change_board(board.instance_id), "switch from the ordinary bag before training: " + issue)
	game.start_battle()
	if win and "letters" in story_before.done and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(EXP_OUT+"n31-battle.png")==OK,"capture integrated battle")
	game.simulation.timeline.set_all(game.party[0],false)
	check(game.enemies[0].hp==500 and game.enemies[0].definition.battle_time_limit_seconds==60,"repeat uses original standard dummy")
	game.simulation.advance(seconds)
	var flow = battle.get_node("MapBattleReturn")
	var switched_resources := {}
	if fail_save and retreat_damage > 0:
		game.pause_battle()
		game.set_adjustment(true)
		check(not game.can_change_board(), "paused training locks the chosen board")
		for key: String in ["hp","stamina","spirit"]:
			game.simulation.t01.restore(game.party[0], key, 1000, game.simulation.state.time_usec)
			switched_resources[key] = CultivationGrowth.cents(game.party[0].get(key))
			check(switched_resources[key] > CultivationGrowth.cents(map.player_status.maxima[key]), "recovered above old board maximum: " + key)
		game.toggle_pause()
	if "letters" in story_before.done:
		check(game.simulation.time_limit_usec==0 and not game.simulation.state.is_finished(),"free practice stays active without a deadline")
	else:
		check(game.simulation.time_limit_usec==60000000,"admission rematch retains its deadline")
	var previous_growth: Dictionary = map.loadout.growth.duplicate(true)
	var previous_resources: Dictionary = map.player_status.resources.duplicate()
	if win:
		game.simulation.t01.damage(game.party[0],game.enemies[0],500,"钝击","none",game.simulation.state.time_usec,{"label":"验收攻击"},false,{})
		game.simulation.advance(.1)
	elif retreat_damage >= 0:
		if retreat_damage > 0:
			game.simulation.t01.damage(game.party[0],game.enemies[0],retreat_damage,"钝击","none",game.simulation.state.time_usec,{"label":"验收攻击"},false,{})
		if fail_save: flow.save_path=EXP_OUT+"missing/save.json"
		check(game.request_retreat(),"active training accepts retreat")
		check(game.simulation.state.finish_reason=="retreat","training retreat settles on the same command")
		if fail_save: check(not game.loot_error.is_empty(), "failed retreat save is reported before command returns")
		else:
			check(game.loot_summary == "本次练功获得修为 %d 点。" % expected_gain, "retreat summary is published before command returns")
			check(flow._recorded == (retreat_damage > 0) and map.event_state.is_active() == (retreat_damage == 0), "zero reward waits for landing, paid retreat closes on award")
	if fail_save:
		flow.save_path=EXP_OUT+"missing/save.json"
		flow._record_result()
		check(not flow.reward_error.is_empty() and game._durable_snapshot.achievements.trial_best_usec==old_best and game._durable_snapshot.growth.progress==old_progress,"failed award save preserves durable state")
		check(map.loadout.growth == previous_growth and map.player_status.resources == previous_resources and map.event_state.is_active(), "failed training save does not publish resources or close the encounter")
		flow.save_path=map.inventory_save_path
	flow._record_result()
	check(flow.reward_error.is_empty(),"replay settles successfully")
	var expected_reason := "retreat" if retreat_damage >= 0 else ("victory" if win else "timeout")
	check(game.simulation.state.finish_reason==expected_reason,"actual replay finish reason")
	check(not game.loot_summary.contains("与执事交谈"),"repeat result avoids replaying admission instructions")
	if "letters" in story_before.done:
		ui._refresh()
		check(ui._retreat_dialog.visible and ui._result_heading.text==("战斗结束" if win else "战斗终止"),"free practice uses the shared result dialog")
		check(ui._loot_label.visible and ui._loot_label.text.contains("本次练功获得修为 %d 点。"%expected_gain),"free practice dialog displays credited cultivation")
	var credited_resources: Dictionary = game._durable_snapshot.growth.resources.duplicate()
	var progress := old_progress + expected_gain * 100
	var leveled := progress >= target
	if leveled:
		progress -= target
		check(game._durable_snapshot.growth.layer == old_layer + 1 and credited_resources.hp > CultivationGrowth.cents(game.party[0].hp), "level gain adds HP to the saved balance after applying battle damage")
	flow._record_result()
	check(game._durable_snapshot.growth.progress == progress, "reward is applied exactly once")
	await flow.return_to_map()
	await settle()
	check(current_scene==map and not map.event_state.is_active(),"returns to same map without auto-opening story or trial")
	check(map.travel.current_node_id==D.data.battle.point_id and map.loadout.growth.progress == progress, "training settles on terrace with expected cultivation")
	if leveled:
		var saved_resources: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map.inventory_save_path)).growth.resources
		for key: String in ["hp", "stamina", "spirit"]:
			var value: int = credited_resources[key]
			check(map.loadout.growth.resources[key] == value and saved_resources[key] == value and CultivationGrowth.cents(map.player_status.resources[key]) == value, "post-level %s: awarded %s, map %s, disk %s" % [key, value, map.loadout.growth.resources[key], saved_resources[key]])
	if not switched_resources.is_empty():
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map.inventory_save_path))
		check(saved.board_id == "base.board.qinglan_2", "landing save uses the new board")
		for key: String in switched_resources:
			check(saved.growth.resources[key] == switched_resources[key], "landing save preserves recovered " + key)
			check(CultivationGrowth.cents(map.player_status.resources[key]) == switched_resources[key], "retained map preserves recovered " + key)
	if "letters" in story_before.done:
		check(map.content.get_node("Points/N31/Sign").visible and not map.loadout.encounter_cooldowns.has(D.data.battle.id),"persistent dummy sign without cooldown")
	check(D.story(map.loadout)==story_before and map.loadout.quest_tracking==tracking_before,"replay leaves main quest and tracking unchanged")
	check(D.trial_replay_ready(map.loadout) and not D.needs_trial_rest(map.loadout),"repeat remains available after victory or timeout")
	check(map.loadout.achievements.counters.kills==0 and map.loadout.achievements.counters.flawless_kills==0,"replays do not farm kill rewards")
	if not win: check(map.loadout.achievements.trial_best_usec==old_best,"timeout cannot replace best result")

func preview_panels() -> void:
	var panel := AchievementPanel.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.present(A.view(map.loadout))
	for category in ["training","battle"]:
		panel.select_category(category)
		await settle()
		var id := "base.achievement.mastery.1" if category=="training" else "base.achievement.bosses.1"
		check(panel.cards.has(id),"long-term goal appears in corresponding category")
		if not panel.cards.has(id): continue
		var card: Control=panel.cards[id]
		check(card.has_node("FutureAvailability") and not card.ready_group.visible and card.ready_button.disabled,"future card indicates later opening with no claim or progress control")
		check(card.get_node("FutureAvailability").get_rect().end.y<=card.size.y and card.reward_box.get_rect().end.y<=card.size.y,"future state and reward stay inside current card proportions")
		panel.list_scroll.scroll_vertical=roundi(card.position.y)
		await settle()
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(EXP_OUT+category+"-preview.png")==OK,"preview screenshot saved")
	panel.queue_free()

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(EXP_OUT)
	MapLoadoutStore.GameSaveSession.index_path=EXP_OUT+"index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,false)
	AudioServer.set_bus_volume_db(0,-60)
	root.size=Vector2i(1920,1080)
	expansion_model()
	state=trial_fixture()
	var path:=EXP_OUT+"replay.json"
	check(MapLoadoutStore.save(state,path).is_empty(),"save repeat fixture")
	map=load("res://scenes/maps/qinglanzong.tscn").instantiate()
	map.inventory_save_path=path
	map.arrival_point_id=D.data.battle.point_id
	map.defer_map_music=true
	root.add_child(map)
	current_scene=map
	await settle()
	check(map.startup_error.is_empty(),"sect map boot: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1);return
	map.activate_location()
	check(not map.content.get_node("Points/N31/Sign").visible,"training sign locked before prologue completion")
	check(D.trial_replay_ready(map.loadout) and not D.battle_ready(map.loadout),"repeat is separate from initial story trial")
	check(not map.qinglan_departure_controller.try_arrival(D.data.battle.point_id),"passing the node does not auto-open repeat")
	await replay_battle(50,true)
	check(not find_tier(map.loadout,TRIAL).ready,"slow victory gives no trial achievement")
	var saved_story:=D.story(map.loadout)
	saved_story.done.append_array(["registration","residence","letters"])
	saved_story.visited_peaks.assign(D.data.exploration.peaks.map(func(peak): return peak.id))
	D.sync_membership_flags(map.loadout)
	map.loadout.set_map_location(D.data.map_access.map_id,D.data.locations.root_test.point_id)
	map.loadout.quest_tracking=QuestTracking.normalized(map.loadout.quest_tracking,QuestTracking.entries(map.loadout))
	check(MapLoadoutStore.save(map.loadout,path).is_empty(),"persist the completed-prologue fixture before entering the battle")
	map.deactivate_location()
	map.queue_free()
	await settle()
	map=load("res://scenes/maps/qinglanzong.tscn").instantiate()
	map.inventory_save_path=path
	map.defer_map_music=true
	root.add_child(map)
	current_scene=map
	await settle()
	var beyond: String=D.data.map_access.map_id+".point.n03"
	check(map.travel.request_destination(beyond),"choose a destination beyond N31")
	map.travel.advance(30)
	await settle()
	check(map.travel.current_node_id==D.data.battle.point_id and map.event_state.phase=="encounter" and map.encounter_dialog.visible,"first intermediate N31 opens training and stops the route")
	if map.event_state.phase=="encounter": await click(map.encounter_dialog.retreat_button)
	check(not map.event_state.is_active() and map.travel.current_node_id==D.data.battle.point_id,"bypass stays on the terrace")
	check(map.travel.request_destination(beyond),"can leave the terrace after bypass")
	map.travel.advance(30)
	check(map.travel.request_destination(D.data.locations.root_test.point_id),"return past N31")
	map.travel.advance(30)
	check(map.travel.current_node_id==D.data.locations.root_test.point_id and not map.event_state.is_active(),"later intermediate arrival does not interrupt travel")
	check(map.travel.request_destination(D.data.battle.point_id),"choose the training point as destination")
	map.travel.advance(30)
	await settle()
	check(not map.encounter_dialog.visible and map.travel.current_node_id==D.data.battle.point_id,"later destination arrival stays quiet")
	for sample in [[500,0],[451,0],[450,2],[420,2],[175,12],[50,18]]:
		check(D.training_reward("retreat",sample[0],500)==sample[1],"retreat tiers at %s HP"%sample[0])
	await replay_battle(40,true,true)
	check(find_tier(map.loadout,TRIAL).ready and A.bonuses(map.loadout.achievements).crit_bp==0,"faster victory is saved as ready without auto-bonus")
	check(map.achievement_controller.claim(map,TRIAL).is_empty(),"claim repeat achievement through real saved controller")
	check(A.bonuses(map.loadout.achievements).crit_bp==50,"real claim grants0.5pp")
	await replay_battle(120,true)
	await replay_battle(90,false,true,80)
	await replay_battle(61,false,false,0)
	map.loadout.growth.progress = CultivationGrowth.target(map.loadout.growth) - 100
	check(MapLoadoutStore.save(map.loadout,path).is_empty(), "start last retreat one cultivation point below the next layer")
	await replay_battle(6,false,false,50)
	check("letters" in D.story(map.loadout).done,"extended practice and retreat preserve the completed prologue")
	check(MapLoadoutStore.load_into(state,path).is_empty() and state.achievements.trial_best_usec==map.loadout.achievements.trial_best_usec and A.bonuses(state.achievements).crit_bp==50,"reload preserves best and one reward")
	await preview_panels()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("ACHIEVEMENT EXPANSION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
