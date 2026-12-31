extends Control

const INK := Color("ece4cd")
const MUTED := Color("b2bdb6")
const JADE := Color("91c6b0")
const GOLD := Color("dfc28a")
const TRAINING_DUMMY_ID := "base.enemy.shilianmukui"
const LAYOUT_SIZE := Vector2(1920, 1080)
const TIMER_ART_SCALE_AT_1440P := 0.80
const TIMER_INNER_CENTER_SOURCE_Y := 105.0
const TIMER_REFERENCE := "00.00"
const PLAYBACK_SIDE := 48.0 * 0.7071067811865476
const PLAYBACK_GAP := 8
const PLAYBACK_SCALE := 0.90
const FixedSeparatorValue := preload("res://scripts/ui/fixed_separator_value.gd")
const RestoreFlight := preload("res://scripts/ui/restore_flight.gd")
const SpellSequence := preload("res://scripts/ui/spell_sequence_sprite.gd")
const SpellVolley := preload("res://scripts/ui/spell_volley_sprite.gd")
const CooldownTargetPicker := preload("res://scripts/ui/cooldown_target_picker.gd")
var _cd_picker: CooldownTargetPicker
const InfusionView := preload("res://scripts/ui/battle_infusion.gd")
var infusion: InfusionView
const SPELL_EFFECT_Z := 4 # Status icons and equipment badges are at 1–3; damage numbers are at 10.
var _spell_sequences: Array[SpellSequence] = []
var _tax_windups: Dictionary = {}
const SettingsInput = preload("res://scripts/settings/settings_input.gd")
const SettingsPanel = preload("res://scripts/settings/settings_panel.gd")
var _restore_flights: Array = []
var _multi_hits := preload("res://scripts/ui/multi_hit_feedback.gd").new()
const BattleCues := preload("res://scripts/ui/battle_cue_batch.gd")
@export var preview_all_status_icons := false
@export_file("*.webp", "*.png") var battle_background_path := ""
@onready var manager: GameManager = $"../GameManager"
@onready var settings := get_node_or_null("/root/GameSettings")
var ally_panel: TeamPanel
var enemy_panel: TeamPanel
var _time: FixedSeparatorValue
var _time_seconds: Label
var _timer_frame: PanelContainer
var _timer_text_center_offset_y := 0.0
var _header_separator: Control
var _backdrop: Control
var _battle_emblem: BattleActionButton
var _battle_logo: TextureRect
var _opening_fade: Tween
var _duel_emblem_art: Texture2D
var _replay_emblem_art: Texture2D
const DUEL_EMBLEM_SIZE := Vector2(216, 216)
const REPLAY_EMBLEM_SCALE := 0.6*0.95
var _status: Label
var _bag_button: Button
var _retry_save_button: BattleActionButton
var _battle_button: BattleActionButton
var _battle_icon: Texture2D
var _wait_icon: Texture2D
var _retreat_button: Button
var _preparation_exit_error: Label
var _settings_button: Button
var _wind_button: BattleActionButton
var _pause_button: Button
const BattleResultDialog := preload("res://scripts/ui/battle_result_dialog.gd")
var _retreat_dialog: BattleResultDialog
var _result_heading: Label
var _loot_label: Label
var battle_exit_handler: Callable
var _review_button: TextureButton
var _exit_button: TextureButton
var _review_note: Label
var _countdown: RetreatCountdown
var _log_panel: Control
var storage_panel
var _speed_buttons: Dictionary = {}
var _battle_log := BattleLog.new()
var replay_active := false
var replay_filter := "all"
var _replay_controls: BattleReplayFilters
var _replay_buttons: Dictionary = {}
var game_audio: GameAudio
var defer_battle_music := false
var source_map_id := ""
var board_change_dialog: MapExitDialog
var _pending_board_change: Dictionary = {}
enum VictoryView { NONE, BANNER, REWARDS, REVIEW }
var victory_view := VictoryView.NONE
var victory_banner
var victory_rewards
var _log_button: BattleActionButton
var _book_details: MapTechniqueScreen
var _resume_after_book_details := false
var _settings_layer: CanvasLayer
var _settings_panel: Control
var _resume_after_settings := false
var _close_layer: CanvasLayer
var _close_dialog: MapExitDialog
var _resume_after_close_dialog := false

func _ready() -> void:
	set_deferred("oversampling_with_scale", CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED)
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	_fit_native_layout()
	get_viewport().size_changed.connect(_fit_native_layout)
	_build_ui()
	if settings != null and not settings.settings_changed.is_connected(_refresh_shortcut_hints):
		settings.settings_changed.connect(_refresh_shortcut_hints)
	_refresh_shortcut_hints()
	if not manager.startup_error.is_empty():
		_status.text = "内容加载失败"
		_battle_log.consume([{"kind": "effect_error", "at_usec": 0, "message": manager.startup_error}], manager.registry)
		set_process(false)
		return
	infusion = InfusionView.new()
	infusion.z_index = 3
	add_child(infusion)
	infusion.configure(manager)
	manager.companions_changed.connect(func():
		_battle_log.bind(manager.simulation.state.teams, manager.simulation.state.companions))
	manager.presentation_events.connect(_on_events)
	manager.battle_restarted.connect(_on_restart)
	manager.battle_started.connect(_on_started)
	manager.adjustment_changed.connect(_clear_restore_flights)
	manager.adjustment_changed.connect(func():
		if manager.adjustment_open: _multi_hits.clear())
	manager.battle_review_requested.connect(_review_victory)
	manager.battle_exit_requested.connect(_exit_battle)
	ItemTooltipHost.for_control(self).technique_requested.connect(_open_book_details)
	game_audio = GameAudio.new()
	add_child(game_audio)
	game_audio.configure(manager, defer_battle_music, source_map_id)
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	_cd_picker = CooldownTargetPicker.new()
	layer.add_child(_cd_picker)
	_cd_picker.setup(manager, self)
	_on_restart()

func _open_book_details(book_id: String) -> void:
	if not is_visible_in_tree() or not manager.registry.library.books.has(book_id) or is_instance_valid(_book_details): return
	var leader := manager.party[0]
	if not leader.knowledge.is_admitted(book_id): return
	_resume_after_book_details = manager.simulation.state.phase == GameState.Phase.BATTLE and not manager.simulation.clock.paused
	manager.pause_battle()
	if manager.wind_targeting(): return
	_book_details = MapTechniqueScreen.new()
	_book_details.practice_view.experience = int(manager._durable_snapshot.get("growth", {}).get("experience", 0))
	var preview_all := manager._durable_loadout != null and manager._durable_loadout.can_preview_all_techniques()
	_book_details.configure(manager.registry.library, leader.knowledge, T01CombatRules.rank(leader),
		int(manager._durable_snapshot.get("spirit_stones", 0)), null if preview_all else leader.knowledge.admitted_books(manager.registry.library).keys())
	add_child(_book_details)
	_book_details.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_book_details.close_requested.connect(_close_book_details)
	_book_details.show()
	_book_details.focus_book(book_id)

func _close_book_details() -> void:
	if not is_instance_valid(_book_details): return
	_book_details.hide()
	_book_details.queue_free()
	_book_details = null
	if _resume_after_book_details and manager.simulation.state.phase == GameState.Phase.BATTLE and manager.simulation.clock.paused: manager.toggle_pause()
	_resume_after_book_details = false

func is_settings_open() -> bool:
	return is_instance_valid(_settings_panel)

func is_close_confirm_open() -> bool:
	return is_instance_valid(_close_dialog) and _close_dialog.visible

func blocks_battle_shortcuts() -> bool:
	return is_settings_open() or is_close_confirm_open() or is_instance_valid(_book_details) or (infusion != null and infusion.picker.visible)

func _open_settings() -> void:
	if infusion != null and infusion.picker.visible: infusion.cancel()
	if not is_visible_in_tree() or is_settings_open() or is_instance_valid(_book_details) or is_close_confirm_open():
		return
	if _log_panel != null and _log_panel.visible:
		return
	_resume_after_settings = manager.simulation != null and manager.simulation.state.phase == GameState.Phase.BATTLE and not manager.simulation.clock.paused
	if _resume_after_settings:
		manager.pause_battle()
	ItemTooltipHost.for_control(self).dismiss()
	if not is_instance_valid(_settings_layer):
		_settings_layer = CanvasLayer.new()
		_settings_layer.name = "BattleSettingsLayer"
		_settings_layer.layer = 20
		add_child(_settings_layer)
	_settings_panel = SettingsPanel.new()
	_settings_layer.add_child(_settings_panel)
	_settings_panel.closed.connect(_close_settings)
	_refresh()

func _close_settings() -> void:
	if not is_instance_valid(_settings_panel):
		return
	_settings_panel.queue_free()
	_settings_panel = null
	if _resume_after_settings and manager.simulation != null and manager.simulation.state.phase == GameState.Phase.BATTLE and manager.simulation.clock.paused:
		manager.toggle_pause()
	_resume_after_settings = false
	_refresh()

