extends SceneTree
## Isolated town scene, full audio buses and real travel curves.
const POINT := "base.map.quyu.qingshizhen.point."
const Transfer = preload("res://scripts/map/map_transfer.gd")
var t: MapTravelState
var mix
var voice: AudioStreamPlayer

func _initialize() -> void:
	run.call_deferred()

func arrive(id: String) -> void:
	assert(t.request_destination(POINT + id))
	t.advance(90.0)
	assert(t.current_node_id == POINT + id and t.mode == "idle", id)

func along(id: String, fraction: float) -> void:
	var path := t.shortest_path(t.current_node_id, POINT + id)
	assert(path.size() == 1 and t.request_destination(POINT + id))
	t.advance(float(path[0].length) / t.walk_speed * fraction)
	mix._process(0.12)

func check_music(presentation: Node, song: String) -> void:
	assert(presentation.playlist.size() == 1)
	assert(presentation.playlist[0] == "res://assets/bgm-" + song + "-1.mp3")
	var player: AudioStreamPlayer = presentation.music
	var track := load(presentation.playlist[0]) as AudioStreamMP3
	assert(track and player.playing and player.stream is AudioStreamMP3)
	assert(is_equal_approx(track.get_length(), player.stream.get_length()))
	var current := player.stream
	player.seek(track.get_length() - 0.12)
	await create_timer(.55).timeout
	assert(player.playing and player.stream != current and player.get_playback_position() < 1.0)
	assert(presentation.track_index == 0 and is_equal_approx(track.get_length(), player.stream.get_length()))

