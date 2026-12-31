extends "res://tests/save_actions_tests.gd"

const EntryMusic = preload("res://scripts/entry/entry_music.gd")

func check_tail(player: MusicPlayer, label: String) -> void:
	var length := player.stream.get_length()
	player.seek(length - 1.5)
	await create_timer(0.06).timeout
	var ratio := (length - player.get_playback_position()) / 3.0
	check(absf(player.volume_linear - player.music_gain * ratio) < 0.025, label + " fades during the last three seconds")
	check(player.volume_linear < player.music_gain * 0.9, label + " process applies the fade")
	player.set_context_paused(true)
	var gain := player.volume_linear
	await create_timer(0.1).timeout
	check(is_equal_approx(player.volume_linear, gain), label + " tail freezes with playback")
	player.set_context_paused(false)
	player.music_gain *= 0.5
	ratio = (length - player.get_playback_position()) / 3.0
	check(absf(player.volume_linear - player.music_gain * ratio) < 0.025, label + " transition gain composes with the tail")
	player.seek(0.0)
	if player is EntryMusic:
		await create_timer(0.45).timeout
		check(is_equal_approx(player.volume_linear, player.music_gain), "menu returns to its scene gain after the intro")
		return
	await create_timer(0.06).timeout
	check(is_equal_approx(player.volume_linear, player.music_gain), label + " seeking to the beginning restores gain")

func check_gap(player: MusicPlayer, label: String, reload_map: Dictionary = {}) -> void:
	player.seek(player.stream.get_length() - 0.1)
	await player.finished
	var started := Time.get_ticks_msec()
	var queued := player.get_stream_playback()
	await create_timer(0.25).timeout
	if not reload_map.is_empty():
		await root.get_node("MapPresentation").finish_loading_music(reload_map)
	check(player.get_stream_playback() == queued and player.stream_paused and is_zero_approx(player.volume_linear), label + " holds the new track silently")
	while player.stream_paused and Time.get_ticks_msec() - started < 3500:
		await process_frame
	var elapsed := Time.get_ticks_msec() - started
	check(elapsed >= 2950 and elapsed < 3250, label + " three-second gap (%d ms)" % elapsed)
	await create_timer(0.4).timeout
	check(player.playing and player.get_playback_position() < 0.8 and is_equal_approx(player.volume_linear, player.music_gain), label + " starts at the beginning with restored gain")

