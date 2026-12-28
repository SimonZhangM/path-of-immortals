extends SceneTree
## Real region and audio buses, isolated saves. Advance the cue timer without
## making the suite depend on the music's duration or waiting several minutes.

const POINT := "base.map.quyu.baishacun.point."
const Transfer = preload("res://scripts/map/map_transfer.gd")

func _initialize() -> void:
	run.call_deferred()

func move_to(travel: MapTravelState, id: String) -> void:
	assert(travel.request_destination(POINT + id))
	travel.advance(60.0)
	assert(travel.current_node_id == POINT + id and travel.mode == "idle")

func check_pier(t: MapTravelState, mix, voice: AudioStreamPlayer) -> void:
	# An in-flight gull can finish. Leaving before the dwell cancels the creak.
	move_to(t, "n22")
	mix._wait = 0.01
	mix._process(0.1)
	var gull := voice.stream
	assert(gull.resource_path.contains("/gull-"))
	move_to(t, "n16")
	mix._process(2.2)
	assert(voice.stream == gull and voice.playing and mix._pending != null)
	voice.stop()
	move_to(t, "n22")
	mix._process(0.1)
	assert(not voice.playing and mix._pending == null)
	# A due gull waits through the local cue and its trailing gap.
	move_to(t, "n16")
	mix._wait = 0.01
	mix._process(2.0)
	assert(not voice.playing and mix._pending != null)
	mix._process(0.11)
	var gains := {"pier-joint-1.wav": -7.5, "pier-joint-3.wav": -6.9}
	assert(voice.playing and is_equal_approx(voice.volume_db, gains[voice.stream.resource_path.get_file()]))
	move_to(t, "n22")
	mix._process(0.3)
	assert(not voice.playing)
	move_to(t, "n16")
	mix._process(3.6)
	assert(not voice.playing and mix._pending == null)
	mix._process(0.2)
	assert(voice.playing and voice.stream.resource_path.contains("/gull-"))
	voice.stop()
	mix._process(3.0)
	assert(not voice.playing and mix._pending == null)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	var settings := root.get_node("GameSettings")
	settings.apply_values({"background_pause":false, "background_mute":false, "volume_master":1.0, "volume_music":1.0, "volume_effects":1.0})
	settings.set_application_focus(true)
	var presentation := root.get_node("MapPresentation")
	var map = load("res://scenes/maps/baishacun.tscn").instantiate()
	map.inventory_save_path = "user://village-ambience.json"
	map.defer_optional_views = true
	map.defer_location_save = true
	map.defer_map_music = true
	root.add_child(map)
	assert(map.startup_error.is_empty())
	var mix = map.get_node("MapAmbience")
	var sea: AudioStreamPlayer = mix.get_node("Loop0")
	var wind: AudioStreamPlayer = mix.get_node("Loop1")
	var bird: AudioStreamPlayer = mix.get_node("Call")
	assert(sea.bus == &"Effects" and wind.bus == sea.bus and bird.bus == sea.bus)
	assert(sea.stream.loop and wind.stream.loop and presentation.music.bus == &"Music")
	presentation.enter_map(map.definition, 0.0)
	await process_frame
	assert(not sea.has_stream_playback() and not wind.has_stream_playback())
	current_scene = map
	map.activate_location()
	map.set_process(false)
	mix.set_process(false)
	mix._process(1.5)
	assert(is_zero_approx(sea.volume_linear) and wind.volume_linear > 0.0)
	# Jump just ahead of both seams. No script restart or new playback is needed.
	sea.seek(sea.stream.get_length() - 0.15)
	wind.seek(wind.stream.get_length() - 0.15)
	await process_frame
	var playback := sea.get_stream_playback()
	var leaves := wind.get_stream_playback()
	await create_timer(0.55).timeout
	assert(sea.get_stream_playback() == playback and sea.get_playback_position() < 1.0)
	assert(wind.get_stream_playback() == leaves and wind.get_playback_position() < 1.0)
	assert(sea.playing and wind.playing and sea.get_playback_position() > 0 and wind.get_playback_position() > 0)
	var t: MapTravelState = map.travel
	t.exploration_enabled = false
	move_to(t, "n05")
	mix._process(0.1)
	assert(is_equal_approx(sea.volume_linear, db_to_linear(-10.0) * 0.18))
	mix._wait = 0.01
	mix._process(1.0)
	assert(bird.stream == null)
	move_to(t, "n13")
	var edge: Dictionary = t.shortest_path(POINT+"n13", POINT+"n14")[0]
	var half_time := float(edge.length) / t.walk_speed * 0.5
	assert(t.request_destination(POINT+"n14"))
	t.advance(half_time)
	mix._wait = 15.0
	mix._process(0.1)
	var middle := sea.volume_linear
	assert(is_equal_approx(middle, db_to_linear(-10.0) * 0.82))
	t.advance(half_time)
	mix._process(0.1)
	assert(is_equal_approx(sea.volume_db, -10.0) and sea.get_stream_playback() == playback)
	map.content.position += Vector2(450, 120)
	map.content.scale *= 1.1
	mix._process(0.1)
	assert(is_equal_approx(sea.volume_db, -10.0))
	t.paused = true
	mix._wait = 0.01
	mix._process(1.0)
	assert(bird.stream == null and sea.volume_db < -13.0)
	t.paused = false
	mix._process(0.1)
	var first := bird.stream
	assert(first != null and first.resource_path.contains("/gull-") and mix._wait >= 65.0 and mix._wait <= 100.0)
	mix._wait = 0.01
	mix._process(0.1)
	assert(bird.stream != first)
	assert(t.request_destination(POINT+"n13"))
	t.advance(half_time)
	mix._process(0.25)
	assert(is_equal_approx(sea.volume_linear, middle))
	t.advance(half_time)
	move_to(t, "n08")
	mix._wait = 0.01
	mix._process(0.1)
	assert(bird.stream.resource_path.contains("/grove-"))
	bird.stop()
	check_pier(t, mix, bird)
	settings.apply_values({"volume_music":0.0})
	await process_frame
	await process_frame
	mix._process(0.1)
	assert(presentation.music.stream_paused and sea.playing and not sea.stream_paused)
	settings.apply_values({"volume_music":1.0, "volume_effects":0.0})
	assert(is_zero_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Effects"))))
	settings.apply_values({"volume_effects":1.0, "volume_master":0.0})
	assert(is_zero_approx(AudioServer.get_bus_volume_linear(0)))
	settings.apply_values({"volume_master":1.0})
	var saved: Dictionary = presentation.suspend_for_overlay()
	mix._process(0.4)
	assert(sea.stream_paused and wind.stream_paused and not bird.playing)
	presentation.resume_from_overlay(saved)
	mix._process(1.5)
	assert(not sea.stream_paused and sea.get_stream_playback() == playback)
	map.deactivate_location()
	map.hide()
	mix._process(0.4)
	presentation.enter_map(map.definition, 0.0)
	mix._process(1.5)
	assert(sea.stream_paused and wind.stream_paused)
	map.show()
	map.activate_location()
	move_to(t, "n01")
	mix.set_process(true)
	var err: String = await Transfer.run(map, map.definition.exits[0])
	assert(err.is_empty() and current_scene.has_node("MapAmbience/Call"))
	var breeze: AudioStreamPlayer = current_scene.get_node("MapAmbience/Loop0")
	assert(breeze.stream.resource_path.ends_with("plain-air.ogg") and breeze.stream.loop)
	await process_frame
	assert(not is_instance_valid(sea))
	var plain = current_scene
	var back: Dictionary = plain.definition.exits.filter(func(e): return e.target_point == POINT+"n01")[0]
	err = await Transfer.run(plain, back)
	assert(err.is_empty() and current_scene.has_node("MapAmbience"))
	await process_frame
	await process_frame
	assert(not is_instance_valid(breeze))
	var restored = current_scene.get_node("MapAmbience")
	assert(restored.get_node("Loop1").playing and restored._wait > 18.0)
	var bank = restored._local_at[POINT+"n16"]
	assert(restored._local_until[bank.calls[0].resource_path] > Time.get_ticks_msec())
	await presentation.fade_out(false, 0.2)
	await create_timer(0.25).timeout
	assert(restored.get_node("Loop1").stream_paused)
	print("BAISHACUN_AMBIENCE_OK")
	current_scene.queue_free()
	await process_frame
	quit()