func run() -> void:
	create_timer(35).timeout.connect(func(): quit(2))
	var settings := root.get_node("GameSettings")
	settings.apply_values({"background_pause":false,"background_mute":false,"volume_master":1.0,"volume_music":1.0,"volume_effects":1.0})
	settings.set_application_focus(true)
	var presentation := root.get_node("MapPresentation")
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = "user://town-ambience.json"
	map.defer_optional_views = true
	map.defer_location_save = true
	map.defer_map_music = true
	map.arrival_point_id = POINT + "n03"
	root.add_child(map)
	assert(map.startup_error.is_empty(), map.startup_error)
	current_scene = map
	mix = map.get_node("MapAmbience")
	var bg = map.content.get_node("Background")
	var wheel: AudioStreamPlayer = mix.get_node("Loop2")
	var water: AudioStreamPlayer = mix.get_node("Loop1")
	voice = mix.get_node("Call")
	assert(bg._wheel_sound == wheel and is_equal_approx(wheel.stream.get_length(), 12.0))
	for p in [mix.get_node("Loop0"), water, wheel]:
		assert(p.bus == &"Effects" and p.stream.loop)
	presentation.enter_map(map.definition, 0.0)
	await process_frame
	assert(not wheel.has_stream_playback())
	map.activate_location()
	map.set_process(false)
	mix.set_process(false)
	t = map.travel
	# Keep route movement real, without triggering arrival quests or exit dialogs.
	t.set_block_signals(true)
	t.paused = false
	t.exploration_enabled = false
	t.blocked_routes.clear()
	t.hidden_points.clear()
	t.route_checkpoints.clear()
	t.set_running_allowed(false)
	mix._process(1.5)
	assert(is_zero_approx(water.volume_linear) and is_zero_approx(wheel.volume_linear))
	assert(not voice.playing and wheel.playing and voice.bus == &"Effects")
	arrive("n34")
	mix._process(2.0)
	assert(not voice.playing)
	arrive("n40")
	t.paused = true
	mix._process(1.0)
	assert(not voice.playing)
	t.paused = false
	mix._process(0.8)
	assert(voice.playing and voice.stream.resource_path.ends_with("town-market.wav"))
	var loud := voice.volume_linear
	assert(is_equal_approx(loud, db_to_linear(-6)))
	along("n13", 0.5)
	assert(is_equal_approx(voice.volume_linear, loud * 0.79))
	t.advance(5.0)
	mix._process(0.1)
	assert(is_equal_approx(voice.volume_linear, loud * 0.58))
	arrive("n38")
	mix._process(0.3)
	assert(not voice.playing)
	arrive("n40")
	mix._process(6.0)
	assert(not voice.playing) # Shared cooldown covers a return via the inn.
	arrive("n15")
	along("n20", 0.352)
	var wheel_peak := db_to_linear(-6.0) * 0.731
	var creek_peak := db_to_linear(-5.0) * 0.75
	assert(is_equal_approx(wheel.volume_linear, wheel_peak) and is_equal_approx(water.volume_linear, creek_peak))
	t.advance(5.0)
	mix._process(0.1)
	assert(is_equal_approx(wheel.volume_linear, db_to_linear(-6.0) * 0.05))
	along("n15", 0.648)
	assert(is_equal_approx(wheel.volume_linear, wheel_peak) and is_equal_approx(water.volume_linear, creek_peak))
	wheel.seek(11.8)
	await process_frame
	var pb := wheel.get_stream_playback()
	await create_timer(0.55).timeout
	assert(wheel.get_stream_playback() == pb and wheel.get_playback_position() < 1.0, str(wheel.get_playback_position()))
	bg._process(0)
	assert(absf(wrapf(bg._wheel_time - wheel.get_playback_position() + bg._output_latency, -6.0, 6.0)) < 0.10)
	var saved: Dictionary = presentation.suspend_for_overlay()
	mix._process(0.25)
	assert(wheel.stream_paused and water.stream_paused)
	presentation.resume_from_overlay(saved)
	mix._process(1.3)
	assert(not wheel.stream_paused and pb == wheel.get_stream_playback())
	t.advance(5.0)
	arrive("n30")
	along("n28", 0.7)
	mix._process(1.5)
	assert(not voice.playing)
	t.advance(8.0)
	for pair in [["n28","cow"], ["n38","hen"], ["n23","forge"], ["n24","horse"], ["n05","aura"], ["n11","leaves"]]:
		arrive(pair[0])
		if pair[0] == "n05":
			mix._process(1.3)
			assert(not voice.playing)
		mix._process(10.0)
		assert(voice.playing and voice.stream.resource_path.contains("town-" + pair[1]), pair[0])
		if pair[0] == "n23":
			var forge_gains := {"town-forge.wav": -3.5, "town-forge2.wav": -4.0, "town-forge-pair.wav": -5.0}
			for i in mix._speaking.calls.size():
				var clip: String = mix._speaking.calls[i].resource_path.get_file()
				assert(is_equal_approx(mix._speaking.call_gains[i], db_to_linear(forge_gains[clip])))
				forge_gains.erase(clip)
			assert(forge_gains.is_empty())
		voice.stop()
		mix._process(0.1)
		mix._process(3.7)
		assert(not voice.playing)
	arrive("n30")
	t.set_block_signals(false)
	mix.set_process(true)
	var err: String = await Transfer.run(map, map.definition.exits[0])
	assert(err.is_empty() and current_scene.has_node("MapAmbience/Call"))
	var grain: AudioStreamPlayer = current_scene.get_node("MapAmbience/Loop1")
	assert(grain.stream.resource_path.ends_with("plain-wheat.ogg") and grain.stream.loop)
	await process_frame
	assert(not is_instance_valid(wheel))
	var plain = current_scene
	await check_music(presentation, "qingheyuan")
	# A short visit must
	# cancel its pending call, and leaving the field must fade the voice.
	plain.set_process(false)
	var fields = plain.get_node("MapAmbience")
	fields.set_process(false)
	var insects: AudioStreamPlayer = fields.get_node("Call")
	var path: MapTravelState = plain.travel
	var entry := path.current_node_id
	path.exploration_enabled = false
	path.set_block_signals(true)
	fields._process(2.0)
	assert(not insects.playing and grain.playing and is_zero_approx(grain.volume_linear))
	for dwell in [0.15, 2.0]:
		assert(path.request_destination("base.map.quyu.qingheyuan.point.n18"))
		path.advance(90.0)
		fields._process(dwell)
		assert(is_equal_approx(grain.volume_linear, db_to_linear(-20.2) * 0.93))
		assert(insects.playing == (dwell > 1.0))
		if insects.playing: assert(insects.stream.resource_path.contains("summer-field-"))
		assert(path.request_destination(entry))
		path.advance(90.0)
		fields._process(0.3)
		assert(not insects.playing and fields._pending == null)
	path.set_block_signals(false)
	fields.set_process(true)
	err = await Transfer.run(plain, plain.definition.exits[0])
	assert(err.is_empty() and current_scene.has_node("MapAmbience"))
	await process_frame
	await process_frame
	assert(not is_instance_valid(grain))
	assert(current_scene.get_node("MapAmbience/Loop2").playing)
	await check_music(presentation, "qingshizhen")
	print("QINGSHIZHEN_AMBIENCE_OK")
	current_scene.queue_free()
	await process_frame
	quit()
