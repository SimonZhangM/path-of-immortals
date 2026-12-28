extends SceneTree
## Core regression for 3-04: entry flow, music fade race, loading overlays, character creation guards.

const EntryMusic = preload("res://scripts/entry/entry_music.gd")
const Crossfade = preload("res://scripts/entry/entry_scene_crossfade.gd")
const LoadingScreen = preload("res://scripts/entry/loading_screen.gd")
const LoadingPreview = preload("res://scripts/entry/loading_preview.gd")
const LoadingOverlay = preload("res://scripts/entry/game_loading_overlay.gd")
const Opening = preload("res://scripts/entry/new_game_opening.gd")
const RootCatalog = preload("res://scripts/entry/character_root_catalog.gd")
const RootPanel = preload("res://scripts/entry/root_selection_panel.gd")
const IdentityForm = preload("res://scripts/entry/character_identity_form.gd")
const Draft = preload("res://scripts/entry/character_creation_draft.gd")
const PageTransition = preload("res://scripts/entry/entry_page_transition.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const BackgroundCycle = preload("res://scripts/entry/start_menu_background_cycle.gd")

class StubCrossfadeSource extends Control:
	var _navigating := true
	var error_label: Label = null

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

func _cleanup_root_overlays() -> void:
	for node_name: String in ["EntryMusic", "EntryMusicEnding", "GameLoadingOverlay", "GameLoadingOverlayClosing", "MenuBlackTransition", "EntrySceneCrossfade"]:
		var node := root.get_node_or_null(node_name)
		if is_instance_valid(node):
			node.queue_free()

func run() -> void:
	create_timer(30).timeout.connect(func():
		push_error("TIMEOUT: entry_flow_creation_304_tests")
		quit(2))
	AudioServer.set_bus_mute(0, true)
	Session.index_path = "user://entry_flow_304_index.json"
	BackgroundCycle.state_path = "user://entry_flow_304_bg.cfg"
	Session.clear_selection()
	root.size = Vector2i(1280, 720)

	await _test_a1_crossfade()
	await _test_a2_music_race()
	await _test_a3_loading_screen_and_preview()
	await _test_a4_character_preparation_guards()
	await _test_a5_overlay_and_opening_guards()
	await _test_a6_entry_preview_async_cleanup()
	await _test_a7_catalog_panel_form_transition()
	await _test_muted_loading()

	_cleanup_root_overlays()
	if is_instance_valid(current_scene):
		current_scene.queue_free()
	await settle()
	print("ENTRY_FLOW_304: %d checks; %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_muted_loading() -> void:
	var presentation := root.get_node("MapPresentation")
	var region: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/qingshizhen.json"))
	var entry := EntryMusic.ensure_for(self)
	await settle()
	check(entry.stream_paused and entry.has_stream_playback(), "muted loading starts with a retained menu track")
	await presentation.finish_loading_music(region)
	check(not is_instance_valid(entry) or not entry.has_stream_playback(), "menu ends before the map track starts")
	var music: MusicPlayer = presentation.music
	check(music.has_stream_playback() and music.stream_paused, "map starts paused under the same mute")
	var old_track := music.get_stream_playback()
	await presentation.finish_loading_music(region)
	check(music.get_stream_playback() == old_track and music.stream_paused, "same-map read keeps the muted playback")

	var router = load("res://scenes/maps/session_start.tscn").instantiate()
	router.inventory_save_path = "user://absent-entry-304-%d.json" % Time.get_ticks_usec()
	Session.resume_requested = true
	root.add_child(router)
	current_scene = router
	await scene_changed
	await settle()
	check(current_scene.scene_file_path == "res://scenes/entry/start_menu.tscn", "unreadable save returns to menu")
	var returned := root.get_node_or_null("EntryMusic") as MusicPlayer
	AudioServer.set_bus_mute(0, false)
	await settle()
	check(returned != null and returned.playing and not music.has_stream_playback(), "unmuting after failure only resumes menu music")
	AudioServer.set_bus_mute(0, true)

func _test_a1_crossfade() -> void:
	var stub := StubCrossfadeSource.new()
	root.add_child(stub)
	var bad_cf := Crossfade.new()
	root.add_child(bad_cf)
	await bad_cf.begin("res://scenes/entry/does_not_exist_304.tscn", stub)
	check(not stub._navigating, "A1: invalid destination resets source._navigating even with null error_label")
	check(not bad_cf.active and bad_cf.is_queued_for_deletion(), "A1: failed crossfade deactivates and queues free")
	await settle()

	var empty_cf := Crossfade.new()
	root.add_child(empty_cf)
	empty_cf._advance_elapsed(0.5)
	check(not empty_cf.active and empty_cf.is_queued_for_deletion(), "A1: _advance_elapsed handles null snapshot cleanly")
	await settle()

	stub._navigating = true
	var cf := Crossfade.new()
	cf.name = "EntrySceneCrossfade"
	root.add_child(cf)
	await cf.begin("res://scenes/entry/character_preparation.tscn", stub)
	check(cf.snapshot != null and cf.snapshot.texture != null, "A1: headless crossfade creates valid fallback snapshot texture")
	check(is_instance_valid(current_scene) and current_scene.scene_file_path.ends_with("character_preparation.tscn"), "A1: headless crossfade reaches preparation scene without hanging")
	cf._advance_elapsed(Crossfade.DURATION)
	check(not cf.active and cf.is_queued_for_deletion(), "A1: crossfade finishes cleanly at duration")
	if is_instance_valid(stub): stub.queue_free()
	if is_instance_valid(current_scene): current_scene.queue_free()
	await settle()

func _test_a2_music_race() -> void:
	_cleanup_root_overlays()
	await settle()
	var m1 := EntryMusic.ensure_for(self)
	await settle()
	check(is_instance_valid(m1) and m1.is_inside_tree(), "A2: EntryMusic attaches to root")
	var target_gain: float = m1._target_gain
	check(target_gain > 0.0 and is_equal_approx(m1.music_gain, target_gain), "A2: EntryMusic records positive target gain")

	var playback := m1.get_stream_playback()
	check(m1.stream_paused and playback != null, "muted menu retains a playback")
	EntryMusic.finish_for(self, 0.25)
	await process_frame
	var recovered := EntryMusic.ensure_for(self)
	check(recovered == m1, "A2: ensure_for reuses active player mid-fade instead of duplicating")
	check(recovered.get_stream_playback() == playback, "muted menu reuse preserves its cursor")
	check(m1._fade == null and is_equal_approx(m1.music_gain, target_gain), "A2: ensure_for cancels fade tween and restores target gain")
	await create_timer(0.32).timeout
	check(is_instance_valid(m1) and not m1.is_queued_for_deletion() and is_equal_approx(m1.music_gain, target_gain), "A2: cancelled fade does not stop or free EntryMusic later")

	EntryMusic.finish_for(self, 0.0)
	check(m1.is_queued_for_deletion(), "A2: zero-second finish_for queues free immediately")
	var m2 := EntryMusic.ensure_for(self)
	check(m2 != m1 and m1.name != EntryMusic.NODE_NAME, "A2: ensure_for renames dying player and spawns replacement")
	await settle()
	check(is_instance_valid(m2) and m2.is_inside_tree() and m2.name == EntryMusic.NODE_NAME, "A2: replacement EntryMusic attaches cleanly")

	m2.playlist = []
	m2._play_track()
	m2._next_track()
	check(is_instance_valid(m2), "A2: empty playlist guards prevent crash")

	EntryMusic.finish_for(self, 0.0)
	await settle()
	var pending := EntryMusic.ensure_for(self)
	EntryMusic.finish_for(self, 0.0)
	check(pending.is_queued_for_deletion(), "A2: finish_for cancels pending deferred player before attach")
	await settle()
	check(root.get_node_or_null(EntryMusic.NODE_NAME) == null, "A2: cancelled pending player does not linger in root")

func _test_a3_loading_screen_and_preview() -> void:
	var detached := LoadingScreen.new()
	detached.set_progress(0.5)
	detached.advance_animation(0.2)
	check(is_equal_approx(detached.progress, 0.5), "A3: detached LoadingScreen tolerates set_progress and advance_animation")
	detached.free()

	var screen := LoadingScreen.new()
	root.add_child(screen)
	await settle(2)
	var prefs := root.get_node("GameSettings")
	var prior: bool = prefs.value("shortcut_hints", true)
	var catalog := preload("res://scripts/entry/loading_tip_catalog.gd")
	var ids: Array[String] = ["base.loading_tip.character"]
	prefs.apply_values({"shortcut_hints": false}, false)
	var count := 0
	for tip in catalog.entries():
		if not tip.has("action"): continue
		count += 1
		check(tip.text == tip.unbound_text and not tip.text.is_empty(), "hidden loading keys keep complete instructions: " + tip.id)
	screen.choose_tip(ids)
	check(count > 0 and screen.tip_label.text == "小提示：" + screen.selected_tip.unbound_text, "filtered loading tip respects hidden keys")
	prefs.apply_values({"shortcut_hints": true}, false)
	screen.choose_tip(ids)
	check(screen.selected_tip.text != screen.selected_tip.unbound_text, "enabling hints restores the mapped key")
	prefs.apply_values({"shortcut_hints": prior}, false)
	screen.config["dot_step_seconds"] = 0.0
	screen.advance_animation(0.15)
	check(screen.dots.visible_count >= 1 and screen.dots.visible_count <= 3, "A3: zero dot_step_seconds clamped safely")
	screen.queue_free()

	var preview := LoadingPreview.new()
	root.add_child(preview)
	await settle(2)
	check(preview.duration >= 0.1, "A3: LoadingPreview clamps duration >= 0.1")
	preview.close_preview()
	check(preview.is_queued_for_deletion(), "A3: LoadingPreview closes cleanly")
	await settle()

func _test_a4_character_preparation_guards() -> void:
	var prep = load("res://scenes/entry/character_preparation.tscn").instantiate()
	root.add_child(prep)
	current_scene = prep
	await settle()
	prep.show_page(3)
	prep.identity_form._select_gender(0)
	var field: LineEdit = prep.identity_form.name_input
	field.grab_focus()
	for letter in "林清云舟远":
		var event := InputEventKey.new()
		event.pressed = true
		event.unicode = letter.unicode_at(0)
		root.push_input(event, true)
	await settle()
	check(field.text == "林清云舟", "A4: accept four characters and block the fifth, got " + field.text)
	check(prep.creation_draft.full_name == field.text and not prep.primary_button.disabled, "A4: four-character name enables Continue")
	field.release_focus()
	check(not DialogueJournal.valid_new_full_name("林清云舟远"), "A4: reject overlong names outside the form")
	prep.show_page(4)
	await settle()
	check(prep.current_page == 4 and prep.root_selection_spin != null, "A4: preparation reaches page 4 with root spin configured")

	prep.creation_busy = true
	prep._turn_page(3)
	check(prep.current_page == 4 and not prep.page_transition.active, "A4: creation_busy blocks _turn_page")
	prep._randomize_roots()
	check(not prep.root_selection_spin.active, "A4: creation_busy blocks _randomize_roots")

	var old_tex: Texture2D = prep.root_selection_art.texture
	prep.root_selection_art.texture = null
	prep._layout_root_selection_art()
	prep.root_selection_art.texture = old_tex
	check(true, "A4: _layout_root_selection_art tolerates null texture")

	prep._creation_failed(null, "测试错误提示")
	check(not prep.creation_busy and is_instance_valid(prep.creation_error_dialog) and prep.creation_error_dialog.visible, "A4: _creation_failed handles null cover and presents error notice")
	prep.queue_free()
	await settle()

func _test_a5_overlay_and_opening_guards() -> void:
	_cleanup_root_overlays()
	await settle()
	var o1 := LoadingOverlay.show_for(self, null, true, false)
	await settle(2)
	o1.reveal()
	o1.reveal()
	check(o1._fading, "A5: repeat reveal is idempotent")
	var o2 := LoadingOverlay.show_for(self, null, true, false)
	check(o2 != o1 and o1.name == "GameLoadingOverlayClosing" and o2.name == "GameLoadingOverlay", "A5: show_for during reveal spawns clean replacement overlay")
	o2.queue_free()
	await settle(2)
	var o3 := LoadingOverlay.show_for(self, null, false, false)
	check(o3 != o2 and o3.name == "GameLoadingOverlay", "A5: show_for while previous overlay is queued_for_deletion spawns fresh overlay")
	o3.queue_free()

	var detached_overlay := LoadingOverlay.new()
	await detached_overlay.fade_from_creation()
	await detached_overlay.reveal()
	check(detached_overlay.is_queued_for_deletion(), "A5: detached overlay fade_from_creation/reveal return safely")
	detached_overlay.free()

	var opening := Opening.new()
	opening._started = true
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ESCAPE
	check(not opening.allow_skip_gui(key), "A5: detached NewGameOpening.allow_skip_gui returns false without tree error")
	await opening.skip()
	check(opening.done, "A5: detached NewGameOpening.skip finishes without tween error")
	opening.start()
	check(opening.done, "A5: NewGameOpening.start ignores calls once done")
	# Detached probes never run _ready(), so the controls have no owner yet.
	for control in [opening.video, opening.skip_button, opening.status]:
		if not control.get_parent(): control.free()
	opening.free()
	await settle()

func _test_a6_entry_preview_async_cleanup() -> void:
	var menu = load("res://scenes/entry/start_menu.tscn").instantiate()
	menu.continue_fallback_path = ""
	root.add_child(menu)
	current_scene = menu
	await settle()

	menu._open_settings()
	var panel: Control = menu.settings_panel
	check(is_instance_valid(panel), "A6: settings panel opens")
	panel.free()
	menu.settings_panel = null
	# Re-open and test closed callback when panel is freed right before emit.
	menu._open_settings()
	panel = menu.settings_panel
	menu.settings_panel = null
	panel.closed.emit()
	panel.queue_free()
	check(menu.settings_panel == null, "A6: settings closed callback tolerates null/freed settings_panel")

	menu._open_saves()
	menu._close_saves()
	current_scene = null
	root.remove_child(menu)
	await create_timer(0.45).timeout
	await settle(4)
	check(root.get_node_or_null("MenuBlackTransition") == null, "A6: detaching start menu mid-_close_saves cleans transition without error")
	menu.free()

	var menu2 = load("res://scenes/entry/start_menu.tscn").instantiate()
	menu2.continue_fallback_path = ""
	root.add_child(menu2)
	current_scene = menu2
	await settle()
	menu2._load_game("user://nonexistent_304.json")
	current_scene = null
	root.remove_child(menu2)
	await settle(6)
	check(root.get_node_or_null("GameLoadingOverlay") == null, "A6: detaching start menu mid-_load_game cleans loading overlay without error")
	menu2.free()

func _test_a7_catalog_panel_form_transition() -> void:
	var c1 := RootCatalog.new()
	var c2 := RootCatalog.new()
	check(c1.records.size() == 73 and c2.records.size() == 73, "A7: RootCatalog caches 73 prose records across instances")
	check(c1.configurations.size() > 0 and c1.configurations.size() == c2.configurations.size(), "A7: RootCatalog caches element combinations")
	c1.records.clear()
	check(c1.draw().is_empty(), "A7: empty records draw returns empty dictionary safely")
	var c3 := RootCatalog.new()
	check(c3.records.size() == 73 and not c3.draw().is_empty(), "A7: mutating one catalog instance does not corrupt static cache")

	var panel := RootPanel.new()
	panel.build(SystemFont.new())
	panel._has_result = true
	panel.set_busy(true)
	check(is_equal_approx(panel._orb_layer.modulate.a, 0.0), "A7: detached RootSelectionPanel._fade_orbs_to sets opacity directly without tween error")
	panel.free()

	var prep_cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/character_preparation.json"))
	var pool: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(prep_cfg.identity_form.name_pool))
	var form := IdentityForm.new()
	form.build(prep_cfg.identity_form, Vector2(2560, 1440), Draft.new(pool.names), SystemFont.new(), SystemFont.new())
	form.resize_content(0.0)
	check(form.name_input.get_theme_font_size("font_size") >= 1, "A7: CharacterIdentityForm clamps font_size >= 1 at zero factor")
	check(form.labels[0].get_theme_font_size("font_size") >= 1 and form.gender_captions[0].get_theme_font_size("font_size") >= 1, "A7: CharacterIdentityForm clamps label and gender font_size >= 1")
	form.free()

	var host := Control.new()
	var bg := TextureRect.new()
	var shade := ColorRect.new()
	var content := Control.new()
	var pt := PageTransition.new()
	host.add_child(bg)
	host.add_child(shade)
	host.add_child(content)
	host.add_child(pt)
	root.add_child(host)
	await settle(2)
	pt.configure(bg, shade, content, Vector2(2560, 1440))
	check(pt.begin(null, {"a": 1.0}, false, 1, Callable()), "A7: EntryPageTransition.begin tolerates null shade material and empty midpoint")
	pt._advance_elapsed(PageTransition.DURATION * 0.5)
	pt._advance_elapsed(PageTransition.DURATION)
	check(not pt.active, "A7: EntryPageTransition finishes cleanly with empty midpoint callable")
	host.queue_free()
	await settle()