func request_window_close() -> void:
	if is_close_confirm_open():
		return
	if manager == null or manager.simulation == null or not manager.startup_error.is_empty():
		get_tree().quit()
		return
	_resume_after_close_dialog = not is_settings_open() and not is_instance_valid(_book_details) \
		and manager.simulation.state.phase == GameState.Phase.BATTLE and not manager.simulation.clock.paused
	if _resume_after_close_dialog:
		manager.pause_battle()
	ItemTooltipHost.for_control(self).dismiss()
	if not is_instance_valid(_close_layer):
		_close_layer = CanvasLayer.new()
		_close_layer.name = "BattleWindowCloseLayer"
		_close_layer.layer = 40
		add_child(_close_layer)
	if not is_instance_valid(_close_dialog):
		_close_dialog = MapExitDialog.new()
		_close_dialog.name = "BattleWindowCloseDialog"
		_close_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
		_close_dialog.use_board_change_art()
		_close_layer.add_child(_close_dialog)
		_close_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_close_dialog.confirmed.connect(_confirm_window_close)
		_close_dialog.cancelled.connect(_cancel_window_close)
	var note := "战果尚未回图结算，直接关闭将丢失" if manager.simulation.state.is_finished() else "当前战斗尚未结算，进度不会保存"
	# Child _input runs before this control. Let the close dialog own the
	# keystroke/click even if the banner finishes fading while it is open.
	victory_banner.set_process_input(false)
	_close_dialog.present_confirmation("确定要退出游戏吗？", note)
	_close_dialog.confirm_button.get_node("Caption").text = "退出游戏"
	_close_dialog.cancel_button.get_node("Caption").text = "取消"
	_refresh()

func _cancel_window_close() -> void:
	if is_instance_valid(_close_dialog):
		_close_dialog.hide()
	victory_banner.set_process_input(true)
	if _resume_after_close_dialog and manager.simulation != null and manager.simulation.state.phase == GameState.Phase.BATTLE and manager.simulation.clock.paused:
		manager.toggle_pause()
	_resume_after_close_dialog = false
	_refresh()

func _confirm_window_close() -> void:
	if is_instance_valid(_close_dialog):
		_close_dialog.set_busy(true)
	if game_audio != null:
		game_audio.stop_all()
	preload("res://scripts/entry/save_metadata.gd").stop()
	get_tree().quit()

func _fit_native_layout() -> void:
	# Retain authored proportions; canvas items and fonts render at output resolution.
	var available := get_viewport_rect().size
	var factor := minf(available.x / LAYOUT_SIZE.x, available.y / LAYOUT_SIZE.y)
	size = LAYOUT_SIZE
	scale = Vector2.ONE * factor
	position = ((available - LAYOUT_SIZE * factor) * 0.5).round()
	_align_replay_emblem.call_deferred()

func _build_ui() -> void:
	var ui_theme := Theme.new()
	ui_theme.default_font_size = 18
	ui_theme.set_stylebox("panel", "TooltipPanel", StyleBoxEmpty.new())
	var font := preload("res://scripts/ui/ui_fonts.gd").sans()
	ui_theme.default_font = font
	ui_theme.set_color("font_color", "Label", INK)
	ui_theme.set_color("font_color", "Button", INK)
	ui_theme.set_color("font_shadow_color", "Label", Color("000000", 0.85))
	ui_theme.set_constant("shadow_offset_x", "Label", 1)
	ui_theme.set_constant("shadow_offset_y", "Label", 1)
	ui_theme.set_stylebox("normal", "Button", _box(Color("182a2a", 0.88), Color("62706a")))
	ui_theme.set_stylebox("hover", "Button", _box(Color("37504b"), GOLD))
	ui_theme.set_stylebox("pressed", "Button", _box(Color("466054"), GOLD))
	ui_theme.set_stylebox("disabled", "Button", _box(Color("1b282d"), Color("374447")))
	theme = ui_theme
	var backdrop: Control = load("res://scripts/ui/battle_backdrop.gd").new()
	_backdrop = backdrop
	# A scene may explicitly override the enemy background for a preview fixture.
	if battle_background_path.is_empty():
		battle_background_path = EnemyPresentation.background_path(manager.registry.get_enemy(manager.enemy_id))
	if not battle_background_path.is_empty():
		backdrop.texture = load(battle_background_path)
	backdrop.name = "BattleBackground"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 27)
	margin.add_theme_constant_override("margin_top", 12)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	var header := Control.new()
	header.custom_minimum_size.y = 106
	root.add_child(header)
	_battle_logo = _art("res://assets/UI-battle-logo.webp")
	_battle_logo.name = "GameTitle"
	_battle_logo.size = Vector2(452.25, 148.5)
	_battle_logo.position = Vector2(-47, -10)
	header.add_child(_battle_logo)
	_timer_frame = PanelContainer.new()
	_timer_frame.anchor_left = 0.5
	_timer_frame.anchor_right = 0.5
	_timer_frame.offset_left = -580.0 / 3.0
	_timer_frame.offset_right = 580.0 / 3.0
	_timer_frame.offset_top = 116.0 / 6.0
	_timer_frame.offset_bottom = 116.0 * 5.0 / 6.0
	_timer_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	header.add_child(_timer_frame)
	var timer_art_layer := Control.new()
	timer_art_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_frame.add_child(timer_art_layer)
	var timer_art := _art("res://assets/battle-time.webp")
	timer_art.name = "TimerBackground"
	timer_art_layer.add_child(timer_art)
	timer_art.set_anchors_preset(Control.PRESET_CENTER)
	var timer_atlas := timer_art.texture as AtlasTexture
	var art_scale := TIMER_ART_SCALE_AT_1440P * LAYOUT_SIZE.y / 1440.0
	var half_art_size := timer_atlas.get_size() * art_scale * 0.5
	# The inner blue plate sits below the center of the transparent crop.
	_timer_text_center_offset_y = (TIMER_INNER_CENTER_SOURCE_Y - timer_atlas.region.get_center().y) * art_scale
	timer_art.offset_left = -half_art_size.x
	timer_art.offset_right = half_art_size.x
	timer_art.offset_top = -half_art_size.y
	timer_art.offset_bottom = half_art_size.y
	var timer_content := MarginContainer.new()
	timer_content.add_theme_constant_override("margin_left", 32)
	timer_content.add_theme_constant_override("margin_right", 32)
	_timer_frame.add_child(timer_content)
	_time = preload("res://scripts/ui/fixed_separator_value.gd").new()
	_time.separator = "."
	_time.gap = 0
	_time.text = TIMER_REFERENCE
	_time.add_theme_font_size_override("font_size", 38)
	_time.add_theme_color_override("font_color", Color("f1dca6"))
	timer_content.add_child(_time)
	_time_seconds = _label(_time, "秒", 20, Color("f1dca6"))
	_time_seconds.name = "TimerSeconds"
	_time_seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_time.resized.connect(_layout_time_suffix)
	_time.minimum_size_changed.connect(_layout_time_suffix)
	_layout_time_suffix.call_deferred()
	var speeds := HBoxContainer.new()
	speeds.name = "PlaybackControls"
	add_child(speeds)
	speeds.anchor_left = 0.5
	speeds.anchor_right = 0.5
	speeds.grow_horizontal = Control.GROW_DIRECTION_BOTH
	speeds.offset_top = margin.get_theme_constant("margin_top") + _timer_frame.offset_bottom + 4
	speeds.offset_bottom = speeds.offset_top + PLAYBACK_SIDE
	speeds.add_theme_constant_override("separation", PLAYBACK_GAP)
	speeds.resized.connect(func(): speeds.pivot_offset = Vector2(speeds.size.x * 0.5, 0.0))
	speeds.scale = Vector2.ONE * PLAYBACK_SCALE
	_pause_button = _playback_button(speeds, "pause", "暂停", manager.pause_battle)
	_speed_buttons[0.5] = _playback_button(speeds, "half_play", "半速", manager.set_speed.bind(0.5))
	get_viewport().size_changed.connect(_speed_buttons[0.5].queue_redraw)
	_speed_buttons[1.0] = _playback_button(speeds, "play", "正常播放", manager.play_normal)
	_speed_buttons[2.0] = _playback_button(speeds, "double", "2倍速", manager.set_speed.bind(2.0))
	_settings_button = _playback_button(speeds, "settings", "系统设置", _open_settings)
	_settings_button.toggle_mode = false
	_settings_button.disabled = false
	_build_header_divider(root)
	var arena := HBoxContainer.new()
	arena.name = "BattleArena"
	arena.add_theme_constant_override("separation", 20)
	root.add_child(arena)
	ally_panel = TeamPanel.new()
	ally_panel.preview_all_status_icons = preview_all_status_icons
	arena.add_child(ally_panel)
	if manager.startup_error.is_empty():
		ally_panel.configure(manager, false)
	var middle := VBoxContainer.new()
	middle.custom_minimum_size.x = 182
	middle.add_theme_constant_override("separation", 8)
	arena.add_child(middle)
	var duel := _action_button(self, "res://assets/battle-start.webp", DUEL_EMBLEM_SIZE, _start_from_emblem)
	duel.dim_when_disabled = false
	_battle_emblem = duel
	_duel_emblem_art = duel.artwork
	_replay_emblem_art = load("res://assets/UI-battle-fupan.webp")
	duel.name = "BattleEmblem"
	duel.anchor_left = 0.5
	duel.anchor_right = 0.5
	duel.anchor_top = 0.5
	duel.anchor_bottom = 0.5
	_layout_emblem(DUEL_EMBLEM_SIZE)
	var stretch := Control.new()
	stretch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stretch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(stretch)
	_wind_button = _action_button(stretch, "res://assets/battle-bt-button.webp", Vector2(214, 56), manager.toggle_wind_targeting)
	_wind_button.name = "WindTargetMode"
	_wind_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_wind_button.offset_left = -107
	_wind_button.offset_right = 107
	_wind_button.offset_top = -72
	_wind_button.offset_bottom = -16
	_wind_button.tooltip_text = "乘风、借势、风过无尘触发时，可暂停指定目标。右键或 Esc 改由自动选择。"
	_wind_button.hide()
	var footer := Control.new()
	footer.custom_minimum_size.y = 120
	middle.add_child(footer)
	var footer_column := VBoxContainer.new()
	footer_column.anchor_left = 0.5
	footer_column.anchor_right = 0.5
	footer_column.offset_left = -130
	footer_column.offset_right = 130
	footer_column.add_theme_constant_override("separation", 8)
	footer.add_child(footer_column)
	_battle_icon = BattleActionButton.trimmed_art("res://assets/battle-icon-battle.webp")
	_wait_icon = BattleActionButton.trimmed_art("res://assets/battle-icon-wait.webp")
	_battle_button = _action_button(footer_column, "res://assets/battle-bt-button.webp", Vector2(260, 68), _toggle_battle)
	_battle_button.artwork_scale = 1.1
	_battle_button.caption_reference = "战斗继续"
	_battle_button.icon_reference = _battle_icon
	var bottom_actions := HBoxContainer.new()
	bottom_actions.add_theme_constant_override("separation", 8)
	footer_column.add_child(bottom_actions)
	# Preserve the original button frames; the 887×443 canvases contain stray near-transparent pixels.
	_bag_button = _action_button(bottom_actions, "res://assets/battle-bt-zhihuan.webp", Vector2(126, 44),
		func(): manager.set_adjustment(not manager.adjustment_open), Rect2i(152, 121, 583, 198))
	_retry_save_button = _action_button(bottom_actions, "res://assets/battle-bt-button.webp", Vector2(126, 44), _retry_inventory_save)
	preload("res://scripts/ui/simple_tooltip.gd").apply(_retry_save_button)
	_retry_save_button.caption = "重试保存"
	_retry_save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_retry_save_button.hide()
	_retreat_button = _action_button(bottom_actions, "res://assets/battle-bt-chetui.webp", Vector2(126, 44),
		_request_retreat, Rect2i(153, 122, 581, 199))
	_preparation_exit_error = _label(_battle_button, "", 16, GOLD)
	_preparation_exit_error.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_preparation_exit_error.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_preparation_exit_error.offset_top = -6
	_preparation_exit_error.offset_bottom = -6
	_preparation_exit_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preparation_exit_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preparation_exit_error.hide()
	_bag_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_retreat_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_panel = TeamPanel.new()
	enemy_panel.preview_all_status_icons = preview_all_status_icons
	arena.add_child(enemy_panel)
	if manager.startup_error.is_empty():
		enemy_panel.configure(manager, true)
	# Translate both complete groups by ten native 2K pixels after container layout.
	# The center emblem/footer retain their previous position and all sizes stay fixed.
	arena.sort_children.connect(func():
		ally_panel.position.y = -7.5
		enemy_panel.position.y = -7.5
		_align_replay_emblem.call_deferred()
	)
	_build_log()
	_build_replay_controls()
	var divider: Control = preload("res://scripts/ui/battle_footer_divider.gd").new()
	divider.name = "BattleFooterDivider"
	middle.add_child(divider)
	var log_button := _action_button(middle, "res://assets/battle-button-fightlog.webp", Vector2(182, 54) * (44.0 / 54.0), _open_battle_record)
	# Match visible artwork height, since the two source images have different ratios.
	var action_art: Vector2 = _bag_button.artwork.get_size()
	var action_box: Vector2 = _bag_button.custom_minimum_size
	var action_height: float = action_art.y * minf(action_box.x / action_art.x, action_box.y / action_art.y)
	var log_art: Vector2 = log_button.artwork.get_size()
	log_button.custom_minimum_size.x = action_height * log_art.x / log_art.y
	log_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	log_button.name = "BattleLogButton"
	_log_button = log_button
	var footer_padding := Control.new()
	footer_padding.custom_minimum_size.y = 14
	footer_padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(footer_padding)
	if manager.startup_error.is_empty():
		storage_panel = BattleStoragePanel.new() if manager.use_saved_loadout else StoragePanel.new()
		storage_panel.z_index = 10
		storage_panel.target_board = ally_panel.bags[0]
		storage_panel.anchor_left = 1
		storage_panel.anchor_right = 1
		storage_panel.anchor_bottom = 1
		storage_panel.offset_left = -23 - MapInventoryScreen.STORAGE_WIDTH if manager.use_saved_loadout else -849
		storage_panel.offset_right = -23 if manager.use_saved_loadout else -27
		storage_panel.offset_top = 128
		storage_panel.offset_bottom = -42 if manager.use_saved_loadout else -27
		add_child(storage_panel)
		if manager.use_saved_loadout:
			storage_panel.configure_battle(manager)
		else:
			storage_panel.configure(manager)
	_countdown = RetreatCountdown.new()
	_countdown.theme = ui_theme
	add_child(_countdown)
	_build_retreat_dialog()
	victory_rewards = preload("res://scripts/ui/battle_reward_dialog.gd").new()
	add_child(victory_rewards)
	victory_rewards.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	victory_rewards.review_requested.connect(manager.request_battle_review)
	victory_rewards.accept_requested.connect(_request_battle_exit)
	victory_banner = preload("res://scripts/ui/battle_victory_banner.gd").new()
	add_child(victory_banner)
	victory_banner.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	victory_banner.dismissed.connect(_show_victory_rewards)
	board_change_dialog = MapExitDialog.new()
	board_change_dialog.name = "BattleBoardChangeDialog"
	board_change_dialog.use_board_change_art()
	board_change_dialog.message.text = "确定更换阵盘吗？"
	board_change_dialog.confirm_button.get_node("Caption").text = "确认"
	add_child(board_change_dialog)
	board_change_dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	board_change_dialog.confirmed.connect(_confirm_board_change)
	board_change_dialog.cancelled.connect(_close_board_change)
	_bind_board_change_request()
	manager.adjustment_changed.connect(_close_board_change)