func run() -> void:
	create_timer(40).timeout.connect(func(): quit(2))
	directory = "res://artifacts/diecuifeng-music-20261110/run-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	var settings := root.get_node("GameSettings")
	settings.apply_values({"background_pause":false, "background_mute":false, "volume_master":1.0, "volume_music":1.0})
	settings.set_application_focus(true)
	settings._base_gain.volume_master = 0.000001
	settings.apply_values({"volume_master":1.0})
	var presentation := root.get_node("MapPresentation")
	var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/diecuifeng.json"))
	check(definition.music == ["res://assets/bgm-diecuifeng-qinglanshandao.mp3"], "peak binds the requested track")
	check(presentation.validate_music(definition).is_empty(), "imported peak music passes normal validation")
	var wrong_track := "res://assets/UI-startbg-haianyuantiao.webp"
	check(not presentation.validate_music({"music":[definition.music[0], wrong_track]}).is_empty(), "an imported texture cannot pass as a later music track")
	var town: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/qingshizhen.json"))
	presentation.enter_map(town, 0.0)
	check(presentation.music.playing and is_equal_approx(presentation.music.volume_linear, presentation.MUSIC_VOLUME), "first town entry has no gap")
	await check_gap(presentation.music, "town loop with same-map reload", town)
	presentation.music.seek(presentation.music.stream.get_length() - 0.1)
	await presentation.music.finished
	check(presentation.music.stream_paused, "a second town loop also waits")
	presentation.enter_map(definition, 0.0)
	check(not presentation.music.stream_paused, "a different map cancels the old gap")
	check(presentation.music.playing and presentation.music.stream.get_length() > 1.0, "peak music loads and starts through normal map playback")
	await check_continuity(presentation, definition)
	await check_tail(presentation.music, "map playlist")
	await presentation._uniform_fade(1.0, presentation.music, 0.0)
	check(is_zero_approx(presentation.music.music_gain) and is_zero_approx(presentation.music.volume_linear), "battle transition reaches silence through the separate gain")
	await presentation._uniform_fade(0.0, presentation.music, presentation.MUSIC_VOLUME)
	check(is_equal_approx(presentation.music.volume_linear, presentation.MUSIC_VOLUME), "battle reveal restores map gain")
	presentation.music.seek(presentation.music.stream.get_length() - 0.8)
	await create_timer(0.06).timeout
	await presentation.fade_out(true, 0.12)
	check(presentation.music.context_paused and is_zero_approx(presentation.music.volume_linear), "transition during the tail reaches zero and pauses")
	presentation.enter_map(definition, 0.0)
	var remaining: float = presentation.music.stream.get_length() - presentation.music.get_playback_position()
	check(not presentation.music.context_paused and absf(presentation.music.volume_linear - presentation.MUSIC_VOLUME * remaining / 3.0) < 0.025, "resuming in the tail applies both gains")
	await check_gap(presentation.music, "map playlist")
	presentation.music.stop()
	var menu: MusicPlayer = EntryMusic.ensure_for(self)
	await settle()
	check(is_zero_approx(menu._track_gain_at(0.0)) and is_zero_approx(menu._track_gain_at(0.12)), "menu suppresses the opening transients")
	check(is_equal_approx(menu._track_gain_at(0.165), 0.14644661) and is_equal_approx(menu._track_gain_at(0.21), 0.5), "menu half-cosine fade")
	check(is_equal_approx(menu._track_gain_at(0.30), 1.0), "menu reaches full gain at 300 ms")
	await check_tail(menu, "menu playlist")
	var previous_track: int = menu.track_index
	await check_gap(menu, "menu playlist")
	check(menu.track_index != previous_track and is_equal_approx(menu.volume_linear, menu.music_gain), "menu advances and restores gain")
	menu.playlist = [wrong_track, menu.playlist[1]]
	menu.track_index = 0
	menu._play_track()
	check(menu.playing and menu.track_index == 1, "bad menu track skips to the next playable slot")
	check(is_zero_approx(menu.volume_linear), "new menu track starts silent even after fallback")
	menu.playlist = [wrong_track]
	menu.track_index = 0
	menu._play_track()
	check(not menu.has_stream_playback(), "all invalid menu tracks stop without looping")
	menu.stop()
	menu.queue_free()
	var manager := GameManager.new()
	var battle := GameAudio.new()
	root.add_child(battle)
	battle.configure(manager, true)
	battle.start_music()
	await check_tail(battle.music, "looping battle music")
	await check_gap(battle.music, "battle loop")
	battle.play_victory()
	await battle._result_fade.finished
	await check_tail(battle.music, "victory music")
	battle.music.seek(battle.music.stream.get_length() - 0.1)
	await create_timer(0.4).timeout
	check(not battle.music.playing, "one-shot music still ends normally")
	battle.queue_free()
	manager.free()
	var cave_track := load("res://assets/bgm-wumingguci1.mp3") as AudioStreamMP3
	for region in ["wumingjiuci", "pangenyouku"]:
		var region_definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % region))
		check(region_definition.music == ["res://assets/bgm-wumingguci1.mp3"], "shared map playlist: " + region)
		check(presentation.validate_music(region_definition).is_empty(), "shared map playlist validates: " + region)
		presentation.enter_map(region_definition, 0.0)
		var stream := presentation.music.stream as AudioStreamMP3
		check(presentation.music.playing and stream != null and stream.data == cave_track.data, "shared map track plays: " + region)
	presentation.music.stop()

	var regional_tracks := {
		"base.map.quyu.diecuifeng": "battle.mp3",
		"base.map.quyu.hepandaotian": "battle2.mp3",
		"base.map.quyu.pangenyouku": "battle-bgm3.mp3",
		"base.map.quyu.wumingjiuci": "battle-bgm3.mp3",
		"base.map.quyu.qinglanshandao": "battle2.mp3",
		"base.map.quyu.qinglanzong": "battle-qinglanzong.mp3",
		"base.map.quyu.tingchaoyuan": "battle-tingchaoyuan.mp3",
		"base.map.quyu.qingshihewan": "battle.mp3",
		"": "battle.mp3",
	}
	for map_id in regional_tracks:
		var regional_manager := GameManager.new()
		var regional_audio := GameAudio.new()
		root.add_child(regional_audio)
		regional_audio.configure(regional_manager, true, map_id)
		regional_audio.start_music()
		var expected_path := "res://assets/" + str(regional_tracks[map_id])
		var expected := load(expected_path) as AudioStreamMP3
		var expected_gain := db_to_linear(-9.0 if regional_tracks[map_id] == "battle.mp3" else -6.0)
		check(regional_audio.music.stream.data == expected.data and not regional_audio.music.stream.loop, "regional battle track with managed repeat: " + map_id)
		check(is_equal_approx(regional_audio.music.volume_linear, expected_gain), "battle gain by actual file: " + map_id)
		regional_audio.play_victory()
		regional_manager.battle_restarted.emit()
		check(regional_audio.music.stream.data == expected.data and not regional_audio._result_started, "restart retains regional battle track: " + map_id)
		check(is_equal_approx(regional_audio.music.volume_linear, expected_gain), "restart restores track gain: " + map_id)
		regional_audio.free()
		regional_manager.free()
	await create_timer(0.2).timeout
	settings._base_gain.volume_master = 1.0
	var result := {"checks":checks, "failures":failures}
	FileAccess.open(directory+"validation.json", FileAccess.WRITE).store_string(JSON.stringify(result, "\t"))
	print("MUSIC TRACK TAIL: "+JSON.stringify(result))
	quit(1 if failures else 0)

