extends SceneTree

const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Files = preload("res://scripts/entry/save_file.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const Metadata = preload("res://scripts/entry/save_metadata.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func key(code: Key, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	event.echo = echo
	root.push_input(event, true)

func run() -> void:
	var directory := "res://artifacts/map-quick-keys/%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory.path_join("auto.json")
	Session.index_path = directory.path_join("last.json")
	var settings := root.get_node("GameSettings")
	settings.apply_values({"background_pause": false, "background_mute": false, "quick_save": false, "auto_save": false})
	settings.set_application_focus(true)
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = Slots.auto_path
	map.defer_optional_views = true
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	await process_frame
	check(map.can_save_timed_checkpoint(), "Map ready for shortcuts")
	key(KEY_F3)
	check(current_scene == map and not Session.resume_requested and not FileAccess.file_exists(Slots.quick_path()), "Empty quick slot leaves map active")
	map.loadout.spirit_stones = 217
	key(KEY_F2)
	var snapshot := Files.read(Slots.quick_path())
	check(Session.has_save(Slots.quick_path()) and snapshot.get("spirit_stones") == 217, "F2 saves to 01 with automatic quick saves disabled")
	check(not FileAccess.file_exists(Slots.auto_path), "Explicit quick save never creates 02")
	map.loadout.spirit_stones = 218
	key(KEY_F2, true)
	check(Files.read(Slots.quick_path()).get("spirit_stones") == 217, "Held F2 does not resave")
	var path := Slots.working_path()
	var clock_start := Metadata.started_ms
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var frozen := Metadata.current_playtime_ms(path)
	OS.delay_msec(30)
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not paused and Metadata.current_playtime_ms(path) == frozen, "Playtime freezes even when background pause is disabled")
	check(Metadata.flush() == OK and Files.read(path).save_info.playtime_ms == frozen, "Background saves store frozen playtime")
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	OS.delay_msec(8)
	check(Metadata.current_playtime_ms(path) >= frozen + 8 and Metadata.started_ms == clock_start, "Foreground playtime resumes in the same session")
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	Metadata.stop()
	var previous := int(Files.read(path).save_info.playtime_ms)
	Metadata.start(path)
	OS.delay_msec(12)
	check(Metadata.current_playtime_ms(path) == previous, "Loading in background preserves saved time")
	settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(MapLoadoutStore.save(map.loadout, path).is_empty(), "Newer working state committed")
	var other := Metadata.stamp(map.loadout.snapshot(), path)
	other.save_info.save_kind = "auto"
	other.save_info.saved_at_unix_ms += 10000
	Files.write(Slots.auto_path, other)
	key(KEY_F3)
	check(Session.active_path == Slots.quick_path() and Session.resume_requested, "F3 requests 01 even with a newer 02")
	var deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.has_method("can_save_timed_checkpoint") and current_scene.can_save_timed_checkpoint() and not root.has_node("GameLoadingOverlay"):
			break
	var restored := is_instance_valid(current_scene) and current_scene.has_method("can_save_timed_checkpoint")
	check(restored and current_scene.loadout.spirit_stones == 217 and current_scene.loadout.map_location == snapshot.get("map_location"), "F3 restores saved map, node and currency")
	check(Files.read(Slots.auto_path).spirit_stones == 218, "F3 preserves 02")
	print("MAP_QUICK_KEYS_AND_FOCUS failures=", failures)
	quit(1 if failures else 0)