func _bind_board_change_request() -> void:
	if ally_panel.bags.is_empty(): return
	var board := ally_panel.bags[0]
	if not board.board_change_requested.is_connected(_open_board_change):
		board.board_change_requested.connect(_open_board_change)

func _open_board_change(data: Dictionary) -> void:
	if board_change_dialog.visible or not ally_panel.bags[0].can_request_board_change(data): return
	_pending_board_change = data.duplicate(true)
	var entry := manager.storage.get_entry(data.storage_id)
	board_change_dialog.present(manager.registry.get_item(entry.item_id).display_name)

func _close_board_change() -> void:
	_pending_board_change.clear()
	if board_change_dialog != null: board_change_dialog.hide()

func _confirm_board_change() -> void:
	if not board_change_dialog.visible: return
	if not ally_panel.bags[0].can_request_board_change(_pending_board_change):
		board_change_dialog.error_label.text = "阵盘状态已变化，请取消后重试。"
		board_change_dialog.confirm_button.disabled = true
		return
	if manager.change_board(_pending_board_change.storage_id):
		_close_board_change()
	else:
		board_change_dialog.error_label.text = manager.board_change_error(_pending_board_change.storage_id)

func _bind_background_focus() -> void:
	if not ally_panel.cards.is_empty():
		ally_panel.cards[0].portrait_layout_changed.connect(_align_portrait_frames.call_deferred)
	for panel in [ally_panel, enemy_panel]:
		if not panel.bags.is_empty():
			panel.bags[0].item_rect_changed.connect(_align_battle_boards.call_deferred)
			panel.bags[0].board_layout_changed.connect(_align_battle_boards.call_deferred)
			panel.bags[0].item_rect_changed.connect(_update_background_focus.call_deferred)
	_align_battle_boards.call_deferred()
	_update_background_focus.call_deferred()

func _align_battle_boards() -> void:
	_align_nameplates()
	_align_portrait_frames()
	if ally_panel.bags.is_empty() or enemy_panel.bags.is_empty(): return
	var player_board: InventoryView = ally_panel.bags[0]
	var enemy_board: InventoryView = enemy_panel.bags[0]
	var player_center := player_board.get_global_transform() * player_board.visible_art_rect().get_center()
	var enemy_parent := enemy_board.get_parent() as Control
	var target_center := enemy_parent.get_global_transform().affine_inverse() * player_center
	var enemy_center := enemy_board.position + enemy_board.visible_art_rect().get_center()
	var offset := target_center.y - enemy_center.y
	if not is_zero_approx(offset):
		enemy_board.position.y += offset

func _update_background_focus() -> void:
	if ally_panel.bags.is_empty() or enemy_panel.bags.is_empty(): return
	var regions: Array[Rect2] = []
	for panel in [ally_panel, enemy_panel]:
		var bag: Control = panel.bags[0]
		var relative := _backdrop.get_global_transform().affine_inverse() * bag.get_global_transform()
		regions.append(Rect2(relative * Vector2.ZERO, bag.size))
	_backdrop.set_board_regions(regions[0], regions[1])

