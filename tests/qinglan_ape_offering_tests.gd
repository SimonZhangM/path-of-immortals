extends "res://tests/river_quest_tests.gd"

const ROAD := "base.map.quyu.qinglanshandao"
const GUARD := ROAD+".point.n18"
const CAVE := ROAD+".point.n19"
const EVENT := "base.map_event.qinglanshandao.encounter_n18"
const FRUIT := "base.material.yanbilingyuan_shanlingguo"
const HOME := "base.warehouse.qingshizhen.home"

func walk(point: String) -> void:
	check(map.travel.request_destination(point),"route available to "+point)
	map.travel.advance(30.0)
	map.player.present(map.travel)
	check(map.travel.current_node_id==point,"arrived at "+point)

func fruits() -> int:
	return state.storage.quantities_by_item().get(FRUIT,0)

func press_key(code: Key) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.pressed = true
	root.push_input(input,true)
	input.pressed = false
	root.push_input(input,true)

func reach_choice() -> void:
	check(map.event_state.phase=="dialogue" and map.dialogue.visible and not map.encounter_dialog.visible,"dialogue precedes battle")
	for i in 6:
		if map.event_state.phase!="dialogue": break
		map._advance_dialogue()
	check(map.event_state.phase=="dialogue_paused" and map.offering_choices.visible,"prompt pauses for a choice")
	map._advance_dialogue()
	check(map.event_state.phase=="dialogue_paused" and not map.reward_dialog.visible,"ordinary advance cannot answer")

func fight(outcome: String) -> void:
	map.encounter_dialog.select_action(1)
	map.encounter_dialog.fight_button.pressed.emit()
	var presentation := root.get_node("MapPresentation")
	while current_scene==map or presentation.transitioning: await process_frame
	var battle := current_scene
	var manager: GameManager = battle.get_node("GameManager")
	manager.set_process(false)
	check(manager.enemy_id=="base.enemy.yanbilingyuan_shouxue","guard battle starts with the correct opponent")
	manager.start_battle()
	manager.simulation._finish(outcome,1000000)
	manager._process(0)
	check((await battle.get_node("MapBattleReturn").return_to_map()).is_empty(),"return after "+outcome)
	await settle()
	check(current_scene==map and not map.travel.paused,"battle returned to the map")

