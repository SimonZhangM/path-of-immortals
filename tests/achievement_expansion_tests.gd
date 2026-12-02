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
	check(view.entries.size()==20 and view.total==46,"20 visible series,46 published tiers")
	check(view.entries.filter(func(r): return not r.tiers[0].available).size()==2,"two fully future series visible")
	for id in ["mastery","bosses"]:
		for n in range(1,4):
			var t := find_tier(state,"base.achievement.%s.%d"%[id,n])
			check(not t.is_empty() and not t.available and not t.ready,"future tier is visible but not eligible")
	check(not find_tier(state,"base.achievement.pill_variety.3").available,"twentieth pill is a visible future tier")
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

func replay_battle(seconds: float, win: bool, fail_save := false) -> void:
	var controller = map.qinglan_departure_controller
	check(controller.try_arrival(D.data.battle.point_id,true),"deliberate click opens repeat trial")
	await settle()
	check(controller.fight_button.text=="再次挑战" and controller.choices.visible,"replay label and choice shown")
	var story_before: Dictionary=D.story(map.loadout).duplicate(true)
	var tracking_before: Dictionary=map.loadout.quest_tracking.duplicate(true)
	var old_best: int=map.loadout.achievements.trial_best_usec
	await click(controller.fight_button)
	await create_timer(2.8).timeout
	var battle := current_scene
	check(battle!=map and battle.has_node("MapBattleReturn"),"repeat button launches actual battle")
	if battle==map: return
	var game: GameManager=battle.get_node("GameManager")
	game.set_process(false)
	game.start_battle()
	game.simulation.timeline.set_all(game.party[0],false)
	check(game.enemies[0].hp==500 and game.enemies[0].definition.battle_time_limit_seconds==60,"repeat uses original standard dummy")
	game.simulation.advance(seconds)
	if win:
		game.simulation.t01.damage(game.party[0],game.enemies[0],500,"钝击","none",game.simulation.state.time_usec,{"label":"验收攻击"},false,{})
		game.simulation.advance(.1)
	var flow = battle.get_node("MapBattleReturn")
	if fail_save:
		flow.save_path=EXP_OUT+"missing/save.json"
		flow._record_result()
		check(not flow.reward_error.is_empty() and game._durable_snapshot.achievements.trial_best_usec==old_best,"failed victory save preserves previous best")
		flow.save_path=map.inventory_save_path
	flow._record_result()
	check(flow.reward_error.is_empty(),"replay settles successfully")
	check(game.simulation.state.result==("victory" if win else "defeat"),"actual replay result")
	check(game.loot_summary.contains("挑战") and not game.loot_summary.contains("与执事交谈"),"repeat result avoids replaying admission instructions")
	await flow.return_to_map()
	await settle()
	check(current_scene==map and not map.event_state.is_active(),"returns to same map without auto-opening story or trial")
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
	AudioServer.set_bus_mute(0,true)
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
	check(D.trial_replay_ready(map.loadout) and not D.battle_ready(map.loadout),"repeat is separate from initial story trial")
	check(not map.qinglan_departure_controller.try_arrival(D.data.battle.point_id),"passing the node does not auto-open repeat")
	await replay_battle(50,true)
	check(not find_tier(map.loadout,TRIAL).ready,"slow victory gives no trial achievement")
	await replay_battle(40,true,true)
	check(find_tier(map.loadout,TRIAL).ready and A.bonuses(map.loadout.achievements).crit_bp==0,"faster victory is saved as ready without auto-bonus")
	check(map.achievement_controller.claim(map,TRIAL).is_empty(),"claim repeat achievement through real saved controller")
	check(A.bonuses(map.loadout.achievements).crit_bp==50,"real claim grants0.5pp")
	await replay_battle(60,false)
	check(MapLoadoutStore.load_into(state,path).is_empty() and state.achievements.trial_best_usec==map.loadout.achievements.trial_best_usec and A.bonuses(state.achievements).crit_bp==50,"reload preserves best and one reward")
	await preview_panels()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("ACHIEVEMENT EXPANSION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