func _action_button(parent: Node, path: String, minimum: Vector2, action: Callable, region: Rect2i = Rect2i()) -> BattleActionButton:
	var button := BattleActionButton.new()
	button.configure(path, minimum, region)
	parent.add_child(button)
	button.pressed.connect(func():
		if button.disabled:
			return
		action.call()
		_refresh()
	)
	return button

func _start_from_emblem() -> void:
	if infusion != null and infusion.picker.visible: return
	if manager.simulation != null and manager.simulation.state.phase == GameState.Phase.PREPARATION:
		manager.start_battle()

func _toggle_battle() -> void:
	if infusion != null and infusion.picker.visible: return
	if manager.simulation == null:
		return
	if replay_active:
		_request_battle_exit()
		return
	if manager.simulation.state.phase == GameState.Phase.PREPARATION:
		manager.start_battle()
	else:
		manager.toggle_pause()

func _playback_button(parent: Node, symbol: String, caption: String, action: Callable) -> Button:
	var button := PlaybackButton.new()
	button.symbol = symbol
	button.tooltip_text = caption
	preload("res://scripts/ui/simple_tooltip.gd").apply(button)
	button.custom_minimum_size = Vector2.ONE * PLAYBACK_SIDE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := _box(Color("2d261f"), Color("d7b477") if state in ["hover", "pressed", "hover_pressed"] else Color("796043"))
		box.set_corner_radius_all(5)
		box.set_content_margin_all(0)
		box.set_border_width_all(2 if state in ["pressed", "hover_pressed"] else 1)
		button.add_theme_stylebox_override(state, box)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _refresh_shortcut_hints() -> void:
	if is_instance_valid(_pause_button): _pause_button.tooltip_text = SettingsInput.caption("暂停", "battle_pause")
	var actions := {0.5: ["半速", "speed_half"], 1.0: ["正常播放", "speed_normal"], 2.0: ["2倍速", "speed_double"]}
	for speed in _speed_buttons:
		_speed_buttons[speed].tooltip_text = SettingsInput.caption(actions[speed][0], actions[speed][1])

func _build_retreat_dialog() -> void:
	var dialog := BattleResultDialog.new()
	_retreat_dialog = dialog
	add_child(_retreat_dialog)
	_retreat_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_heading = dialog.message
	_result_heading.text = "战斗失败"
	var column := _result_heading.get_parent()
	_loot_label = _label(column, "", 18, GOLD)
	_loot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.move_child(_loot_label, 1)
	_loot_label.hide()
	_review_note = dialog.error_label
	_review_note.text = ""
	_review_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_review_note.hide()
	_review_button = dialog.cancel_button
	_exit_button = dialog.confirm_button
	_review_button.get_parent().move_child(_review_button, 0)
	_review_button.get_node("Caption").text = "战斗复盘"
	_exit_button.get_node("Caption").text = "返回地图" if battle_exit_handler.is_valid() else "退出战斗"
	dialog.cancelled.connect(manager.request_battle_review)
	dialog.confirmed.connect(_request_battle_exit)
	_retreat_dialog.hide()

func _request_retreat() -> void:
	if manager.simulation == null: return
	if not manager.request_retreat() and not manager.consumption_save_error.is_empty():
		_preparation_exit_error.text = manager.consumption_save_error
		_preparation_exit_error.show()

func _retry_inventory_save() -> void:
	if manager.can_retry_inventory_save() and manager.persist_consumption():
		_preparation_exit_error.hide()
		_refresh()

func _request_battle_exit() -> void:
	if not manager.request_battle_exit() and not manager.consumption_save_error.is_empty():
		_show_exit_error(manager.consumption_save_error)

func _show_exit_error(error: String) -> void:
	if victory_view != VictoryView.NONE:
		_show_victory_rewards()
		victory_rewards.error_label.text = error
	elif replay_active or manager.simulation.state.phase == GameState.Phase.PREPARATION:
		_preparation_exit_error.text = error
		_preparation_exit_error.show()
	else:
		_review_note.text = error
		_review_note.show()

func _exit_battle() -> void:
	if _exit_button.disabled:
		return
	_retreat_dialog.set_busy(true)
	_preparation_exit_error.hide()
	if victory_view != VictoryView.NONE: victory_rewards.set_busy(true)
	var preparing := manager.simulation.state.phase == GameState.Phase.PREPARATION
	if not preparing:
		# Flush same-frame result sounds before stopping all polyphonic voices.
		await get_tree().process_frame
		await get_tree().create_timer(0.05).timeout
	if battle_exit_handler.is_valid():
		var error: String = await battle_exit_handler.call()
		if not error.is_empty():
			_show_exit_error(error)
			_retreat_dialog.set_busy(false)
		return
	if preparing: get_parent().process_mode = Node.PROCESS_MODE_DISABLED
	game_audio.stop_all()
	# Let the audio mixer release active streams before closing the application.
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()

func _build_log() -> void:
	_log_panel = preload("res://scripts/ui/battle_record_panel.gd").new()
	add_child(_log_panel)
	_log_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_log_panel.configure(manager, _battle_log)

func _build_replay_controls() -> void:
	_replay_controls=BattleReplayFilters.new()
	_replay_controls.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	# Align the artwork's central tips with the screen/emblem/exit-button axis.
	_replay_controls.position=Vector2(960,827)-Vector2(1086,242)*0.21
	add_child(_replay_controls)
	_replay_buttons=_replay_controls.buttons
	_replay_controls.filter_selected.connect(func(key:String):
		replay_filter=key
		for panel in [ally_panel,enemy_panel]:
			panel.show_companion_replay(replay_active, key)
			for board:InventoryView in panel.bags:
				board.replay_filter=key
				board.queue_redraw())
	_replay_controls.hide()

func _layout_emblem(display_size: Vector2) -> void:
	var half_size := display_size * 0.5
	var center_y := -20.0
	_battle_emblem.custom_minimum_size = display_size
	_battle_emblem.offset_left = -half_size.x
	_battle_emblem.offset_right = half_size.x
	_battle_emblem.offset_top = center_y - half_size.y
	_battle_emblem.offset_bottom = center_y + half_size.y
	_battle_emblem.pivot_offset = half_size

func _set_replay(enabled:bool)->void:
	if replay_active==enabled:return
	ItemTooltipHost.for_control(self).dismiss(false)
	replay_active=enabled
	if _opening_fade:
		_opening_fade.kill()
	_battle_logo.modulate.a = 0.0
	_battle_emblem.modulate.a = 1.0 if enabled else 0.0
	_battle_emblem.artwork=_replay_emblem_art if enabled else _duel_emblem_art
	_layout_emblem(_replay_emblem_art.get_size() * REPLAY_EMBLEM_SCALE if enabled else DUEL_EMBLEM_SIZE)
	_battle_emblem.queue_redraw()
	_align_replay_emblem.call_deferred()
	replay_filter="all"
	_replay_controls.select_filter("all")
	for panel in [ally_panel,enemy_panel]:
		if panel==null:continue
		panel.show_companion_replay(enabled, "all")
		for board:InventoryView in panel.bags:
			board.replay_mode=enabled
			board.replay_tooltip_center = _replay_item_info_center
			board.replay_filter="all"
			board.queue_redraw()

func _align_replay_emblem() -> void:
	_align_nameplates()
	_align_portrait_frames()
	if not replay_active or ally_panel.cards.is_empty() or enemy_panel.cards.is_empty():
		return
	var ally_portrait := ally_panel.cards[0].portrait
	var ally_center := ally_portrait.get_global_rect().get_center()
	var local_center := get_global_transform().affine_inverse() * ally_center
	_battle_emblem.position.y = local_center.y - _battle_emblem.size.y * 0.5

func _align_portrait_frames() -> void:
	if ally_panel == null or enemy_panel == null or ally_panel.cards.is_empty() or enemy_panel.cards.is_empty():
		return
	enemy_panel.cards[0].align_portrait_frame_to(ally_panel.cards[0])

func _align_nameplates() -> void:
	if ally_panel == null or enemy_panel == null or ally_panel.cards.is_empty() or enemy_panel.cards.is_empty():
		return
	for panel: TeamPanel in [ally_panel, enemy_panel]:
		for card: PartyMemberCard in panel.cards:
			card.name_label.z_index = SPELL_EFFECT_Z + 1
	var player_plate: TextureRect = ally_panel.cards[0].nameplate
	var enemy_plate: TextureRect = enemy_panel.cards[0].nameplate
	var delta := player_plate.get_global_rect().end.y - enemy_plate.get_global_rect().end.y
	if not is_zero_approx(delta):
		enemy_plate.position.y += delta / enemy_plate.get_global_transform().get_scale().y

func _replay_item_info_center() -> Vector2:
	var emblem := _battle_emblem.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _battle_emblem.size)
	var filters := _replay_controls.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _replay_controls.size)
	return Vector2(emblem.get_center().x, (emblem.end.y + filters.position.y) * 0.5 - 8)

func _open_battle_record() -> void:
	if manager.simulation == null: return
	var state := manager.simulation.state
	if not state.is_finished() and (state.phase != GameState.Phase.BATTLE or not manager.simulation.clock.paused): return
	if victory_view in [VictoryView.BANNER, VictoryView.REWARDS]: return
	move_child(_log_panel, get_child_count() - 1)
	_log_panel.present(not state.is_finished())

