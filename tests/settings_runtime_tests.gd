extends SceneTree
const Settings = preload("res://scripts/settings/game_settings.gd")
const EntryMusic = preload("res://scripts/entry/entry_music.gd")
var checks := 0
var failures := 0
var service: Node

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func _run() -> void:
	service = root.get_node_or_null("GameSettings")
	if service == null:
		service = Settings.new()
		service.name = "SettingsRuntimeTestService"
		root.add_child(service)
	var original := Settings.values_snapshot()
	check(Settings.value("auto_save") == true and Settings.value("fps_limit") == 60, "confirmed initial values")
	check(Settings.value("volume_master") == 1.0 and Settings.value("volume_music") == 1.0 and Settings.value("volume_effects") == 1.0, "initial audio preserves full source loudness")
	var detached := Settings.values_snapshot()
	detached.bindings.map_inventory = KEY_X
	check(Settings.value("bindings").map_inventory == KEY_I, "snapshot cannot mutate committed bindings")
	var cursor_defaults: Dictionary = service.defaults_for_page("other")
	var game_defaults: Dictionary = service.defaults_for_page("game")
	check(game_defaults.size() == 7 and game_defaults.get("beginner_guides") == true and game_defaults.get("background_pause") == true and service.defaults_for_page("controls").size() == 3 and service.defaults_for_page("display").size() == 7 and service.defaults_for_page("audio").size() == 4 and cursor_defaults == {"custom_cursor": true, "cursor_size": "normal", "cursor_glow": true}, "page defaults cover exact supported settings")
	check(InputMap.has_action("dialogue_continue") and InputMap.action_get_events("dialogue_continue").size() == 1, "dialogue action installed with one key")
	_test_key_validation(original.bindings)
	var changed_count := [0]
	service.settings_changed.connect(func(): changed_count[0] += 1)
	var rebound := Settings.values_snapshot()
	rebound.bindings.map_inventory = KEY_B
	check(service.apply_values(rebound).is_empty(), "valid remap applies")
	var old_input := InputEventKey.new()
	old_input.physical_keycode = KEY_I
	var new_input := InputEventKey.new()
	new_input.physical_keycode = KEY_B
	check(InputMap.event_is_action(new_input, "map_inventory") and not InputMap.event_is_action(old_input, "map_inventory"), "new key replaces old key rather than adding alternate")
	check(InputMap.action_get_events("map_inventory").size() == 1, "remapped action still has one key")
	var conflict := Settings.values_snapshot()
	conflict.bindings.map_techniques = KEY_B
	var before: int = changed_count[0]
	check(not service.apply_values(conflict).is_empty() and changed_count[0] == before, "same-context conflict rejected without change signal")
	check(Settings.value("bindings").map_techniques == KEY_G and InputMap.action_get_events("map_techniques")[0].physical_keycode == KEY_G, "invalid draft leaves committed state and InputMap intact")
	conflict.bindings.map_techniques = KEY_ESCAPE
	check(not service.apply_values(conflict).is_empty(), "Esc remains reserved")
	check(Settings.validate_bindings(original.bindings).is_empty(), "dialogue and battle may share Space across contexts")
	for arrow in [KEY_LEFT, KEY_RIGHT]:
		var draft := Settings.values_snapshot()
		draft.bindings.dialogue_continue = arrow
		check(service.apply_values(draft).contains("切换话题") and changed_count[0]==before, "topic navigation cannot be bound as dialogue continue")
		check(Settings.value("bindings")==rebound.bindings and InputMap.action_get_events("dialogue_continue")[0].physical_keycode==KEY_SPACE, "rejecting an arrow preserves committed controls")
	var shared: Dictionary = original.bindings.duplicate(true)
	shared.dialogue_continue = KEY_I
	check(Settings.validate_bindings(shared).is_empty(), "dialogue may reuse a map key behind the dialogue input gate")
	var battle_conflict: Dictionary = original.bindings.duplicate(true)
	battle_conflict.battle_pause = KEY_I
	check(not Settings.validate_bindings(battle_conflict).is_empty(), "battle pause cannot share the inventory key consumed before battle input")
	battle_conflict = original.bindings.duplicate(true)
	battle_conflict.speed_half = KEY_I
	check(not Settings.validate_bindings(battle_conflict).is_empty(), "battle speed cannot share the inventory key")
	battle_conflict = Settings.value("bindings")
	battle_conflict.map_inventory = KEY_F2
	check(not service.apply_values({"bindings": battle_conflict}).is_empty() and Settings.value("bindings").map_inventory == KEY_B, "inventory cannot take a battle speed key and invalid draft remains atomic")
	check(not service.apply_values({"fps_limit": 120}).is_empty() and Engine.max_fps == 60, "render cap cannot exceed 60")
	await _test_smart_fps(changed_count)
	check(service.apply_values({"fps_limit": 30}).is_empty() and Engine.max_fps == 30, "render cap applies through Engine.max_fps")
	var available: Array = service.available_resolutions()
	for size: Vector2i in available:
		check(Settings.WINDOW_RESOLUTIONS.has(size), "only registered presets can be offered")
	var temporary := Vector2i(1350,811)
	check(not service.validate_values({"display_mode":"windowed","resolution":temporary}).is_empty(), "reject transient window sizes")
	check(service._deserialize_values({"display_mode":"windowed","resolution":[1350,811]}).resolution == available.back(), "normalize obsolete custom sizes on load")
	check(not service.validate_values({"display_mode":"borderless","resolution":Vector2i(-1,0)}).is_empty(), "invalid dimensions cannot bypass fullscreen validation")
	var room := Vector2i(2560,1440)
	if DisplayServer.get_name() != "headless":
		room = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size - Vector2i(24,56)
	var preferred := Settings.MIN_WINDOW
	for candidate: Vector2i in [Vector2i(1280,800), Vector2i(1440,900), Vector2i(1680,1050), Vector2i(1920,1200), Vector2i(2560,1600), Vector2i(3840,2400)]:
		var fits := candidate.x <= room.x and candidate.y <= room.y
		check(Settings.WINDOW_RESOLUTIONS.has(candidate) and available.has(candidate) == fits, "16:10 preset respects usable space: %s" % candidate)
		if fits: preferred = candidate
	check(service.apply_values({"display_mode":"windowed","resolution":preferred}, false).is_empty() and Settings.value("resolution") == preferred, "largest fitting 16:10 preset or minimum applies")
	check(service.apply_values({"display_mode": original.display_mode, "resolution": original.resolution}, false).is_empty(), "display mode restored after 16:10 check")
	check(not service.apply_values({"volume_music": -0.1}).is_empty(), "invalid volume rejected")
	check(service.apply_values({"auto_save": false, "quick_save": false}).is_empty() and not Settings.value("auto_save") and not Settings.value("quick_save"), "save preferences are independent committed values")
	var entry := EntryMusic.new()
	root.add_child(entry)
	await process_frame
	var click = root.get_node("UiButtonAudio").player
	var map_music = root.get_node("MapPresentation").music
	check(entry.bus == "Music" and map_music.bus == "Music" and click.bus == "Effects", "entry/map music and UI effects routed separately")
	var entry_gain := entry.volume_db
	var click_gain: float = click.volume_db
	check(service.apply_values({"volume_master": 0.8, "volume_music": 0.5, "volume_effects": 0.25}).is_empty(), "audio settings apply")
	check(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.8) and is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Music")), 0.5) and is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Effects")), 0.25), "independent audio bus gains")
	check(entry.volume_db == entry_gain and click.volume_db == click_gain, "source gains remain unchanged")
	service.preview_audio({"volume_music": 0.2, "volume_effects": 0.4})
	check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Music")), 0.2) and Settings.value("volume_music") == 0.5, "audio preview does not commit draft")
	service.cancel_preview()
	check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Music")), 0.5), "cancel restores committed audio")
	service.apply_values({"background_pause": true, "background_mute": true})
	paused = false
	AudioServer.set_bus_mute(0, false)
	service.set_application_focus(false)
	check(paused and AudioServer.is_bus_mute(0), "focus loss pauses gameplay and mutes audio")
	service.set_application_focus(true)
	check(not paused and not AudioServer.is_bus_mute(0), "focus return releases owned pause and mute")
	_test_window_focus()
	paused = true
	AudioServer.set_bus_mute(0, true)
	service.set_application_focus(false)
	service.set_application_focus(true)
	check(paused and AudioServer.is_bus_mute(0), "preexisting pause and mute preserved")
	paused = false
	AudioServer.set_bus_mute(0, false)
	service.apply_values({"background_pause": false})
	service.set_application_focus(false)
	check(not paused and AudioServer.is_bus_mute(0), "background pause and mute independent")
	service.set_application_focus(true)
	service.apply_values({"background_pause": false, "background_mute": false})
	if OS.get_environment("SETTINGS_DISPLAY_TEST") == "1":
		check(DisplayServer.get_name() != "headless", "display test has actual window")
		check(service.apply_values({"display_mode": "windowed", "resolution": Vector2i(1280,720)}).is_empty(), "window mode and supported resolution apply")
		await process_frame
		await process_frame
		check(root.mode == Window.MODE_WINDOWED and root.size == Vector2i(1280,720), "actual window becomes 1280x720")
		await _check_window_restore(temporary, available)
		check(service.apply_values({"display_mode": "borderless"}).is_empty(), "borderless fullscreen applies")
		await process_frame
		await process_frame
		check(root.mode == Window.MODE_FULLSCREEN and Settings.value("resolution") == service.native_resolution(), "fullscreen uses native display size")
	entry.stop()
	entry.stream = null
	entry.queue_free()
	# Persistence round-trip, backup recovery, and corrupt-field sanitization
	var saved_path: String = Settings.settings_path
	var persist_path := "user://settings_runtime_persist_test.json"
	for suffix in ["", ".bak", ".tmp"]:
		var abs_p := ProjectSettings.globalize_path(persist_path + suffix)
		if FileAccess.file_exists(abs_p): DirAccess.remove_absolute(abs_p)
	Settings.settings_path = persist_path
	var custom := original.duplicate(true)
	custom.dialogue_speed = "fast"
	custom.dialogue_auto = true
	custom.battle_speed = 2.0
	custom.fps_limit = 30
	for key in Settings.EFFECT_KEYS:
		check(Settings.value(key) == true and not service.validate_values({key: 1}).is_empty(), key + " defaults on and requires a boolean")
		custom[key] = false
	custom.volume_master = 0.75
	custom.volume_music = 0.4
	custom.volume_effects = 0.6
	custom.custom_cursor = false
	custom.cursor_size = "large"
	custom.bindings.map_inventory = KEY_K
	check(service.apply_values(custom).is_empty() and FileAccess.file_exists(persist_path), "apply persists settings.json to disk")
	# Reset in-memory without overwriting disk, then reload from disk
	check(service.apply_values(original, false).is_empty() and Settings.value("dialogue_speed") == "medium", "in-memory reset does not overwrite persisted file")
	check(service.load_persisted(persist_path), "load_persisted reads saved file")
	for key in Settings.EFFECT_KEYS:
		check(Settings.value(key) == false, key + " survives reload")
	check(Settings.value("dialogue_speed") == "fast" and Settings.value("dialogue_auto") == true and is_equal_approx(float(Settings.value("battle_speed")), 2.0), "gameplay preferences survive reload")
	check(int(Settings.value("fps_limit")) == 30 and Engine.max_fps == 30 and is_equal_approx(float(Settings.value("volume_music")), 0.4), "fps and audio survive reload")
	check(Settings.value("custom_cursor") == false and Settings.value("cursor_size") == "large" and int(Settings.value("bindings").map_inventory) == KEY_K, "cursor and keybindings survive reload")
	check(InputMap.action_get_events("map_inventory")[0].physical_keycode == KEY_K, "reloaded keybinding updates InputMap")
	# Corrupt primary falls back to .bak (created by second write)
	var custom2 := custom.duplicate(true)
	custom2.dialogue_speed = "instant"
	check(service.apply_values(custom2).is_empty() and FileAccess.file_exists(persist_path + ".bak"), "second save produces .bak backup")
	var corrupt_file := FileAccess.open(persist_path, FileAccess.WRITE)
	corrupt_file.store_string("{not valid json")
	corrupt_file.close()
	check(service.load_persisted(persist_path) and Settings.value("dialogue_speed") == "fast", "corrupt primary recovers from .bak")
	# Invalid field values fall back safely while valid fields survive
	var partial_file := FileAccess.open(persist_path, FileAccess.WRITE)
	partial_file.store_string(JSON.stringify({"schema": 1, "dialogue_speed": "warp", "fps_limit": 240, "map_particles": "no", "volume_music": 0.25, "bindings": {"map_inventory": KEY_ESCAPE, "map_tasks": KEY_Z, "dialogue_continue": KEY_F}}))
	partial_file.close()
	var disk_before := FileAccess.get_sha256(persist_path)
	check(service.load_persisted(persist_path), "partial invalid file loads cleanly")
	for key in Settings.EFFECT_KEYS:
		check(Settings.value(key) == true, key + " missing or invalid uses default")
	var recovered: Dictionary = Settings.value("bindings")
	check(recovered.map_tasks == KEY_Z and recovered.dialogue_continue == KEY_SPACE and recovered.map_task_tracker == KEY_F, "old tracker conflict recovers locally without losing Z")
	check(InputMap.action_get_events("map_tasks")[0].physical_keycode == KEY_Z and FileAccess.get_sha256(persist_path) == disk_before, "recovery applies without rewriting the player's file")
	check(Settings.value("dialogue_speed") == "medium" and int(Settings.value("fps_limit")) == 60 and int(Settings.value("bindings").map_inventory) == KEY_I and is_equal_approx(float(Settings.value("volume_music")), 0.25), "invalid fields fall back to defaults while valid fields persist")
	Settings.settings_path = saved_path
	check(service.apply_values(original).is_empty(), "all original session settings restored")
	service.set_application_focus(true)
	await create_timer(0.45).timeout
	print("SETTINGS_RUNTIME: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _test_window_focus() -> void:
	service._waiting_for_focus = true
	service._sample_window_focus(false)
	check(not paused and not AudioServer.is_bus_mute(0), "initial activation does not block startup")
	service.set_application_focus(true)
	service._sample_window_focus(false)
	check(paused and AudioServer.is_bus_mute(0), "window loss alone covers a missed application event")
	service._sample_window_focus(true)
	check(service._focus_seen_last_frame and paused and AudioServer.is_bus_mute(0), "first focused frame keeps mute and pause even without an application event")
	service._sample_window_focus(true)
	service.set_application_focus(false)
	service._resume_window()
	check(paused and AudioServer.is_bus_mute(0) and not service.is_foreground(), "switching away cancels the queued resume")
	service._sample_window_focus(true)
	check(not service._focus_seen_last_frame, "a stale window flag immediately after focus-out cannot resume")
	service._sample_window_focus(false)
	service._sample_window_focus(true)
	service._sync_window_mode(true)
	service._resume_window()
	check(paused and AudioServer.is_bus_mute(0) and not service.is_foreground(), "minimizing during the return frame cancels resume")
	service._sync_window_mode(false)
	service.set_application_focus(true)

func _test_smart_fps(changed_count: Array) -> void:
	service.set_application_focus(true)
	check(service.apply_values({"fps_limit": Settings.FPS_SMART}).is_empty() and Engine.max_fps == 30, "smart mode starts idle")
	service.apply_values({"fps_limit": 60}, false)
	check(service.load_persisted() and Settings.value("fps_limit") == Settings.FPS_SMART and Engine.max_fps == 30, "reload the chosen mode, not the current cap")
	var changes: int = changed_count[0]
	var file_hash := FileAccess.get_sha256(Settings.settings_path)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(90, 75)
	motion.relative = Vector2(10, 5)
	root.push_input(motion, true)
	await process_frame
	check(Engine.max_fps == 30, "pointer motion alone stays idle")
	service.request_smooth_frames()
	check(Engine.max_fps == 60, "activity raises cap immediately")
	service.set_application_focus(false)
	service.request_smooth_frames()
	check(Engine.max_fps == 15 and paused and AudioServer.is_bus_mute(0), "background cap takes priority alongside pause and mute")
	service.set_application_focus(true)
	check(Engine.max_fps == 60 and not paused, "quick focus return keeps recent activity")
	await create_timer(0.8, true, false, true).timeout
	service.request_smooth_frames()
	await create_timer(2.6, true, false, true).timeout
	check(Engine.max_fps == 60, "further activity renews the three second hold")
	await create_timer(0.65, true, false, true).timeout
	check(Engine.max_fps == 30 and Settings.value("fps_limit") == Settings.FPS_SMART, "idle timeout restores 30 without replacing smart mode")
	check(changed_count[0] == changes and FileAccess.get_sha256(Settings.settings_path) == file_hash, "cap transitions neither emit settings changes nor save")
	service.apply_values({"background_pause": false, "background_mute": false}, false)
	service.set_application_focus(false)
	check(Engine.max_fps == 15 and not paused and not AudioServer.is_bus_mute(0), "background limit independent of pause and mute")
	service.set_application_focus(true)
	check(Engine.max_fps == 30, "idle focus return restores 30")
	service.request_smooth_frames()
	for cap in [30, 60]:
		service.apply_values({"fps_limit": cap}, false)
		service.request_smooth_frames()
		service.set_application_focus(false)
		check(Engine.max_fps == cap, "fixed cap ignores activity and focus changes")
		service.set_application_focus(true)
	service.apply_values({"background_pause": true, "background_mute": true, "fps_limit": Settings.FPS_SMART}, false)
	check(Engine.max_fps == 30, "reselecting smart starts without a stale hold")
	service._sync_window_mode(true)
	service.set_application_focus(true)
	service.request_smooth_frames()
	check(not service.is_foreground() and paused and AudioServer.is_bus_mute(0) and Engine.max_fps == 15, "minimization takes priority over a spurious focus-in and activity")
	service.apply_values({"background_pause": false, "fps_limit": 60}, false)
	check(not paused and AudioServer.is_bus_mute(0) and Engine.max_fps == 60, "minimized game can run muted at a fixed cap")
	service.apply_values({"background_pause": true, "background_mute": false}, false)
	check(paused and not AudioServer.is_bus_mute(0), "minimized pause is independent of mute")
	service._sync_window_mode(false)
	service.set_application_focus(true)
	check(service.is_foreground() and not paused and not AudioServer.is_bus_mute(0) and Engine.max_fps == 60, "restored and focused window releases the owned pause")
	service.apply_values({"background_mute": true, "fps_limit": Settings.FPS_SMART}, false)
	check(Engine.max_fps == 30, "restored smart mode is idle")

func _test_key_validation(defaults: Dictionary) -> void:
	for pair in [["dialogue_continue", KEY_F], ["map_task_tracker", KEY_SPACE]]:
		var draft := defaults.duplicate()
		draft[pair[0]] = pair[1]
		var before := Settings.values_snapshot()
		check(service.apply_values({"bindings": draft}).contains("按键冲突") and Settings.values_snapshot() == before, "tracker and dialogue must not share a key in either direction")
	for code in [75.5, KEY_MASK_SHIFT, KEY_MASK_CTRL | KEY_K, KEY_UNKNOWN, KEY_SPECIAL, 0xffffff, 4294967371, -1, null, "75"]:
		var bindings := defaults.duplicate()
		bindings.map_character = code
		bindings.map_tasks = KEY_K
		check(not Settings.validate_bindings(bindings).is_empty(), "reject malformed physical key %s" % str(code))
		var loaded: Dictionary = service._deserialize_values({"bindings": bindings})
		check(loaded.bindings.map_character == KEY_C and loaded.bindings.map_tasks == KEY_K, "invalid key does not alias or displace a valid K")
	for code in [75.0, KEY_F12, KEY_KP_ENTER, KEY_KP_ADD, KEY_BACKSPACE, KEY_SECTION]:
		var valid: Dictionary = service._deserialize_values({"bindings": {"map_character": code}})
		check(valid.bindings.map_character is int and valid.bindings.map_character == code, "valid physical key survives decoding")
	# Restoring F forces character back to C, which in turn displaces inventory.
	var chain := {"dialogue_continue": KEY_J, "map_task_tracker": KEY_J, "map_character": KEY_F, "map_inventory": KEY_C, "map_tasks": KEY_Z}
	var result: Dictionary = service._deserialize_values({"bindings": chain})
	var expected := defaults.duplicate()
	expected.map_tasks = KEY_Z
	check(result.bindings == expected, "recover cascading collisions only")
	var overlap := {"map_character": KEY_J, "map_inventory": KEY_J, "battle_pause": KEY_J, "map_tasks": KEY_Z}
	check(service._deserialize_values({"bindings": overlap}).bindings == expected, "restore all members across overlapping map and battle groups")
	var fallback: Vector2i = service._deserialize_values({"display_mode": "windowed"}).resolution
	for bad in [[1280.9, 720.2], [4294968576, 4294968016], [1280, INF]]:
		check(service._deserialize_values({"display_mode": "windowed", "resolution": bad}).resolution == fallback, "invalid window dimensions cannot wrap or truncate")

func _check_window_restore(temporary: Vector2i, presets: Array) -> void:
	var requested := Settings.MIN_WINDOW
	check(root.min_size == requested, "native minimum matches smallest preset")
	root.size = temporary
	for i in 4: await process_frame
	check(root.size == temporary and service.available_resolutions() == presets, "dragging never changes the preset list")
	var panel = preload("res://scripts/settings/settings_panel.gd").new()
	root.add_child(panel)
	panel.select_page("audio")
	check(not panel.has_unsaved_changes(), "opening at a temporary size leaves a clean draft")
	panel.widgets.volume_master.value = 32
	panel.apply()
	for i in 4: await process_frame
	check(root.size == temporary and Settings.value("resolution") == requested and is_equal_approx(Settings.value("volume_master"),0.32), "audio alone preserves the transient window and the saved preference")
	panel.queue_free()
	check(service.load_persisted(), "reload committed display settings")
	for i in 4: await process_frame
	check(root.size == requested, "reload reconciles the real window even if preferences match")
	root.mode = Window.MODE_MAXIMIZED
	for i in 4: await process_frame
	check(root.mode == Window.MODE_MAXIMIZED and service.available_resolutions() == presets, "maximized client size stays temporary")
	panel = preload("res://scripts/settings/settings_panel.gd").new()
	root.add_child(panel)
	panel.select_page("display")
	var box: OptionButton = panel.widgets.resolution
	check(box.allow_reselect and box.get_selected_metadata() == requested, "same preset can be selected again")
	box.item_selected.emit(box.selected)
	panel.widgets.volume_master.value = 100
	panel.apply()
	for i in 4: await process_frame
	check(root.mode == Window.MODE_WINDOWED and root.size == requested, "explicit same preset exits maximize and restores dimensions")
	panel.queue_free()
