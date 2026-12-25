extends SceneTree
const OUT := "res://artifacts/battle-reward-escape-20261129/"
var checks := 0
var failures := 0
var exit_calls := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)
func key(code: Key, pressed := true, echo := false) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=pressed
	event.echo=echo
	root.push_input(event,true)
func settle() -> void:
	for i in 5: await process_frame
func fail_exit() -> String:
	exit_calls+=1
	await create_timer(0.1).timeout
	return "测试返回失败，可重试"
func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	root.get_node("SavePlaytime").set_process(false)
	MapLoadoutStore.GameSaveSession.index_path=OUT+"index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	AudioServer.set_bus_mute(0,true)
	var scene=load("res://scenes/main/main.tscn").instantiate()
	var game: GameManager=scene.get_node("GameManager")
	game.use_saved_loadout=true
	game.loadout_save_path=""
	game.enemy_id="base.enemy.chisong_liaozhu"
	var flow=load("res://scripts/map/map_battle_return.gd").new()
	flow.manager=game
	flow.save_path=OUT+"battle.json"
	flow.map_scene_path="res://scenes/maps/qingshihewan.tscn"
	var event: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshihewan_cliff_encounter.json"))
	var events:=MapEventRegistry.new()
	check(events.configure([event],[event.point_id]).is_empty(),"event registry")
	flow.events=MapEventState.new(events,{})
	flow.event_id=event.id
	flow.point_id=event.point_id
	flow._loot_rolls=[0,0,0,0,0]
	scene.add_child(flow)
	var ui=scene.get_node("MainUI")
	ui.battle_exit_handler=fail_exit
	root.add_child(scene)
	current_scene=scene
	game.set_process(false)
	game.loadout_save_path=flow.save_path
	check(game.startup_error.is_empty(),"actual battle startup")
	await settle()
	key(KEY_ESCAPE)
	await settle()
	check(exit_calls==0,"preparation Esc does not leave via reward shortcut")
	game.start_battle()
	game.simulation._finish("victory",0)
	game._process(0)
	ui._refresh()
	await settle()
	key(KEY_ESCAPE)
	await settle()
	check(exit_calls==0 and ui.victory_view==ui.VictoryView.BANNER,"banner Esc cannot skip into exit")
	for action in ["escape", "right", "cancel"]:
		ui.request_window_close()
		await settle()
		check(ui.is_close_confirm_open() and ui.victory_banner.visible, "confirm above banner")
		if action == "escape":
			key(KEY_ESCAPE)
			key(KEY_ESCAPE, false)
		else:
			var button = ui._close_dialog.cancel_button
			var point: Vector2 = button.get_global_transform_with_canvas() * (button.size * 0.5)
			for pressed in [true, false]:
				var click := InputEventMouseButton.new()
				click.position = point
				click.global_position = point
				click.button_index = MOUSE_BUTTON_RIGHT if action == "right" else MOUSE_BUTTON_LEFT
				click.pressed = pressed
				root.push_input(click, true)
		await settle()
		check(not ui.is_close_confirm_open() and ui.victory_banner.visible and exit_calls == 0, action + " cancels only the front dialog")
	var skip := InputEventMouseButton.new()
	skip.button_index = MOUSE_BUTTON_LEFT
	skip.pressed = true
	root.push_input(skip, true)
	check(not ui.victory_banner.visible and ui.victory_rewards.visible, "banner accepts skip again after cancel")
	ui.request_window_close()
	key(KEY_ESCAPE)
	check(not ui.is_close_confirm_open() and exit_calls == 0, "reward Esc cannot escape through close confirmation")
	var reward=ui.victory_rewards
	var receipt:=game._durable_snapshot.duplicate(true)
	var drops:=game.loot_item_ids.duplicate()
	check(not drops.is_empty() and reward.visible,"nonempty loot shown")
	key(KEY_ESCAPE,false)
	key(KEY_ESCAPE,true,true)
	key(KEY_SPACE)
	await settle()
	check(exit_calls==0,"release repeat and unrelated keys ignored")
	reward.set_busy(true)
	key(KEY_ESCAPE)
	await settle()
	check(exit_calls==0,"busy modal blocks Esc")
	reward.set_busy(false)
	reward.hide()
	key(KEY_ESCAPE)
	await settle()
	check(exit_calls==0,"hidden rewards cannot exit")
	reward.show()
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE,true,true)
	await create_timer(0.3).timeout
	check(exit_calls==1 and reward.visible and not reward.accept_button.disabled and reward.error_label.text.contains("失败"),"Esc shares exit flow; repeated press blocked; failure retry enabled")
	check(game._durable_snapshot==receipt,"exit attempt never duplicates loot")
	game.loot_item_ids.clear()
	ui._show_victory_rewards()
	check(reward.empty_label.visible,"zero-loot screenshot state")
	key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	check(exit_calls==2 and reward.error_label.text.contains("失败"),"empty reward Esc also exits and retries")
	game.loot_item_ids.assign(drops)
	ui._show_victory_rewards()
	ui.battle_exit_handler=flow.return_to_map
	key(KEY_ESCAPE)
	await create_timer(2.5).timeout
	check(not is_instance_valid(scene),"Esc uses real map return and frees battle")
	var maps:=root.get_children().filter(func(node):return node.scene_file_path=="res://scenes/maps/qingshihewan.tscn")
	check(maps.size()==1 and maps[0].startup_error.is_empty(),"returned map startup")
	if maps.size()==1:
		check(maps[0].loadout.battle_rewards.size()==1,"one victory receipt after return")
		check(maps[0].loadout.storage_records().filter(func(record):return record.category=="beast").size()==drops.size(),"all earned loot preserved")
	for map in maps: map.queue_free()
	await settle()
	root.get_node("MapPresentation").music.stop()
	await create_timer(0.2).timeout
	print("BATTLE REWARD ESC: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