func _process(_delta: float) -> void:
	_multi_hits.advance(manager.simulation, _present_events)
	_sync_tax_windups()
	for sprite in _spell_sequences.duplicate():
		if not sprite.advance(manager.simulation, _delta):
			sprite.hide()
			sprite.queue_free()
			_spell_sequences.erase(sprite)
	_refresh()
	_advance_restore_flights(_delta)

func _cancel_tax_windup(id: String) -> void:
	var sprite: SpellSequence = _tax_windups.get(id)
	if sprite == null: return
	_tax_windups.erase(id)
	_spell_sequences.erase(sprite)
	sprite.hide()
	sprite.queue_free()

func _sync_tax_windups() -> void:
	var sim := manager.simulation
	if sim == null or sim.timeline == null: return
	var cues := sim.timeline.tax_windups
	if cues.is_empty() and _tax_windups.is_empty(): return
	var now := sim.presentation_time_usec()
	for id: String in _tax_windups.keys():
		if sim.state.is_finished() or not cues.has(id) or now >= cues[id].due or _tax_windups[id].started_usec != cues[id].at_usec:
			_cancel_tax_windup(id)
	if sim.state.is_finished(): return
	for id: String in cues:
		var cue: Dictionary = cues[id]
		if now < cue.at_usec or now >= cue.due or _tax_windups.has(id): continue
		_show_spell_sequence(cue, "impact", id)

func _advance_restore_flights(delta: float) -> void:
	if not is_visible_in_tree() or manager.adjustment_open or victory_view != VictoryView.NONE:
		_clear_restore_flights()
		return
	for flight in _restore_flights.duplicate():
		flight.advance(delta)
		if flight.elapsed >= flight.duration:
			_restore_flights.erase(flight)
			flight.queue_free()

func _clear_restore_flights() -> void:
	for flight in _restore_flights:
		flight.hide()
		flight.queue_free()
	_restore_flights.clear()

func _clear_spell_sequences() -> void:
	_tax_windups.clear()
	for sprite in _spell_sequences:
		sprite.hide()
		sprite.queue_free()
	_spell_sequences.clear()

func _show_union_sequences(event: Dictionary) -> void:
	var track: Dictionary = manager.registry.library.spell_timelines[event.item_id]
	var branch := event.duplicate()
	branch.item_id = track.weaponSequence
	var phase := "projectile" if event.kind == "union_flight" else "impact"
	# Only one gold seed during wind-up. Each branch has its own arrival tangent.
	branch.skip_windup = false
	for entry: Dictionary in event.weapon_entries:
		branch.weapon_entry = entry
		_show_spell_sequence(branch, phase)
		branch.skip_windup = true

func _show_spell_sequence(event: Dictionary, phase: String, windup_id := "") -> void:
	var library := manager.registry.library
	var track: Dictionary = library.derived_timelines[event.effect] if event.get("kind") == "thunder_launch" else library.spell_timelines[event.item_id]
	var anchor: Array = track.get("targetPortraitAnchor", [0.5, 0.5])
	var source := ally_panel if int(event.side) == 0 else enemy_panel
	var recipient := enemy_panel if int(event.side) == 0 else ally_panel
	var recipient_id: String
	var weapon_target: bool = track.get("subject") == "weapon"
	var item_target: bool = track.get("subject") == "item"
	if item_target:
		if event.enemy_item:
			phase = "enemyImpact"
		else:
			recipient = source
	if track.get("subject") == "caster" or weapon_target:
		recipient = source
		recipient_id = event.owner_id
	else:
		recipient_id = event.target_id
	var local := get_global_transform_with_canvas().affine_inverse()
	for i in recipient.members.size():
		if recipient.members[i].id != recipient_id: continue
		var portrait := recipient.cards[i].portrait
		var target := local * (portrait.get_global_transform_with_canvas() * (portrait.size * Vector2(anchor[0], anchor[1])))
		if track.get("targetAnchor") == "nameplate_top_center":
			target = local * recipient.cards[i].nameplate_top_center()
		if weapon_target:
			if phase == "casterShield":
				if int(event.side) == 1:
					target = local * (portrait.get_global_transform_with_canvas() * (portrait.size * Vector2(1.0 - anchor[0], anchor[1])))
			else:
				var weapon: Dictionary = event.weapon_entry
				var center := source.bags[i].recovery_origin({"instance_id": weapon.instance_id, "entry": weapon})
				if not center.is_finite(): return
				target = local * center
		if item_target:
			var entry: Dictionary = event.target_entry
			var center := recipient.bags[i].recovery_origin({"instance_id": entry.instance_id, "entry": entry})
			if not center.is_finite(): return
			target = local * center
		var origin := target
		# A wind-up painted on the recipient shares the impact's portrait anchor.
		if phase in ["release", "projectile"] and track.get("origin") == "casterPortrait":
			var owner_index := source.members.find_custom(func(member): return member.id == event.owner_id)
			if owner_index < 0: return
			var caster := source.cards[owner_index].portrait
			origin = local * (caster.get_global_transform_with_canvas() * (caster.size * 0.5))
			if phase == "release": target = origin
		elif phase == "projectile" and track.get("subject") != "enemy":
			var owner_index := source.members.find(manager.simulation.state.teams[int(event.side)][0])
			if owner_index < 0: return
			var board: InventoryView = source.bags[owner_index]
			if track.has("originAboveTop"):
				origin = local * (board.get_global_transform_with_canvas() * board.grid_rect().get_center())
				origin.y = (local * get_viewport_rect().position).y - float(track.originAboveTop)
			else:
				var cell := board.recovery_origin(event)
				if not cell.is_finite(): return
				origin = local * cell
		if phase == "impact" and track.has("boardFrost") and recipient.members[i].frozen_until > event.at_usec:
			recipient.bags[i].show_spell_frost(recipient.members[i], track.boardFrost.sheet, event.at_usec)
		var volley := track.has("volley")
		if volley and phase == "impact":
			# Trailing shots are still in flight when the first hit resolves.
			for flight in _spell_sequences:
				if not flight.impact and flight.action_id == event.record_action_id:
					origin = flight._origin
					break
		var sprite: SpellSequence = SpellVolley.new() if volley else SpellSequence.new()
		if track.get("subject") == "caster" and library.spells[event.item_id].opcode == "sword_screen":
			sprite.bound_screen = recipient.members[i].sword_screen
			if sprite.bound_screen.is_empty():
				sprite.free()
				return
		sprite.z_index = SPELL_EFFECT_Z
		if windup_id.is_empty():
			sprite.action_id = event.record_action_id
		else:
			_tax_windups[windup_id] = sprite
		if weapon_target:
			sprite.weapon_id = event.weapon_entry.instance_id
			sprite.skip_windup = phase == "projectile" and event.get("skip_windup", false)
		var portrait_scale := 1.0
		if item_target:
			var board: InventoryView = recipient.bags[i]
			var cell := board.board_layout.footprint_rect(Vector2i.ZERO, Vector2i.ONE, board.size)
			portrait_scale = (local * board.get_global_transform_with_canvas() * cell).size.x / float(track.referenceCellWidth)
		if track.has("referencePortraitWidth"):
			var portrait_to_ui := local * portrait.get_global_transform_with_canvas()
			portrait_scale = portrait_to_ui.x.length() * portrait.size.x / float(track.referencePortraitWidth)
		if weapon_target and phase == "projectile":
			# Match the arc and sprite size to the same portrait scale as the trial.
			track = track.duplicate()
			track.arcHeight *= portrait_scale
		if volley: sprite.scale = Vector2.ONE * portrait_scale
		sprite.configure(track, phase, origin, target, event.at_usec)
		if windup_id.is_empty() and track.has("contact_usec") and event.kind == "item_activated":
			# A manual request may arrive after this frame's UI update.
			sprite.sample(track.contact_usec)
		if not volley: sprite.scale *= portrait_scale
		if track.has("nameplateRootOffset"):
			# Both phases keep the flash centred and the painted root just below the plaque.
			var bottom: Vector2 = local * recipient.cards[i].nameplate_bottom_center()
			var height := bottom.y + 2.0 * portrait_scale - target.y
			if height > 0.0:
				sprite.scale = Vector2.ONE * (height / float(track.nameplateRootOffset))
		if phase == "casterShield":
			var shield: Dictionary = track.sequences.casterShield
			var width := (local * portrait.get_global_transform_with_canvas()).x.length() * portrait.size.x
			sprite.scale = Vector2.ONE * width * float(shield.portraitRatio) / float(shield.sourceExtent)
			sprite.rotation = deg_to_rad(shield.angleDegrees)
			if int(event.side) == 1:
				sprite.scale.x *= -1
				sprite.rotation *= -1
		# Reflect a pre-painted trajectory about the recipient's fixed anchor.
		if track.get("mirrorForEnemy", false) and int(event.side) == 1:
			sprite.scale.x *= -1.0
		var burst: Dictionary = track.sequences.impact
		if phase == "impact" and (burst.get("inheritFlightAngle", false) or burst.has("blendProjectileMs")):
			for flight in _spell_sequences:
				if not flight.impact and flight.action_id == sprite.action_id and flight.weapon_id == sprite.weapon_id:
					if burst.get("inheritFlightAngle", false): sprite.inherit_flight_angle(flight)
					if burst.has("blendProjectileMs"): sprite.blend_projectile(flight, burst.blendProjectileMs)
					break
		add_child(sprite)
		_spell_sequences.append(sprite)
		return

