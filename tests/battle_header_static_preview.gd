extends SceneTree

func _initialize() -> void: run.call_deferred()
func run() -> void:
	create_timer(25).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.get_node("GameSettings").apply_values({"background_pause": false})
	root.size = Vector2i(2560, 1440)
	var scene = load("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.use_saved_loadout = false
	game.loadout_save_path = ""
	game.enemy_id = "base.enemy.shilianmukui"
	root.add_child(scene)
	game.set_process(false)
	assert(game.startup_error.is_empty())
	var ui = scene.get_node("MainUI")
	for i in 8: await process_frame
	var buttons: HBoxContainer = ui.find_child("PlaybackControls", true, false)
	assert(buttons.get_child_count() == 5)
	var timer_rect: Rect2 = ui._timer_frame.get_global_rect()
	assert(absf(timer_rect.get_center().x - buttons.get_global_rect().get_center().x) < 1)
	assert(buttons.global_position.y > timer_rect.end.y)
	for i in 5:
		var button: Button = buttons.get_child(i)
		assert(absf(button.size.x - 48 * sqrt(0.5)) < 0.1)
		assert(button.size.is_equal_approx(Vector2.ONE * button.size.x))
		if i > 0:
			var previous: Control = buttons.get_child(i - 1)
			assert(absf(button.position.x - previous.get_rect().end.x - 8) < 1)
	assert(not ui._status.is_visible_in_tree())
	for name in ["HeaderDividerLine", "LeftMotto", "RightMotto"]:
		assert(ui.find_child(name, true, false) == null)
	for panel in [ui.ally_panel, ui.enemy_panel]:
		for value in panel.cards[0].stat_values.values():
			assert(value.outlined)
	var emblem: BattleActionButton = ui._battle_emblem
	var logo: TextureRect = ui.find_child("GameTitle", true, false)
	var original := emblem.get_global_rect()
	assert(emblem.modulate.a == 1.0 and logo.modulate.a == 1.0)
	game.start_battle()
	assert(game.simulation.state.phase == GameState.Phase.BATTLE, game.simulation.configuration_error)
	game.pause_battle()
	await create_timer(0.2).timeout
	assert(emblem.modulate.a > 0.0 and emblem.modulate.a < 1.0)
	assert(is_equal_approx(emblem.modulate.a, logo.modulate.a))
	await create_timer(0.4).timeout
	assert(emblem.get_global_rect().is_equal_approx(original) and emblem.modulate.a == 0.0 and logo.modulate.a == 0.0)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/battle-header-static.png")
	game.restart()
	assert(emblem.modulate.a == 1.0 and logo.modulate.a == 1.0)
	game.start_battle()
	game.simulation._finish("defeat", 0)
	game._process(0)
	game.request_battle_review()
	await create_timer(0.6).timeout
	assert(ui.replay_active and emblem.modulate.a == 1.0 and logo.modulate.a == 0.0)
	scene.queue_free()
	for i in 8: await process_frame
	await create_timer(0.2).timeout
	print("BATTLE HEADER: centered playback controls, outlined values, opening fade, restart and replay passed")
	quit()
