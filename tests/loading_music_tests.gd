extends SceneTree
const Entry = preload("res://scripts/entry/entry_music.gd")
const OUT := "res://artifacts/loading-music-20261128/"
var checks := 0
var failures := 0
var handed_over := false
var samples: Array = []

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func handoff(presentation: Node, definition: Dictionary, play_destination: bool) -> void:
	await presentation.finish_loading_music(definition, play_destination)
	handed_over = true

func verify(source: MusicPlayer, definition: Dictionary, label: String, play_destination := true) -> void:
	var presentation = root.get_node("MapPresentation")
	await create_timer(0.12).timeout
	var position := source.get_playback_position()
	var gain := source.music_gain
	await create_timer(0.15).timeout
	check(source.playing and source.get_playback_position() > position and is_equal_approx(source.music_gain, gain), label + " source playback advances before completion")
	handed_over = false
	var started := Time.get_ticks_usec()
	handoff(presentation, definition, play_destination)
	var intermediate_out := false
	while not handed_over:
		var elapsed := (Time.get_ticks_usec() - started) / 1000000.0
		if is_instance_valid(source):
			intermediate_out = intermediate_out or (source.music_gain > 0.0 and source.music_gain < gain * 0.9)
			samples.append({"case": label, "phase": "out", "time": elapsed, "gain": source.music_gain})
		check(presentation.music_state != "resuming", label + " destination not started during outgoing fade")
		await process_frame
	var out_seconds := (Time.get_ticks_usec() - started) / 1000000.0
	check(intermediate_out and absf(out_seconds - 0.5) < 0.14, label + " measured outgoing fade lasts 0.5 seconds")
	if not play_destination:
		check(not presentation.music.playing, label + " deferred destination remains stopped")
		return
	check(presentation.map_id == definition.id and presentation.music.playing and presentation.music.music_gain < 0.12, label + " destination starts near zero only after source ends")
	var intermediate_in := false
	var previous: float = presentation.music.music_gain
	var monotonic := true
	while presentation.music_state == "resuming":
		var current: float = presentation.music.music_gain
		monotonic = monotonic and current >= previous
		intermediate_in = intermediate_in or (current > 0.05 and current < presentation.MUSIC_VOLUME * 0.9)
		previous = current
		samples.append({"case": label, "phase": "in", "time": (Time.get_ticks_usec() - started) / 1000000.0, "gain": current})
		await process_frame
	var total := (Time.get_ticks_usec() - started) / 1000000.0
	check(intermediate_in and monotonic and absf(total - out_seconds - 0.5) < 0.14, label + " measured incoming fade lasts 0.5 seconds")
	check(is_equal_approx(presentation.music.music_gain, presentation.MUSIC_VOLUME), label + " destination reaches configured volume")

func run() -> void:
	create_timer(20).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	var settings = root.get_node("GameSettings")
	settings.apply_values({"background_pause": false, "background_mute": false, "volume_master": 1.0, "volume_music": 1.0})
	settings.set_application_focus(true)
	settings._base_gain.volume_master = 0.000001
	settings.apply_values({"volume_master": 1.0})
	var town: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/qingshizhen.json"))
	var peak: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/diecuifeng.json"))
	var presentation = root.get_node("MapPresentation")
	var entry = Entry.ensure_for(self)
	await process_frame
	await verify(entry, town, "menu to map")
	await verify(presentation.music, town, "same map reload")
	await verify(presentation.music, peak, "different map reload")
	await verify(presentation.music, peak, "deferred music", false)
	await presentation.finish_loading_music(town)
	await create_timer(0.6).timeout
	check(presentation.music.playing and presentation.music_state == "playing", "direct start without source fades into destination")
	var file := FileAccess.open(OUT + "result.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "failures": failures, "samples": samples}, "\t"))
	file.close()
	print("LOADING_MUSIC: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
