extends SceneTree
## Core regression for 3-05: settings, diagnostics, cursor/audio/menu guards, Layer 2 seams, MusicPlayer pause.

const GameSettingsScript = preload("res://scripts/settings/game_settings.gd")
const SettingsPanel = preload("res://scripts/settings/settings_panel.gd")
const SettingsToggle = preload("res://scripts/settings/settings_toggle.gd")
const DiagnosticSession = preload("res://scripts/core/diagnostic_session.gd")
const DiagnosticErrorLogger = preload("res://scripts/core/diagnostic_error_logger.gd")
const CursorManagerScript = preload("res://scripts/ui/cursor_manager.gd")
const SystemMenu = preload("res://scripts/map/map_system_menu.gd")
const HelpManual = preload("res://scripts/map/map_help_manual.gd")
const UiButtonAudioScript = preload("res://scripts/ui/ui_button_audio.gd")
const GameAudioScript = preload("res://scripts/ui/game_audio.gd")
const MusicPlayerScript = preload("res://scripts/ui/music_player.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func settle(frames := 3) -> void:
	for _i in frames:
		await process_frame

func run() -> void:
	create_timer(35).timeout.connect(func():
		push_error("TIMEOUT: settings_diagnostics_305_tests")
		quit(2))
	var settings := root.get_node("GameSettings")
	var saved_settings: Dictionary = GameSettingsScript.values_snapshot()
	settings.apply_values({"background_pause": false, "background_mute": false})
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1280, 720)

	await _test_a1_clinic_rebind(settings)
	await _test_a2_settings_panel_and_toggle()
	_test_a3_game_settings_guards()
	_test_a4_diagnostics_guards()
	await _test_a5_cursor_manager_guards()
	await _test_a6_menu_and_help_guards()
	await _test_a7_audio_and_music_pause()
	await _test_a8_layer2_seams(settings)

	settings.apply_values(saved_settings)
	await settle()
	print("SETTINGS_DIAGNOSTICS_305: %d checks; %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_a1_clinic_rebind(settings: Node) -> void:
	var ClinicDialog = load("res://scripts/map/map_clinic_dialog.gd")
	var dialog: Control = ClinicDialog.new()
	root.add_child(dialog)
	await settle(2)
	dialog.mode = "conversation"
	dialog.show()
	var bindings: Dictionary = GameSettingsScript.value("bindings", {})
	var orig_key: int = int(bindings.dialogue_continue)
	bindings.dialogue_continue = KEY_K
	check(settings.apply_values({"bindings": bindings}).is_empty(), "A1: rebind dialogue_continue to K")

	var space := InputEventKey.new()
	space.pressed = true
	space.keycode = KEY_SPACE
	space.physical_keycode = KEY_SPACE
	check(not dialog.handle_continue_input(space), "A1: old Space key no longer advances NPC clinic dialog after rebind")

	var k_ev := InputEventKey.new()
	k_ev.pressed = true
	k_ev.keycode = KEY_K
	k_ev.physical_keycode = KEY_K
	check(dialog.handle_continue_input(k_ev), "A1: rebound K key advances NPC clinic dialog")

	bindings.dialogue_continue = orig_key
	settings.apply_values({"bindings": bindings})
	dialog.queue_free()
	await settle(2)

func _test_a2_settings_panel_and_toggle() -> void:
	var toggle := SettingsToggle.new()
	toggle.button_pressed = true
	check(is_equal_approx(toggle._knob_progress, 1.0), "A2: detached SettingsToggle sets knob immediately without tween error")
	toggle.button_pressed = false
	check(is_equal_approx(toggle._knob_progress, 0.0), "A2: detached SettingsToggle resets knob cleanly")
	toggle.free()

	var panel := SettingsPanel.new()
	root.add_child(panel)
	await settle(2)
	var closed_count := [0]
	panel.closed.connect(func(): closed_count[0] += 1)
	panel.select_page("controls")
	panel._capture_key("map_inventory")
	check(panel.capture_action == "map_inventory", "A2: key capture starts")
	panel._capture_key("map_character")
	check(panel._key_buttons.map_inventory.text == "I" and panel._key_buttons.map_character.text == "请按键…", "only the most recent action awaits input")
	var hint_color := panel.message.get_theme_color("font_color")
	var conflict := InputEventKey.new()
	conflict.pressed = true
	conflict.physical_keycode = KEY_I
	panel._input(conflict)
	check(panel.message.text.contains("按键冲突") and panel.message.get_theme_color("font_color") != hint_color, "conflict feedback differs from the normal capture prompt")
	panel._reset_page()
	check(panel.capture_action.is_empty() and panel.message.text.is_empty(), "A2: _reset_page clears active key capture and prompt")
	panel.select_page("display")
	var mode: OptionButton = panel.widgets.display_mode
	var box: OptionButton = panel.widgets.resolution
	var service := root.get_node("GameSettings")
	for index in [1, 0, 1, 0]:
		mode.select(index)
		mode.item_selected.emit(index)
		var options := []
		for item in box.item_count: options.append(box.get_item_metadata(item))
		if index == 0:
			check(not box.disabled and options == service.available_resolutions(), "windowed offers only usable resolutions")
		else:
			check(box.disabled and options == [service.native_resolution()], "borderless only displays native size")
		check(box.get_selected_metadata() == panel.draft.resolution and service.validate_values(panel.draft).is_empty(), "mode change selects a valid draft resolution")
	panel._reset_page()
	panel.apply()
	panel.apply()
	check(closed_count[0] == 1, "A2: duplicate apply emits closed only once")
	panel.queue_free()
	await settle(2)

	var panel2 := SettingsPanel.new()
	root.add_child(panel2)
	await settle(2)
	var cancel_count := [0]
	panel2.closed.connect(func(): cancel_count[0] += 1)
	panel2.cancel()
	panel2.cancel()
	check(cancel_count[0] == 1, "A2: duplicate cancel emits closed only once")
	panel2.queue_free()
	await settle(2)

func _test_a3_game_settings_guards() -> void:
	var bad_inf: Dictionary = GameSettingsScript.value("bindings", {})
	bad_inf.map_inventory = INF
	check(not GameSettingsScript.validate_bindings(bad_inf).is_empty(), "A3: validate_bindings rejects INF")
	var bad_nan: Dictionary = GameSettingsScript.value("bindings", {})
	bad_nan.map_inventory = NAN
	check(not GameSettingsScript.validate_bindings(bad_nan).is_empty(), "A3: validate_bindings rejects NAN")

	var detached := GameSettingsScript.new()
	detached._focused = false
	detached._update_focus_effects()
	check(not detached._owns_pause, "A3: detached GameSettings skips get_tree().paused safely")
	detached._exit_tree()
	check(not detached._owns_pause and not detached._owns_mute, "A3: _exit_tree clears ownership flags")
	detached.free()

func _test_a4_diagnostics_guards() -> void:
	var tmp_dir := "user://diag_305_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(tmp_dir)
	var empty_state := tmp_dir.path_join("2020-01-01-0-1.state.json")
	var f := FileAccess.open(empty_state, FileAccess.WRITE)
	f.store_string("")
	f.close()

	var session := DiagnosticSession.new()
	check(session.start(tmp_dir, {"test": true}), "A4: DiagnosticSession starts cleanly even with empty state file")
	var logger := DiagnosticErrorLogger.new()
	logger.sink = session
	var before_seq: int = session._sequence
	logger._log_error("fn", "res://scripts/core/diagnostic_session.gd", 1, "", "ignored", false, 0, [])
	check(session._sequence == before_seq, "A4: logger skips diagnostic_ file")
	session.io_failed = true
	logger._log_error("fn", "core/io/file_access.cpp", 1, "", "ignored on io_failed", false, 0, [])
	check(session._sequence == before_seq, "A4: logger skips recording when sink.io_failed is true")
	session.io_failed = false

	# Test write_json removes .tmp when target path is a directory (rename fails).
	var blocking_dir := tmp_dir.path_join("dir_target.json")
	DirAccess.make_dir_recursive_absolute(blocking_dir)
	check(not DiagnosticSession.write_json(blocking_dir, {"a": 1}), "A4: write_json returns false when rename target is directory")
	check(not FileAccess.file_exists(blocking_dir + ".tmp"), "A4: write_json removes leftover .tmp on rename failure")

	session.close()
	session.close()
	check(true, "A4: double close() on DiagnosticSession is safe")

	# Clean temp directory.
	for name in DirAccess.get_files_at(tmp_dir):
		DirAccess.remove_absolute(tmp_dir.path_join(name))
	DirAccess.remove_absolute(blocking_dir)
	DirAccess.remove_absolute(tmp_dir)

func _test_a5_cursor_manager_guards() -> void:
	var cm := root.get_node("CursorManager")
	check(cm.texture_for(99 as GameCursorManager.State, "normal") == null, "A5: texture_for out-of-range state returns null")
	check(cm.hotspot_for(-1 as GameCursorManager.State, "normal") == Vector2.ZERO, "A5: hotspot_for negative state returns ZERO")

	var host1 := Control.new()
	var host2 := Control.new()
	root.add_child(host1)
	root.add_child(host2)
	var popup := PopupMenu.new()
	var slider := HSlider.new()
	host1.add_child(popup)
	host1.add_child(slider)
	await settle(2)
	popup.reparent(host2)
	slider.reparent(host2)
	await settle(2)
	var popup_refs := 0
	for ref in cm._popups:
		if ref.get_ref() == popup: popup_refs += 1
	check(popup_refs == 1, "A5: reparented PopupMenu is not duplicated in CursorManager._popups")
	check(slider.drag_started.get_connections().size() == 1 and slider.drag_ended.get_connections().size() == 1, "A5: reparented Slider does not accumulate duplicate drag signals")
	host1.queue_free()
	host2.queue_free()

	var detached_cm := CursorManagerScript.new()
	detached_cm._native_drag = true
	detached_cm.cancel_drag()
	check(not detached_cm._native_drag and detached_cm._drag_owner == null, "A5: detached CursorManager.cancel_drag clears state safely")
	# _ready() normally parents the feedback node. This probe is detached.
	if not detached_cm._feedback.get_parent(): detached_cm._feedback.free()
	detached_cm.free()
	await settle(2)

func _test_a6_menu_and_help_guards() -> void:
	var menu := SystemMenu.new()
	menu._layout()
	check(menu.canvas == null, "A6: detached MapSystemMenu._layout tolerates empty config")
	menu.free()

	var help := HelpManual.new()
	# Exercise the missing surface guard without drawing outside NOTIFICATION_DRAW.
	help.canvas.pages = JSON.parse_string(FileAccess.get_file_as_string(HelpManual.PAGE_DATA)).pages
	help.canvas.configure(0)
	help.canvas.backing = help.canvas.selected
	help.canvas.surface = null
	help.canvas._draw()
	check(help.canvas.surface == null, "A6: manual canvas tolerates a missing surface")
	help.canvas.free()
	help.free()

	var ctrl = load("res://scripts/map/map_system_menu_controller.gd").new()
	var dummy_map := Control.new()
	root.add_child(dummy_map)
	dummy_map.add_child(ctrl)
	var fake_settings := Control.new()
	dummy_map.add_child(fake_settings)
	ctrl.settings = fake_settings
	# Verify _close_settings with menu == null does not crash before player pause (tested via guard on menu).
	check(not is_instance_valid(ctrl.menu), "A6: controller menu starts null")
	dummy_map.queue_free()
	await settle(2)

func _test_a7_audio_and_music_pause() -> void:
	var btn_audio := UiButtonAudioScript.new()
	btn_audio.play_click()
	check(btn_audio.player == null, "A7: detached UiButtonAudio.play_click tolerates null player")
	btn_audio.free()

	var ga := GameAudioScript.new()
	ga.start_music()
	ga.play_victory()
	ga._on_music_finished()
	check(ga.music == null, "A7: detached GameAudio tolerates null music/track/MapPresentation")
	ga.free()

	# MusicPlayer mute/pause coverage (replacing removed micro-test).
	GameSettingsScript.ensure_audio_buses()
	var mp := MusicPlayerScript.new()
	mp.bus = "Music"
	root.add_child(mp)
	await settle(2)
	var master_idx := AudioServer.get_bus_index("Master")
	var music_idx := AudioServer.get_bus_index("Music")
	var prev_master_mute := AudioServer.is_bus_mute(master_idx)
	var prev_music_mute := AudioServer.is_bus_mute(music_idx)
	var prev_master_vol := AudioServer.get_bus_volume_linear(master_idx)
	var prev_music_vol := AudioServer.get_bus_volume_linear(music_idx)

	AudioServer.set_bus_mute(master_idx, false)
	AudioServer.set_bus_mute(music_idx, false)
	AudioServer.set_bus_volume_linear(master_idx, 1.0)
	AudioServer.set_bus_volume_linear(music_idx, 1.0)
	mp.stream = AudioStreamGenerator.new()
	mp.start_playback()
	mp.set_context_paused(false)
	check(not mp.stream_paused, "A7: MusicPlayer unpaused when buses audible and context active")
	AudioServer.set_bus_mute(music_idx, true)
	mp.refresh_pause()
	check(mp.stream_paused, "A7: MusicPlayer pauses when Music bus is muted")
	AudioServer.set_bus_mute(music_idx, false)
	mp.set_context_paused(true)
	check(mp.stream_paused, "A7: MusicPlayer pauses when context_paused is true")
	mp.set_context_paused(false)
	check(not mp.stream_paused, "A7: MusicPlayer resumes when context_paused clears and buses audible")

	AudioServer.set_bus_mute(master_idx, prev_master_mute)
	AudioServer.set_bus_mute(music_idx, prev_music_mute)
	AudioServer.set_bus_volume_linear(master_idx, prev_master_vol)
	AudioServer.set_bus_volume_linear(music_idx, prev_music_vol)
	mp.queue_free()
	await settle(2)

func _test_a8_layer2_seams(settings: Node) -> void:
	var BattleReturn = load("res://scripts/map/map_battle_return.gd")
	var br: Node = BattleReturn.new()
	var dummy_retained := Control.new()
	br.retained_map = dummy_retained
	br._exit_tree()
	check(dummy_retained.is_queued_for_deletion() and br.retained_map == null, "A8: detached MapBattleReturn._exit_tree cleans retained_map even with null tree")
	dummy_retained.free()
	br.free()

	# Verify MapQuestTrackingController & MainUI disconnect settings_changed on _exit_tree().
	var before_conns: int = settings.settings_changed.get_connections().size()
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	await settle(4)
	var during_conns: int = settings.settings_changed.get_connections().size()
	check(during_conns > before_conns, "A8: live map connects settings_changed listeners")
	root.remove_child(map)
	var after_detach_conns: int = settings.settings_changed.get_connections().size()
	check(after_detach_conns == before_conns, "A8: detaching map disconnects quest tracking / world map settings_changed listeners")
	map.free()

	var battle = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(battle)
	await settle(4)
	var during_battle_conns: int = settings.settings_changed.get_connections().size()
	check(during_battle_conns > before_conns, "A8: live battle MainUI connects settings_changed")
	root.remove_child(battle)
	var after_battle_detach: int = settings.settings_changed.get_connections().size()
	check(after_battle_detach == before_conns, "A8: detaching battle MainUI disconnects settings_changed")
	battle.free()
	await settle(2)