func check_continuity(presentation, peak: Dictionary) -> void:
	var player: MusicPlayer = presentation.music
	player.seek(8.0)
	await create_timer(0.1).timeout
	var playback := player.get_stream_playback()
	var position := player.get_playback_position()
	await presentation.finish_loading_music(peak)
	check(player.get_stream_playback() == playback and player.get_playback_position() >= position, "same-map reload preserves playback and position")
	var road: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/qinglanshandao.json"))
	var tracks := preload("res://scripts/map/world_map_catalog.gd").music_for_map(road.id)
	check(tracks == peak.music, "travel can identify a shared track before loading the destination scene")
	await presentation.cover_map(Vector2.RIGHT, tracks)
	check(player.get_stream_playback() == playback and not player.stream_paused and is_equal_approx(player.music_gain, presentation.MUSIC_VOLUME), "shared music plays at full gain under black")
	check(presentation.map_id == peak.id and player.get_playback_position() > position, "source owns advancing playback until arrival commits")
	await presentation._reveal_region(road, Vector2.RIGHT)
	check(presentation.map_id == road.id and player.get_stream_playback() == playback, "destination takes ownership without restarting")
	var reordered := {"id":"test.mixed", "music":["res://assets/bgm-baishacun.mp3", peak.music[0]]}
	await presentation.finish_loading_music(reordered)
	check(player.get_stream_playback() == playback and presentation.track_index == 1, "shared track keeps its new playlist index")
	presentation.enter_map(peak, 0.0)
	check(presentation.track_index == 0 and player.get_stream_playback() == playback, "return to single-track map preserves playback")