func _show_restore(event: Dictionary) -> void:
	var resource: String = event.get("resource", "")
	for panel: TeamPanel in [ally_panel, enemy_panel]:
		for index in panel.members.size():
			if panel.members[index].id != event.get("target_id", ""): continue
			var card: PartyMemberCard = panel.cards[index]
			var bar: Control = card.stat_bars.get(resource)
			var icon: TextureRect = card.stat_icons.get(resource)
			if resource in ["armor", "barrier"]:
				var row := card.armor_status if resource == "armor" else card.barrier_status
				bar = row.bar
				icon = row.icon
			if bar == null or icon == null or not bar.is_visible_in_tree(): return
			var origin := Vector2.INF
			var status: String = event.get("recovery_status", "")
			if not status.is_empty() and panel.status_icons.member == panel.members[index]:
				origin = panel.status_icons.recovery_origin(status)
			if not origin.is_finite():
				for source_panel: TeamPanel in [ally_panel, enemy_panel]:
					for source_index in source_panel.members.size():
						if source_panel.members[source_index].id == event.get("owner_id", ""):
							origin = source_panel.bags[source_index].recovery_origin(event)
			# Passive recovery with no item attribution originates at its resource icon.
			if not origin.is_finite():
				origin = icon.get_global_transform_with_canvas() * (icon.size * 0.5)
			var flight := RestoreFlight.new()
			add_child(flight)
			flight.configure(RestoreFlight.RESOURCE_ICONS.get(resource, icon.texture), get_global_transform_with_canvas().affine_inverse() * origin, bar)
			_restore_flights.append(flight)
			return

func _input(event: InputEvent) -> void:
	if is_close_confirm_open():
		_close_dialog.handle_confirmation_input(event)
		return
	if is_settings_open():
		return
	if is_instance_valid(_book_details):
		if event is InputEventKey:
			if event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.is_action_pressed("map_techniques", false, true)): _close_book_details()
			get_viewport().set_input_as_handled()
		return
	if victory_view in [VictoryView.BANNER, VictoryView.REWARDS]:
		if event is InputEventKey:
			if victory_view == VictoryView.REWARDS and victory_rewards.is_visible_in_tree() and not victory_rewards.accept_button.disabled:
				if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
					victory_rewards.accept_requested.emit()
			get_viewport().set_input_as_handled()
		return
	if board_change_dialog != null and board_change_dialog.visible:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed: _close_board_change()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey:
			if event.pressed and (event.keycode == KEY_ESCAPE or event.is_action_pressed("map_inventory", false, true)):
				_close_board_change()
			get_viewport().set_input_as_handled()
		return
	if infusion != null and infusion.picker.visible:
		if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
			infusion.cancel()
			get_viewport().set_input_as_handled()
		return
	if manager == null or storage_panel == null or not manager.adjustment_open:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if not storage_panel.get_global_rect().has_point(event.position):
			# _input runs before InventoryView._gui_input. Let an occupied ally
			# cell handle its right-click return before treating it as outside.
			for board: InventoryView in ally_panel.bags:
				var local: Vector2 = board.get_global_transform_with_canvas().affine_inverse() * event.position
				if board._has_point(local) and not board.inventory.item_at(board._cell_at(local)).is_empty():
					return
			manager.set_adjustment(false)
			get_viewport().set_input_as_handled()

