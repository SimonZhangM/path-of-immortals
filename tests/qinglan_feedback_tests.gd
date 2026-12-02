extends "res://tests/qingheyuan_tests.gd"
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const SECT := "base.map.quyu.qinglanzong"
var exit_calls := 0

func failed_return() -> String:
	exit_calls += 1
	await create_timer(0.3).timeout
	return "测试返回失败"

func click(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglan-feedback-20261123"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/session-%d.json"%Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1920,1080)
	var map := await boot("qinglanzong",SECT+".point.n30")
	current_scene = map
	map.activate_location()
	check(map.startup_error.is_empty(),"map starts")
	if not map.startup_error.is_empty(): quit(1); return
	var raw: Dictionary = map.loadout.snapshot()
	var saved := Departure.initial()
	saved.accepted_location = Departure.data.accepted_location
	saved.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion"]
	saved.token_received = true
	raw.quests[Departure.ID] = saved
	raw.growth.roots = ["metal","wood","water"]
	check(map.loadout.restore(raw).is_empty(),"root fixture valid")
	map.qinglan_departure_controller.try_arrival(SECT+".point.n30")
	for i in 4: map._advance_dialogue()
	var result: Control = map.dialogue.root_display
	check(result.visible and is_zero_approx(result.modulate.a),"roots begin transparent")
	await create_timer(0.95).timeout
	check(result.modulate.a>0.35 and result.modulate.a<0.65,"roots partially visible at one second")
	await capture("01-roots-mid-fade")
	var alpha := result.modulate.a
	map._advance_dialogue()
	check(result.modulate.a>=alpha,"next line does not restart reveal")
	await create_timer(1.1).timeout
	check(is_equal_approx(result.modulate.a,1.0),"roots finish fade after two seconds")
	await capture("02-roots-revealed")
	while not Departure.story(map.loadout).active.is_empty(): map._advance_dialogue()
	await create_timer(0.25).timeout
	check(not result.visible,"dismissal clears roots")
	place(map,SECT+".point.n31")
	map.qinglan_departure_controller.try_arrival(SECT+".point.n31")
	map.dialogue.set_line_text("准备好了。",false)
	map.dialogue._layout()
	await settle()
	for resolution: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await settle()
		check(absf(map.dialogue.next_marker.get_rect().get_center().y-map.dialogue.text_label.get_rect().get_center().y)<0.1,"triangle aligns to single-line text center at "+str(resolution))
		await capture("03-triangle-"+str(resolution.x))
	root.size = Vector2i(1920,1080)
	while not Departure.story(map.loadout).active.is_empty(): map._advance_dialogue()
	map.qinglan_departure_controller.try_arrival(SECT+".point.n31",true)
	await create_timer(MapEventPicture.FADE_IN_SECONDS+0.1).timeout
	var controller = map.qinglan_departure_controller
	var initial_position: Vector2 = controller.choices.position
	# A failed entry must restore both buttons and full opacity.
	var real_path: String = map.inventory_save_path
	map.inventory_save_path = output+"/missing/failure.json"
	map._saved_loadout_revision = -1
	click(controller.fight_button)
	check(controller._trial_starting and controller.choices.visible,"click starts fade without hiding buttons")
	controller.start_trial()
	await create_timer(0.08).timeout
	check(controller.choices.modulate.a>0 and controller.choices.modulate.a<1,"buttons fade progressively")
	check(absf(controller.choices.modulate.a-map.dialogue.picture.modulate.a)<0.05,"buttons and picture fade together")
	check(controller.choices.position.is_equal_approx(initial_position),"buttons stay in place while fading")
	await create_timer(MapEventPicture.FADE_OUT_SECONDS+MapEventPicture.FADE_IN_SECONDS+0.15).timeout
	check(current_scene==map and controller.choices.visible and not controller.fight_button.disabled and is_equal_approx(controller.choices.modulate.a,1.0),"entry failure restores choice")
	map.inventory_save_path = real_path
	click(controller.fight_button)
	await create_timer(2.8).timeout
	var battle := current_scene
	check(battle!=map and battle.has_node("MapBattleReturn"),"single battle opens after fade")
	if battle==map: quit(1); return
	var manager: GameManager = battle.get_node("GameManager")
	var ui = battle.get_node("MainUI")
	manager.set_process(false)
	manager.start_battle()
	manager.simulation.t01.damage(manager.party[0],manager.enemies[0],500.0,"钝击","none",0,{"label":"测试攻击"},false,{})
	manager.simulation.advance(0.1)
	battle.get_node("MapBattleReturn")._record_result()
	check(manager.simulation.state.result=="victory","actual dummy victory")
	ui._refresh()
	ui.victory_banner.reset()
	ui._show_victory_rewards()
	await settle()
	var cursors = root.get_node("CursorManager")
	var original_handler: Callable = ui.battle_exit_handler
	ui.battle_exit_handler = failed_return
	click(ui.victory_rewards.accept_button)
	check(ui.victory_rewards.accept_button.disabled,"leave disables repeat clicks")
	check(cursors.hover_state_for(ui.victory_rewards.accept_button)==GameCursorManager.State.INTERACT,"busy victory leave retains interact cursor")
	check(cursors.hover_state_for(ui._exit_button)==GameCursorManager.State.NORMAL or not ui._exit_button.is_visible_in_tree(),"hidden return button cannot impose forbidden cursor")
	click(ui.victory_rewards.accept_button)
	await create_timer(0.45).timeout
	check(exit_calls==1 and not ui.victory_rewards.accept_button.disabled,"failed return retries without duplicate calls")
	# Timeout/retreat return uses the shared confirmation busy state too.
	ui.victory_rewards.hide()
	ui._retreat_dialog.show()
	ui._retreat_dialog.set_busy(true)
	check(cursors.hover_state_for(ui._exit_button)==GameCursorManager.State.INTERACT,"busy timeout return retains interact cursor")
	ui._retreat_dialog.set_busy(false)
	ui._exit_button.disabled = true
	check(cursors.hover_state_for(ui._exit_button)==GameCursorManager.State.FORBIDDEN,"genuinely disabled return keeps forbidden cursor")
	ui._retreat_dialog.set_busy(false)
	ui._retreat_dialog.hide()
	ui._show_victory_rewards()
	ui.battle_exit_handler = original_handler
	click(ui.victory_rewards.accept_button)
	await create_timer(2.8).timeout
	check(current_scene==map and Departure.story(map.loadout).active=="trial_passed","actual leave returns to result dialogue")
	check(cursors.current_state!=GameCursorManager.State.FORBIDDEN,"no forbidden cursor after return")
	print("QINGLAN FEEDBACK: %d checks; %d failures"%[checks,failures])
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