func pass_days(days: int) -> void:
	var later := state.snapshot()
	check(WorldCalendar.advance(later.calendar,days,"base.test.ape")=="" and state.restore(later)=="","calendar advances")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/qinglan-ape-20261217/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,ROAD,17)
	await switch_to("qinglanshandao",17)
	if not map.startup_error.is_empty(): quit(1); return
	var crossing := ROAD+".route.r18"
	var route: MapRoute = map.content.get_node("Routes/R18_N17_N18")
	check(not route.visible and route.display_spans().is_empty(),"unopened trail has no dashes or discovery hints")
	check(not map.travel.request_destination(GUARD) and map.travel.shortest_path(ROAD+".point.n17",CAVE).is_empty(),"unopened trail blocks access to guard and cave")
	# Simulate an open approach only in this fixture to exercise the guard.
	map.travel.unopened_routes.erase(crossing)
	map._exploration_presented = false
	map._visit_exploration(ROAD+".point.n17")
	walk(GUARD)
	check(fruits()==0 and map.encounter_dialog.visible and not map.dialogue.visible,"no fruit goes straight to encounter")
	check(not map.travel.request_destination(CAVE),"guard blocks route")
	map._retreat_encounter()
	var fixture := state.snapshot()
	for i in 3: fixture.owned_units["test.fruit.%d"%i] = FRUIT
	check(state.restore(fixture)=="" and state.transfer_warehouse(HOME,FRUIT,false)=="","store fruit")
	walk(GUARD)
	check(map.encounter_dialog.visible and fruits()==0,"warehouse does not trigger the choice")
	map._retreat_encounter()
	check(state.transfer_warehouse(HOME,FRUIT,true,false,2)=="" and fruits()==2,"two in bag and one in warehouse")
	walk(GUARD)
	reach_choice()
	if failures>0: quit(1); return
	var row: HBoxContainer = map.offering_choices
	check(row.get_child(0).has_focus() and row.get_child(0).text=="给它水果" and row.get_child(1).text=="算了，不给了","inline buttons and default focus")
	await shot("choice")
	press_key(KEY_RIGHT)
	check(row.get_child(1).has_focus(),"keyboard selects decline")
	press_key(KEY_ESCAPE)
	check(map.is_system_menu_open() and row.visible and fruits()==2,"menu does not choose a branch")
	press_key(KEY_ESCAPE)
	await settle()
	check(not map.is_system_menu_open() and row.get_child(1).has_focus(),"resume preserves focus")
	press_key(KEY_SPACE)
	check(map.encounter_dialog.visible and not map.dialogue.visible and not row.visible and fruits()==2,"declining preserves fruit and opens encounter")
	await fight("retreat")
	check(map.travel.current_node_id==ROAD+".point.n17" and fruits()==2 and not map.travel.request_destination(CAVE),"retreat leaves the guard")
	walk(GUARD)
	reach_choice()
	await click(row.get_child(1))
	check(map.encounter_dialog.visible and not map.encounter_dialog.fight_button.disabled,"mouse can also decline")
	var earlier_rewards := state.battle_rewards.keys()
	await fight("victory")
	# The guard can drop the very fruit used for the peaceful route.
	var expected := 2
	for receipt in state.battle_rewards:
		if receipt not in earlier_rewards:
			expected += state.battle_rewards[receipt].drops.count(FRUIT)
	check(fruits()==expected and map.travel.current_node_id==GUARD and not map.travel.hidden_points.has(CAVE),"victory opens the route without spending fruit")
	check(state.encounter_cooldowns[EVENT]==WorldCalendar.current_day(state.calendar)+20,"ordinary victory retains its 20-day deadline")
	pass_days(19)
	check(not map.event_state.target_available(GUARD) and not map.travel.shortest_path(GUARD,CAVE).is_empty(),"open through day 19")
	pass_days(1)
	check(map.event_state.target_available(GUARD) and not map.travel.request_destination(CAVE),"on day 20 the guard closes the route")
	check(map._try_start_event(GUARD,"click",true),"clicking the renewed guard works")
	reach_choice()
	var rewards := state.battle_rewards.duplicate(true)
	var before := state.achievements.duplicate(true)
	var prompt: String = map.dialogue.text_label.get_parsed_text()
	map.inventory_save_path = directory+"missing/retry.json"
	await click(row.get_child(0))
	check(map.dialogue.error_label.visible and map.dialogue.error_label.text.contains("保存") and map.dialogue.text_label.get_parsed_text()==prompt,"failed offering keeps original prompt and separate error")
	check(fruits()==expected and row.visible and map.event_state.target_available(GUARD) and map.travel.hidden_points.has(CAVE),"failed save takes nothing and permits retry")
	map.inventory_save_path = path
	await click(row.get_child(0))
	expected -= 1
	check(fruits()==expected and state.warehouses[HOME].size()==1 and not row.visible and not map.dialogue.error_label.visible,"one loose fruit consumed")
	check(map.dialogue.visible and map.event_state.current_line().contains("接住") and not map.encounter_dialog.visible,"departure without battle")
	map._answer_offering(true)
	check(fruits()==expected and state.battle_rewards==rewards,"no duplicate cost or battle loot")
	# Saving reconciles playtime. Compare only battle progress and receipts.
	check(state.achievements.counters.kills==before.counters.kills and state.achievements.counters.flawless_kills==before.counters.flawless_kills,"no kill or flawless kill")
	check(state.achievements.receipts==before.receipts and state.achievements.sets==before.sets,"no battle or ape achievement credit")
	map._advance_dialogue()
	check(map.event_state.current_line().contains("这就走了"),"surprised reaction follows the departure")
	if render: await create_timer(0.8).timeout
	await shot("surprise")
	map._advance_dialogue()
	map._advance_dialogue()
	check(not map.event_state.is_active() and not map.travel.paused and not map._try_start_event(GUARD,"click",true),"free movement, guard cannot reopen")
	MapEventState.begin_session()
	await switch_to("qinglanshandao",18)
	pass_days(60)
	check(fruits()==expected and not map.event_state.target_available(GUARD) and not map.content.get_node("Points/N18/Sign").visible,"peace survives reload and three respawn cycles")
	check(map.event_state.target_available(ROAD+".point.n17"),"other encounters are unaffected")
	walk(CAVE)
	var hint: String = map.event_registry.events[EVENT].offering.passage_hint
	var notice: Label = map.status_header._save_notice
	check(not hint.strip_edges().is_empty() and notice.is_visible_in_tree() and notice.text == hint, "show configured cave notice")
	check(not map.travel.paused and not map.is_exit_open(),"reserved entrance without a fake transfer")
	await shot("entrance")
	walk(GUARD)
	check(not map.event_state.is_active() and fruits()==expected,"return journey stays clear")
	check(map.travel.request_destination(ROAD+".point.n17"),"a legacy save beyond the closure can leave")
	map.travel.advance(30.0)
	check(map.travel.current_node_id == ROAD+".point.n17" and not map.travel.request_destination(GUARD),"leaving the cave side never unlocks the entrance")
	Meta.stop()
	map.deactivate_location()
	map.free()
	root.get_node("MapPresentation").music.stop()
	print("QINGLAN_APE: %d checks, %d failures, %s"%[checks,failures,directory])
	quit(1 if failures else 0)