func _layout_time_suffix() -> void:
	if not is_instance_valid(_time_seconds): return
	var font := _time.get_theme_font("font", "Label")
	var font_size := _time.get_theme_font_size("font_size")
	# In MM:SS.hh, align the gap between the two seconds digits to the frame center.
	if _time.text.contains(":"):
		var ones_width := font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var dot_width := font.get_string_size(".", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_time.separator_offset = ones_width + dot_width * 0.5
	else:
		_time.separator_offset = 0.0
	var gap := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var center_y := _time.size.y * 0.5 + _timer_text_center_offset_y
	# The digit 1 is taller. Center the reference once so changing digits keep the same baseline.
	var ink := CooldownRing.ink_vertical_bounds(font, TIMER_REFERENCE, font_size)
	var default_baseline := (_time.size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
	_time.baseline_offset = center_y - (ink.x + ink.y) * 0.5 - default_baseline
	var small_font := _time_seconds.get_theme_font("font")
	var small_size := _time_seconds.get_theme_font_size("font_size")
	var suffix_ink := CooldownRing.ink_vertical_bounds(small_font, _time_seconds.text, small_size)
	var suffix_baseline := center_y - (suffix_ink.x + suffix_ink.y) * 0.5
	_time_seconds.position = Vector2(_time.text_right() + gap, suffix_baseline - small_font.get_ascent(small_size))
	_time_seconds.size = Vector2(_time_seconds.get_minimum_size().x, small_font.get_height(small_size))

func _refresh() -> void:
	if manager.simulation == null:
		return
	var sim := manager.simulation
	var state := sim.state
	var preparing := state.phase == GameState.Phase.PREPARATION
	var fighting := state.phase == GameState.Phase.BATTLE
	if fighting and not sim.clock.paused and not replay_active and is_visible_in_tree() and settings != null:
		settings.request_smooth_frames()
	if infusion != null: infusion.sync_phase()
	var choosing := infusion != null and infusion.picker.visible
	_battle_emblem.disabled = not preparing or choosing
	_battle_emblem.mouse_filter = Control.MOUSE_FILTER_STOP if preparing else Control.MOUSE_FILTER_IGNORE
	_battle_emblem.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if preparing else Control.CURSOR_ARROW
	var finishing_impact := state.is_finished() and _spell_sequences.any(func(sprite): return sprite.impact)
	var victory_rewards_result := state.result == "victory" and not manager.free_practice
	if state.is_finished() and victory_rewards_result and not finishing_impact and not replay_active:
		# Recover a BANNER state left by an interrupted debug hot reload too.
		if victory_view == VictoryView.NONE or (victory_view == VictoryView.BANNER and not victory_banner.visible and victory_banner.timer.is_stopped()):
			_begin_victory()
	var timestamp := format_battle_time(sim.presentation_time_usec())
	var minute_field_changed := timestamp.contains(":") != _time.text.contains(":")
	_time.text = timestamp
	if minute_field_changed: _layout_time_suffix()
	var retry_save := manager.can_retry_inventory_save()
	if fighting and manager.consumption_save_error.is_empty(): _preparation_exit_error.hide()
	_retry_save_button.visible = retry_save
	_retry_save_button.tooltip_text = manager.consumption_save_error
	var targeting := manager.wind_targeting()
	_wind_button.visible = manager.has_wind_targets() and not targeting and not manager.adjustment_open and not retry_save
	if _wind_button.visible:
		_wind_button.caption = "风系 · 指定" if sim.cultivation.wind_manual else "风系 · 自动"
	_bag_button.visible = not retry_save
	_bag_button.disabled = not manager.can_adjust()
	var reviewing := replay_active
	for panel in [ally_panel, enemy_panel]:
		var lost := state.result == "victory" if panel.enemy_side else state.result in ["defeat", "retreat"]
		for card: PartyMemberCard in panel.cards:
			card.set_replay_defeated(reviewing and lost)
		for board: InventoryView in panel.bags:
			board.show_cooldown_badges = not reviewing
			board.replay_mode = reviewing
			board.replay_filter = replay_filter
	_replay_controls.visible = reviewing
	_battle_button.disabled = choosing or targeting or (state.is_finished() and not reviewing)
	_battle_button.caption = "离开战场" if reviewing else ("战斗开始" if preparing else ("战斗结束" if state.is_finished() else ("战斗继续" if sim.clock.paused else "战斗暂停")))
	_battle_button.action_icon = null if reviewing else (_wait_icon if fighting and not sim.clock.paused else _battle_icon)
	_battle_button.icon_reference = null if reviewing else _battle_icon
	_battle_button.caption_reference = "离开战场" if reviewing else "战斗继续"
	_log_button.disabled = targeting or not (fighting and sim.clock.paused or state.is_finished()) or victory_view in [VictoryView.BANNER, VictoryView.REWARDS]
	for speed in _speed_buttons:
		_speed_buttons[speed].disabled = choosing or targeting or state.is_finished()
		_speed_buttons[speed].set_pressed_no_signal(not sim.clock.paused and is_equal_approx(speed, sim.clock.speed_multiplier))
	_pause_button.disabled = targeting or not fighting
	_pause_button.set_pressed_no_signal(fighting and sim.clock.paused)
	_retreat_button.disabled = not manager.allow_retreat or targeting or _exit_button.disabled or not (preparing or fighting) or state.retreat_at_usec >= 0
	_countdown.update_remaining(state.retreat_at_usec - sim.presentation_time_usec() if state.retreat_at_usec >= 0 else 0)
	_retreat_dialog.visible = not finishing_impact and not reviewing and state.is_finished() and not victory_rewards_result and (manager.free_practice or state.result == "defeat" or battle_exit_handler.is_valid())
	# Retreat and timeout also report "defeat" as their result, with distinct reasons.
	var defeated := _retreat_dialog.visible and not manager.free_practice and state.finish_reason == "defeat"
	_retreat_dialog.set_defeat_banner(manager.party[0].cultivation_rank_id if defeated else "")
	if defeated and is_instance_valid(game_audio) and game_audio.has_method("play_defeat"):
		game_audio.call("play_defeat")
	if _retreat_dialog.visible:
		var summary := manager.loot_summary
		if manager.free_practice and not manager.loot_practice_caption.is_empty():
			summary = (summary + "\n" + manager.loot_practice_caption).strip_edges()
		if manager.free_practice and not manager.loot_companion_caption.is_empty():
			summary = (summary + "\n" + manager.loot_companion_caption).strip_edges()
		_loot_label.text = summary
		_loot_label.visible = not summary.is_empty()
	if retry_save:
		_status.text = "阵盘保存失败" if preparing else "战斗已暂停 · 保存失败"
	elif preparing:
		_status.text = "战前准备"
	elif state.is_finished():
		var heading: String = {"victory": "战斗胜利", "defeat": "战斗失败", "draw": "平局", "retreat": "战斗失败"}[state.result]
		if state.finish_reason == "timeout":
			heading = "考核失败" if manager.enemy_id == TRAINING_DUMMY_ID else "考核超时"
		elif manager.free_practice and state.finish_reason == "retreat":
			heading = "战斗终止"
		elif manager.free_practice and state.result == "victory":
			heading = "战斗结束"
		_result_heading.text = heading
		_status.text = "平局 · 无法继续攻击" if state.result == "draw" else heading
	else:
		_status.text = "战斗已暂停" if sim.clock.paused else "战斗进行中"
	if sim.time_limit_usec > 0 and not state.is_finished():
		_status.text += " · 剩余%d秒" % ceili(maxi(0, sim.time_limit_usec - sim.presentation_time_usec()) / 1_000_000.0)

func _on_restart() -> void:
	_multi_hits.clear()
	_clear_spell_sequences()
	_preparation_exit_error.hide()
	_set_replay(false)
	if _opening_fade:
		_opening_fade.kill()
	_battle_logo.modulate.a = 1.0
	_battle_emblem.modulate.a = 1.0
	_clear_restore_flights()
	victory_view = VictoryView.NONE
	victory_banner.reset()
	victory_rewards.hide()
	_retreat_dialog.set_busy(false)
	_close_board_change()
	_bind_board_change_request()
	_bind_background_focus()
	if not ally_panel.bags.is_empty(): infusion.bind(ally_panel.bags[0])
	if storage_panel != null and not ally_panel.bags.is_empty():
		storage_panel.target_board = ally_panel.bags[0]
	_battle_log.reset()
	_battle_log.bind(manager.simulation.state.teams, manager.simulation.state.companions)
	_log_panel.hide()
	_review_note.hide()
	_refresh()

func _begin_victory() -> void:
	victory_view = VictoryView.BANNER
	# Publish a usable result UI before optional audio: an audio failure must
	# never leave BANNER blocking input while no banner/timer exists.
	victory_banner.present(manager.party[0].definition.get("cultivation_rank", "base.cultivation.mortal"))
	_close_board_change()
	manager.set_adjustment(false)
	if storage_panel != null: storage_panel.hide()
	_log_panel.hide()
	victory_rewards.hide()
	_retreat_dialog.hide()
	if is_instance_valid(game_audio):
		if game_audio.has_method("play_victory"):
			game_audio.call("play_victory")
		else:
			# A running Godot debug session may retain the pre-update audio script.
			# Its existing player is enough to finish this battle without a lockup.
			var player: AudioStreamPlayer = game_audio.get("music")
			if is_instance_valid(player):
				GameAudio.play_result_track(player, "victory")

func _show_victory_rewards() -> void:
	_set_replay(false)
	if manager.simulation == null or manager.simulation.state.result != "victory": return
	victory_view = VictoryView.REWARDS
	victory_banner.reset()
	var records: Array[Dictionary] = []
	var counts := {}
	for id: String in manager.loot_item_ids: counts[id] = int(counts.get(id, 0)) + 1
	if manager._durable_loadout != null:
		for id: String in counts:
			var record: Dictionary = manager._durable_loadout.records[id].duplicate(true)
			record.quantity = counts[id]
			records.append(record)
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json"))
	victory_rewards.present_loot(records, config.categories, manager.loot_error, manager.loot_practice_caption, manager.loot_companion_caption)
	_refresh()

func _review_victory() -> void:
	if manager.simulation == null or not manager.simulation.state.is_finished(): return
	if manager.simulation.state.result != "victory" or _retreat_dialog.visible:
		_set_replay(true)
		_refresh()
		return
	if victory_view != VictoryView.REWARDS or victory_rewards.accept_button.disabled: return
	victory_view = VictoryView.REVIEW
	_set_replay(true)
	victory_rewards.hide()
	victory_banner.reset()
	_refresh()

static func format_battle_time(time_usec: int) -> String:
	var centiseconds := time_usec / 10_000
	var seconds := centiseconds / 100
	var suffix := "%02d.%02d" % [seconds % 60, centiseconds % 100]
	return "%02d:%s" % [seconds / 60, suffix] if seconds >= 60 else suffix

func _art(path: String) -> TextureRect:
	var source: Texture2D = load(path)
	# Ignore source padding without changing the user's image file or stretching its art.
	var trimmed := AtlasTexture.new()
	trimmed.atlas = source
	trimmed.region = source.get_image().get_used_rect()
	var view := TextureRect.new()
	view.texture = trimmed
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view

func _on_started() -> void:
	_opening_fade = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_opening_fade.tween_property(_battle_logo, "modulate:a", 0.0, 0.5)
	_opening_fade.tween_property(_battle_emblem, "modulate:a", 0.0, 0.5)
	_clear_spell_sequences()
	_preparation_exit_error.hide()
	_clear_restore_flights()
	_refresh()

func _is_animated_heal(event: Dictionary) -> bool:
	return event.get("spell", {}).get("opcode") == "heal" and manager.registry.library.spell_timelines.has(event.get("item_id", ""))

# An existing 雷印 can spawn a nested damage packet (hit -> mark consumption -> 雷击).
# Its damage numbers are separate, but a hit on the same target at the same instant
# already has feedback from the spell. Other targets, actions and later ticks do not.
func _shares_spell_impact(event: Dictionary, impacts: Dictionary, derived_parents: Dictionary) -> bool:
	var id: int = event.get("record_action_id", -1)
	while id > 0:
		var impact: Dictionary = impacts.get(id, {})
		if not impact.is_empty() and impact.target_id == event.target_id and impact.at_usec == event.at_usec:
			return true
		if event.get("record_mode") != "derived": break
		var parent: int = derived_parents.get(id, 0)
		if parent >= id: break
		id = parent
	return false

func _ordinary_hit_type(event: Dictionary, item: ItemData) -> String:
	if event.get("trait_id") == HitFeedback.MOON_SLASH: return HitFeedback.MOON_SLASH
	if event.has("trait_id") and event.get("damage_type") == "斩击": return "斩击"
	if item == null or item.category == "spell": return ""
	var kind := item.activation_damage_type()
	if not kind.is_empty(): return kind
	# Keep physical counters. A magic packet alone does not opt a passive into the flash.
	var fallback: String = event.get("damage_type", "")
	return "" if fallback == "法术型" else fallback

func _pierce_direction(event: Dictionary, card: PartyMemberCard) -> Vector2:
	var source := ally_panel if event.side == 0 else enemy_panel
	var portrait := card.portrait
	var center := portrait.get_global_transform_with_canvas() * (portrait.size * 0.5)
	for i in source.members.size():
		if source.members[i].id != event.get("owner_id", ""): continue
		var origin := source.bags[i].recovery_origin(event)
		if origin.is_finite() and origin != center: return center - origin
	# A consumed item may no longer have a board position.
	return Vector2(1 if event.side == 0 else -1, -0.5)

func _on_events(events: Array[Dictionary]) -> void:
	_battle_log.consume(events, manager.registry, false)
	_log_panel.refresh_records()
	_present_events(_multi_hits.separate(events, manager))

func _show_defense_breaks(breaks: Dictionary) -> void:
	if manager.adjustment_open or victory_view != VictoryView.NONE or not is_visible_in_tree(): return
	for panel: TeamPanel in [ally_panel, enemy_panel]:
		for index in panel.cards.size():
			var id: String = panel.members[index].id
			if not breaks.has(id): continue
			var card := panel.cards[index]
			# A batch can contain several distinct contacts against this target.
			for broken: Dictionary in breaks[id].values():
				var paired := broken.has("barrier") and broken.has("armor")
				if broken.has("barrier"): card.barrier_status.show_break(false, false)
				if broken.has("armor"):
					card.armor_status.show_break(true, paired and card.barrier_status.is_visible_in_tree())
				var single := "barrier_break" if broken.has("barrier") else "armor_break"
				game_audio.play("defense_break" if paired else single)

func _present_events(events: Array[Dictionary]) -> void:
	var sounded := {}
	var cues := BattleCues.new()
	var chase_openers := {}
	var breaks := {}
	# Damage precedes spell_impact in the batch; collect the impact and its lineage first.
	var impacts := {}
	var derived_parents := {}
	for event in events:
		# Only authoritative losses count, even when a shield refills in the same batch.
		cues.collect(event)
		if event.kind == "shield_broken" and event.get("resource") == "barrier":
			breaks.get_or_add(event.target_id, {}).get_or_add(event.at_usec, {})["barrier"] = true
		elif event.kind in ["damage", "armor_only", "armor_reduced"] and event.get("armor_depleted", false):
			breaks.get_or_add(event.target_id, {}).get_or_add(event.at_usec, {})["armor"] = true
		if event.kind == "item_activated" and event.get("spell", {}).get("opcode") == "followup":
			chase_openers[event.record_parent_id] = true
		elif event.kind == "spell_impact":
			impacts[event.record_action_id] = event
		elif event.get("record_mode") == "derived" and event.has("record_action_id"):
			derived_parents[event.record_action_id] = event.get("record_parent_id", 0)
	if not breaks.is_empty(): _show_defense_breaks(breaks)
	for event in events:
		if event.kind in ["union_flight", "union_converge"]:
			_show_union_sequences(event)
			continue
		if event.kind == "thunder_launch":
			_show_spell_sequence(event, "impact")
			continue
		if event.kind == "thunder_cancel":
			for sprite in _spell_sequences.duplicate():
				if sprite.action_id == event.record_action_id and sprite.started_usec == event.launch_usec and sprite.impact:
					sprite.hide()
					sprite.queue_free()
					_spell_sequences.erase(sprite)
			continue
		if event.kind == "pill_used":
			cues.play_consumable(event, manager.registry, game_audio)
			continue
		if event.kind == "item_activated":
			cues.play_activation(event, game_audio)
			if event.has("heavy_clapper"):
				game_audio.play("clapper_heavy" if event.heavy_clapper else "clapper")
			var track: Dictionary = manager.registry.library.spell_timelines.get(event.get("item_id", ""), {})
			if event.get("spell", {}).get("opcode") == "tax_cast" and track.has("contact_usec"):
				# Only a committed tax may cross the contact frame. Unexpected
				# activations go straight to the same frame, without delaying fees.
				_cancel_tax_windup(event.instance_id)
				var contact := event.duplicate()
				contact.at_usec -= track.contact_usec
				_show_spell_sequence(contact, "impact")
				game_audio.play_spell(event)
				continue
			if track.get("subject") == "caster":
				_show_spell_sequence(event, "impact")
			if GameAudio.SELF_CASTS.has(event.get("item_id", "")) or _is_animated_heal(event) \
					or event.get("spell", {}).get("opcode") in ["guard_critical", "force_critical"]:
				game_audio.play_spell(event)
			continue
		if event.kind == "spell_launch" or event.kind == "spell_impact":
			if event.kind == "spell_launch" and manager.registry.library.spell_timelines[event.item_id].sequences.has("release"):
				_show_spell_sequence(event, "release")
			_show_spell_sequence(event, "projectile" if event.kind == "spell_launch" else "impact")
			if event.kind == "spell_impact":
				var track: Dictionary = manager.registry.library.spell_timelines[event.item_id]
				if track.sequences.has("casterShield"): _show_spell_sequence(event, "casterShield")
				if not track.has("command_usec"): game_audio.play_spell(event)
			continue
		var missed: bool = event.kind == "miss"
		if missed:
			var track: Dictionary = manager.registry.library.spell_timelines.get(event.get("item_id", ""), {})
			if track.get("sequences", {}).has("miss"):
				_show_spell_sequence(event, "miss")
		var damage_status := ""
		if event.kind == "status_damage": damage_status = event.get("status", "")
		elif event.kind == "toxin_damage": damage_status = "毒蚀"
		elif event.kind == "damage" and event.get("record_mode") == "dot" and event.get("label") == "灼烧":
			damage_status = "灼烧"
		if missed or not damage_status.is_empty() or event.kind == "resource_drained":
			var target_id: String = event.get("target_id", "")
			for panel in [ally_panel, enemy_panel]:
				for index in panel.members.size():
					if panel.members[index].id != target_id:
						continue
					var card: PartyMemberCard = panel.cards[index]
					if missed:
						var dodge_track: Dictionary = manager.registry.library.spell_timelines.get(event.get("dodge_spell_id", ""), {})
						if event.get("talisman_blocked", false): game_audio.play("talisman_block")
						elif event.get("dodge_spell_id", "") == "base.spell.wind_05": game_audio.play("base.spell.wind_05")
						card.show_miss(dodge_track.get("sideNumbers", false), event.get("talisman_blocked", false))
					elif event.kind == "resource_drained":
						var drained_by_status: bool = event.get("record_mode") == "dot" and event.get("label") == "枯脉"
						card.show_drain(event.resource, event.value, panel.status_icons.icon_texture("枯脉") if drained_by_status else null, panel.enemy_side)
					else:
						card.show_status_loss(panel.status_icons.icon_texture(damage_status), event.value,
							event.get("armor_absorbed", 0.0), event.get("shield_absorbed", 0.0))
					break
			continue
		if event["kind"] == "restore":
			if float(event.get("value", 0)) <= 0: continue
			if not is_visible_in_tree() or victory_view != VictoryView.NONE or manager.adjustment_open: continue
			var key := "restore:%s:%s:%s:%s" % [event.get("at_usec", 0), event.get("owner_id", ""), event.get("instance_id", event.get("item_id", "")), event.get("target_id", "")]
			var cast_heal: bool = (
				_is_animated_heal(event) and event.get("resource") == "hp"
				and event.get("owner_id") == event.get("target_id") and not event.get("periodic", false)
			)
			if not cast_heal and not sounded.has(key):
				sounded[key] = true
				game_audio.play("restore")
			_show_restore(event)
			continue
		if event["kind"] != "damage":
			continue
		var target_panel := enemy_panel if event["side"] == 0 else ally_panel
		for index in target_panel.members.size():
			if target_panel.members[index].id == event["target_id"]:
				var spell_hit := _shares_spell_impact(event, impacts, derived_parents)
				var use_generic_hit := not spell_hit and not event.has("derived_effect")
				var side_numbers: bool = spell_hit and manager.registry.library.spell_timelines.get(event.get("item_id", ""), {}).get("sideNumbers", false)
				var card := target_panel.cards[index]
				var sound_key := BattleCues.contact(event)
				var item := manager.registry.get_item(event.get("item_id", "")) if use_generic_hit else null
				var kind := _ordinary_hit_type(event, item)
				var element := HitFeedback.ElementImpact.for_item(item)
				# Standalone elemental contacts (火砂) already have their own visual.
				var has_sheet := HitFeedback.IMPACT_SHEETS.has(kind) and (kind != "法术型" or element.is_empty())
				var rapid: bool = has_sheet and kind != "法术型" and (event.get("rapid_followup", false) or chase_openers.has(event.get("record_action_id", -1)))
				var first_hit := not sounded.has(sound_key)
				var custom_hit := has_sheet or not element.is_empty()
				var direction := Vector2.ZERO
				if custom_hit and first_hit:
					direction = Vector2.RIGHT if event.side == 0 else Vector2.LEFT
					if kind == "穿刺": direction = _pierce_direction(event, card)
				var feedback := card.show_hit(event["value"], float(event.get("armor_absorbed", 0.0)), float(event.get("shield_absorbed", 0.0)),
					use_generic_hit and not custom_hit, side_numbers or custom_hit,
					kind if has_sheet and first_hit else "", direction, element if first_hit else "", BattleCues.is_critical(event))
				if rapid and first_hit:
					feedback.chase_at_usec = event.at_usec
				if first_hit and not event.has("derived_effect") and not event.get("periodic", false) and event.get("record_mode") != "dot":
					# Spell damage reuses the portrait response, never the generic star sheet.
					if spell_hit:
						card.react_to_hit(feedback, "法术型", Vector2.ZERO, false)
					elif custom_hit:
						var motion_kind := "斩击" if kind == HitFeedback.MOON_SLASH else kind
						card.react_to_hit(feedback, motion_kind, direction, cues.critical_hits.has(sound_key))
				if first_hit and kind == "斩击" and HitFeedback.ElementImpact.water_fire_slash(item, event, events):
					feedback.show_water_fire_slash(direction)
				# Enemy spells and their follow-ups share the portrait arcs with ordinary hits.
				if target_panel.enemy_side or use_generic_hit: card.place_loss(feedback)
				if event.has("derived_effect"):
					game_audio.play_spell(event)
				if not use_generic_hit: break
				if first_hit:
					sounded[sound_key] = true
					_multi_hits.track(event, feedback.impact_sprite)
					if item != null and item.combat.get("clapper_cue", false): break
					var breaking: bool = breaks.get(event.target_id, {}).has(event.get("at_usec", 0))
					game_audio.play_battle_hit(event, item, rapid, cues.critical_hits.has(sound_key), breaking)
				break

func _label(parent: Node, value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(parent: Node, value: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 16)
	button.custom_minimum_size.y = 48
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _box(color: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	return box

func _build_header_divider(parent: Node) -> void:
	_header_separator = Control.new()
	_header_separator.name = "HeaderSpacing"
	_header_separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_separator.custom_minimum_size.y = 26
	parent.add_child(_header_separator)
	# Retain layout spacing and the status value for diagnostics, not visual copy.
	_status = _label(_header_separator, "", 17, GOLD)
	_status.name = "BattleStatus"
	_status.hide()

func _exit_tree() -> void:
	if settings != null and settings.settings_changed.is_connected(_refresh_shortcut_hints):
		settings.settings_changed.disconnect(_refresh_shortcut_hints)
