extends SceneTree

class ReturnMap extends Control:
	var definition: Dictionary

func _initialize() -> void: run.call_deferred()
func settle() -> void:
	for i in 8: await process_frame

func track_number(player: MusicPlayer, prefix: String) -> int:
	assert(player.playing and not player.stream.loop and player.bus == "Music")
	for number in range(1, 5):
		var expected := load("res://assets/%s%d.mp3" % [prefix, number]) as AudioStreamMP3
		if player.stream.data == expected.data: return number
	assert(false, "Unexpected " + prefix + " track")
	return 0

func check_rotation() -> void:
	var last := {}
	for cycle in 2:
		var seen := {"victory": [], "failure": []}
		for draw in 4:
			for prefix: String in seen:
				var manager := GameManager.new()
				var audio := GameAudio.new()
				root.add_child(audio)
				audio.configure(manager, true)
				if prefix == "victory": audio.play_victory()
				else: audio.play_defeat()
				var number := track_number(audio.music, prefix)
				var db := -7.5 if prefix == "failure" and number == 4 else -6.0
				assert(is_equal_approx(audio.music.music_gain, db_to_linear(db)))
				assert(number != last.get(prefix) and not seen[prefix].has(number))
				last[prefix] = number
				seen[prefix].append(number)
				audio.free()
				manager.free()

func run() -> void:
	create_timer(20).timeout.connect(func(): quit(2))
	var settings := root.get_node("GameSettings")
	settings.apply_values({"background_pause": false, "background_mute": false, "volume_master": 1.0, "volume_music": 1.0})
	settings.set_application_focus(true)
	settings._base_gain.volume_master = 0.000001
	settings.apply_values({"volume_master": 1.0})
	check_rotation()
	var presentation := root.get_node("MapPresentation")
	var region: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/qingshihewan.json"))
	presentation.enter_map(region, 0.0)
	var region_stream: AudioStream = presentation.music.stream
	var scene = load("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.use_saved_loadout = true
	game.loadout_save_path = ""
	game.enemy_id = "base.enemy.chisong_liaozhu"
	scene.get_node("MainUI").source_map_id = region.id
	root.add_child(scene)
	game.set_process(false)
	assert(game.startup_error.is_empty())
	await settle()
	var ui = scene.get_node("MainUI")
	var audio: GameAudio = ui.game_audio
	assert(audio.music.playing and not audio.music.stream.loop and audio.music.stream.data == audio._battle_track.data)
	assert(presentation.music.context_paused and presentation.music_state == "paused")
	var battle_stream := audio.music.stream
	game.start_battle()
	game.simulation._finish("victory", 0)
	game._process(0)
	ui._refresh()
	assert(audio._result_started and audio.music.stream == battle_stream)
	var fade := audio._result_fade
	assert(fade != null and fade.is_running())
	fade.custom_step(0.075)
	assert(is_equal_approx(audio.music.music_gain, audio.battle_music_gain * 0.5))
	audio.play_victory()
	assert(audio._result_fade == fade)
	await fade.finished
	assert(audio.music.playing and not audio.music.stream.loop)
	assert(audio.music.stream != battle_stream)
	track_number(audio.music, "victory")
	assert(is_equal_approx(audio.music.music_gain, db_to_linear(-6.0)))
	var playback := audio.music.get_stream_playback()
	ui._show_victory_rewards()
	ui._review_victory()
	ui._show_victory_rewards()
	ui._refresh()
	audio.play_victory()
	assert(audio.music.get_stream_playback() == playback)
	# Seek near the real file's end to verify natural one-shot completion quickly.
	audio.music.seek(audio.music.stream.get_length() - 0.1)
	await create_timer(0.6).timeout
	assert(not audio.music.playing)
	assert(presentation.music.stream_paused and is_zero_approx(presentation.music.volume_linear))
	await create_timer(2.8).timeout
	assert(not presentation.music.context_paused and presentation.music.playing)
	assert(presentation.music.volume_linear > 0.0)
	assert(presentation.music.stream == region_stream and presentation.music_state in ["playing", "resuming"])
	var region_playback: AudioStreamPlayback = presentation.music.get_stream_playback()
	ui._refresh()
	audio.play_victory()
	assert(not audio.music.playing)
	assert(presentation.music.get_stream_playback() == region_playback)
	game.restart()
	game.set_process(false)
	assert(audio.music.playing and audio.music.stream.data == battle_stream.data and not audio._result_started)
	assert(presentation.music.context_paused and presentation.music_state == "paused")
	game.start_battle()
	game.simulation._finish("defeat", 1)
	game._process(0)
	ui._refresh()
	assert(audio._result_started and audio.music.stream.data == battle_stream.data and ui._retreat_dialog.visible)
	await create_timer(0.12).timeout
	assert(audio.music.music_gain > 0 and audio.music.music_gain < db_to_linear(-6))
	ui._refresh()
	await create_timer(0.35).timeout
	var loss := track_number(audio.music, "failure")
	assert(is_equal_approx(audio.music.music_gain, db_to_linear(-7.5 if loss == 4 else -6.0)))
	playback = audio.music.get_stream_playback()
	ui._review_victory()
	ui._refresh()
	assert(ui.replay_active and audio.music.get_stream_playback() == playback)
	audio.music.seek(audio.music.stream.get_length() - 0.1)
	await create_timer(0.6).timeout
	assert(not audio.music.playing and not presentation.music.context_paused)
	assert(presentation.music.stream_paused and is_zero_approx(presentation.music.volume_linear))
	await create_timer(2.8).timeout
	assert(presentation.music.playing and presentation.music.volume_linear > 0.0)
	assert(presentation.music.stream == region_stream)
	for reason: String in ["retreat", "timeout", "draw", "victory", "defeat"]:
		game.free_practice = reason in ["victory", "defeat"]
		game.restart()
		# Let the new team's deferred inventory layout finish before rebuilding it.
		await process_frame
		game.start_battle()
		game.simulation._finish(reason, 1)
		ui._refresh()
		assert(not audio._result_started and audio.music.stream.data == battle_stream.data, reason)
	game.free_practice = false
	game.restart()
	await process_frame
	for outcome in ["victory", "defeat"]:
		game.start_battle()
		game.simulation._finish(outcome, 1)
		ui._refresh()
		assert(audio._result_fade != null and audio._result_fade.is_running())
		game.restart()
		await create_timer(0.5).timeout
		assert(not audio._result_started and audio.music.stream.data == battle_stream.data and is_equal_approx(audio.music.music_gain, db_to_linear(-9)))
	game.start_battle()
	game.simulation._finish("defeat", 1)
	ui._refresh()
	battle_stream = audio.music.stream
	var destination := ReturnMap.new()
	destination.definition = region
	root.add_child(destination)
	await presentation.change_battle_scene(scene, destination, ui, destination, false, audio)
	assert(not audio.music.playing and audio.music.stream == battle_stream)
	assert(presentation.music.playing and not presentation.music.context_paused)
	destination.queue_free()
	audio.stop_all()
	presentation.music.stop()
	scene.queue_free()
	await settle()
	await create_timer(0.2).timeout
	print("RESULT MUSIC: two rotations, victory and defeat fades, replay, exclusions, restart and map return passed")
	quit()
