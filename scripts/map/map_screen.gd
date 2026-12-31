@tool
extends Control

signal startup_progress(value: float)

const Ali = preload("res://scripts/quests/ali_spring_quest.gd")
const BareRoot = preload("res://scripts/map/biluolingyuan/bare_root.gd")
const MIN_ZOOM := 1.0
const MAX_ZOOM := 1.75
const ZOOM_STEP := 1.1

@export_file("*.json") var definition_path := "res://data/maps/qingshihewan.json"
@export var inventory_save_path := MapLoadoutStore.DEFAULT_PATH
const AchievementController = preload("res://scripts/map/map_achievement_controller.gd")
const Intimidation = preload("res://scripts/map/map_encounter_intimidation.gd")
var achievement_controller = AchievementController.new()
var guides
var loadout: MapLoadoutState
var _saved_loadout_revision := -1
const SHORTCUT_SAVE_WARNING := "快捷栏设置未保存，下次打开面板或收展快捷栏时重试。"
var _shortcut_retry_revision := -1
var _shortcut_retry_path := ""
var _shortcut_retry_base := -1
var definition: Dictionary = {}
var startup_error: String = ""
var zoom_factor := 1.25
var _dragging := false
var _pointer_down := false
var _recenter_tween: Tween
var _press_position := Vector2.ZERO
var _drag_delta := Vector2.ZERO
var _suppress_click := false
var _cursor_position := Vector2(-1, -1)
var travel: MapTravelState
var exploration: MapExplorationState
var exploration_save_error := ""
var _exploration_presented := false
var _exploration_visit_ids: Array = []
var _exploration_quest_target := ""
var location_save_error := ""
var _location_active := false
var player: MapPlayer
var event_registry: MapEventRegistry
var event_state: MapEventState
var dialogue: MapDialogue
var reward_dialog: MapRewardDialog
var chest_dialog: Control
var chest_observation_dialog: Control
var gathering_dialog: MapGatheringDialog
var gathering_result: Control
var gathering_animation: MapGatheringAnimation
var rest_dialog: MapRestDialog
var location_view: Control
var service_panel: Control
var achievement_panel: Control
var mutual_aid_controller: Node
var cultivation_dialog: MapCultivationDialog
var cultivation_progress_dialog: MapCultivationProgressDialog
var cultivation_session: MapCultivationSession
var _cultivation_adjusting := false
var shop_dialog: MapShopDialog
var clinic_dialog: MapClinicDialog
var inn_dialog: MapInnDialog
var shops: Dictionary = {}
var inn_food_shops: Dictionary = {}
var _gathering_rng := RandomNumberGenerator.new()
var _chest_rng := RandomNumberGenerator.new()
var encounter_dialog: MapEncounterDialog
const ChoiceStyle = preload("res://scripts/map/map_task_choice_style.gd")
var offering_choices: HBoxContainer
var _encounter_enemies: Dictionary = {}
const TravelDialog = preload("res://scripts/map/map_travel_dialog.gd")
var exit_dialog: TravelDialog
var exits_by_point: Dictionary = {}
var _active_exit: Dictionary = {}
var transfer_queued := false
var arrival_point_id := ""
var arrival_facing := ""
var transfer_snapshot: Dictionary = {}
var defer_map_music := false
var defer_location_save := false
var staged_startup := false
var defer_optional_views := false
var _inventory_ui_config: Dictionary
var startup_timings: Dictionary = {}
var _startup_registry: ContentRegistry
const StartupResources = preload("res://scripts/map/map_startup_resources.gd")
var startup_appearance: Dictionary = {}
var _player_config: Dictionary = {}
var sign_motion: MapSignMotion
var sign_tooltip: PanelContainer
var showing_location_names := false
var _story_locked_signs: Dictionary = {}
var player_status: MapPlayerStatus
var status_header: MapStatusHeader
var calendar_readout: MapCalendarReadout
var inventory_screen: MapInventoryScreen
var technique_screen: Control
var quest_tracker_controller: Node
var quest_story_controller: Node
var river_story_controller: Node
var herb_story_controller: Node
var homecoming_story_controller: Node
var qinglan_departure_controller: Node
var river_bounty_controller: Node
var deer_rest_controller: Node
var old_lamp_controller: Node
var old_bench_story_controller: Node
var mountain_side_controller: Node
var fishing_net_story_controller: Node
var merchant_story_controller: Node
var character_screen: Control
var companion_screen: Control
var task_screen: Control
var breakthrough_screen: Control
var breakthrough_exit_dialog: MapExitDialog
var breakthrough_session = preload("res://scripts/map/map_breakthrough_session.gd").new()
var _breakthrough_adjusting := false
var _breakthrough_result_tween: Tween
const GrowthFeedback = preload("res://scripts/presentation/cultivation_feedback/effects.gd")
var growth_feedback: GrowthFeedback
var _layer_chime: AudioStreamPlayer
var _breakthrough_origin := -1
var world_map: Control
var _world_reveal_pending := false
var shortcut_bar: Control
var _shortcut_actions: Dictionary = {}
var save_browser_controller: Node
var system_menu_controller: Node
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
var inventory_catalog: MapInventoryCatalog
var _bag_art: MapInventoryScreen.ArtQueue
var _last_view_size := Vector2.ZERO
@onready var map_viewport: Control = $MapViewport
@onready var _game_settings := get_node_or_null("/root/GameSettings")
@onready var content: Node2D = $MapViewport/MapContent
@onready var _sight = content.get_node_or_null("Sight")

func _ready() -> void:
	var breeze := content.get_node_or_null("Background/Breeze")
	if breeze != null: breeze.bind_map_effects()
	add_to_group("save_preview_maps")
	if not Engine.is_editor_hint() and _game_settings != null and not _game_settings.foreground_changed.is_connected(_on_foreground_changed):
		_game_settings.foreground_changed.connect(_on_foreground_changed)
	var op := RuntimeTrace.begin("map.initialize", {"scene": scene_file_path})
	_ready_impl()
	RuntimeTrace.end(op, startup_error)

func _ready_impl() -> void:
	# Re-rasterize text at its displayed size inside scaled map/UI groups.
	set_deferred("oversampling_with_scale", CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED)
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(definition_path))
	if not raw is Dictionary or not raw.has("source_size") or raw["source_size"].size() != 2:
		startup_error = "地图元信息无效：" + definition_path
		push_error(startup_error)
		return
	definition = raw
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	mouse_exited.connect(_clear_hover)
	resized.connect(_fit_map)
	_fit_map()
	if staged_startup: return
	if not Engine.is_editor_hint():
		_setup_player()
		if startup_error.is_empty():
			_setup_events()
		if startup_error.is_empty():
			_setup_status_header()
		if startup_error.is_empty():
			_restore_saved_location()
		if startup_error.is_empty():
			_setup_exploration()
		if startup_error.is_empty():
			startup_error = MapPresentation.validate_music(definition)
		if startup_error.is_empty(): _adopt_autosave()
		if startup_error.is_empty():
			if not defer_location_save: activate_location()
			if not defer_map_music: MapPresentation.enter_map(definition)
			var remember_error := MapLoadoutStore.GameSaveSession.remember(inventory_save_path)
			if remember_error != OK:
				push_warning("无法记录最后使用的存档：%s" % error_string(remember_error))

func initialize_staged(with_chapter := false, job: RefCounted = null) -> void:
	var op := RuntimeTrace.begin("map.initialize_staged", {"scene": scene_file_path})
	await _initialize_staged_impl(with_chapter, job)
	RuntimeTrace.end(op, "cancelled" if job != null and job.cancelled else startup_error)

func _initialize_staged_impl(with_chapter: bool, job: RefCounted) -> void:
	var transferring := not transfer_snapshot.is_empty()
	startup_progress.emit(0.0)
	if job != null and job.cancelled: return
	_startup_registry = ContentRegistry.new()
	var registry_started := Time.get_ticks_usec()
	var registry_ok: bool
	# During the chapter only, let the private registry read and validate its data
	# off the video thread. Join before any state restoration or scene work.
	var worker := Thread.new()
	if with_chapter and worker.start(_startup_registry.load_base_content) == OK:
		while worker.is_alive(): await get_tree().process_frame
		registry_ok = worker.wait_to_finish()
	else:
		registry_ok = _startup_registry.load_base_content()
	if job != null and job.cancelled: return
	if not registry_ok:
		startup_error = "地图玩家状态配置无效：" + "; ".join(_startup_registry.errors)
		return
	startup_timings.registry = (Time.get_ticks_usec()-registry_started)/1000.0
	startup_progress.emit(0.12)
	await get_tree().process_frame
	if job != null and job.cancelled: return
	_prepare_player_config()
	var animations := MapPlayer.animation_set(_player_config, startup_appearance.gender, startup_appearance.level)
	var resources := StartupResources.new()
	resources.progress_changed.connect(func(value: float): startup_progress.emit(lerpf(0.12, 0.42, value)))
	var resources_started := Time.get_ticks_usec()
	await resources.prepare(get_tree(), definition, animations, with_chapter, job)
	if job != null and job.cancelled: return
	startup_timings.resources = (Time.get_ticks_usec()-resources_started)/1000.0
	# Scene-tree construction stays on the main thread, with a rendered frame
	# between stages so the loading page continues to receive input and animate.
	var steps: Array[Callable] = [_setup_player, _setup_events, _setup_status_header]
	if with_chapter:
		steps.append(_setup_inventory.bind(_startup_registry, true))
		steps.append(_setup_inventory_controllers)
	else:
		steps.append(_setup_initial_inventory)
	steps.append(_restore_saved_location)
	steps.append(_setup_exploration)
	var completed := 0
	for step: Callable in steps:
		if not startup_error.is_empty() or (job != null and job.cancelled): return
		var started := Time.get_ticks_usec()
		var trace_step := RuntimeTrace.begin("map.startup_step", {"step": step.get_method()})
		step.call()
		RuntimeTrace.end(trace_step, startup_error)
		startup_timings[step.get_method()] = (Time.get_ticks_usec()-started)/1000.0
		if not startup_error.is_empty(): return
		completed += 1
		startup_progress.emit(lerpf(0.42, 0.92, float(completed) / steps.size()))
		await get_tree().process_frame
		await get_tree().process_frame
	if job != null and job.cancelled: return
	if startup_error.is_empty(): startup_error = MapPresentation.validate_music(definition)
	if startup_error.is_empty() and not transferring: _adopt_autosave()
	if not startup_error.is_empty(): return
	startup_progress.emit(0.96)
	if job != null and job.cancelled: return
	if not defer_location_save:
		activate_location()
		if not location_save_error.is_empty(): return
	if not defer_map_music: MapPresentation.enter_map(definition)
	if not transferring:
		var remember_error := MapLoadoutStore.GameSaveSession.remember(inventory_save_path)
		if remember_error != OK: push_warning("无法记录最后使用的存档：%s" % error_string(remember_error))
	startup_progress.emit(1.0)

func _adopt_autosave() -> void:
	if not MapLoadoutStore.SaveSlots.is_snapshot(inventory_save_path): return
	if not defer_location_save:
		loadout.set_map_location(definition.id, travel.current_node_id)
	var adopted := MapLoadoutStore.adopt_session(loadout, inventory_save_path)
	startup_error = adopted.error
	if startup_error.is_empty():
		inventory_save_path = adopted.path
		# Direct scene startup may already have built the book panel.
		if technique_screen != null: technique_screen.save_path = inventory_save_path
		_saved_loadout_revision = loadout.revision

func _restore_saved_location() -> void:
	# Explicit transition/battle-return arrivals always take precedence.
	if not arrival_point_id.is_empty() or loadout.map_location.get("map_id", "") != definition.id: return
	if QinglanDepartureQuest.story(loadout).active=="reunion" and definition.id==QinglanDepartureQuest.data.route_triggers.reunion.map_id:
		var snapshot_load := MapLoadoutStore.SaveSlots.is_snapshot(inventory_save_path)
		var before_resume: Dictionary = QinglanDepartureQuest.story(loadout).route_resume.duplicate(true)
		startup_error=QinglanDepartureQuest.restore_reunion_trip(loadout,"" if snapshot_load else inventory_save_path,travel.adjacency)
		if not startup_error.is_empty(): return
		if not snapshot_load and QinglanDepartureQuest.story(loadout).route_resume != before_resume:
			_saved_loadout_revision = loadout.revision
	var point_id: String = loadout.map_location.get("point_id", "")
	if not travel.node_positions.has(point_id): return
	travel.current_node_id = point_id
	travel.map_position = travel.node_positions[point_id]
	travel.stop_at_current_node()
	player.position = travel.map_position
	content.position = map_viewport.size * 0.5 - player.position * content.scale
	_clamp_position()
	# Quest corridors were initially built from the map's default entry point.
	# Recompute after restoring the actual node, before revealing exploration.
	if river_story_controller!=null: river_story_controller.refresh()
	# A save on the training terrace restores the node without emitting node_arrived.
	# Queue its introduction for the normal unobstructed map frame, only on save load.
	if QinglanDepartureQuest.training_ready(loadout) and not loadout.narrative.flags.get(QinglanDepartureQuest.TRAINING_SEEN,false):
		qinglan_departure_controller.arrival_pending = true

func activate_location() -> void:
	if not startup_error.is_empty() or loadout == null or travel == null: return
	_location_active = true
	if river_story_controller!=null: river_story_controller.set_process(true)
	if herb_story_controller!=null: herb_story_controller.set_process(true)
	if homecoming_story_controller!=null: homecoming_story_controller.set_process(true)
	if qinglan_departure_controller!=null: qinglan_departure_controller.set_process(true)
	if deer_rest_controller!=null: deer_rest_controller.set_process(true)
	if old_lamp_controller!=null: old_lamp_controller.set_process(true)
	if river_bounty_controller!=null: river_bounty_controller.set_process(true)
	if old_bench_story_controller!=null: old_bench_story_controller.set_process(true)
	if mountain_side_controller!=null: mountain_side_controller.set_process(true)
	if fishing_net_story_controller!=null: fishing_net_story_controller.set_process(true)
	if merchant_story_controller!=null: merchant_story_controller.set_process(true)
	loadout.set_map_location(definition.id, travel.current_node_id)
	_save_location()
	if not staged_startup and location_save_error.is_empty():
		MapLoadoutStore.SaveMetadata.start(inventory_save_path)
	_sync_shortcut_visibility()
	if status_header != null: status_header.set_effects_active(true)

func deactivate_location() -> void:
	_stop_layer_chime()
	_cancel_recenter()
	_set_location_names(false)
	_location_active = false
	if status_header != null: status_header.set_effects_active(false)
	_sync_shortcut_visibility()

func commit_arrival(crossed_map := false) -> String:
	# A successful write freezes the preview synchronously. Update the staged
	# map's signs and quest markers while its event records are still private.
	_sync_calendar(false)
	quest_tracker_controller.refresh()
	var error := Checkpoints.commit_arrival(loadout, inventory_save_path, crossed_map)
	if error.is_empty():
		_saved_loadout_revision = loadout.revision
		MapEventState.session_completed = event_state.completed
		MapEventState.session_encounters = event_state.encounters
	return error

func _save_location() -> void:
	location_save_error = _save_loadout()
	if not location_save_error.is_empty(): push_warning("地图落点尚未保存：" + location_save_error)

func _setup_status_header() -> void:
	var registry := _startup_registry if _startup_registry != null else ContentRegistry.new()
	if _startup_registry == null and not registry.load_base_content():
		startup_error = "地图玩家状态配置无效：" + "; ".join(registry.errors)
		push_error(startup_error)
		return
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))
	if not config is Dictionary:
		startup_error = "地图顶部栏配置无效。"
		push_error(startup_error)
		return
	# Scene changes carry the current model; only a fresh session initializes it.
	if player_status == null:
		player_status = MapPlayerStatus.new()
		startup_error = player_status.configure(registry, config)
	if not startup_error.is_empty():
		push_error(startup_error)
		return
	# Events are created before the player status on a fresh map session.
	# Bind only after initialization so dialogue shares the header's live state.
	if dialogue != null:
		dialogue.player_status = player_status
	status_header = MapStatusHeader.new()
	startup_error = status_header.configure(player_status, config, definition.get("title_image", ""))
	if not startup_error.is_empty():
		push_error(startup_error)
		status_header.free()
		status_header = null
		return
	if definition.get("use_text_title", false) and not definition.has("title_image"):
		status_header.set_plaque_text(definition.name)
	calendar_readout = status_header.calendar_readout
	add_child(status_header)
	status_header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	status_header.map_title.visible = bool(definition.get("show_map_title", true))
	status_header.settings_button.tooltip_text = "存储／读取存档"
	status_header.settings_button.pressed.connect(_open_system_menu)
	status_header.settings_button.tooltip_text = "系统菜单"
	status_header.locator_button.pressed.connect(_locate_player)
	if staged_startup: return
	_setup_inventory(registry)

func _setup_initial_inventory() -> void:
	_setup_inventory(_startup_registry)

func _locate_player() -> void:
	if not can_use_region_header_action(): return
	_end_drag()
	_recenter_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_recenter_tween.tween_method(_recenter_step.bind(content.position), 0.0, 1.0, 0.60)
	status_header.set_locator_glow(false)
	player.show_locator()

func _recenter_step(progress: float, origin: Vector2) -> void:
	if _game_settings != null and is_visible_in_tree(): _game_settings.request_smooth_frames()
	var body_center := player.transform * player.offset
	var target := _bounded_position(map_viewport.size * 0.5 - body_center * content.scale)
	content.position = origin.lerp(target, progress)
	_refresh_cursor()

func _cancel_recenter() -> void:
	if _recenter_tween != null:
		_recenter_tween.kill()
		_recenter_tween = null

func _refresh_travel_capacity() -> void:
	travel.set_running_allowed(not loadout.storage_blocks_running())

func _setup_inventory(registry: ContentRegistry, defer_controllers := false) -> void:
	var phase_started := Time.get_ticks_usec()
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json"))
	_inventory_ui_config = config
	var character := registry.get_character(player_status.character_id)
	inventory_catalog = MapInventoryCatalog.new()
	inventory_catalog.configure(config)
	var created := MapLoadoutStore.create_state(registry, registry.get_board(character.board_layout))
	startup_error = created.error
	if not startup_error.is_empty():
		push_error(startup_error)
		return
	loadout = created.state
	if transfer_snapshot.is_empty():
		inventory_save_path = MapLoadoutStore.session_path(inventory_save_path)
		startup_error = MapLoadoutStore.load_into(loadout, inventory_save_path, player_status.growth)
	else:
		startup_error = loadout.restore(transfer_snapshot)
		transfer_snapshot = {}
	if not startup_error.is_empty():
		loadout = null
		# Staged startup hands this recoverable error to the router and the menu.
		if staged_startup: push_warning(startup_error)
		else: push_error(startup_error)
		return
	player_status._active_board_bonuses=loadout.board.resource_bonuses.duplicate()
	player_status.character_definition.board_layout=loadout.board.id
	player_status.achievements=loadout.achievements
	player_status.apply_growth(loadout.growth)
	if not player_status.changed.is_connected(player_status.capture_growth): player_status.changed.connect(player_status.capture_growth)
	loadout.changed.connect(func():
		if not loadout.growth.is_empty():
			player_status._active_board_bonuses=loadout.board.resource_bonuses.duplicate()
			player_status.character_definition.board_layout=loadout.board.id
			player_status.achievements=loadout.achievements
			player_status.apply_growth(loadout.growth)
	)
	loadout.book_change_saved.connect(_mark_saved_revision)
	loadout.changed.connect(_refresh_travel_capacity)
	_refresh_travel_capacity()
	event_state.reward_claimed = loadout.has_reward
	event_state.gathering_introduced = func(id: String): return loadout.gathering_introduced.has(id)
	event_state.gathering_started.connect(_on_gathering_started)
	event_state.chest_resolver = func(event: Dictionary): return MapChestRewards.current_event(loadout,event)
	event_state.encounter_followup_resolver = func(event: Dictionary): return preload("res://scripts/map/map_encounter_harvest.gd").resolve(loadout,event)
	event_state.offering_available = func(item_id: String): return not MapEventRegistry.Offering.carried_unit(loadout,item_id).is_empty()
	event_state.enemy_lookup = registry.get_enemy
	event_state.enemy_available = func(id: String): return registry.enemy_battle_error(id).is_empty()
	event_state.event_unlocked = func(event: Dictionary): return MapEventRegistry.is_unlocked(loadout,event)
	loadout.changed.connect(_sync_story_locked_signs)
	_sync_story_locked_signs()
	startup_timings.inventory_restore = (Time.get_ticks_usec()-phase_started)/1000.0
	phase_started = Time.get_ticks_usec()
	for event: Dictionary in event_registry.events.values():
		if event.get("pending_enemy", false): continue
		if event.type == "encounter":
			for id: String in event.get("enemy_sequence", [event.enemy_id]):
				if registry.get_enemy(id).is_empty():
					startup_error = "地图遭遇引用未知敌人：" + id
					return
		if not event.get("enabled", true): continue
		if event.type == "shop":
			var shop := MapShop.new()
			startup_error = shop.load_catalog(event.catalog,loadout)
			if not startup_error.is_empty(): return
			shops[event.id] = shop
		if event.type == "inn" and event.has("food_catalog"):
			var food_shop := MapShop.new()
			startup_error = food_shop.load_catalog(event.food_catalog,loadout)
			if not startup_error.is_empty(): return
			inn_food_shops[event.id] = food_shop
		if event.type == "gathering" and MapGatheringRewards.record_for(loadout.records, event.item_id).get("category") not in ["plant", "mineral"]:
			startup_error = "采集点引用了未知材料。"
			return
		if event.type == "chest":
			startup_error = MapChestRewards.configuration_error(loadout,event)
			if not startup_error.is_empty(): return
			if loadout.has_reward(event.reward_id): event_state.completed[event.id] = true
		if event.type == "encounter":
			var current_event := event_state.resolved_event(event.id)
			if not event_state.enemy_available.call(current_event.enemy_id): continue
			var enemy := registry.get_enemy(current_event.enemy_id)
			if enemy.is_empty() or not ResourceLoader.exists(enemy.get("portrait", ""), "Texture2D"):
				startup_error = "地图遭遇引用了未知敌人或头像。"
				push_error(startup_error)
				return
			var presentation_error := EnemyPresentation.validation_error(enemy.get("presentation"))
			if not presentation_error.is_empty():
				startup_error = "地图遭遇敌人展示配置无效：" + presentation_error
				push_error(startup_error)
				return
			_encounter_enemies[event.id] = PartyMemberState.new(enemy, registry)
			_encounter_enemies[event.id].equip_definition_loadout()
		if event.has("reward") and not loadout.records.has(event.reward.item_id):
			startup_error = "剧情奖励引用了未知物品。"
			push_error(startup_error)
			return
		if event.has("post_victory_harvest") and loadout.records.get(event.post_victory_harvest.item_id, {}).get("category") != "plant":
			startup_error = "战后采摘引用未知药材。"
			return
		if event.has("offering") and not loadout.records.has(event.offering.item_id):
			startup_error = "守路遭遇引用了未知物品。"
			return
	startup_timings.inventory_event_bindings = (Time.get_ticks_usec()-phase_started)/1000.0
	phase_started = Time.get_ticks_usec()
	inventory_catalog.replace_entries(loadout.storage_records())
	player_status.apply_board(loadout.board)
	_sync_currency()
	loadout.changed.connect(_sync_currency)
	_sync_player_name()
	loadout.changed.connect(_sync_player_name)
	loadout.changed.connect(func(): player_status.apply_board(loadout.board))
	loadout.changed.connect(_sync_calendar)
	# Restore persisted deadlines before the first frame, without completion fades.
	_sync_calendar(false)
	_sync_completed_signs()
	ItemTooltipHost.for_control(self).technique_requested.connect(_open_book_details)
	startup_timings.inventory_status = (Time.get_ticks_usec()-phase_started)/1000.0
	if not defer_controllers: _setup_inventory_controllers()

func _setup_inventory_controllers() -> void:
	var phase_started := Time.get_ticks_usec()
	quest_tracker_controller = preload("res://scripts/map/map_quest_tracking_controller.gd").new()
	quest_tracker_controller.map = self
	add_child(quest_tracker_controller)
	if not startup_error.is_empty(): return
	quest_story_controller = preload("res://scripts/map/map_quest_story_controller.gd").new()
	quest_story_controller.map = self
	add_child(quest_story_controller)
	if not startup_error.is_empty(): return
	river_story_controller = preload("res://scripts/map/map_river_story_controller.gd").new()
	river_story_controller.map = self
	add_child(river_story_controller)
	if not startup_error.is_empty(): return
	herb_story_controller = preload("res://scripts/map/map_quest_story_controller.gd").new()
	herb_story_controller.map = self
	herb_story_controller.model = HerbQuest
	add_child(herb_story_controller)
	if not startup_error.is_empty(): return
	homecoming_story_controller = preload("res://scripts/map/map_quest_story_controller.gd").new()
	homecoming_story_controller.map = self
	homecoming_story_controller.model = HomecomingQuest
	add_child(homecoming_story_controller)
	if not startup_error.is_empty(): return
	qinglan_departure_controller = preload("res://scripts/map/map_qinglan_departure_controller.gd").new()
	qinglan_departure_controller.map = self
	qinglan_departure_controller.model = QinglanDepartureQuest
	add_child(qinglan_departure_controller)
	if not startup_error.is_empty(): return
	if definition.id in [OldLampQuest.data.places.yard.map_id,OldLampQuest.data.places.falls.map_id,OldLampQuest.data.places.entry.map_id]:
		old_lamp_controller = preload("res://scripts/map/map_old_lamp_controller.gd").new()
		old_lamp_controller.map = self
		old_lamp_controller.model = OldLampQuest
		add_child(old_lamp_controller)
		if not startup_error.is_empty(): return
	if definition.id==DeerRestQuest.data.tree.map_id:
		deer_rest_controller = preload("res://scripts/map/map_deer_rest_controller.gd").new()
		deer_rest_controller.map = self
		deer_rest_controller.model = DeerRestQuest
		add_child(deer_rest_controller)
		if not startup_error.is_empty(): return
	river_bounty_controller = preload("res://scripts/map/map_river_bounty_controller.gd").new()
	river_bounty_controller.map = self
	river_bounty_controller.model = RiverBountyQuest
	add_child(river_bounty_controller)
	if not startup_error.is_empty(): return
	old_bench_story_controller = preload("res://scripts/map/map_old_bench_story_controller.gd").new()
	old_bench_story_controller.map = self
	old_bench_story_controller.model = OldBenchQuest
	add_child(old_bench_story_controller)
	if not startup_error.is_empty(): return
	mountain_side_controller = preload("res://scripts/map/map_mountain_side_controller.gd").new()
	mountain_side_controller.map = self
	add_child(mountain_side_controller)
	if not startup_error.is_empty(): return
	fishing_net_story_controller = preload("res://scripts/map/map_quest_story_controller.gd").new()
	fishing_net_story_controller.map = self
	fishing_net_story_controller.model = FishingNetQuest
	add_child(fishing_net_story_controller)
	if not startup_error.is_empty(): return
	merchant_story_controller = preload("res://scripts/map/map_merchant_story_controller.gd").new()
	merchant_story_controller.map = self
	merchant_story_controller.model = MerchantRoadQuest
	add_child(merchant_story_controller)
	if not startup_error.is_empty(): return
	startup_timings.inventory_controllers = (Time.get_ticks_usec()-phase_started)/1000.0
	_setup_shortcut_bar()
	if not loadout.guide_id.is_empty():
		guides = preload("res://scripts/map/map_guides.gd").new()
		add_child(guides)
		guides.bind_map(self)
	if not defer_optional_views:
		_ensure_inventory_view()
		_ensure_technique_view()
	elif DisplayServer.get_name() != "headless":
		inventory_catalog.reset_filters("equipment")
		_bag_art = MapInventoryScreen.ArtQueue.new()
		add_child(_bag_art)
		_bag_art.warm(inventory_catalog.visible_entries(),loadout.board.texture_path)

func _setup_shortcut_bar() -> void:
	register_shortcut_action("map_character",func(): set_character_open(true))
	register_shortcut_action("map_companions",func(): set_companion_open(true))
	register_shortcut_action("map_breakthrough",func(): set_breakthrough_open(true))
	register_shortcut_action("map_inventory",func(): set_inventory_open(true))
	register_shortcut_action("map_techniques",func(): set_technique_open(true))
	register_shortcut_action("map_tasks",func(): set_task_open(true))
	register_shortcut_action("map_world_map",func(): set_world_map_open(true))
	loadout.sync_map_shortcuts()
	shortcut_bar=preload("res://scripts/map/map_shortcut_bar.gd").new()
	shortcut_bar.player_gender = player_status.gender
	add_child(shortcut_bar)
	shortcut_bar.entry_requested.connect(_open_shortcut)
	shortcut_bar.collapsed_changed.connect(func(collapsed: bool):
		var before := loadout.revision
		var changed: bool = loadout.map_shortcuts.get("collapsed", false) != collapsed
		loadout.set_map_shortcuts_collapsed(collapsed)
		_save_shortcut_preferences(before, int(changed)))
	loadout.map_shortcuts_changed.connect(func(): shortcut_bar.refresh(loadout.map_shortcuts))
	shortcut_bar.refresh(loadout.map_shortcuts)
	dialogue.visibility_changed.connect(_sync_dialogue_layers)
	_sync_dialogue_layers()
	_sync_shortcut_visibility()

func _clear_shortcut_retry() -> void:
	if _shortcut_retry_revision < 0: return
	_shortcut_retry_revision = -1
	_shortcut_retry_path = ""
	_shortcut_retry_base = -1
	if status_header != null: status_header.clear_save_notice_if(SHORTCUT_SAVE_WARNING)

func _only_shortcuts_dirty(revision: int) -> bool:
	return _shortcut_retry_base >= 0 and _shortcut_retry_base == _saved_loadout_revision \
		and _shortcut_retry_path == inventory_save_path and _shortcut_retry_revision == revision

func _save_shortcut_preferences(before: int, edits: int) -> void:
	# Count only the revisions we own. Earlier gameplay edits or signal callbacks
	# that change the loadout must still block inventory close on a failed write.
	var base := _saved_loadout_revision
	var clean := before == base or _only_shortcuts_dirty(before)
	var path := inventory_save_path
	var error := _save_loadout()
	if error.is_empty(): return
	_shortcut_retry_revision = loadout.revision
	_shortcut_retry_path = path
	_shortcut_retry_base = base if clean and loadout.revision == before + edits else -1
	push_warning(error)
	if status_header != null: status_header.show_save_notice(SHORTCUT_SAVE_WARNING, true)

func _sync_dialogue_layers() -> void:
	# The hanging plaque inherits the header's Z, but belongs with the map during dialogue.
	var map_ui_z := dialogue.z_index - 1 if dialogue.visible else status_header.z_index
	status_header.map_title.z_index = map_ui_z - status_header.z_index
	shortcut_bar.z_index = map_ui_z
	# In dialogue the top strip is part of the click-to-advance surface.
	for label: Label in [status_header.spirit_stones_value, status_header.experience_value]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE if dialogue.visible else Control.MOUSE_FILTER_PASS

func _shortcut_available(action: String) -> bool:
	return loadout!=null and (action=="map_character" or loadout.map_shortcut_available(action))

func register_shortcut_action(action: String, open_callback: Callable) -> void:
	_shortcut_actions[action]=open_callback

func _can_open_region_panel() -> bool:
	# Only fresh entries from the map. Switching and dismissing a panel have their own rules.
	return player != null and can_use_region_header_action()

func _open_shortcut(action: String) -> void:
	if not _shortcut_available(action) or not _can_open_region_panel(): return
	if _shortcut_actions.has(action): _shortcut_actions[action].call()

func _sync_shortcut_visibility() -> void:
	if shortcut_bar==null: return
	var fullscreen_open := is_map_panel_open()
	shortcut_bar.visible = _location_active and startup_error.is_empty() and not MapPresentation.transitioning and not fullscreen_open
	shortcut_bar.set_interactive(can_save_timed_checkpoint())

func _ensure_inventory_view() -> void:
	if inventory_screen != null: return
	# Catalog/state exist before any UI; refresh from the current state on first open.
	inventory_catalog.replace_entries(loadout.storage_records())
	inventory_screen = MapInventoryScreen.new()
	inventory_screen.art_queue = _bag_art
	inventory_screen.technique_details_allowed = func(): return not _breakthrough_adjusting
	inventory_screen.configure(inventory_catalog, _inventory_ui_config, loadout.board, loadout, player_status)
	inventory_screen.formation_save_callback = _save_loadout
	add_child(inventory_screen)
	inventory_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inventory_screen.close_requested.connect(func(): set_inventory_open(false))
	inventory_screen.book_admission_requested.connect(_admit_book)
	inventory_screen.warehouse_transfer_requested.connect(_transfer_warehouse)
	inventory_screen.warehouse_bulk_transfer_requested.connect(func(id: String, withdraw: bool): _transfer_warehouse(id,"",withdraw,true))
	inventory_screen.warehouse_quantity_transfer_requested.connect(func(id: String, item_id: String, withdraw: bool, quantity: int): _transfer_warehouse(id,item_id,withdraw,false,quantity))
	inventory_screen.warehouse_undo_requested.connect(_undo_warehouse)
	inventory_screen.warehouse_history_provider = func(): return warehouse_transfers.view_history(loadout)
	inventory_screen.visibility_changed.connect(_update_optional_view_visibility)

func _ensure_technique_view() -> void:
	if technique_screen != null:
		technique_screen.refresh_admitted_books()
		return
	var registry := loadout.registry
	technique_screen = preload("res://scripts/map/map_technique_screen.gd").new()
	var technique_memory := preload("res://scripts/map/map_technique_view_memory.gd")
	technique_screen.selected_book_id = technique_memory.read_book(technique_memory.preference_path(inventory_save_path), registry.library)
	technique_screen.bind_learning(loadout,inventory_save_path)
	technique_screen.refresh_admitted_books()
	technique_screen.book_selected.connect(func(book_id: String):
		var slot := technique_memory.preference_path(inventory_save_path)
		if technique_memory.save_book(slot, registry.library, book_id) != OK:
			push_warning("功法浏览记录保存失败，本次选择仍保留，重启后可能无法恢复。"))
	add_child(technique_screen)
	technique_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	technique_screen.close_requested.connect(func(): set_technique_open(false))
	technique_screen.visibility_changed.connect(_update_optional_view_visibility)

func _update_optional_view_visibility() -> void:
	if status_header!=null:
		status_header.settings_button.z_index = 20 if is_world_map_open() else 0
		status_header.set_region_buttons_enabled(not is_inventory_open() and not is_companion_open())
	if is_visible_in_tree() and status_header!=null:
		# Visibility propagates while a map is revealing its children.
		_raise_visible_status_header.call_deferred()
	_sync_shortcut_visibility()
	if loadout != null:
		# Gameplay changes and restored slots have their own commit boundaries.
		if _shortcut_retry_revision >= 0 and (_shortcut_retry_path != inventory_save_path \
				or _shortcut_retry_revision != loadout.revision or _saved_loadout_revision == loadout.revision):
			_clear_shortcut_retry()
		var panels := {
			"map_character": is_character_open(), "map_inventory": is_inventory_open(),
			"map_companions": is_companion_open(),
			"map_techniques": is_technique_open(), "map_tasks": is_task_open(),
			"map_world_map": is_world_map_open(), "map_breakthrough": is_breakthrough_open(),
		}
		var before := loadout.revision
		var edits := 0
		for action: String in panels:
			if panels[action] and loadout.mark_map_shortcut_read(action):
				edits += 1
		if edits > 0 or (_shortcut_retry_revision >= 0 and panels.values().has(true)):
			_save_shortcut_preferences(before, edits)
	if sign_motion != null: sign_motion.set_suspended(is_map_panel_open() or is_world_map_open() or is_save_browser_open() or is_system_menu_open())

func _raise_visible_status_header() -> void:
	if is_visible_in_tree() and is_instance_valid(status_header) and not is_system_menu_open() and not is_save_browser_open() and status_header.get_index()!=get_child_count()-1:
		move_child(status_header,-1)

func is_system_menu_open() -> bool:
	return system_menu_controller!=null and system_menu_controller.is_open()

func is_story_dialogue_open() -> bool:
	if old_lamp_controller!=null and old_lamp_controller.reading(): return true
	if qinglan_departure_controller!=null and is_instance_valid(qinglan_departure_controller.document) and qinglan_departure_controller.document.visible: return true
	return event_state!=null and event_state.phase in ["dialogue","dialogue_paused","illustration"] and is_instance_valid(dialogue) and dialogue.visible

func can_pause_story() -> bool:
	if is_story_dialogue_open(): return true
	# A mandatory claim with a contradictory receipt cannot succeed on retry.
	# Allow loading a backup without treating a normal reward as dismissible.
	if event_state == null or event_state.phase != "reward" or not is_instance_valid(reward_dialog) or not reward_dialog.visible: return false
	if old_lamp_controller != null and old_lamp_controller.owns_dialogue():
		return OldLampQuest.story(loadout).active=="rocks" and loadout.reward_conflicts(OldLampQuest.data.pick)
	if mountain_side_controller != null and mountain_side_controller.owns_dialogue() and mountain_side_controller.current_id in [MountainSideQuests.GRAIN,Ali.ID]:
		return loadout.reward_conflicts(MountainSideQuests.data.quests[mountain_side_controller.current_id].item_reward)
	return false

func _open_system_menu() -> void:
	var op := RuntimeTrace.begin("ui.system_menu", {"open": true})
	_open_system_menu_impl()
	RuntimeTrace.end(op, "", {"visible": is_system_menu_open()})

func _open_system_menu_impl() -> void:
	if system_menu_controller==null:
		system_menu_controller = preload("res://scripts/map/map_system_menu_controller.gd").new()
		system_menu_controller.map = self
		add_child(system_menu_controller)
	system_menu_controller.open()

func is_save_browser_open() -> bool:
	return save_browser_controller!=null and save_browser_controller.is_open()

func _open_save_browser() -> void:
	var op := RuntimeTrace.begin("ui.save_browser", {"open": true})
	_ensure_save_browser_controller().open()
	RuntimeTrace.end(op, "", {"visible": is_save_browser_open()})

func _ensure_save_browser_controller() -> Node:
	if save_browser_controller==null:
		save_browser_controller = preload("res://scripts/map/map_save_browser_controller.gd").new()
		save_browser_controller.map = self
		add_child(save_browser_controller)
	return save_browser_controller

func is_world_map_open() -> bool:
	return world_map != null and world_map.visible

func set_world_map_open(open: bool) -> void:
	var op := RuntimeTrace.begin("ui.world_map", {"open": open})
	_set_world_map_open_impl(open)
	RuntimeTrace.end(op, "", {"visible": is_world_map_open()})

func _set_world_map_open_impl(open: bool) -> void:
	if open and not _shortcut_available("map_world_map"): return
	if open and not _can_open_region_panel(): return
	if is_world_map_open() == open: return
	ItemTooltipHost.for_control(self).dismiss()
	_end_drag()
	_clear_hover()
	if open:
		_present_world_map()
		player.pause()
	else:
		world_map.hide()
		_resume_fullscreen_parent()
	status_header.map_title.visible = not (cultivation_progress_dialog!=null and cultivation_progress_dialog.visible) and bool(definition.get("show_map_title", true))

func _ensure_world_map_view() -> void:
	if world_map == null:
		world_map = preload("res://scripts/map/map_world_map.gd").new()
		add_child(world_map)
		world_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		world_map.visibility_changed.connect(_update_optional_view_visibility)
		world_map.close_requested.connect(set_world_map_open.bind(false))

func _present_world_map() -> void:
	_ensure_world_map_view()
	var cards := {}
	var garden := MountainSideQuests.garden_card(loadout.quests)
	if not garden.is_empty(): cards[MountainSideQuests.GARDEN] = garden
	world_map.present(definition.id, loadout.map_visited, _world_reveal_pending, cards)
	_world_reveal_pending = false
	_refresh_world_quest_markers()

var warehouse_transfers := preload("res://scripts/map/map_warehouse_transfer.gd").new()

func _transfer_warehouse(id: String, item_id: String, withdraw: bool, all_items: bool = false, quantity: int = -1) -> void:
	if not is_inventory_open() or inventory_screen.warehouse_id != id: return
	var before := _warehouse_units()
	var error := warehouse_transfers.transfer(loadout,id,item_id,withdraw,inventory_save_path,all_items,quantity)
	_finish_warehouse_command(error, before)

func _undo_warehouse(operation_id: int) -> void:
	if not is_inventory_open() or inventory_screen.warehouse_id.is_empty(): return
	var before := _warehouse_units()
	var error := warehouse_transfers.revert(loadout,operation_id,inventory_save_path,inventory_screen.warehouse_id)
	_finish_warehouse_command(error, before)

func _warehouse_units() -> int:
	# Each key is one physical unit, including stacks. Undo naturally reverses the sign.
	return loadout.warehouses.get(inventory_screen.warehouse_id, {}).size()

func _finish_warehouse_command(error: String, before: int) -> void:
	if error.is_empty():
		inventory_screen.panel_corners.transferred(_warehouse_units() - before)
		_saved_loadout_revision = loadout.revision
		loadout.interaction.emit("place")
	else:
		var notice := AcceptDialog.new()
		notice.title = "仓库存取"
		notice.dialog_text = error
		add_child(notice)
		notice.confirmed.connect(notice.queue_free)
		notice.canceled.connect(notice.queue_free)
		notice.popup_centered()
	inventory_screen._refresh_warehouse_actions.call_deferred()

func _sync_calendar(animate_signs: bool = true) -> void:
	player_status.food_modifiers = MapFood.modifiers(loadout)
	player_status.cultivation_bonus_percent = loadout.cultivation_bonus_percent()
	player_status.apply_calendar(loadout.calendar)
	var today := WorldCalendar.current_day(loadout.calendar)
	if cultivation_session!=null: cultivation_session.sync_calendar(today)
	for event: Dictionary in event_registry.events.values():
		var managed := false
		var waiting := false
		if event.type == "chest":
			managed = true
			waiting = loadout.has_reward(MapChestRewards.current_event(loadout,event).reward_id)
		elif event.type == "gathering":
			managed = true
			waiting = MapGatheringRewards.depleted(loadout,event)
		elif event.type == "encounter" and event.has("offering"):
			managed = true
			waiting = MapEventRegistry.Offering.passage_open(loadout,event)
		elif event.type == "encounter" and loadout.encounter_cooldowns.has(event.id):
			managed = true
			waiting = today < int(loadout.encounter_cooldowns[event.id])
			if not preload("res://scripts/map/map_encounter_harvest.gd").reward(loadout,event).is_empty(): waiting = false
		if not managed: continue
		var was_waiting := event_state.completed.has(event.id)
		if waiting: event_state.completed[event.id] = true
		else: event_state.completed.erase(event.id)
		if was_waiting != waiting: _on_encounter_changed(event.id, animate_signs)

func is_inventory_open() -> bool:
	return inventory_screen != null and inventory_screen.visible

func is_technique_open() -> bool:
	return technique_screen != null and technique_screen.visible

func is_map_panel_open() -> bool:
	return is_inventory_open() or is_technique_open() or is_character_open() \
		or is_companion_open() or is_task_open() or is_breakthrough_open()

func is_companion_open() -> bool:
	return companion_screen != null and companion_screen.visible

func set_companion_open(open: bool) -> void:
	if is_companion_open() == open: return
	if open:
		if not _shortcut_available("map_companions") or not _can_open_region_panel(): return
		_ensure_companion_view()
	ItemTooltipHost.for_control(self).dismiss()
	companion_screen.visible = open
	status_header.map_title.visible = not open and bool(definition.get("show_map_title",true))
	_end_drag()
	_clear_hover()
	if open: player.pause()
	else: _resume_fullscreen_parent()

func _ensure_companion_view() -> void:
	var human := Ali.Roster.human(loadout.narrative)
	var members := loadout.companion_members()
	var growth: Dictionary = loadout.companion_growth.get(members[0], MapLoadoutState.CompanionGrowth.initial())
	if companion_screen != null:
		if companion_screen.human_form == human and companion_screen.growth == growth: return
		companion_screen.queue_free()
	companion_screen = preload("res://scripts/map/map_companion_screen.gd").new(members[0], loadout.registry, growth, members.size(), human)
	add_child(companion_screen)
	companion_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	companion_screen.visibility_changed.connect(_update_optional_view_visibility)
	companion_screen.close_requested.connect(set_companion_open.bind(false))

func is_character_open() -> bool:
	return character_screen != null and character_screen.visible

func set_character_open(open: bool) -> void:
	var op := RuntimeTrace.begin("ui.character", {"open": open})
	_set_character_open_impl(open)
	RuntimeTrace.end(op, "", {"visible": is_character_open()})

func _set_character_open_impl(open: bool) -> void:
	if is_character_open()==open: return
	if open and not _can_open_region_panel(): return
	if open: _ensure_character_view()
	ItemTooltipHost.for_control(self).dismiss()
	character_screen.visible = open
	status_header.map_title.visible = not open and bool(definition.get("show_map_title",true))
	_end_drag()
	_clear_hover()
	if open: player.pause()
	else: _resume_fullscreen_parent()

func _ensure_character_view() -> void:
	if character_screen!=null: return
	character_screen = preload("res://scripts/map/map_character_screen.gd").new()
	add_child(character_screen)
	character_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	character_screen.bind_state(player_status, loadout)
	character_screen.visibility_changed.connect(_update_optional_view_visibility)
	character_screen.close_requested.connect(set_character_open.bind(false))
	character_screen.techniques_requested.connect(_open_character_techniques)

func _open_character_techniques() -> void:
	if not is_character_open() or not character_screen.can_process(): return
	_switch_fullscreen("map_techniques")
	if is_technique_open(): technique_screen.preview_primary_book()

func is_task_open() -> bool:
	return task_screen != null and task_screen.visible

func is_breakthrough_open() -> bool:
	return breakthrough_screen != null and breakthrough_screen.visible

func set_breakthrough_open(open: bool) -> void:
	var op := RuntimeTrace.begin("ui.breakthrough", {"open": open})
	_set_breakthrough_open_impl(open)
	RuntimeTrace.end(op, "", {"visible": is_breakthrough_open()})

func _set_breakthrough_open_impl(open: bool) -> void:
	if is_changing_realm(): return
	if open and not _shortcut_available("map_breakthrough"): return
	if is_breakthrough_open()==open: return
	if open and not _can_open_region_panel(): return
	if open: _ensure_breakthrough_view()
	else:
		breakthrough_session.set_paused(true)
		if breakthrough_session.phase=="paused" and breakthrough_session.runtime!=null and not breakthrough_session.runtime.error.is_empty(): return
	ItemTooltipHost.for_control(self).dismiss()
	breakthrough_screen.visible = open
	status_header.map_title.visible = not open and bool(definition.get("show_map_title",true))
	_end_drag()
	_clear_hover()
	if open: player.pause()
	else:
		_resume_fullscreen_parent()
		_breakthrough_origin = -1
		if growth_feedback != null and growth_feedback.major:
			growth_feedback.play()
		else:
			_try_rejoice()

func _try_rejoice() -> void:
	if HomecomingQuest.rejoice_available(loadout):
		homecoming_story_controller.try_arrival(travel.current_node_id)

func is_changing_realm() -> bool:
	return growth_feedback != null and growth_feedback.major and growth_feedback.timeline != null

# Keep one voice on the map so the soft tail can outlive the visual.
func play_layer_chime(stream: AudioStream) -> void:
	if not is_visible_in_tree() or not _location_active: return
	if _layer_chime == null:
		_layer_chime = AudioStreamPlayer.new()
		_layer_chime.bus = "Effects"
		add_child(_layer_chime)
	_layer_chime.stream = stream
	_layer_chime.play()

func _stop_layer_chime() -> void:
	if _layer_chime != null: _layer_chime.stop()

func _prepare_growth_feedback(realm: int, layer: int, on_board: bool) -> void:
	_stop_layer_chime()
	if growth_feedback != null: growth_feedback.release()
	if not on_board:
		var body := player.transform * player.offset
		var screen_point := content.position + body * content.scale
		if realm != int(loadout.growth.realm) or not Rect2(Vector2.ZERO,map_viewport.size).grow(-90.0).has_point(screen_point):
			_cancel_recenter()
			content.position = _bounded_position(map_viewport.size * 0.5 - body * content.scale)
	growth_feedback = GrowthFeedback.new()
	add_child(growth_feedback)
	status_header.set_growth_active(true)
	growth_feedback.prepare(self, realm, layer, on_board)
	growth_feedback.completed.connect(_growth_feedback_finished, CONNECT_ONE_SHOT)

func _growth_feedback_finished() -> void:
	var was_realm := growth_feedback.major
	growth_feedback = null
	status_header.set_growth_active(false)
	if was_realm: _try_rejoice()

func present_layer_gain(previous_layer: int, on_board := false) -> void:
	if previous_layer < 1 or int(loadout.growth.layer) <= previous_layer or int(loadout.growth.realm) == 0: return
	if growth_feedback != null and growth_feedback.major: return
	_prepare_growth_feedback(int(loadout.growth.realm), previous_layer, on_board)
	growth_feedback.play()

func _ensure_breakthrough_view() -> void:
	_breakthrough_origin = int(loadout.growth.realm)
	if cultivation_session!=null and cultivation_session.active:
		cultivation_session.set_paused(true,WorldCalendar.current_day(loadout.calendar))
	breakthrough_session.bind_runtime(loadout,player_status,inventory_save_path)
	breakthrough_session.configure(loadout)
	if breakthrough_screen!=null: return
	breakthrough_session.runtime.working_saved.connect(_mark_saved_revision)
	breakthrough_screen = preload("res://scripts/map/map_breakthrough_screen.gd").new()
	add_child(breakthrough_screen)
	breakthrough_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	breakthrough_screen.bind_session(breakthrough_session,loadout)
	breakthrough_screen.bind_feedback_header(status_header)
	breakthrough_screen.change_requested.connect(_open_breakthrough_inventory)
	breakthrough_screen.close_requested.connect(_exit_breakthrough)
	breakthrough_screen.result_confirmed.connect(_finish_breakthrough_result)
	breakthrough_screen.visibility_changed.connect(_update_optional_view_visibility)

func _finish_breakthrough_result() -> void:
	if _breakthrough_result_tween!=null or not is_breakthrough_open() or breakthrough_session.phase not in ["succeeded","failed"]: return
	var succeeded: bool=breakthrough_session.phase=="succeeded"
	var result: Dictionary=breakthrough_session.runtime.result_snapshot()
	var audio: Node=breakthrough_screen.get_node("BreakthroughAudio")
	if succeeded: audio.set_result_transition(true)
	if not breakthrough_session.reset():
		if succeeded: audio.set_result_transition(false)
		breakthrough_screen.result_view.error_label.text=breakthrough_session.runtime.error
		return
	if succeeded:
		breakthrough_screen.present_result("succeeded",result)
		map_viewport.modulate.a=0.0
		_breakthrough_result_tween=create_tween().set_ignore_time_scale(true).set_parallel(true)
		_breakthrough_result_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_breakthrough_result_tween.tween_property(breakthrough_screen,"modulate:a",0.0,1.0)
		_breakthrough_result_tween.tween_property(map_viewport,"modulate:a",1.0,1.0)
		_breakthrough_result_tween.finished.connect(func():
			_breakthrough_result_tween=null
			set_breakthrough_open(false)
			breakthrough_screen.modulate.a=1.0
			audio.set_result_transition(false))
		return
	set_breakthrough_open(false)

func _exit_breakthrough() -> void:
	if is_instance_valid(breakthrough_exit_dialog) and breakthrough_exit_dialog.visible: return
	if breakthrough_exit_dialog==null:
		breakthrough_exit_dialog=MapExitDialog.new()
		breakthrough_exit_dialog.name="BreakthroughExitConfirmation"
		breakthrough_exit_dialog.z_index=100
		add_child(breakthrough_exit_dialog)
		breakthrough_exit_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		breakthrough_exit_dialog.cancelled.connect(breakthrough_exit_dialog.hide)
		breakthrough_exit_dialog.confirmed.connect(_confirm_breakthrough_exit)
	ItemTooltipHost.for_control(self).dismiss()
	breakthrough_screen.stage.get_node("GainFeedback").clear()
	breakthrough_exit_dialog.present_confirmation("确定退出突破流程吗？","注意：退出后不保留当前进度。")

func _confirm_breakthrough_exit() -> void:
	if not is_instance_valid(breakthrough_exit_dialog) or not breakthrough_exit_dialog.visible: return
	if not breakthrough_session.reset():
		breakthrough_exit_dialog.error_label.text = breakthrough_session.runtime.error
		return
	breakthrough_exit_dialog.hide()
	set_breakthrough_open(false)

func _open_breakthrough_inventory() -> void:
	if not is_breakthrough_open() or not breakthrough_session.can_adjust(): return
	breakthrough_session.set_paused(true)
	if not breakthrough_session.can_adjust() or (breakthrough_session.phase=="paused" and breakthrough_session.runtime!=null and not breakthrough_session.runtime.error.is_empty()): return
	_breakthrough_adjusting = true
	breakthrough_screen.get_node("BreakthroughAudio").set_adjusting(true)
	breakthrough_screen.hide()
	_ensure_inventory_view()
	inventory_screen.set_warehouse()
	inventory_screen.show()
	status_header.map_title.hide()
	player.pause()
	_end_drag()
	_clear_hover()

func _return_from_breakthrough_inventory() -> void:
	_breakthrough_adjusting = false
	breakthrough_screen.show()
	breakthrough_screen.get_node("BreakthroughAudio").set_adjusting(false)
	breakthrough_screen.refresh()
	status_header.map_title.hide()
	player.pause()
	_end_drag()
	_clear_hover()

func set_task_open(open: bool) -> void:
	var op := RuntimeTrace.begin("ui.task", {"open": open})
	_set_task_open_impl(open)
	RuntimeTrace.end(op, "", {"visible": is_task_open()})

func _set_task_open_impl(open: bool) -> void:
	if open and not _shortcut_available("map_tasks"): return
	if is_task_open()==open: return
	if open and not _can_open_region_panel(): return
	if open: _ensure_task_view()
	ItemTooltipHost.for_control(self).dismiss()
	task_screen.visible = open
	status_header.map_title.visible = not open and bool(definition.get("show_map_title",true))
	_end_drag()
	_clear_hover()
	if open: player.pause()
	else: _resume_fullscreen_parent()

func _ensure_task_view() -> void:
	if task_screen==null:
		task_screen = preload("res://scripts/map/map_task_screen.gd").new()
		task_screen.close_requested.connect(func(): set_task_open(false))
		add_child(task_screen)
		task_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		task_screen.bind_header(status_header)
		task_screen.bind_loadout(loadout)
		task_screen.bind_memory(inventory_save_path)
		task_screen.detail_body.map_targets_checker = quest_tracker_controller.has_targets
		task_screen.detail_body.track_requested.connect(quest_tracker_controller.toggle_task)
		task_screen.detail_body.map_requested.connect(quest_tracker_controller.locate_selected)
		task_screen.visibility_changed.connect(_update_optional_view_visibility)

func _admit_book(book_id: String) -> void:
	if not is_inventory_open() or not inventory_screen.is_admission_open(): return
	var dialog = inventory_screen.admission_dialog
	if dialog.book_id != book_id: return
	var origin: Vector2 = inventory_screen.book_origin(book_id)
	var error := MapLoadoutStore.admit_book(loadout, book_id, inventory_save_path)
	if error.is_empty():
		dialog.hide()
		preload("res://scripts/presentation/cultivation_feedback/insight.gd").new().admitted(inventory_screen, loadout.registry.library.books[book_id], origin)
	else:
		dialog.panel.error_label.text = error
		dialog.panel.error_label.show()
		dialog.set_enabled(loadout.book_admission_error(book_id).is_empty())

func _open_book_details(book_id: String) -> void:
	if is_inventory_open() and inventory_screen.is_admission_open(): return
	if not _shortcut_available("map_techniques"): return
	if _breakthrough_adjusting: return
	if is_character_open() or is_companion_open() or is_task_open() or is_breakthrough_open(): return
	if not is_visible_in_tree() or not loadout.registry.library.books.has(book_id) or not loadout.knowledge.is_admitted(book_id): return
	if is_inventory_open():
		if not _prepare_inventory_close(): return
		if not inventory_screen.warehouse_id.is_empty(): _close_home_warehouse()
		else: inventory_screen.hide()
	elif event_state != null and event_state.is_active(): return
	_ensure_technique_view()
	technique_screen.show()
	technique_screen.focus_book(book_id)
	status_header.map_title.hide()
	player.pause()
	_end_drag()
	_clear_hover()

func set_technique_open(open: bool) -> void:
	var op := RuntimeTrace.begin("ui.technique", {"open": open})
	_set_technique_open_impl(open)
	RuntimeTrace.end(op, "", {"visible": is_technique_open()})

func _set_technique_open_impl(open: bool) -> void:
	if open and not _shortcut_available("map_techniques"): return
	if open and not _can_open_region_panel(): return
	if is_technique_open() == open: return
	if open: _ensure_technique_view()
	ItemTooltipHost.for_control(self).dismiss()
	technique_screen.visible = open
	status_header.map_title.visible = not open and bool(definition.get("show_map_title", true))
	_end_drag()
	_clear_hover()
	if open: player.pause()
	else:
		if _cultivation_adjusting:
			_cultivation_adjusting = false
			if cultivation_session != null: cultivation_session.suspend("inventory", false, WorldCalendar.current_day(loadout.calendar))
			cultivation_progress_dialog.show()
			status_header.map_title.hide()
			return
		player.play()

func _prepare_inventory_close() -> bool:
	inventory_screen.close_board_change_dialog()
	inventory_screen.close_formation_dialog()
	inventory_screen.cancel_item_drag()
	# Never flush a pending bag read marker into a different working file.
	var path_changed := _shortcut_retry_revision >= 0 and _shortcut_retry_path != inventory_save_path
	var save_error := "存档位置已变更，未保存行囊。" if path_changed else _save_loadout()
	if save_error.is_empty(): return true
	if _only_shortcuts_dirty(loadout.revision) and not _breakthrough_adjusting \
			and breakthrough_session.phase not in ["running", "paused"]:
		status_header.show_save_notice(SHORTCUT_SAVE_WARNING, true)
		return true
	var notice := AcceptDialog.new()
	notice.dialog_text = save_error
	add_child(notice)
	notice.confirmed.connect(notice.queue_free)
	notice.canceled.connect(notice.queue_free)
	notice.popup_centered()
	return false

func _handle_fullscreen_switch(event: InputEventKey) -> bool:
	for action in ["map_inventory","map_techniques","map_tasks","map_breakthrough","map_world_map","map_character"]:
		if event.is_action_pressed(action, false, true): return _switch_fullscreen(action)
	return false

func _switch_fullscreen(target: String) -> bool:
	if not is_visible_in_tree() or player==null or loadout==null or not startup_error.is_empty() or MapPresentation.transitioning: return false
	if is_save_browser_open() or is_system_menu_open() or is_exit_open(): return false
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	var current := ""
	if is_inventory_open(): current = "map_inventory"
	elif is_technique_open(): current = "map_techniques"
	elif is_character_open(): current = "map_character"
	elif is_companion_open(): current = "map_companions"
	elif is_task_open(): current = "map_tasks"
	elif is_breakthrough_open(): current = "map_breakthrough"
	elif is_world_map_open(): current = "map_world_map"
	if current.is_empty(): return false
	# Closing the current panel remains available after a promotion hides its shortcut.
	var warehouse := is_inventory_open() and not inventory_screen.warehouse_id.is_empty()
	if target==current and not (warehouse and target=="map_inventory"): return false
	if not _shortcut_available(target): return true
	if _breakthrough_adjusting:
		if target=="map_inventory": return false
		if target=="map_breakthrough": set_inventory_open(false)
		return true
	if is_breakthrough_open() and target!=current and breakthrough_session.phase!="ready":
		if target=="map_inventory":
			_open_breakthrough_inventory()
			return true
		return true
	if event_state!=null and event_state.is_active() and not warehouse and not _cultivation_adjusting: return false
	if is_inventory_open():
		if not _prepare_inventory_close(): return true
		if warehouse: _close_home_warehouse()
		else: inventory_screen.hide()
	if is_technique_open(): technique_screen.hide()
	if is_character_open(): character_screen.hide()
	if is_companion_open(): companion_screen.hide()
	if is_task_open(): task_screen.hide()
	if is_breakthrough_open(): breakthrough_screen.hide()
	if is_world_map_open(): world_map.hide()
	match target:
		"map_character":
			_ensure_character_view()
			character_screen.show()
		"map_companions":
			_ensure_companion_view()
			companion_screen.show()
		"map_techniques":
			_ensure_technique_view()
			technique_screen.show()
		"map_inventory":
			_ensure_inventory_view()
			inventory_screen.set_warehouse()
			inventory_screen.show()
		"map_tasks":
			_ensure_task_view()
			task_screen.show()
		"map_breakthrough":
			_ensure_breakthrough_view()
			breakthrough_screen.show()
		"map_world_map":
			_present_world_map()
	ItemTooltipHost.for_control(self).dismiss()
	status_header.map_title.visible = target=="map_world_map" and bool(definition.get("show_map_title",true))
	player.pause()
	_end_drag()
	_clear_hover()
	return true

func is_exit_open() -> bool:
	return exit_dialog != null and exit_dialog.visible

func set_inventory_open(open: bool) -> void:
	var op := RuntimeTrace.begin("ui.inventory", {"open": open})
	_set_inventory_open_impl(open)
	RuntimeTrace.end(op, "", {"visible": is_inventory_open()})

func _set_inventory_open_impl(open: bool) -> void:
	if open and not _can_open_region_panel(): return
	if not open and is_inventory_open() and not inventory_screen.warehouse_id.is_empty():
		_close_home_warehouse()
		return
	if is_world_map_open() or is_technique_open() or is_character_open() or is_companion_open() or is_task_open() or is_breakthrough_open() or is_exit_open():
		return
	if is_inventory_open() == open:
		return
	if open: _ensure_inventory_view()
	if not open and not _prepare_inventory_close(): return
	inventory_screen.visible = open
	status_header.map_title.visible = not open and bool(definition.get("show_map_title", true))
	_end_drag()
	_clear_hover()
	if open:
		player.pause()
	else:
		if _breakthrough_adjusting:
			_return_from_breakthrough_inventory()
			return
		if _cultivation_adjusting:
			_cultivation_adjusting=false
			if cultivation_session!=null: cultivation_session.suspend("inventory",false,WorldCalendar.current_day(loadout.calendar))
			cultivation_progress_dialog.show()
			status_header.map_title.hide()
			return
		player.play()

func _mark_saved_revision(path: String, saved_revision: int) -> void:
	if path == inventory_save_path and saved_revision == loadout.revision:
		_saved_loadout_revision = saved_revision

func _save_loadout(force_write := false) -> String:
	if Engine.is_editor_hint() or not _location_active or not startup_error.is_empty() or loadout == null:
		return ""
	# Scene exit/save boundaries must include the fractional breakthrough tail.
	if breakthrough_session.runtime!=null and breakthrough_session.phase in ["running","paused"]:
		breakthrough_session.set_paused(true)
		if not breakthrough_session.runtime.error.is_empty(): return breakthrough_session.runtime.error
	if not force_write and _saved_loadout_revision == loadout.revision: return ""
	var error := MapLoadoutStore.save(loadout, inventory_save_path)
	if error.is_empty():
		_saved_loadout_revision = loadout.revision
		_clear_shortcut_retry()
	return error

func _exit_tree() -> void:
	var error := _save_loadout()
	if not error.is_empty():
		push_error(error)

func _sync_currency() -> void:
	if player_status.spirit_stones != loadout.spirit_stones:
		player_status.spirit_stones = loadout.spirit_stones
		player_status.changed.emit()

func _sync_player_name() -> void:
	player_status.apply_identity(loadout.narrative)
	if shortcut_bar != null:
		shortcut_bar.player_gender = player_status.gender
	if is_instance_valid(player):
		var error := player.apply_appearance(player_status.gender, int(player_status.growth.get("realm", 0)) + 1)
		if not error.is_empty():
			startup_error = error
			push_error(error)
		# Hold the former appearance through the result page and the one-second return.
		# The actual realm and rewards have already been committed by the run.
		if is_breakthrough_open() and _breakthrough_origin >= 0 and int(loadout.growth.realm) > _breakthrough_origin \
				and loadout.growth.get("breakthrough_attempt", {}).get("phase", "") == "succeeded" \
				and (growth_feedback == null or not growth_feedback.major):
			_prepare_growth_feedback(_breakthrough_origin, 1 if _breakthrough_origin == 0 else 10, false)

func _set_location_names(enabled: bool) -> void:
	if enabled == showing_location_names: return
	showing_location_names = enabled
	for point: MapRoutePoint in content.get_node("Points").get_children():
		point.show_location_name(enabled)
	if enabled and sign_tooltip != null: sign_tooltip.dismiss()

func _input(event: InputEvent) -> void:
	if is_changing_realm() or (event_state!=null and event_state.phase in ["overnight","spring_view"]):
		get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event is InputEventKey and (event.keycode == KEY_ALT or event.physical_keycode == KEY_ALT):
		if not event.echo:
			_set_location_names(event.pressed and is_visible_in_tree() and is_instance_valid(player) and _cursor_map_available() and not MapPresentation.transitioning)
		return
	if is_system_menu_open() and is_instance_valid(system_menu_controller.help_manual): return
	if not Engine.is_editor_hint() and is_save_browser_open():
		if event is InputEventKey:
			if event.is_action_pressed("ui_cancel") and not event.echo: save_browser_controller.close()
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and is_system_menu_open():
		if is_instance_valid(system_menu_controller.settings): return
		if event is InputEventKey:
			if event.is_action_pressed("ui_cancel") and not event.echo: system_menu_controller.close()
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and is_inventory_open() and inventory_screen.is_item_document_open():
		if event is InputEventKey:
			if event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.is_action_pressed("map_inventory", false, true)): inventory_screen.item_document.hide()
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and is_inventory_open() and inventory_screen.is_admission_open():
		if event is InputEventKey:
			if event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.is_action_pressed("map_inventory", false, true)): inventory_screen.admission_dialog.hide()
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event is InputEventKey and is_inventory_open() and inventory_screen.is_formation_dialog_open():
		# Keep native editing/navigation, but never switch the underlying fullscreen panel.
		if event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or (event.is_action_pressed("map_inventory", false, true) and not get_viewport().gui_get_focus_owner() is LineEdit)):
			inventory_screen.close_formation_dialog()
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event is InputEventKey and event.is_action("ui_cancel") and can_pause_story():
		if event.pressed and not event.echo:
			# Only an explicit choice at the street board uses Escape to defer.
			if event.keycode == KEY_ESCAPE and river_bounty_controller != null and river_bounty_controller.has_street_choice():
				river_bounty_controller.handle_choice_input(event)
			else:
				_open_system_menu()
		get_viewport().set_input_as_handled()
		return
	if event_state != null and event_state.phase == "achievement_panel":
		var close_key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
		var close_mouse: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and not achievement_panel.contains_frame_point(event.position)
		if close_key or close_mouse:
			_close_achievement_panel()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if event_state != null and event_state.phase == "service_panel":
		if mutual_aid_controller != null and mutual_aid_controller.is_receipt_open():
			var dismiss_key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
			var dismiss_mouse: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and not preload("res://scripts/map/map_large_dialog.gd").frame_contains(mutual_aid_controller.receipt, event.position)
			if dismiss_key or dismiss_mouse:
				mutual_aid_controller.dismiss_receipt()
				get_viewport().set_input_as_handled()
			elif event is InputEventKey or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT):
				get_viewport().set_input_as_handled()
			return
		var close_key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
		var close_mouse: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and not service_panel.contains_frame_point(event.position)
		if close_key or close_mouse:
			_close_service_panel()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if event_state != null and event_state.phase == "location_view":
		var close_key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
		var close_mouse: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
		if close_key or close_mouse:
			if location_view == null or not location_view.dismiss_detail():
				_close_location_view()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if ChoiceStyle.handle_pair_input(offering_choices,event,_answer_offering): return
	if homecoming_story_controller!=null and homecoming_story_controller.handle_reply_input(event): return
	if qinglan_departure_controller!=null and qinglan_departure_controller.handle_reply_input(event): return
	if mountain_side_controller!=null and mountain_side_controller.handle_choice_input(event): return
	if deer_rest_controller!=null and deer_rest_controller.handle_choice_input(event): return
	if old_lamp_controller!=null and old_lamp_controller.handle_document_input(event): return
	if qinglan_departure_controller!=null and qinglan_departure_controller.handle_choice_input(event): return
	if river_bounty_controller!=null and river_bounty_controller.handle_choice_input(event): return
	if old_bench_story_controller!=null and old_bench_story_controller.handle_choice_input(event): return
	if fishing_net_story_controller!=null and fishing_net_story_controller.handle_recovery_input(event): return
	if _breakthrough_result_tween!=null:
		get_viewport().set_input_as_handled()
		return
	if is_breakthrough_open() and breakthrough_screen.handle_completion_illustration_input(event): return
	if river_story_controller!=null and river_story_controller.handle_notice_input(event): return
	if is_instance_valid(breakthrough_exit_dialog) and breakthrough_exit_dialog.handle_confirmation_input(event): return
	if is_instance_valid(reward_dialog) and reward_dialog.visible and (reward_dialog.close_as_accept or reward_dialog.close_as_cancel):
		var close_key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE
		var close_mouse: bool = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and not preload("res://scripts/map/map_large_dialog.gd").frame_contains(reward_dialog,event.position)
		if close_key or close_mouse:
			reward_dialog.request_close()
			get_viewport().set_input_as_handled()
			return
	if not Engine.is_editor_hint() and event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("map_task_tracker", false, true):
		if quest_tracker_controller!=null and quest_tracker_controller.can_toggle():
			quest_tracker_controller.toggle_shown()
			get_viewport().set_input_as_handled()
			return
	if not Engine.is_editor_hint() and is_breakthrough_open() and event is InputEventKey and event.pressed and not event.echo and (event.keycode==KEY_SPACE or event.physical_keycode==KEY_SPACE):
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit: return
		breakthrough_session.activate_primary()
		get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event is InputEventKey and event.pressed and not event.echo:
		if _handle_fullscreen_switch(event):
			get_viewport().set_input_as_handled()
			return
	if not Engine.is_editor_hint() and is_companion_open():
		if event is InputEventKey:
			if event.is_action_pressed("ui_cancel") and not event.echo:
				set_companion_open(false)
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and is_character_open():
		if event is InputEventKey:
			if event.pressed and not event.echo and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("map_character", false, true)):
				set_character_open(false)
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("map_character", false, true):
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit: return
		set_character_open(true)
		if is_character_open():
			get_viewport().set_input_as_handled()
			return
	if not Engine.is_editor_hint() and is_breakthrough_open():
		if event is InputEventKey:
			if event.pressed and not event.echo and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("map_breakthrough", false, true)):
				set_breakthrough_open(false)
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("map_breakthrough", false, true):
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit: return
		set_breakthrough_open(true)
		if is_breakthrough_open():
			get_viewport().set_input_as_handled()
			return
	if not Engine.is_editor_hint() and is_task_open():
		if event is InputEventKey:
			if event.pressed and not event.echo and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("map_tasks", false, true)):
				set_task_open(false)
			else:
				task_screen.navigate(event)
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			task_screen.pick_column(event.position)
		return
	if not Engine.is_editor_hint() and event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("map_tasks", false, true):
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit: return
		# Let other contexts use their own binding when task opening is blocked.
		set_task_open(true)
		if is_task_open():
			get_viewport().set_input_as_handled()
			return
	if not Engine.is_editor_hint() and is_world_map_open():
		if event is InputEventKey:
			if event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.is_action_pressed("map_world_map", false, true)):
				set_world_map_open(false)
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("map_world_map", false, true) and not (event_state!=null and event_state.is_active()):
		if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit: return
		set_world_map_open(true)
		if is_world_map_open():
			get_viewport().set_input_as_handled()
			return
	if not Engine.is_editor_hint() and event_state != null and event_state.phase == "gathering_animation":
		# The short committed action cannot be skipped or submit another gather.
		if event is InputEventKey or event is InputEventMouse:
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and is_technique_open():
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ESCAPE or event.is_action_pressed("map_techniques", false, true):
				set_technique_open(false)
			else:
				# Let the focused rank button receive native activation/navigation.
				# The early return below still prevents map movement shortcuts.
				var focus := get_viewport().gui_get_focus_owner()
				if focus != null and technique_screen.progress_art.rank_selection.is_ancestor_of(focus):
					for action in ["ui_accept", "ui_focus_next", "ui_focus_prev", "ui_left", "ui_right", "ui_up", "ui_down"]:
						if event.is_action(action): return
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event_state != null and event_state.phase == "inn":
		if inn_dialog.mode=="food":
			if inn_dialog.food_view.handle_modal_input(event): return
			if inn_dialog.food_view.handle_quick_purchase_input(event): return
		if inn_dialog.handle_continue_input(event):
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed and not inn_dialog.contains_frame_point(event.position): _close_inn()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey:
			if event.pressed and not event.echo and event.keycode == KEY_ESCAPE: _close_inn()
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event_state != null and event_state.phase == "clinic":
		if clinic_dialog.handle_continue_input(event):
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed and not clinic_dialog.contains_frame_point(event.position): _close_clinic()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey:
			if event.pressed and not event.echo and event.keycode == KEY_ESCAPE: _close_clinic()
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event_state != null and event_state.phase == "shop":
		if shop_dialog.handle_modal_input(event):
			return
		# Let the focused quantity editor receive native typing and submission;
		# this early return still prevents map shortcuts behind the shop.
		if event is InputEventKey and event.keycode != KEY_ESCAPE and shop_dialog.crafting and not shop_dialog.busy:
			var panel: Control = shop_dialog.crafting_panel
			if panel.batch_quantity.visible and panel.batch_quantity.get_line_edit().has_focus(): return
		if shop_dialog.handle_quick_purchase_input(event): return
		if shop_dialog.conversing and shop_dialog.conversation_view.handle_continue_input(event):
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed and not shop_dialog.contains_frame_point(event.position): _close_shop()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey:
			if event.pressed and not event.echo and event.keycode == KEY_ESCAPE: _close_shop()
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and is_inventory_open() and not inventory_screen.warehouse_id.is_empty():
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or (event.is_action_pressed("map_inventory", false, true) and not get_viewport().gui_get_focus_owner() is LineEdit)):
			_close_home_warehouse()
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event_state != null and event_state.phase == "cultivation":
		if _cultivation_adjusting:
			if event is InputEventKey and event.pressed and not event.echo:
				if event.keycode==KEY_ESCAPE or (event.is_action_pressed("map_inventory", false, true) and not get_viewport().gui_get_focus_owner() is LineEdit):
					if inventory_screen.is_board_change_dialog_open(): inventory_screen.close_board_change_dialog()
					elif inventory_screen.is_formation_dialog_open(): inventory_screen.close_formation_dialog()
					else: set_inventory_open(false)
					get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.keycode == KEY_ESCAPE and event.echo:
			get_viewport().set_input_as_handled()
			return
		if cultivation_progress_dialog.technique_choice.visible:
			if (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.keycode==KEY_ESCAPE):
				if event.pressed and (event is InputEventKey or not preload("res://scripts/map/map_large_dialog.gd").frame_contains(cultivation_progress_dialog.technique_choice,event.position)): cultivation_progress_dialog.technique_choice.close()
				get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			var view: Control = cultivation_progress_dialog if cultivation_progress_dialog.visible else cultivation_dialog
			if event.pressed and not view.contains_frame_point(event.position): _close_cultivation()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey:
			if event.pressed and event.keycode == KEY_ESCAPE: _close_cultivation()
			get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event_state != null and event_state.phase == "rest" and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if rest_dialog.food_choice.visible:
			if event.pressed and not preload("res://scripts/map/map_large_dialog.gd").frame_contains(rest_dialog.food_choice, event.position): rest_dialog.food_choice.close()
		elif event.pressed and not rest_dialog.contains_frame_point(event.position):
			_cancel_rest()
		get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event_state != null and event_state.phase == "chest_reward" and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and not preload("res://scripts/map/map_large_dialog.gd").frame_contains(reward_dialog, event.position): _accept_reward()
		get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event_state != null and event_state.phase in ["chest_observation", "chest"] and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		var view: Control = chest_observation_dialog if chest_observation_dialog.visible else chest_dialog
		if event.pressed and not view.contains_frame_point(event.position): _cancel_chest()
		get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and is_exit_open() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and not preload("res://scripts/map/map_large_dialog.gd").frame_contains(exit_dialog,event.position):
			_cancel_exit()
		get_viewport().set_input_as_handled()
		return
	if not Engine.is_editor_hint() and event_state != null and event_state.phase == "encounter" and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and encounter_dialog != null and encounter_dialog.visible and not encounter_dialog.contains_frame_point(event.position): _retreat_encounter()
		get_viewport().set_input_as_handled()
		return
	if Engine.is_editor_hint() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var quick_save := event.is_action_pressed("map_quick_save", false, true)
	if (quick_save or event.is_action_pressed("map_quick_load", false, true)) and can_save_timed_checkpoint():
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit: return
		get_viewport().set_input_as_handled()
		if quick_save:
			var error := Checkpoints.quick_save_now(loadout, inventory_save_path)
			if status_header != null:
				status_header.show_save_notice("已保存至 01 快速档" if error.is_empty() else error, not error.is_empty())
		else:
			_ensure_save_browser_controller().quick_load()
		return
	if is_exit_open():
		if event.keycode == KEY_ESCAPE:
			_cancel_exit()
		get_viewport().set_input_as_handled()
		return
	if event_state != null and event_state.is_active():
		if event_state.phase == "chest_reward":
			if event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE]: _accept_reward()
			get_viewport().set_input_as_handled()
			return
		if event_state.phase == "gathering":
			if event.keycode == KEY_ESCAPE: _cancel_gathering()
			get_viewport().set_input_as_handled()
			return
		if event_state.phase == "gathering_reward":
			if event.keycode == KEY_ESCAPE: _cancel_gathering()
			elif event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _accept_gathering()
			get_viewport().set_input_as_handled()
			return
		if event_state.phase == "rest":
			if event.keycode == KEY_ESCAPE: _cancel_rest()
			get_viewport().set_input_as_handled()
			return
		if event_state.phase in ["chest_observation", "chest"]:
			if event.keycode == KEY_ESCAPE: _cancel_chest()
			get_viewport().set_input_as_handled()
			return
		if event_state.phase == "encounter":
			if event.keycode == KEY_ESCAPE:
				_retreat_encounter()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("dialogue_continue", false, true) and dialogue != null and dialogue.visible:
			dialogue.request_advance()
			get_viewport().set_input_as_handled()
		return
	if is_inventory_open() and inventory_screen.is_board_change_dialog_open():
		if event.keycode == KEY_ESCAPE or event.is_action_pressed("map_inventory", false, true):
			inventory_screen.close_board_change_dialog()
		get_viewport().set_input_as_handled()
		return
	if is_inventory_open() and event.keycode == KEY_ESCAPE:
		set_inventory_open(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map_inventory", false, true):
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit: return
		if not is_inventory_open() and not _can_open_region_panel(): return
		set_inventory_open(not is_inventory_open())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map_techniques", false, true) and not is_inventory_open():
		if not _shortcut_available("map_techniques") or not _can_open_region_panel(): return
		set_technique_open(true)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE:
		_open_system_menu()
		get_viewport().set_input_as_handled()

func _setup_events() -> void:
	var files: Variant = definition.get("event_files", [])
	if not files is Array:
		startup_error = "地图事件文件列表无效。"
		push_error(startup_error)
		return
	event_registry = MapEventRegistry.new()
	startup_error = event_registry.load_files(files, travel.node_positions.keys())
	var story: GDScript
	match definition.id:
		"base.map.quyu.diecuifeng": story = DeerRestQuest
		Ali.MAP: story = Ali
		"base.map.quyu.qinglanzong": story = QinglanDepartureQuest
		"base.map.quyu.qingshihewan": story = MerchantRoadQuest
	if startup_error.is_empty() and story != null:
		startup_error = story.battle_error()
		if startup_error.is_empty() and story == MerchantRoadQuest:
			startup_error = MerchantRoadQuest.road_link_error(event_registry.events)
		if startup_error.is_empty():
			var battle: Dictionary = story.data.battle
			if event_registry.events.has(battle.id) or not travel.node_positions.has(battle.point_id):
				startup_error = "剧情战斗事件重复或节点不存在。"
			else:
				event_registry.events[battle.id] = battle.duplicate(true)
	if not startup_error.is_empty():
		push_error(startup_error)
		return
	dialogue = MapDialogue.new()
	startup_error = dialogue.prepare(event_registry)
	if startup_error.is_empty() and not event_registry.guarded_points.is_empty():
		var offers := MapEventRegistry.new()
		for id: String in event_registry.guarded_points.values():
			var guard: Dictionary = event_registry.events[id]
			if not travel.adjacency[guard.point_id].any(func(edge): return edge.to==guard.offering.guarded_point):
				startup_error = "守路遭遇与入口节点不相邻。"
				break
			offers.events[id] = MapEventRegistry.Offering.dialogue(guard)
		if startup_error.is_empty(): startup_error = dialogue.prepare(offers)
	if not startup_error.is_empty():
		push_error(startup_error)
		dialogue.free()
		dialogue = null
		return
	if transfer_snapshot.is_empty():
		event_state = MapEventState.new(event_registry)
	else:
		# Refreshing destination cooldowns during preparation must not change
		# the source's session records if the arrival commit later fails.
		event_state = MapEventState.new(event_registry, MapEventState.session_completed.duplicate(true), MapEventState.session_encounters.duplicate(true))
	event_state.encounter_changed.connect(_on_encounter_changed)
	add_child(dialogue)
	dialogue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialogue.advance_requested.connect(_advance_dialogue)
	dialogue.visibility_changed.connect(_update_optional_view_visibility)
	_chest_rng.randomize()
	_gathering_rng.randomize()
	if not defer_optional_views: _ensure_event_views()
	startup_error = _configure_exits(definition.get("exits", []))
	if not startup_error.is_empty():
		push_error(startup_error)
		return
	if not exits_by_point.is_empty():
		exit_dialog = TravelDialog.new()
		add_child(exit_dialog)
		exit_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		exit_dialog.cancelled.connect(_cancel_exit)
		exit_dialog.confirmed.connect(_confirm_exit)
	travel.node_arrived.connect(_on_node_arrived)
	if definition.has("sign_motion"):
		sign_motion = MapSignMotion.new()
		add_child(sign_motion)
		startup_error = sign_motion.configure(content.get_node("Points"), map_viewport, definition.sign_motion)
		if not startup_error.is_empty():
			push_error(startup_error)
			return
		sign_tooltip = preload("res://scripts/map/map_sign_tooltip.gd").new()
		sign_tooltip.map = self
		add_child(sign_tooltip)
	_sync_completed_signs()

func _ensure_event_views() -> void:
	if reward_dialog != null: return
	reward_dialog = MapRewardDialog.new()
	reward_dialog.use_small_reward_art(MapExitDialog.DESIGN_SIZE.y)
	add_child(reward_dialog)
	reward_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reward_dialog.accept_requested.connect(_accept_reward)
	reward_dialog.cancel_requested.connect(_cancel_harvest_reward)
	chest_dialog = load("res://scripts/map/map_chest_dialog.gd").new()
	add_child(chest_dialog)
	chest_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chest_dialog.accept_requested.connect(_accept_chest)
	chest_dialog.cancelled.connect(_cancel_chest)
	chest_observation_dialog = load("res://scripts/map/map_chest_observation_dialog.gd").new()
	add_child(chest_observation_dialog)
	chest_observation_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chest_observation_dialog.open_requested.connect(_open_chest)
	chest_observation_dialog.cancelled.connect(_cancel_chest)
	gathering_dialog = MapGatheringDialog.new()
	add_child(gathering_dialog)
	gathering_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gathering_dialog.gathering_requested.connect(_begin_gathering)
	gathering_dialog.cancelled.connect(_cancel_gathering)
	gathering_result = load("res://scripts/map/map_gathering_result_dialog.gd").new()
	add_child(gathering_result)
	gathering_result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gathering_result.accept_requested.connect(_accept_gathering)
	gathering_result.cancelled.connect(_cancel_gathering)
	gathering_animation = MapGatheringAnimation.new()
	add_child(gathering_animation)
	gathering_animation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gathering_animation.finished.connect(_finish_gathering_animation)
	rest_dialog = MapRestDialog.new()
	add_child(rest_dialog)
	rest_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rest_dialog.rest_requested.connect(_confirm_rest)
	rest_dialog.warehouse_requested.connect(_open_home_warehouse)
	rest_dialog.cancelled.connect(_cancel_rest)
	cultivation_dialog=MapCultivationDialog.new()
	add_child(cultivation_dialog)
	cultivation_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cultivation_dialog.cancelled.connect(_close_cultivation)
	cultivation_dialog.cultivation_requested.connect(_request_cultivation)
	cultivation_progress_dialog=MapCultivationProgressDialog.new()
	add_child(cultivation_progress_dialog)
	cultivation_progress_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cultivation_progress_dialog.ended.connect(_close_cultivation)
	cultivation_progress_dialog.pause_requested.connect(_toggle_cultivation_pause)
	cultivation_progress_dialog.board_requested.connect(_open_cultivation_inventory)
	cultivation_progress_dialog.technique_requested.connect(_open_cultivation_techniques)
	cultivation_progress_dialog.technique_choice.technique_chosen.connect(func(id: String):
		if cultivation_session!=null: cultivation_session.choose_technique(id)
	)
	cultivation_progress_dialog.technique_choice.books_chosen.connect(_confirm_cultivation_books)
	cultivation_progress_dialog.technique_choice.closed.connect(func():
		if cultivation_session!=null: cultivation_session.suspend("choice",false,WorldCalendar.current_day(loadout.calendar))
	)
	shop_dialog = MapShopDialog.new()
	add_child(shop_dialog)
	shop_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shop_dialog.cancelled.connect(_close_shop)
	shop_dialog.purchase_requested.connect(_purchase_shop_item)
	shop_dialog.crafting_panel.enhancement_requested.connect(_enhance_shop_item)
	shop_dialog.alchemy_panel.craft_requested.connect(_craft_alchemy)
	shop_dialog.sale_requested.connect(_sell_shop_item)
	shop_dialog.dialogue_requested.connect(_shop_dialogue_command)
	shop_dialog.benefit_tooltip_shown.connect(_shop_benefit_tooltip_shown)
	clinic_dialog = MapClinicDialog.new(MountainSideQuests.clinic_topic if definition.id==RiverQuest.TOWN else Callable())
	add_child(clinic_dialog)
	clinic_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clinic_dialog.cancelled.connect(_close_clinic)
	clinic_dialog.dialogue_requested.connect(_clinic_dialogue_command)
	clinic_dialog.treatment_requested.connect(_confirm_clinic_treatment)
	clinic_dialog.herb_quest_requested.connect(_begin_herb_delivery)
	inn_dialog = MapInnDialog.new()
	add_child(inn_dialog)
	inn_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inn_dialog.cancelled.connect(_close_inn)
	inn_dialog.dialogue_requested.connect(_inn_dialogue_command)
	inn_dialog.lodging_requested.connect(_confirm_inn_lodging)
	inn_dialog.food_purchase_requested.connect(_purchase_inn_food)
	encounter_dialog = MapEncounterDialog.new()
	add_child(encounter_dialog)
	encounter_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	encounter_dialog.fight_requested.connect(_confirm_encounter)
	encounter_dialog.retreat_requested.connect(_retreat_encounter)
	encounter_dialog.intimidate_requested.connect(_intimidate_encounter)
	encounter_dialog.offer_requested.connect(_answer_offering.bind(true))
	if definition.get("preview_local_scenery", false):
		for view in [chest_dialog, chest_observation_dialog, gathering_dialog, rest_dialog, encounter_dialog]:
			view.scenery_preview = _local_scenery

# Use the unmarked terrain beneath the current node until a dedicated illustration is supplied.
func _local_scenery() -> Texture2D:
	var preview := AtlasTexture.new()
	preview.atlas = (content.get_node("Background") as Sprite2D).texture
	var extent := preview.atlas.get_size()
	var crop := Vector2(540, 747).min(extent)
	var focus := travel.map_position * extent / _source_size()
	preview.region = Rect2((focus - crop * 0.5).round().clamp(Vector2.ZERO, extent - crop), crop)
	return preview

func _configure_exits(configs: Variant) -> String:
	if not configs is Array:
		return "地图出口列表无效。"
	var checked := {}
	for config: Variant in configs:
		if not config is Dictionary:
			return "地图出口配置无效。"
		for key in ["point_id", "title", "scene", "target_point"]:
			if not config.get(key) is String or config[key].strip_edges().is_empty():
				return "地图出口字段无效：" + key
		if not travel.node_positions.has(config.point_id) or checked.has(config.point_id) or not ResourceLoader.exists(config.scene, "PackedScene"):
			return "地图出口节点重复、缺失或目标场景无效。"
		if config.has("target_facing") and config.target_facing not in ["left", "right"]:
			return "地图出口目标朝向无效。"
		if config.get("trigger", "arrival") not in ["arrival", "click"]:
			return "地图出口触发方式无效。"
		if config.has("required_story_flag"):
			if not config.required_story_flag is String or not config.required_story_flag.begins_with("base.story."):
				return "地图出口剧情条件无效。"
		var required_flags: Variant = config.get("required_story_flags", [])
		if not required_flags is Array:
			return "地图出口剧情条件列表无效。"
		for flag: Variant in required_flags:
			if not flag is String or not flag.begins_with("base.story."):
				return "地图出口剧情条件无效。"
		if config.has("required_story_flag") or not required_flags.is_empty():
			if not config.get("locked_hint") is String or config.locked_hint.strip_edges().is_empty():
				return "地图出口未解锁提示缺失。"
		checked[config.point_id] = config.duplicate(true)
	exits_by_point = checked
	return ""

func _sync_completed_signs(animate: bool = false) -> void:
	for point: MapRoutePoint in content.get_node("Points").get_children():
		var event_id: String = event_registry.by_point.get(point.point_id, "")
		if event_state.completed.has(event_id) and point.has_node("Sign"):
			if sign_motion != null:
				sign_motion.complete(point.point_id, animate)
			else:
				point.get_node("Sign").hide()

func _sync_story_locked_signs() -> void:
	if definition.id == Ali.MAP:
		BareRoot.show_on(content.get_node("Background"), Ali.jade_fallen(loadout))
	for event: Dictionary in event_registry.events.values():
		if event.get("enabled",true) and event.get("requires_story_flags",[]).is_empty() and event.id not in ["base.map_event.qingshizhen.shop",OldLampQuest.data.nest_event] and definition.id not in [QinglanDepartureQuest.data.map_access.map_id,RiverQuest.RIVER,RiverQuest.SHRINE]: continue
		var point_id: String = event.point_id
		var locked := not MapEventRegistry.is_unlocked(loadout,event)
		if _story_locked_signs.get(point_id,false)==locked: continue
		_story_locked_signs[point_id] = locked
		if sign_motion!=null:
			if locked: sign_motion.complete(point_id,false)
			elif not event_state.completed.has(event.id): sign_motion.restore(point_id)
		else:
			for point: MapRoutePoint in content.get_node("Points").get_children():
				if point.point_id==point_id and point.has_node("Sign"):
					point.get_node("Sign").visible = not locked and not event_state.completed.has(event.id)

func _on_encounter_changed(event_id: String, animate_signs: bool = true) -> void:
	var point_id: String = event_registry.events[event_id].point_id
	if event_registry.by_point.get(point_id, "") != event_id: return
	if not MapEventRegistry.is_unlocked(loadout,event_registry.events[event_id]):
		if sign_motion != null: sign_motion.complete(point_id,false)
		else:
			for point: MapRoutePoint in content.get_node("Points").get_children():
				if point.point_id==point_id and point.has_node("Sign"): point.get_node("Sign").hide()
	elif event_state.completed.has(event_id):
		_sync_completed_signs(animate_signs)
	elif sign_motion != null:
		sign_motion.restore(point_id)
	else:
		for point: MapRoutePoint in content.get_node("Points").get_children():
			if point.point_id == point_id and point.has_node("Sign"):
				point.get_node("Sign").show()

func _advance_dialogue() -> void:
	if is_system_menu_open() or is_save_browser_open(): return
	if old_lamp_controller!=null and old_lamp_controller.owns_dialogue():
		old_lamp_controller.advance()
		return
	if mountain_side_controller!=null and mountain_side_controller.owns_dialogue():
		mountain_side_controller.advance()
		return
	if deer_rest_controller!=null and deer_rest_controller.owns_dialogue():
		deer_rest_controller.advance()
		return
	if qinglan_departure_controller!=null and qinglan_departure_controller.owns_dialogue():
		qinglan_departure_controller.advance()
		return
	if river_bounty_controller!=null and river_bounty_controller.owns_dialogue():
		river_bounty_controller.advance()
		return
	if old_bench_story_controller!=null and old_bench_story_controller.owns_dialogue():
		old_bench_story_controller.advance()
		return
	if merchant_story_controller!=null and merchant_story_controller.owns_dialogue():
		merchant_story_controller.advance()
		return
	if fishing_net_story_controller!=null and fishing_net_story_controller.owns_dialogue():
		fishing_net_story_controller.advance()
		return
	if homecoming_story_controller!=null and homecoming_story_controller.owns_dialogue():
		homecoming_story_controller.advance()
		return
	if herb_story_controller!=null and herb_story_controller.owns_dialogue():
		herb_story_controller.advance()
		return
	if river_story_controller!=null and river_story_controller.owns_dialogue():
		river_story_controller.advance()
		return
	if quest_story_controller!=null and quest_story_controller.owns_dialogue():
		quest_story_controller.advance()
		return
	if event_state == null or not event_state.is_active():
		return
	if event_state.phase=="dialogue_paused": return
	var event := event_state.active_event()
	if event_state.phase=="dialogue" and event_state.line_index+1==event.get("lines",[]).size():
		var flags: Array = event.get("story_flags_on_complete",[])
		if not flags.is_empty():
			var before_revision := loadout.revision
			var error := NpcDialogueActions.set_story_flags(loadout,flags,inventory_save_path)
			if not error.is_empty():
				dialogue.show_error(error)
				return
			if loadout.revision != before_revision:
				_saved_loadout_revision = loadout.revision
	var completed_id := event_state.advance()
	_present_event_progress(completed_id)

func _present_event_progress(completed_id: String = "") -> void:
	if event_state.phase == "achievement_panel":
		if achievement_panel == null:
			achievement_panel = preload("res://scripts/map/map_achievement_panel.gd").new()
			add_child(achievement_panel)
			achievement_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			achievement_panel.cancelled.connect(_close_achievement_panel)
			achievement_panel.claim_requested.connect(_claim_achievement)
			achievement_panel.advance_requested.connect(_advance_achievement)
		achievement_panel.present(get_achievement_view())
		return
	if event_state.phase == "service_panel":
		if service_panel == null:
			service_panel = preload("res://scripts/map/map_service_panel.gd").new()
			add_child(service_panel)
			service_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			service_panel.cancelled.connect(_close_service_panel)
			mutual_aid_controller = preload("res://scripts/map/map_mutual_aid_controller.gd").new()
			add_child(mutual_aid_controller)
			mutual_aid_controller.setup(self, service_panel)
		service_panel.present(event_state.active_event())
		service_panel.set_chronicle_entries(preload("res://scripts/map/tudimiao_chronicle_view.gd").entries(loadout.quests, loadout.narrative, loadout.granted_rewards, loadout.calendar))
		mutual_aid_controller.open()
		player.pause()
		return
	if event_state.phase == "location_view":
		if location_view == null:
			location_view = preload("res://scripts/map/map_location_view.gd").new()
			add_child(location_view)
			location_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			location_view.cancelled.connect(_close_location_view)
			location_view.marker_requested.connect(_open_location_rest)
		location_view.present(event_state.active_event())
		if qinglan_departure_controller!=null:
			qinglan_departure_controller.record_peak_entry(event_state.active_event())
		player.pause()
		return
	_ensure_event_views()
	if not completed_id.is_empty():
		dialogue.dismiss()
		reward_dialog.hide()
		chest_dialog.hide()
		chest_observation_dialog.hide()
		gathering_dialog.hide()
		gathering_result.hide()
		gathering_animation.dismiss()
		player.show()
		rest_dialog.hide()
		cultivation_dialog.hide()
		cultivation_progress_dialog.hide()
		shop_dialog.hide()
		clinic_dialog.hide()
		inn_dialog.hide()
		travel.paused = false
		_sync_completed_signs(true)
		_end_drag()
		_clear_hover()
	elif event_state.phase == "shop":
		var stock_before := loadout.revision
		var stock_error: String = shops[event_state.active_id].ensure_stock(loadout, inventory_save_path)
		if not stock_error.is_empty():
			push_error(stock_error)
			if status_header != null: status_header.show_save_notice(stock_error, true)
			_close_shop()
			return
		if loadout.revision != stock_before: _saved_loadout_revision = loadout.revision
		shop_dialog.present(event_state.active_event(),shops[event_state.active_id],loadout,player_status)
		if shop_dialog.conversation_view!=null: _shop_dialogue_command("visit","")
	elif event_state.phase == "inn":
		inn_dialog.present(event_state.active_event(),loadout,player_status,inn_food_shops.get(event_state.active_id,null))
		_inn_dialogue_command("visit","")
	elif event_state.phase == "clinic":
		clinic_dialog.present(event_state.active_event(),loadout,player_status)
		_clinic_dialogue_command("visit","")
	elif event_state.phase == "cultivation":
		dialogue.dismiss()
		reward_dialog.hide()
		cultivation_dialog.present(event_state.active_event())
	elif event_state.phase == "rest":
		dialogue.dismiss()
		reward_dialog.hide()
		rest_dialog.z_index = location_view.z_index + 1 if location_view != null and location_view.visible else 42
		rest_dialog.present(event_state.active_event(),player_status.needs_rest(),loadout)
	elif event_state.phase == "gathering":
		var event := event_state.active_event()
		if not MapGatheringRewards.pending(loadout,event).is_empty():
			_show_gathering_result()
		else:
			var record := MapGatheringRewards.record_for(loadout.records, event.item_id)
			_set_gathering_profile(MapGatheringOptions.path_for_record(record))
			gathering_dialog.bind_herb(record,loadout,event.presentation,event.id)
			gathering_dialog.present(event.title)
	elif event_state.phase == "chest_observation":
		dialogue.dismiss()
		reward_dialog.hide()
		chest_dialog.hide()
		chest_observation_dialog.present(event_state.active_event())
	elif event_state.phase == "chest":
		dialogue.dismiss()
		reward_dialog.hide()
		var event := event_state.active_event()
		var before_revision := loadout.revision
		var error := MapChestRewards.ensure_offer(loadout,event,inventory_save_path,_chest_rng)
		if error.is_empty() and loadout.revision != before_revision:
			_saved_loadout_revision = loadout.revision
		_show_chest_choices(event, error)
	elif event_state.phase == "encounter":
		dialogue.dismiss()
		reward_dialog.hide()
		var event := event_state.active_event()
		var bare_root: bool = event.id==Ali.TOAD and Ali.jade_fallen(loadout)
		if event.id==Ali.TOAD and not bare_root and Ali.next_step(Ali.saved(loadout))=="spring":
			event.enemy_description_override = event.dew_description
		if event.get("pending_enemy", false):
			encounter_dialog.present(event, null)
			return
		# Resolve per opening so rotation never reuses the preceding species' preview.
		var enemy := PartyMemberState.new(loadout.registry.get_enemy(event.enemy_id), loadout.registry)
		enemy.equip_definition_loadout()
		_encounter_enemies[event.id] = enemy
		var player_rank := int(loadout.registry.get_cultivation(loadout.cultivation_rank_id).get("order", 0))
		encounter_dialog.present(event, enemy, Intimidation.status(loadout, event_state, travel.current_node_id), player_rank)
		if definition.id == Ali.MAP:
			BareRoot.show_on(encounter_dialog.location_illustration, bare_root)
	elif event_state.phase == "reward":
		dialogue.dismiss()
		var active := event_state.active_event()
		var reward: Dictionary = active.reward
		var record: Dictionary = loadout.records[reward.item_id].duplicate(true)
		record.quantity = reward.quantity
		record.identified = loadout.can_use_item(reward.item_id)
		reward_dialog.present(record, inventory_catalog.category_names.get(record.category, "法器"), false, true, false, active.has("harvest_source_event_id"))
	else:
		reward_dialog.hide()
		var event := event_state.active_event()
		if event_state.phase=="dialogue_paused" and event.has("encounter"):
			dialogue.present(event,event.lines[event_state.line_index],event.speaker_id,event_state.phase)
			_show_offering(event.choices)
		else:
			dialogue.present(event, event_state.current_line(), event_state.current_speaker_id(), event_state.phase)

func _show_offering(labels: Array) -> void:
	if offering_choices==null:
		offering_choices = ChoiceStyle.create_pair(self,_answer_offering)
		resized.connect(_layout_offering)
		dialogue.resized.connect(_layout_offering)
	for i in 2: offering_choices.get_child(i).text = labels[i]
	offering_choices.show()
	_layout_offering()
	offering_choices.get_child(0).grab_focus()

func _layout_offering() -> void:
	if offering_choices.visible: ChoiceStyle.layout(offering_choices,self)

func _answer_offering(accepting: bool) -> void:
	if is_system_menu_open() or is_save_browser_open(): return
	var direct := event_state.phase=="encounter" and encounter_dialog.visible and encounter_dialog.offer_button.visible
	if not direct and (offering_choices==null or not offering_choices.visible): return
	var error := event_state.answer_offering(loadout,inventory_save_path,accepting)
	if not error.is_empty():
		if direct: _encounter_error(error)
		else: dialogue.show_error(error)
		return
	if direct: encounter_dialog.hide()
	else: offering_choices.hide()
	if accepting:
		_saved_loadout_revision = loadout.revision
		inventory_catalog.replace_entries(loadout.storage_records())
	_present_event_progress()

func _accept_reward() -> void:
	if reward_dialog == null or not reward_dialog.visible or not reward_dialog.completion_pending \
			or reward_dialog.accept_button.disabled or loadout == null:
		_dispatch_reward()
		return
	# A single saved claim can change several resources, or none (e.g. capped XP).
	var item_id := reward_dialog.completion_item_id
	var before := int(loadout.storage.quantities_by_item().get(item_id, 0)) if not item_id.is_empty() else 0
	var stones := loadout.spirit_stones
	var xp := int(loadout.growth.get("experience", 0))
	_dispatch_reward()
	var gained_item: bool = not item_id.is_empty() and loadout.storage.quantities_by_item().get(item_id, 0) > before
	if gained_item or loadout.spirit_stones > stones or int(loadout.growth.get("experience", 0)) > xp:
		UiButtonAudio.play_cue(&"quest_reward")
	if gained_item:
		shortcut_bar.play_bag_reward()

func _dispatch_reward() -> void:
	if old_lamp_controller!=null and old_lamp_controller.owns_dialogue():
		old_lamp_controller.accept_reward()
		return
	if event_state.phase == "chest_reward":
		# The item and coins were saved by the collection button; this only closes.
		reward_dialog.hide()
		event_state.phase = "chest"
		_present_event_progress(event_state.close_chest(true))
		return
	if qinglan_departure_controller!=null and qinglan_departure_controller.owns_dialogue():
		qinglan_departure_controller.accept_reward()
		return
	if deer_rest_controller!=null and deer_rest_controller.owns_dialogue():
		deer_rest_controller.accept_reward()
		return
	if river_bounty_controller!=null and river_bounty_controller.owns_dialogue():
		river_bounty_controller.accept_reward()
		return
	if old_bench_story_controller!=null and old_bench_story_controller.owns_dialogue():
		old_bench_story_controller.accept_reward()
		return
	if merchant_story_controller!=null and merchant_story_controller.owns_dialogue():
		merchant_story_controller.accept_reward()
		return
	if mountain_side_controller!=null and mountain_side_controller.owns_dialogue():
		mountain_side_controller.accept_reward()
		return
	if fishing_net_story_controller!=null and fishing_net_story_controller.owns_dialogue():
		fishing_net_story_controller.accept_reward()
		return
	if homecoming_story_controller!=null and homecoming_story_controller.owns_dialogue():
		homecoming_story_controller.accept_reward()
		return
	if herb_story_controller!=null and herb_story_controller.owns_dialogue():
		herb_story_controller.accept_reward()
		return
	if river_story_controller!=null and river_story_controller.owns_dialogue():
		river_story_controller.accept_reward()
		return
	if quest_story_controller!=null and quest_story_controller.owns_dialogue():
		quest_story_controller.accept_reward()
		return
	if event_state.phase != "reward" or reward_dialog.accept_button.disabled:
		return
	reward_dialog.accept_button.disabled = true
	var active := event_state.active_event()
	var error := ""
	if active.has("harvest_source_event_id"):
		error = preload("res://scripts/map/map_encounter_harvest.gd").claim(loadout, event_registry.events[active.harvest_source_event_id], active.reward, inventory_save_path)
	else:
		error = MapLoadoutStore.claim_reward(loadout, active.reward, inventory_save_path)
	if not error.is_empty():
		reward_dialog.error_label.text = error
		reward_dialog.accept_button.disabled = false
		return
	_saved_loadout_revision = loadout.revision
	reward_dialog.pick_sound.play()
	_present_event_progress(event_state.accept_reward())

func _cancel_harvest_reward() -> void:
	if event_state == null or event_state.phase != "reward" or reward_dialog.accept_button.disabled: return
	if not event_state.cancel_harvest(): return
	reward_dialog.hide()
	travel.stop_at_current_node()
	travel.paused = false
	player.present(travel)
	_end_drag()
	_clear_hover()

func _setup_exploration() -> void:
	# Capture this before recording the first point. Old saves may already
	# have a current location but no visit ledger for it.
	_world_reveal_pending = (loadout.map_visited.get(definition.id, []).is_empty()
		and loadout.map_location.get("map_id", "") != definition.id)
	_exploration_presented = false
	_exploration_visit_ids.clear()
	var settings: Variant = definition.get("exploration", {})
	if not settings is Dictionary or not settings.get("enabled", false) is bool:
		startup_error = "地图探索配置无效。"
		push_error(startup_error)
		return
	if not settings.get("enabled", false):
		# Fully visible maps still record the player's actual arrival.
		_visit_exploration(travel.current_node_id)
		return
	var hint: Variant = settings.get("hint_length", 72.0)
	if not (hint is float or hint is int) or not is_finite(float(hint)) or float(hint) <= 0:
		startup_error = "地图探索路线提示长度无效。"
		push_error(startup_error)
		return
	exploration = MapExplorationState.new()
	if definition.id == RiverQuest.TOWN:
		loadout.changed.connect(_present_exploration)
	travel.exploration_enabled = true
	_visit_exploration(travel.current_node_id)
	if _sight != null: _sight.configure(travel, loadout)

func _visit_exploration(point_id: String) -> void:
	if loadout == null or travel == null or not travel.node_positions.has(point_id): return
	var changed := loadout.visit_map_point(definition.id, point_id)
	# A legacy character returning from the far side can leave even if both
	# endpoints were visited before the closure.
	if not travel.unopened_routes.is_empty():
		var far_points := travel.unopened_routes.values()
		if point_id in far_points or travel.last_arrival.get("from", "") in far_points:
			_exploration_presented = false
	_present_exploration()
	if changed or not exploration_save_error.is_empty():
		exploration_save_error = _save_loadout()
		if not exploration_save_error.is_empty(): push_warning("探索进度尚未保存：" + exploration_save_error)

func is_passing_to_quest_target() -> bool:
	return not _exploration_quest_target.is_empty() and travel.mode != "idle" and travel.destination_id == _exploration_quest_target

func _present_exploration() -> void:
	if exploration == null: return
	var target := ""
	if definition.id==Ali.MAP: target = Ali.target(loadout)
	if definition.id==MountainSideQuests.GARDEN: target = MountainSideQuests.garden_target(loadout)
	if definition.id == RiverQuest.TOWN:
		target = MountainSideQuests.FoxReturn.route_target(loadout, MountainSideQuests.data.quests[MountainSideQuests.FOX])
	var visited_ids: Array = loadout.map_visited.get(definition.id, [])
	if not _exploration_presented or visited_ids!=_exploration_visit_ids or target!=_exploration_quest_target:
		# Keep old visits on disk while their isolated points are closed.
		var graph := travel.accessible_graph()
		for excluded: String in definition.exploration.get("excluded_points", []):
			graph.erase(excluded)
		exploration.rebuild(graph, visited_ids)
		if not target.is_empty(): exploration.reveal_path_to(graph, travel.current_node_id, target)
		FishingNetQuest.reveal_route(loadout,definition.id,exploration)
		if definition.id==MountainSideQuests.GARDEN and MountainSideQuests.completed(loadout,MountainSideQuests.BRIDGE):
			preload("res://scripts/map/dongtian/unfold.gd").reveal_paths(graph,exploration)
		travel.revealed_points = exploration.revealed.duplicate()
		travel.revealed_routes = exploration.full_routes.duplicate()
		for point: MapRoutePoint in content.get_node("Points").get_children():
			point.present_exploration(exploration.revealed.has(point.point_id) and not travel.hidden_points.has(point.point_id), exploration.visited.has(point.point_id))
		for route: MapRoute in content.get_node("Routes").get_children():
			var first: String = route.get_node(route.start_point).point_id
			var last: String = route.get_node(route.end_point).point_id
			route.present_exploration(exploration.full_routes.has(route.route_id), exploration.revealed.has(first), exploration.revealed.has(last), float(definition.exploration.get("hint_length", 72.0)))
			if travel.blocked_routes.has(route.route_id):
				if travel.hidden_points.has(first) or travel.hidden_points.has(last): route.hide()
				else: route.present_exploration(false,exploration.revealed.has(first),exploration.revealed.has(last),float(definition.exploration.get("hint_length",72.0)))
			if route.route_id==QinglanDepartureQuest.data.garden_route_id and QinglanDepartureQuest.garden_route_hidden(loadout,definition.id): route.hide()
		_exploration_presented = true
		_exploration_visit_ids = visited_ids.duplicate()
		_exploration_quest_target = target

func _show_new_routes(point_id: String, known_routes: Dictionary, known_points: Dictionary) -> void:
	if not preload("res://scripts/settings/game_settings.gd").value("map_particles", true): return
	for road: MapRoute in content.get_node("Routes").get_children():
		if known_routes.has(road.route_id) or not road.exploration_full or road.unopened or not road.visible:
			continue
		var first := road.get_node(road.start_point) as MapRoutePoint
		var last := road.get_node(road.end_point) as MapRoutePoint
		if first.point_id != point_id and last.point_id != point_id: continue
		var reverse := last.point_id == point_id
		var destination := first if reverse else last
		if not destination.visible: continue
		var reveal := preload("res://scripts/map/map_route_reveal.gd").new()
		reveal.mount(road, reverse, null if known_points.has(destination.point_id) else destination)
		known_points[destination.point_id] = true

func _on_node_arrived(point_id: String) -> void:
	if guides != null: guides.arrived(point_id)
	RuntimeTrace.event("map.arrival", {"map": definition.id, "node": point_id})
	if _location_active and qinglan_departure_controller!=null and QinglanDepartureQuest.can_finish_crossing(loadout,definition.id,travel.last_arrival):
		travel.stop_at_current_node()
		qinglan_departure_controller.begin("garden_return")
		if not qinglan_departure_controller.retry_begin.is_empty(): return
	if _location_active and qinglan_departure_controller!=null:
		qinglan_departure_controller.record_arrival(point_id)
	if _location_active and old_bench_story_controller!=null: old_bench_story_controller.record_arrival(point_id)
	# Capture discovery before recording this arrival; the existing visit ledger persists it.
	var first_visit: bool = point_id not in loadout.map_visited.get(definition.id, [])
	# Story refreshes can rebuild exploration before this arrival finishes.
	var discover := first_visit and _exploration_presented and exploration != null
	var known_routes := travel.revealed_routes
	var known_points := travel.revealed_points.duplicate() if discover else {}
	if _location_active: loadout.set_map_location(definition.id, point_id)
	# Only entering or leaving the mother's house can change the board
	# prerequisite text without changing quest progress or unlocking a shortcut.
	if _location_active and (point_id == HomecomingQuest.data.home.point_id or loadout.map_previous_location == HomecomingQuest.data.home):
		if quest_tracker_controller != null and HomecomingQuest.ID in loadout.quest_tracking.ids:
			quest_tracker_controller.refresh()
	if _location_active and river_story_controller!=null and (RiverQuest.detour_active(loadout,definition.id) or not QinglanDepartureQuest.access_stage(loadout,definition.id).is_empty()):
		river_story_controller.refresh()
	if _location_active and river_story_controller!=null and point_id == RiverQuest.data.shrine_hidden_point and RiverQuest.courtyard_closed(loadout):
		river_story_controller.refresh()
	# A legacy save on the garden bank gets one exit; close it upon returning.
	if _location_active and river_story_controller!=null and definition.id==QinglanDepartureQuest.data.locations.garden_return.map_id and point_id==QinglanDepartureQuest.data.locations.garden_return.point_id and "garden_return" in QinglanDepartureQuest.story(loadout).done:
		river_story_controller.refresh()
	_visit_exploration(point_id)
	if first_visit and definition.id==MountainSideQuests.GARDEN:
		quest_tracker_controller.refresh()
	if discover: _show_new_routes(point_id, known_routes, known_points)
	if _location_active: _save_location()
	if merchant_story_controller!=null and merchant_story_controller.try_arrival(point_id): return
	if exits_by_point.has(point_id) and exits_by_point[point_id].get("trigger", "arrival") == "arrival" and not event_state.is_active():
		travel.stop_at_current_node()
		if _try_start_story_event(point_id, "arrival", true):
			return
		if _try_open_exit(point_id):
			return
	_try_start_event(point_id, "arrival", true, first_visit)

func _close_location_view() -> void:
	if not event_state.close_location_view(): return
	location_view.hide()
	travel.paused = false
	player.play()
	_end_drag()
	_clear_hover()

func _close_service_panel() -> void:
	if not event_state.close_service_panel(): return
	if mutual_aid_controller != null: mutual_aid_controller.dismiss_receipt()
	service_panel.hide()
	travel.paused = false
	player.play()
	_end_drag()
	_clear_hover()

func _close_achievement_panel() -> void:
	if achievement_panel != null and achievement_panel.busy: return
	if not event_state.close_achievement_panel(): return
	achievement_panel.hide()
	travel.paused = false
	player.play()
	_end_drag()
	_clear_hover()

func _claim_achievement(id: String) -> void:
	if event_state.phase != "achievement_panel": return
	var error: String = achievement_controller.claim(self, id)
	achievement_panel.resolve_claim(id, error, get_achievement_view())

func _advance_achievement(id: String) -> void:
	if event_state.phase != "achievement_panel": return
	var error: String = achievement_controller.advance_tier(self, id)
	achievement_panel.resolve_advance(error, get_achievement_view())

func _open_location_rest(marker_id: String) -> void:
	if location_view == null or not location_view.visible: return
	if not event_state.open_location_rest(marker_id): return
	_present_event_progress()

func _open_home_warehouse() -> void:
	if event_state.phase != "rest" or not rest_dialog.visible or rest_dialog.warehouse_button.disabled: return
	var warehouse_id: String = event_state.active_event().get("warehouse_id","")
	if warehouse_id.is_empty(): return
	warehouse_transfers.clear()
	rest_dialog.hide()
	_ensure_inventory_view()
	inventory_screen.set_warehouse(warehouse_id)
	inventory_screen.show()
	status_header.map_title.hide()
	player.pause()
	_end_drag()
	_clear_hover()

func _close_home_warehouse() -> void:
	warehouse_transfers.clear()
	inventory_screen.hide()
	inventory_screen.set_warehouse()
	status_header.map_title.visible = bool(definition.get("show_map_title",true))
	if event_state.phase == "rest": _close_rest()
	player.play()
	_end_drag()
	_clear_hover()

func _enhance_shop_item(main_id: String, auxiliaries: Array, material_id: String, expected_level: int, quantity := 1) -> void:
	if event_state.phase != "shop" or not shop_dialog.visible or shop_dialog.busy or not shop_dialog.crafting: return
	var shop: MapShop = shops.get(event_state.active_id)
	if shop == null or not shop.definition.get("crafting_tab",false): return
	shop_dialog.set_busy(true)
	var error := preload("res://scripts/map/map_enhancement_transaction.gd").execute(loadout, main_id, auxiliaries, material_id, expected_level, inventory_save_path, shop.definition.get("enhancement_service","blacksmith"),quantity)
	if error.is_empty(): _saved_loadout_revision = loadout.revision
	else: shop_dialog.trade_audio.play("invalid")
	await shop_dialog.crafting_panel.show_result(error)
	if is_instance_valid(shop_dialog): shop_dialog.set_busy(false)

func _craft_alchemy(recipe_id: String, batches: int) -> void:
	if event_state.phase != "shop" or not shop_dialog.visible or shop_dialog.busy or not shop_dialog.crafting: return
	var shop: MapShop = shops.get(event_state.active_id)
	if shop == null or shop.definition.profile != "base.shop_profile.alchemy": return
	shop_dialog.alchemy_panel.clear_error()
	shop_dialog.set_busy(true)
	var result := preload("res://scripts/map/map_alchemy.gd").execute(loadout,recipe_id,batches,inventory_save_path)
	if result.error.is_empty():
		_saved_loadout_revision = loadout.revision
		shop_dialog.present_alchemy_result(result.produced,result.batches)
		return
	shop_dialog.set_busy(false)
	shop_dialog.alchemy_panel.show_error(result.error)
	shop_dialog.trade_audio.play("invalid")

func _purchase_shop_item(item_id: String, quantity: int) -> void:
	if event_state.phase != "shop" or not shop_dialog.visible or shop_dialog.busy or shop_dialog.selling or shop_dialog.crafting or shop_dialog.conversing: return
	var shop: MapShop = shops.get(event_state.active_id)
	if shop == null: return
	shop_dialog.set_busy(true)
	var error := shop.purchase(loadout,item_id,quantity,inventory_save_path)
	if error.is_empty():
		_saved_loadout_revision = loadout.revision
		UiButtonAudio.play_cue(&"trade")
	shop_dialog.set_busy(false)
	shop_dialog.refresh_checkout()
	var item_name := str(loadout.records.get(item_id, {}).get("name", item_id))
	shop_dialog.message.text = error if not error.is_empty() else "已购买 %s ×%d，已放入储物袋。" % [item_name,quantity]
	if not error.is_empty(): shop_dialog.warn_purchase(error)

func _sell_shop_item(item_id: String, quantity: int) -> void:
	if event_state.phase != "shop" or not shop_dialog.visible or shop_dialog.busy or not shop_dialog.selling or shop_dialog.crafting or shop_dialog.conversing: return
	var shop: MapShop = shops.get(event_state.active_id)
	if shop == null: return
	shop_dialog.set_busy(true)
	var before := loadout.spirit_stones
	var error := shop.sell(loadout,item_id,quantity,inventory_save_path,shop_dialog.selected_storage_id)
	if error.is_empty():
		_saved_loadout_revision = loadout.revision
		UiButtonAudio.play_cue(&"trade")
		shop_dialog.quantity = 1
	shop_dialog.set_busy(false)
	if not error.is_empty():
		shop_dialog._refresh_page(false)
		shop_dialog.warn_purchase(error)
	else:
		var item_name := str(loadout.records.get(item_id, {}).get("name", item_id))
		shop_dialog.message.text = "已出售 %s ×%d，获得%d灵石。" % [item_name,quantity,loadout.spirit_stones-before]

func _close_shop() -> void:
	if event_state.phase != "shop" or shop_dialog.busy: return
	travel.stop_at_current_node()
	event_state.close_shop()
	shop_dialog.hide()
	travel.paused = false
	player.present(travel)
	_end_drag()
	_clear_hover()

func _close_clinic() -> void:
	if clinic_dialog.is_busy() or not event_state.close_clinic(): return
	travel.stop_at_current_node()
	clinic_dialog.hide()
	travel.paused = false
	player.present(travel)
	_end_drag()
	_clear_hover()

func _close_inn() -> void:
	if inn_dialog.is_busy() or not event_state.close_inn(): return
	travel.stop_at_current_node()
	inn_dialog.hide()
	travel.paused = false
	player.present(travel)
	_end_drag()
	_clear_hover()

func _confirm_inn_lodging(room_id: String) -> void:
	if event_state.phase!="inn" or not inn_dialog.visible or inn_dialog.mode!="lodging" or inn_dialog.is_busy(): return
	inn_dialog.lodging_content.set_busy(true)
	inn_dialog.sync_busy()
	var result := MapInnLodging.stay(loadout,player_status,event_state.active_event().get("lodging",{}),room_id,inventory_save_path)
	if result.error.is_empty(): _saved_loadout_revision = loadout.revision
	else: inn_dialog.food_view.trade_audio.play("invalid")
	inn_dialog.lodging_content.set_busy(false)
	inn_dialog.sync_busy()
	inn_dialog.lodging_content.refresh(result.error if not result.error.is_empty() else "已歇息一晚，三项状态已恢复。", not result.error.is_empty())

func _purchase_inn_food(item_id: String, quantity: int) -> void:
	if event_state.phase!="inn" or not inn_dialog.visible or inn_dialog.mode!="food" or inn_dialog.is_busy() or inn_dialog.food_shop == null: return
	var view := inn_dialog.food_view
	view.set_busy(true)
	inn_dialog.sync_busy()
	var error := inn_dialog.food_shop.purchase(loadout,item_id,quantity,inventory_save_path)
	if error.is_empty():
		_saved_loadout_revision = loadout.revision
		UiButtonAudio.play_cue(&"trade")
	view.set_busy(false)
	inn_dialog.sync_busy()
	var item_name := str(loadout.records.get(item_id,{}).get("name",item_id))
	view.message.text = error if not error.is_empty() else "已购买 %s ×%d，已放入储物袋。" % [item_name,quantity]
	if not error.is_empty(): view.warn_purchase(error)

func _inn_dialogue_command(action: String, topic: String) -> void:
	if event_state.phase!="inn" or inn_dialog.library==null or inn_dialog.mode!="conversation": return
	var context := {"resources":player_status.resources,"maxima":player_status.maxima}
	var before_revision := loadout.revision
	var error := NpcDialogueActions.command(loadout,inn_dialog.library,action,inventory_save_path,topic,context)
	if error.is_empty() and loadout.revision != before_revision: _saved_loadout_revision = loadout.revision
	inn_dialog.refresh_dialogue(error,action)

func _begin_herb_delivery() -> void:
	if event_state.phase!="clinic" or clinic_dialog.is_busy() or not HerbQuest.clinic_available(loadout): return
	if MountainSideQuests.clinic_letter_pending(loadout): return
	var error := HerbQuest.delivery_error(loadout)
	if not error.is_empty():
		if clinic_dialog.mode!="conversation": clinic_dialog.set_mode("conversation")
		clinic_dialog.dialogue_note.text = error
		return
	_close_clinic()
	if event_state.phase=="clinic": return
	herb_story_controller.begin("delivery" if HerbQuest.ready(loadout) else "missing")

func _clinic_dialogue_command(action: String, topic: String) -> void:
	if event_state.phase!="clinic" or clinic_dialog.library==null: return
	if action=="select" and topic==MountainSideQuests.PRESCRIPTION:
		if clinic_dialog.library.definition.id!="base.npc.suqinghe" or MountainSideQuests.clinic_topic(loadout).is_empty(): return
		_close_clinic()
		if event_state.phase=="clinic": return
		mountain_side_controller.current_id = topic
		mountain_side_controller.begin("invite")
		return
	if action=="select" and topic=="chat" and MountainSideQuests.chess_chat_ready(loadout,clinic_dialog.library):
		_close_clinic()
		if event_state.phase=="clinic": return
		mountain_side_controller.current_id = MountainSideQuests.CHESS
		mountain_side_controller.begin("door")
		return
	var context := {"resources":player_status.resources,"maxima":player_status.maxima}
	var before_revision := loadout.revision
	var error := NpcDialogueActions.command(loadout,clinic_dialog.library,action,inventory_save_path,topic,context)
	if error.is_empty() and loadout.revision != before_revision: _saved_loadout_revision = loadout.revision
	clinic_dialog.refresh_dialogue(error,"" if action=="after_treatment" and loadout.revision==before_revision else action)

func _shop_dialogue_command(action: String, topic: String) -> void:
	if event_state.phase!="shop" or not shop_dialog.conversing: return
	var view: MapClinicDialog = shop_dialog.conversation_view
	if view==null or view.library==null: return
	if action=="select" and topic==MountainSideQuests.BOAT:
		if shop_dialog.busy or not view.story_topic.is_valid() or MountainSideQuests.counter_topic(loadout).is_empty(): return
		_close_shop()
		mountain_side_controller.current_id = topic
		mountain_side_controller.begin("invite")
		return
	var context := {"resources":player_status.resources,"maxima":player_status.maxima}
	var before_revision := loadout.revision
	var error := NpcDialogueActions.command(loadout,view.library,action,inventory_save_path,topic,context)
	if error.is_empty() and loadout.revision != before_revision: _saved_loadout_revision = loadout.revision
	view.refresh_dialogue(error,action)

func _shop_benefit_tooltip_shown() -> void:
	if event_state.phase!="shop" or shop_dialog.busy or shop_dialog.conversing or not shop_dialog.apprentice_badge.is_visible_in_tree(): return
	var benefit: Dictionary = shop_dialog.shop.definition.get("purchase_discount",{})
	var flag: String = benefit.get("dialogue_unlock_flag","")
	if flag.is_empty(): return
	var before_revision := loadout.revision
	var error := NpcDialogueActions.record_dialogue_fact(loadout,flag,inventory_save_path)
	var previous_error: String = shop_dialog.apprentice_badge.get_meta("unlock_error","")
	if error.is_empty():
		if loadout.revision != before_revision: _saved_loadout_revision = loadout.revision
		if not previous_error.is_empty() and shop_dialog.message.text==previous_error: shop_dialog.message.text = ""
	else: shop_dialog.message.text = error
	shop_dialog.apprentice_badge.set_meta("unlock_error",error)

func _confirm_clinic_treatment() -> void:
	if event_state.phase!="clinic" or not clinic_dialog.visible or clinic_dialog.mode!="treatment" or clinic_dialog.is_busy(): return
	clinic_dialog.treatment_content.set_busy(true)
	clinic_dialog.sync_busy()
	var event := event_state.active_event()
	var result := MapClinicTreatment.treat(loadout,player_status,event.get("treatment",{}),inventory_save_path,clinic_dialog.library)
	if result.error.is_empty(): _saved_loadout_revision = loadout.revision
	else: clinic_dialog.feedback_audio.play("invalid")
	clinic_dialog.treatment_content.set_busy(false)
	clinic_dialog.sync_busy()
	clinic_dialog.treatment_content.refresh(result.error if not result.error.is_empty() else "诊治完成，气血已恢复。", not result.error.is_empty())

func _request_cultivation(mode_id: String, duration_days: int) -> void:
	if event_state.phase != "cultivation" or not cultivation_dialog.visible: return
	var session:=MapCultivationSession.new()
	# Site playback only: accelerate the same simulation, resources and calendar together.
	# Breakthrough training creates its own session and retains its independent speed.
	session.speed=float(CultivationGrowth.rules().default_speed)
	if not session.begin(event_state.active_event(),mode_id,duration_days,WorldCalendar.current_day(loadout.calendar)): return
	var books: Array[Dictionary] = []
	for record: Dictionary in loadout.storage_records():
		if record.category == "book" and not record.get("reading_only",false): books.append(record)
	session.set_available_techniques(books)
	if not session.bind(loadout,player_status,inventory_save_path):
		cultivation_dialog.notice.text=session.error
		return
	cultivation_session=session
	if guides != null: guides.bind_practice(session)
	session.layer_advanced.connect(present_layer_gain.bind(true))
	session.step_saved.connect(_mark_saved_revision)
	cultivation_dialog.hide()
	cultivation_progress_dialog.present(session)

func _toggle_cultivation_pause() -> void:
	if cultivation_session==null or not cultivation_session.active: return
	cultivation_session.set_paused(not cultivation_session.paused,WorldCalendar.current_day(loadout.calendar))

func _open_cultivation_techniques() -> void:
	if cultivation_session==null or not cultivation_progress_dialog.visible: return
	if not cultivation_session.suspend("choice",true,WorldCalendar.current_day(loadout.calendar)): return
	cultivation_progress_dialog.technique_choice.present_multiple(cultivation_session.techniques,cultivation_session.pending_ids if cultivation_session._selection_pending else cultivation_session.selected_ids,int(cultivation_session.site.get("slots",1)))

func _confirm_cultivation_books(ids: Array[String]) -> void:
	if cultivation_session == null: return
	var dialog := cultivation_progress_dialog.technique_choice
	cultivation_session.refresh_records()
	if cultivation_session.select_books(ids):
		dialog.close()
		return
	dialog.present_multiple(cultivation_session.techniques, ids, int(cultivation_session.site.get("slots", 1)))
	dialog.error_label.text = "所选功法已不可修习，请调整后确认。"
	dialog.error_label.show()

func _open_cultivation_inventory() -> void:
	if cultivation_session==null or not cultivation_progress_dialog.visible: return
	if not cultivation_session.suspend("inventory",true,WorldCalendar.current_day(loadout.calendar)): return
	_cultivation_adjusting=true
	cultivation_progress_dialog.hide()
	_ensure_inventory_view()
	inventory_screen.set_warehouse()
	inventory_screen.show()
	status_header.map_title.hide()
	player.pause()
	_end_drag()
	_clear_hover()

func _close_cultivation() -> void:
	if _cultivation_adjusting or event_state.phase != "cultivation": return
	if cultivation_session != null and not cultivation_session.finish(WorldCalendar.current_day(loadout.calendar)): return
	if not event_state.close_cultivation(): return
	cultivation_progress_dialog.technique_choice.close()
	cultivation_progress_dialog.hide()
	travel.stop_at_current_node()
	cultivation_dialog.hide()
	status_header.map_title.visible=bool(definition.get("show_map_title",true))
	travel.paused=false
	player.present(travel)
	_end_drag()
	_clear_hover()

func _confirm_rest() -> void:
	if event_state.phase != "rest" or not rest_dialog.visible or rest_dialog.start_button.disabled: return
	if rest_dialog.food_choice.visible: return
	rest_dialog.set_busy(true)
	var event := event_state.active_event()
	var result := MapTimeActions.rest(loadout,player_status,event,inventory_save_path,rest_dialog.selected_food_id)
	if not result.error.is_empty():
		rest_dialog.set_busy(false)
		rest_dialog.error_label.text = result.error
		return
	_saved_loadout_revision = loadout.revision
	_close_rest()

func _cancel_rest() -> void:
	if event_state.phase != "rest" or rest_dialog.later_button.disabled: return
	if rest_dialog.food_choice.visible:
		rest_dialog.food_choice.close()
		return
	_close_rest()

func _close_rest() -> void:
	travel.stop_at_current_node()
	event_state.close_rest()
	rest_dialog.hide()
	rest_dialog.food_choice.close()
	if event_state.phase == "location_view":
		travel.paused = true
		_present_event_progress()
		_end_drag()
		_clear_hover()
		return
	travel.paused = false
	player.present(travel)
	_end_drag()
	_clear_hover()

func _set_gathering_profile(path: String) -> void:
	if gathering_dialog.options.profile_path == path: return
	remove_child(gathering_dialog)
	gathering_dialog.queue_free()
	gathering_dialog = MapGatheringDialog.new(path)
	if definition.get("preview_local_scenery", false):
		gathering_dialog.scenery_preview = _local_scenery
	add_child(gathering_dialog)
	gathering_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gathering_dialog.gathering_requested.connect(_begin_gathering)
	gathering_dialog.cancelled.connect(_cancel_gathering)

func _begin_gathering(forecast: Dictionary) -> void:
	if event_state.phase != "gathering": return
	var animation_error := gathering_animation.prepare(gathering_dialog.options, forecast.get("method_id", ""))
	if not animation_error.is_empty():
		gathering_dialog.error_label.text = animation_error
		gathering_dialog.set_busy(false)
		return
	var before_revision := loadout.revision
	var error := MapGatheringRewards.prepare(loadout,event_state.active_event(),forecast.get("method_id",""),inventory_save_path,_gathering_rng)
	if not error.is_empty():
		gathering_dialog.error_label.text = error
		gathering_dialog.set_busy(false)
		return
	if loadout.revision != before_revision:
		_saved_loadout_revision = loadout.revision
	event_state.phase = "gathering_animation"
	gathering_dialog.hide()
	# Keep the idle avatar visible at the gathering node beneath the centered tool.
	player.present(travel)
	gathering_animation.play_prepared()

func _finish_gathering_animation() -> void:
	if event_state.phase != "gathering_animation": return
	_show_gathering_result()

func _show_gathering_result() -> void:
	var offer := MapGatheringRewards.pending(loadout,event_state.active_event())
	if offer.is_empty(): return
	event_state.phase = "gathering_reward"
	gathering_dialog.hide()
	var record := MapGatheringRewards.record_for(loadout.records, offer.item_id).duplicate(true)
	record.quantity = offer.quantity
	gathering_result.present_herb(record,loadout)
	# All acknowledgement paths play one click only after the claim succeeds.
	gathering_result.accept_button.set_meta(UiButtonAudio.SILENT_CLICK, true)

func _accept_gathering() -> void:
	if event_state.phase != "gathering_reward" or gathering_result.accept_button.disabled: return
	gathering_result.accept_button.disabled = true
	var event := event_state.active_event()
	var error := MapGatheringRewards.claim(loadout,event,inventory_save_path)
	if not error.is_empty():
		gathering_result.error_label.text = error
		gathering_result.accept_button.disabled = false
		return
	_saved_loadout_revision = loadout.revision
	UiButtonAudio.play_click()
	_present_event_progress(event_state.close_gathering(loadout.gathering_offers[event.id].id))
	# close_gathering marks this node exhausted after the inventory signal.
	if quest_tracker_controller!=null: quest_tracker_controller.refresh()
	if quest_story_controller!=null: quest_story_controller.after_gathering()
	if river_story_controller!=null: river_story_controller.try_arrival(travel.current_node_id)

func _on_gathering_started(event_id: String) -> void:
	if MapGatheringRewards.mark_introduced(loadout,event_id): _save_location()

func _cancel_gathering() -> void:
	if event_state.phase not in ["gathering","gathering_reward"]: return
	if event_state.phase == "gathering_reward":
		# Dismissing a finished harvest acknowledges the same receipt as 收下.
		# If storage/save fails, still allow leaving to make room; keep the roll
		# pending so the materials are neither lost nor duplicated on retry.
		_accept_gathering()
		if event_state.phase != "gathering_reward": return
	travel.stop_at_current_node()
	event_state.close_gathering()
	gathering_dialog.hide()
	gathering_result.hide()
	travel.paused = false
	player.present(travel)
	_end_drag()
	_clear_hover()

func _open_chest() -> void:
	if event_state.phase != "chest_observation": return
	chest_observation_dialog.set_busy(true)
	var event := event_state.active_event()
	var before_revision := loadout.revision
	var error := MapChestRewards.ensure_offer(loadout,event,inventory_save_path,_chest_rng)
	if not error.is_empty():
		chest_observation_dialog.error_label.text = error
		chest_observation_dialog.set_busy(false)
		UiButtonAudio.play_click()
		return
	if loadout.revision != before_revision:
		_saved_loadout_revision = loadout.revision
	if event_state.open_chest():
		_show_chest_choices(event)
		UiButtonAudio.play_cue(&"chest")

# Stage-two presentation seam: receives the full event (including result copy)
# and the persisted offer. Replacing its UI must not reroll or grant rewards.
func _show_chest_choices(event: Dictionary, error := "") -> void:
	var records: Array[Dictionary] = []
	if error.is_empty():
		for id: String in MapChestRewards.items(loadout,event):
			var record: Dictionary = loadout.records[id].duplicate(true)
			record.quantity = 1
			record.identified = loadout.can_use_item(id)
			records.append(record)
	chest_observation_dialog.hide()
	chest_dialog.present_choices(event,records,inventory_catalog.category_names,loadout,error)

func _accept_chest() -> void:
	if event_state.phase != "chest" or chest_dialog.accept_button.disabled: return
	chest_dialog.set_busy(true)
	var error := MapChestRewards.claim(loadout,event_state.active_event(),chest_dialog.selected_index,inventory_save_path)
	if not error.is_empty():
		chest_dialog.error_label.text = error
		chest_dialog.set_busy(false)
		return
	_saved_loadout_revision = loadout.revision
	UiButtonAudio.play_click()
	var received := MapChestRewards.receipt_records(loadout,event_state.active_event(),chest_dialog.selected_index)
	chest_dialog.hide()
	chest_observation_dialog.hide()
	event_state.phase = "chest_reward"
	reward_dialog.present_changes(received)
	reward_dialog.close_as_accept = false
	reward_dialog.close_button.hide()
	for tile in reward_dialog.change_cards: tile.loadout = loadout

func _cancel_chest() -> void:
	if event_state.phase not in ["chest_observation", "chest"]: return
	if event_state.phase == "chest" and chest_dialog.review_button.disabled: return
	if event_state.phase == "chest_observation" and chest_observation_dialog.later_button.disabled: return
	travel.stop_at_current_node()
	event_state.close_chest(false)
	chest_dialog.hide()
	chest_observation_dialog.hide()
	travel.paused = false
	player.present(travel)
	_end_drag()
	_clear_hover()

func _encounter_retreat_point() -> String:
	# A preview has no fight to clear. Its only action must leave a through route passable.
	if event_state != null and event_state.active_event().get("pending_enemy", false):
		return travel.current_node_id
	if event_state != null and event_state.active_id==QinglanDepartureQuest.data.battle.id:
		return travel.current_node_id
	var candidates: Array = travel.adjacency.get(travel.current_node_id,[]).filter(
		func(edge: Dictionary): return travel.edge_allowed(edge))
	# The last traversed edge is authoritative during this visit. A save may
	# still describe an earlier departure point; use it only after a reload.
	if travel.last_arrival.get("to", "") == travel.current_node_id:
		var incoming: String = travel.last_arrival.get("from", "")
		for edge: Dictionary in candidates:
			if edge.to == incoming: return incoming
	var previous: String = loadout.map_previous_location.get("point_id","")
	for edge: Dictionary in candidates:
		if edge.to==previous: return previous
	# Old saves have no arrival history. Prefer an already visited neighbour.
	var visited: Array = loadout.map_visited.get(definition.id,[])
	candidates.sort_custom(func(a: Dictionary,b: Dictionary):
		if (a.to in visited)!=(b.to in visited): return a.to in visited
		return a.length<b.length)
	return "" if candidates.is_empty() else str(candidates[0].to)

func _place_after_encounter(point_id: String) -> void:
	if not travel.node_positions.has(point_id): return
	travel.last_arrival.clear()
	travel.current_node_id = point_id
	travel.map_position = travel.node_positions[point_id]
	travel.stop_at_current_node()
	_visit_exploration(point_id)
	player.present(travel)

func _retreat_encounter() -> void:
	if event_state.phase != "encounter" or encounter_dialog == null or not encounter_dialog.visible or encounter_dialog.retreat_button.disabled:
		return
	var retreat_point := _encounter_retreat_point()
	if not retreat_point.is_empty() and retreat_point!=travel.current_node_id:
		var prepared := MapLoadoutStore.candidate(loadout)
		if not prepared.error.is_empty():
			_encounter_error(prepared.error)
			return
		var candidate: MapLoadoutState = prepared.state
		candidate.set_map_location(definition.id,retreat_point)
		candidate.visit_map_point(definition.id,retreat_point)
		candidate.map_previous_location.clear()
		var error := MapLoadoutStore.save(candidate,inventory_save_path)
		if not error.is_empty():
			_encounter_error(error)
			return
		loadout.restore(candidate.snapshot())
		_saved_loadout_revision = loadout.revision
		_place_after_encounter(retreat_point)
		Checkpoints.after_action(loadout,inventory_save_path,"encounter_retreat")
	travel.stop_at_current_node()
	event_state.cancel_encounter()
	encounter_dialog.hide()
	travel.paused = false
	player.present(travel)
	_end_drag()
	_clear_hover()

func _intimidate_encounter() -> void:
	if event_state.phase != "encounter" or not encounter_dialog.is_visible_in_tree() or encounter_dialog.intimidate_button.disabled: return
	encounter_dialog.set_busy(true)
	var starting_layer := int(loadout.growth.layer)
	var result := Intimidation.settle(loadout, event_state, travel.current_node_id, inventory_save_path, player_status.companion_ids)
	if not result.error.is_empty():
		_encounter_error(result.error)
		return
	var error := resume_after_battle(result.snapshot)
	if not error.is_empty():
		_encounter_error(error)
		return
	Checkpoints.after_action(loadout, inventory_save_path, "encounter_intimidation")
	present_layer_gain(starting_layer)
	var cultivation := ("%.2f" % (result.gains.cultivation / 100.0)).rstrip("0").rstrip(".")
	var notice := "已逼退%s，修为 +%s，历练 +%d" % [result.name, cultivation, result.gains.experience]
	if not result.gains.companions.is_empty(): notice += "　" + result.gains.companions
	status_header.show_save_notice(notice)

func _confirm_encounter() -> void:
	if event_state.phase != "encounter" or encounter_dialog.fight_button.disabled:
		return
	encounter_dialog.set_busy(true)
	_start_encounter_battle.call_deferred()

func _encounter_error(message: String) -> void:
	if event_state.active_id==Ali.BATTLE:
		mountain_side_controller.battle_error(message)
		if MapPresentation.transitioning: await MapPresentation.cancel_battle_entry(self)
		return
	if qinglan_departure_controller!=null and event_state.active_id==QinglanDepartureQuest.data.battle.id and not encounter_dialog.visible:
		qinglan_departure_controller.battle_error(message)
		return
	if deer_rest_controller!=null and event_state.active_id==DeerRestQuest.data.battle.id:
		deer_rest_controller.battle_error(message)
		return
	encounter_dialog.error_label.text = message
	encounter_dialog.set_busy(false)

func _start_encounter_battle(direct_story := false) -> void:
	if event_state.phase != "encounter": return
	if direct_story:
		var deer_ready: bool = deer_rest_controller!=null and event_state.active_id==DeerRestQuest.data.battle.id and DeerRestQuest.battle_ready(loadout)
		var trial_ready: bool = qinglan_departure_controller!=null and event_state.active_id==QinglanDepartureQuest.data.battle.id and QinglanDepartureQuest.can_start_trial(loadout)
		if not deer_ready and not trial_ready and not (event_state.active_id==Ali.BATTLE and Ali.battle_ready(loadout)): return
	elif not encounter_dialog.visible: return
	if event_state.active_event().get("pending_enemy", false):
		encounter_dialog.set_busy(false)
		return
	var event := event_state.active_event()
	var error := event_registry.story_entry_error(event_state.active_id, event)
	if not error.is_empty():
		_encounter_error(error)
		return
	var covered: bool = event.id == Ali.BATTLE
	var _battle_scripts: Array[Script]
	if covered:
		# Hold the cold script dependencies through load(), as on map entry.
		var worker := Thread.new()
		var started := worker.start(preload("res://scripts/map/map_scene_loader.gd").prepare_scripts.bind(event.battle_scene))
		await MapPresentation.cover_battle_entry(self)
		# Present the black frame before building the UI and writing slot 01.
		await get_tree().process_frame
		if started == OK:
			while worker.is_alive(): await get_tree().process_frame
			_battle_scripts = worker.wait_to_finish()
	error = _save_loadout()
	if not error.is_empty():
		_encounter_error(error)
		return
	var scene := load(String(event.battle_scene)) as PackedScene
	if scene == null:
		_encounter_error("战斗场景暂时无法载入，请重试。")
		return
	var battle := scene.instantiate()
	var manager := battle.get_node_or_null("GameManager") as GameManager
	if manager == null:
		battle.free()
		_encounter_error("战斗入口配置无效。")
		return
	manager.enemy_id = event.enemy_id
	manager.allow_retreat = event.get("allow_retreat", true)
	manager.player_snapshot = player_status.battle_snapshot()
	manager.use_saved_loadout = true
	manager.loadout_save_path = inventory_save_path
	var battle_ui := battle.get_node_or_null("MainUI")
	if battle_ui == null or scene_file_path.is_empty():
		battle.free()
		_encounter_error("战斗返回入口配置无效。")
		return
	var return_flow := MapBattleReturn.new()
	return_flow.name = "MapBattleReturn"
	return_flow.manager = manager
	return_flow.player_status = player_status
	return_flow.events = event_state
	return_flow.event_id = event.id
	return_flow.training = event.id == QinglanDepartureQuest.data.battle.id and QinglanDepartureQuest.training_ready(loadout)
	manager.free_practice = return_flow.training
	return_flow.map_scene_path = scene_file_path
	return_flow.point_id = event.point_id
	return_flow.retreat_point_id = Ali.POOL if event.id==Ali.BATTLE else _encounter_retreat_point()
	return_flow.facing = "left" if player.flip_h else "right"
	return_flow.save_path = inventory_save_path
	battle.add_child(return_flow)
	battle_ui.battle_exit_handler = return_flow.return_to_map
	battle_ui.defer_battle_music = true
	battle_ui.source_map_id = definition.id
	battle_ui.hide()
	battle.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().root.add_child(battle)
	if not manager.startup_error.is_empty():
		battle.queue_free()
		_encounter_error("战斗载入失败：" + manager.startup_error)
		if not covered: MapPresentation.enter_map(definition)
		return
	# Keep PREPARATION until the player explicitly presses 战斗开始.
	error = Ali.checkpoint(loadout,inventory_save_path) if event.id==Ali.BATTLE else Checkpoints.write(loadout,inventory_save_path,"quick","before_battle")
	if not error.is_empty():
		battle.queue_free()
		_encounter_error(error)
		return
	# Board artwork is initialized during binding/resizing, even while disabled.
	return_flow.retained_map = self
	if guides != null:
		var battle_guides := preload("res://scripts/ui/battle_guides.gd").new()
		battle_ui.add_child(battle_guides)
		battle_guides.bind_battle(battle_ui, guides.memory, event.id == QinglanDepartureQuest.data.battle.id)
	# Keep the locked dialog under the same fade as the map until the full-black swap.
	if encounter_dialog != null and encounter_dialog.visible:
		hidden.connect(encounter_dialog.hide, CONNECT_ONE_SHOT)
	await MapPresentation.change_battle_scene(self, battle, self, battle_ui, true, battle_ui.game_audio, covered)
	# The transition hides and disables this map. Reuse it after settlement.

func resume_after_battle(snapshot: Dictionary) -> String:
	# Restore the committed battle snapshot into the existing model so all
	# retained views keep their signal bindings and receive the new ownership.
	var error := loadout.restore(snapshot)
	if not error.is_empty(): return error
	_saved_loadout_revision = loadout.revision
	inventory_catalog.replace_entries(loadout.storage_records())
	_sync_calendar(false)
	_sync_completed_signs(false)
	_place_after_encounter(str(loadout.map_location.get("point_id",travel.current_node_id)))
	travel.stop_at_current_node()
	travel.paused = false
	if encounter_dialog != null:
		encounter_dialog.hide()
		encounter_dialog.set_busy(false)
	player.present(travel)
	_end_drag()
	_clear_hover()
	if river_story_controller!=null: river_story_controller.set_process(true)
	if merchant_story_controller!=null: merchant_story_controller.set_process(true)
	if deer_rest_controller!=null: deer_rest_controller.set_process(true)
	if old_lamp_controller!=null: old_lamp_controller.set_process(true)
	if travel.current_node_id in [Ali.POOL,Ali.SPRING,MountainSideQuests.DOOR] and mountain_side_controller!=null:
		mountain_side_controller.set_process(true)
	if qinglan_departure_controller!=null: qinglan_departure_controller.record_arrival(travel.current_node_id)
	return ""

func _exit_lock_hint(config: Dictionary) -> String:
	if config.point_id==Ali.LANDING and not Ali.can_return_to_cavern(loadout,config.target_point):
		return config.locked_hint
	if OldLampQuest.exit_locked(loadout, definition.id, config.point_id): return "还是再找找吧。"
	var east_gate: String = OldLampQuest.data.places.other.point_id
	if east_gate in [config.point_id, config.get("target_point", "")] and not OldLampQuest.east_available(loadout):
		return "洞中老根盘结，暂时无法通行。"
	if config.point_id==OldLampQuest.data.places.falls.point_id and not OldLampQuest.stone_open(loadout): return "巨石挡住了去路。"
	var gate_hint := QinglanDepartureQuest.gate_exit_hint(loadout,definition.id,config.get("point_id",""))
	if not gate_hint.is_empty(): return gate_hint
	var flag: String = config.get("required_story_flag", "")
	if not flag.is_empty() and not loadout.narrative.flags.get(flag, false):
		return config.locked_hint
	for required: String in config.get("required_story_flags", []):
		if not loadout.narrative.flags.get(required, false):
			return config.locked_hint
	return ""

func _point_accessible(point_id: String) -> bool:
	return not travel.hidden_points.has(point_id) and RiverQuest.point_allowed(loadout,point_id) and QinglanDepartureQuest.point_allowed(loadout,definition.id,point_id)

func _try_open_exit(point_id: String) -> bool:
	if is_world_map_open() or MapPresentation.transitioning: return false
	if not _point_accessible(point_id): return false
	if exit_dialog == null or is_exit_open() or is_map_panel_open() or is_save_browser_open() or is_system_menu_open() or event_state.is_active() or _has_visible_modal_dialog() or travel.mode != "idle" or point_id != travel.current_node_id or not exits_by_point.has(point_id):
		return false
	if point_id==Ali.ARRAY and not loadout.narrative.flags.get("base.story.biluolingyuan.array_open",false):
		return mountain_side_controller.try_arrival(point_id,true)
	# The old shrine's observations must not reveal the destination before the trip.
	if point_id==Ali.LANDING and not _exit_lock_hint(exits_by_point[point_id]).is_empty(): return false
	if point_id==OldLampQuest.data.places.falls.point_id and not OldLampQuest.stone_open(loadout): return false
	if OldLampQuest.exit_locked(loadout, definition.id, point_id): return false
	if river_story_controller!=null and river_story_controller.try_exit(point_id): return true
	if qinglan_departure_controller!=null and qinglan_departure_controller.try_exit(point_id): return true
	_active_exit = exits_by_point[point_id].duplicate(true)
	travel.paused = true
	exit_dialog.present(_active_exit.title)
	var lock_hint := _exit_lock_hint(_active_exit)
	if not lock_hint.is_empty():
		exit_dialog.show_blocked(lock_hint)
	elif HerbQuest.exit_blocked(loadout,definition.id,point_id):
		exit_dialog.show_blocked(HerbQuest.exit_hint(loadout))
	_end_drag()
	_clear_hover()
	return true

func _cancel_exit() -> void:
	if not is_exit_open() or exit_dialog.cancel_button.disabled:
		return
	exit_dialog.hide()
	_active_exit.clear()
	travel.paused = false
	_end_drag()
	_clear_hover()

func _confirm_exit() -> void:
	if not is_exit_open() or exit_dialog.confirm_button.disabled:
		return
	exit_dialog.set_busy(true)
	transfer_queued = true
	_complete_exit.call_deferred()

func _complete_exit() -> void:
	transfer_queued = false
	if MapPresentation.transitioning: return
	if _active_exit.is_empty() or not is_exit_open() or travel.current_node_id != _active_exit.point_id:
		if exit_dialog != null:
			exit_dialog.set_busy(false)
			if is_exit_open() and (_active_exit.is_empty() or travel.current_node_id != _active_exit.point_id):
				exit_dialog.hide()
				_active_exit.clear()
				travel.paused = false
		return
	var lock_hint := _exit_lock_hint(_active_exit)
	if not lock_hint.is_empty():
		exit_dialog.show_blocked(lock_hint)
		return
	if HerbQuest.exit_blocked(loadout,definition.id,_active_exit.point_id):
		exit_dialog.show_blocked(HerbQuest.exit_hint(loadout))
		return
	if RiverQuest.exit_blocked(loadout,definition.id):
		exit_dialog.show_blocked("门外的山兽还未走远。")
		return
	if QinglanDepartureQuest.shrine_trip(loadout,_active_exit):
		qinglan_departure_controller.begin_shrine_exit(_active_exit)
		return
	var error := _save_loadout()
	if not error.is_empty():
		exit_dialog.error_label.text = error
		exit_dialog.set_busy(false)
		return
	RuntimeTrace.event("map.transfer", {"from_map": definition.id, "from_node": travel.current_node_id, "target_scene": _active_exit.scene, "target_node": _active_exit.target_point})
	error = await preload("res://scripts/map/map_transfer.gd").run(self,_active_exit.duplicate(true))
	if not error.is_empty() and is_instance_valid(exit_dialog):
		exit_dialog.error_label.text = error
		exit_dialog.set_busy(false)

func _try_start_story_event(point_id: String, trigger: String, stationary: bool) -> bool:
	if not startup_error.is_empty() or is_world_map_open(): return false
	if not _point_accessible(point_id): return false
	if not stationary or point_id!=travel.current_node_id: return false
	if old_lamp_controller!=null and old_lamp_controller.interact(point_id,trigger=="click"): return true
	if mountain_side_controller!=null and mountain_side_controller.try_outing_arrival(point_id,trigger=="click"): return true
	if deer_rest_controller!=null and deer_rest_controller.try_arrival(point_id,trigger=="click"): return true
	if merchant_story_controller!=null and merchant_story_controller.try_arrival(point_id,trigger=="click"): return true
	if not MapEventRegistry.story_allowed(loadout,point_id): return false
	if qinglan_departure_controller!=null and qinglan_departure_controller.try_arrival(point_id,trigger=="click"): return true
	if quest_story_controller!=null and quest_story_controller.try_arrival(point_id): return true
	if river_story_controller!=null and river_story_controller.try_arrival(point_id,trigger=="click",trigger=="arrival"): return true
	if mountain_side_controller!=null and mountain_side_controller.try_outing_arrival(point_id,trigger=="click",true): return true
	if herb_story_controller!=null and herb_story_controller.try_arrival(point_id,trigger=="click"): return true
	if homecoming_story_controller!=null and homecoming_story_controller.try_arrival(point_id,trigger=="click"): return true
	if mountain_side_controller!=null and mountain_side_controller.try_arrival(point_id,trigger=="click"): return true
	if fishing_net_story_controller!=null and fishing_net_story_controller.try_arrival(point_id,trigger=="click"): return true
	if river_bounty_controller!=null and river_bounty_controller.try_arrival(point_id,trigger=="click"): return true
	if old_bench_story_controller!=null and old_bench_story_controller.try_arrival(point_id,trigger=="click"): return true
	return false

func _try_start_event(point_id: String, trigger: String, stationary: bool, first_visit := false) -> bool:
	if not startup_error.is_empty() or is_world_map_open(): return false
	if not _point_accessible(point_id): return false
	if _try_start_story_event(point_id,trigger,stationary): return true
	return _start_registered_event(point_id,trigger,stationary,first_visit)

func _start_registered_event(point_id: String, trigger: String, stationary: bool, first_visit := false, direct_offer := false) -> bool:
	if trigger=="arrival" and QinglanDepartureQuest.peak_viewed(loadout,event_registry.by_point.get(point_id,"")): return false
	# A real exit takes over this point when the destination map becomes available.
	if stationary and point_id==travel.current_node_id and not event_state.is_active() and event_registry.guarded_points.has(point_id) and not exits_by_point.has(point_id):
		var guard: Dictionary = event_registry.events[event_registry.guarded_points[point_id]]
		if MapEventRegistry.Offering.passage_open(loadout,guard):
			status_header.show_save_notice(guard.offering.passage_hint)
			return true
	if event_state.try_start(point_id, travel.current_node_id, stationary, trigger, first_visit, false, direct_offer):
		RuntimeTrace.event("map.event", {"map": definition.id, "node": point_id, "event": event_state.active_id})
		travel.paused = true
		_end_drag()
		_clear_hover()
		_present_event_progress()
		return true
	return false

func _prepare_player_config() -> void:
	_player_config = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/player.json"))
	if not transfer_snapshot.is_empty():
		startup_appearance = MapPlayer.appearance_hint(transfer_snapshot)
	elif startup_appearance.is_empty():
		# Direct map entry has no session router to supply the hint.
		var path := MapLoadoutStore.session_path(inventory_save_path)
		startup_appearance = StartupResources.read_header(path).appearance

func _setup_player() -> void:
	if _player_config.is_empty(): _prepare_player_config()
	var config := _player_config
	_player_config = {}
	config.display_scale = float(config.display_scale)*float(definition.get("player_display_scale_multiplier",1.0))
	if not arrival_facing.is_empty():
		config.initial_facing = arrival_facing
	var positions := {}
	for point: MapRoutePoint in content.get_node("Points").get_children():
		positions[point.point_id] = content.to_local(point.global_position)
	var edges: Array[Dictionary] = []
	for route: MapRoute in content.get_node("Routes").get_children():
		route.sync_endpoints()
		var curve := Curve2D.new()
		curve.bake_interval = route.curve.bake_interval
		for i in route.curve.point_count:
			var p := route.curve.get_point_position(i)
			var mapped := content.to_local(route.to_global(p))
			var incoming := content.to_local(route.to_global(p + route.curve.get_point_in(i))) - mapped
			var outgoing := content.to_local(route.to_global(p + route.curve.get_point_out(i))) - mapped
			curve.add_point(mapped, incoming, outgoing)
		edges.append({"id": route.route_id, "from": route.get_node(route.start_point).point_id, "to": route.get_node(route.end_point).point_id, "curve": curve, "unopened": route.unopened})
	travel = MapTravelState.new()
	var start_id: String = arrival_point_id if not arrival_point_id.is_empty() else definition.get("start_point", config.start_point)
	startup_error = travel.configure(positions, edges, start_id, config.walk_speed, config.run_speed)
	if not startup_error.is_empty():
		push_error(startup_error)
		travel = null
		return
	player = MapPlayer.new()
	player.name = "MapPlayer"
	startup_error = player.configure(config, startup_appearance.gender, startup_appearance.level)
	if not startup_error.is_empty():
		push_error(startup_error)
		player.free()
		player = null
		travel = null
		return
	content.add_child(player)
	player.position = travel.map_position
	if definition.has("ambience"):
		var ambience := preload("res://scripts/map/map_ambience.gd").new()
		ambience.name = "MapAmbience"
		add_child(ambience)
		startup_error = ambience.configure(definition.ambience, travel)
		if not startup_error.is_empty(): return
	# Start with the player visible. Subsequent camera movement stays manual.
	content.position = map_viewport.size * 0.5 - player.position * content.scale
	_clamp_position()

func _sync_locator_glow(delta: float) -> void:
	if status_header == null or player == null: return
	var frame_size := player.sprite_frames.get_frame_texture(player.animation, player.frame).get_size()
	var body := Rect2(player.offset - frame_size * 0.5, frame_size)
	var bounds := content.transform * player.transform * body
	var outside := not Rect2(Vector2.ZERO, map_viewport.size).intersects(bounds)
	if quest_tracker_controller != null:
		var visible_body := map_viewport.get_transform() * bounds if not outside and player.is_visible_in_tree() else Rect2()
		quest_tracker_controller.sync_player_overlap(visible_body, delta)
	var recentering := _recenter_tween != null and _recenter_tween.is_running()
	status_header.set_locator_glow(outside and not recentering and player.is_visible_in_tree() and can_use_region_header_action())

func _process(delta: float) -> void:
	if not startup_error.is_empty(): return
	if guides != null: guides.sync()
	_sync_locator_glow(delta)
	if showing_location_names and (not is_visible_in_tree() or not _cursor_map_available() or MapPresentation.transitioning):
		_set_location_names(false)
	if loadout != null and not loadout.bonus_load_notice.is_empty() and status_header != null and _region_view_active():
		status_header.show_save_notice(loadout.bonus_load_notice, true)
		loadout.bonus_load_notice = ""
	if not Engine.is_editor_hint(): achievement_controller.tick(self)
	_sync_shortcut_visibility()
	if is_save_browser_open() or is_system_menu_open(): return
	if is_breakthrough_open():
		if not is_instance_valid(breakthrough_exit_dialog) or not breakthrough_exit_dialog.visible:
			breakthrough_session.advance(delta)
			breakthrough_screen.advance_ambient(delta)
		breakthrough_screen.refresh_rotation()
	if is_character_open() or is_companion_open() or is_task_open() or is_breakthrough_open() or is_save_browser_open() or is_system_menu_open(): return
	if not Engine.is_editor_hint():
		if cultivation_session != null: cultivation_session.advance(delta)
		if cultivation_dialog != null and cultivation_dialog.is_visible_in_tree():
			cultivation_dialog.scenery.advance(delta)
		elif cultivation_progress_dialog != null and cultivation_progress_dialog.is_visible_in_tree():
			cultivation_progress_dialog.scenery.advance(delta)
	if is_world_map_open() or is_map_panel_open() or is_exit_open():
		return
	if travel != null and player != null:
		if event_state == null or not event_state.is_active():
			if travel.mode != "idle" and not travel.paused and is_visible_in_tree() and _game_settings != null:
				_game_settings.request_smooth_frames()
			travel.advance(delta)
		player.present(travel)

# Detached data contract for the future ancient-tree achievement popup.
func get_achievement_view(include_future := false) -> Dictionary:
	if loadout==null: return {}
	var result := MapLoadoutState.Achievements.view(loadout,include_future)
	result.recovery_active=can_recover_achievements()
	result.error=achievement_controller.last_error
	return result

func can_recover_achievements() -> bool:
	if not can_save_timed_checkpoint() or get_tree().paused: return false
	if _cultivation_adjusting or _breakthrough_adjusting: return false
	if cultivation_session!=null and cultivation_session.active: return false
	# Only the persistent buttons are HUD. Their description pauses recovery.
	if is_instance_valid(shortcut_bar) and is_instance_valid(shortcut_bar.tooltip) and shortcut_bar.tooltip.is_visible_in_tree(): return false
	var exempt: Array=[map_viewport,status_header,shortcut_bar,get_node_or_null("Backdrop")]
	if quest_tracker_controller!=null: exempt.append(quest_tracker_controller.tracker)
	for child: Node in get_children():
		if AchievementController.visible_overlay(child,exempt): return false
	# Tooltip hosts are viewport siblings; native tooltip windows also block.
	var viewport := get_viewport()
	var host: Variant=viewport.get_meta(ItemTooltipHost.SOURCE_META,null)
	if is_instance_valid(host) and is_instance_valid(host.tooltip) and host.tooltip.is_visible_in_tree(): return false
	for window: Window in viewport.get_embedded_subwindows():
		if window.visible: return false
	return true

func _region_view_active() -> bool:
	if is_changing_realm(): return false
	if Engine.is_editor_hint() or not _location_active or not startup_error.is_empty() or loadout==null: return false
	if MapPresentation.transitioning or not is_visible_in_tree() or not can_process(): return false
	if is_system_menu_open() or is_save_browser_open() or is_world_map_open() or is_map_panel_open() or is_exit_open(): return false
	return event_state != null and travel != null

func _has_visible_modal_dialog(ignore_dialogue := false) -> bool:
	# Some view-only dialogs have no active event phase.
	for view in [dialogue,reward_dialog,chest_dialog,chest_observation_dialog,gathering_dialog,gathering_result,gathering_animation,rest_dialog,cultivation_dialog,cultivation_progress_dialog,shop_dialog,clinic_dialog,inn_dialog,encounter_dialog]:
		if ignore_dialogue and view == dialogue: continue
		if is_instance_valid(view) and view.is_visible_in_tree(): return true
	return false

func can_save_timed_checkpoint() -> bool:
	return _region_view_active() and not event_state.is_active() and not travel.paused and not _has_visible_modal_dialog()

func can_use_region_header_action(allow_quest_dialogue := false) -> bool:
	if not _region_view_active(): return false
	# Only the tracker fold control may operate over a quest conversation.
	var quest_dialogue := allow_quest_dialogue and event_state.active_id.begins_with("base.map_event.quest.") \
		and is_instance_valid(dialogue) and dialogue.is_visible_in_tree() and is_story_dialogue_open()
	if not quest_dialogue and (event_state.is_active() or travel.paused): return false
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	return not _has_visible_modal_dialog(quest_dialogue)

func _select_destination(pointer: Vector2) -> void:
	if is_character_open() or is_companion_open() or is_task_open() or is_breakthrough_open() or is_save_browser_open() or is_system_menu_open(): return
	if travel == null or is_world_map_open() or is_map_panel_open() or is_exit_open() or (event_state != null and event_state.is_active()):
		return
	var closest_id := _node_at(pointer)
	if not closest_id.is_empty():
		RuntimeTrace.event("map.destination", {"map": definition.id, "node": closest_id})
		if closest_id == travel.current_node_id and travel.map_position.is_equal_approx(travel.node_positions[closest_id]):
			# A click on the occupied node can advance its task immediately,
			# including while a queued route still marks travel as moving.
			travel.stop_at_current_node()
			if _try_start_event(closest_id, "click", true):
				return
		if _try_open_exit(closest_id):
			return
		if _try_start_event(closest_id, "click", travel.mode == "idle"):
			return
		travel.request_destination(closest_id)
		player.present(travel)

func in_map_sight(pointer: Vector2) -> bool:
	return _sight == null or not _sight.visible or _sight.in_range(
		(pointer - map_viewport.position - content.position) / content.scale)

func _node_at(pointer: Vector2) -> String:
	if not is_instance_valid(content) or not map_viewport.get_rect().has_point(pointer) or not in_map_sight(pointer):
		return ""
	if quest_tracker_controller!=null:
		var target: String = quest_tracker_controller.point_at_marker(pointer)
		if not target.is_empty(): return target
	var closest_id := ""
	var closest_distance := INF
	# Constant minimum hit target, expanding with the drawn marker when zoomed.
	var radius := maxf(18.0, 22.4 * content.scale.x + 4.0)
	for point: MapRoutePoint in content.get_node("Points").get_children():
		if not point.is_visible_in_tree(): continue
		var screen_position := map_to_screen(content.to_local(point.global_position))
		var distance := pointer.distance_to(screen_position)
		if distance <= radius and distance < closest_distance:
			closest_id = point.point_id
			closest_distance = distance
	if closest_id.is_empty() and _sight != null and _sight.visible:
		var local := (pointer - map_viewport.position - content.position) / content.scale
		return _sight.nearby_road(local, maxf(10.0 / content.scale.x, 12.0))
	return closest_id

func _refresh_cursor() -> void:
	if is_character_open() or is_companion_open() or is_task_open() or is_breakthrough_open() or is_save_browser_open() or is_system_menu_open(): return
	if is_world_map_open() or is_map_panel_open() or is_exit_open() or (event_state != null and event_state.is_active()):
		mouse_default_cursor_shape = Control.CURSOR_ARROW
	elif _dragging:
		mouse_default_cursor_shape = Control.CURSOR_MOVE
	else:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _node_at(_cursor_position).is_empty() else Control.CURSOR_ARROW

func _clear_hover() -> void:
	_cursor_position = Vector2(-1, -1)
	if sign_tooltip != null: sign_tooltip.dismiss()
	_refresh_cursor()

func cursor_hover_state(point: Vector2) -> int:
	if not _cursor_map_available():
		return GameCursorManager.State.NORMAL
	if not map_viewport.get_rect().has_point(point): return GameCursorManager.State.NORMAL
	if not _node_at(point).is_empty(): return GameCursorManager.State.INTERACT
	return GameCursorManager.State.NORMAL

func cursor_press_feedback_enabled(point: Vector2) -> bool:
	return (get_viewport().gui_get_hovered_control() == self and _cursor_map_available()
		and map_viewport.get_rect().has_point(point) and _cursor_can_pan() and _node_at(point).is_empty())

func _cursor_map_available() -> bool:
	return not (definition.is_empty() or is_save_browser_open() or is_system_menu_open()
		or is_world_map_open() or is_inventory_open() or is_technique_open() or is_character_open() or is_companion_open() or is_task_open()
		or is_breakthrough_open() or is_exit_open() or (event_state != null and event_state.is_active()))

func _cursor_can_pan() -> bool:
	var extent := _source_size() * content.scale
	return extent.x > map_viewport.size.x + 0.01 or extent.y > map_viewport.size.y + 0.01

func cursor_cancel_drag() -> void:
	_end_drag()

func _source_size() -> Vector2:
	return Vector2(definition["source_size"][0], definition["source_size"][1])

func _fit_scale() -> float:
	# 100% means the image width exactly fills the viewport.
	return size.x / _source_size().x

func map_to_screen(point: Vector2) -> Vector2:
	return map_viewport.position + content.position + point * content.scale

func _fit_map() -> void:
	if sign_tooltip != null: sign_tooltip.dismiss()
	if definition.is_empty() or size.x <= 0 or size.y <= 0:
		return
	var focus := _source_size() * 0.5
	if _last_view_size != Vector2.ZERO:
		focus = (_last_view_size * 0.5 - content.position) / content.scale
	var header_height := 0.0 if Engine.is_editor_hint() else MapStatusHeader.height_for_width(size.x)
	map_viewport.position = Vector2(0, header_height)
	map_viewport.size = Vector2(size.x, maxf(1.0, size.y - header_height))
	content.scale = Vector2.ONE * _fit_scale() * zoom_factor
	content.position = map_viewport.size * 0.5 - focus * content.scale
	_last_view_size = map_viewport.size
	_clamp_position()

func _clamp_position() -> void:
	_cancel_recenter()
	content.position = _bounded_position(content.position)
	_refresh_cursor()

func _bounded_position(candidate: Vector2) -> Vector2:
	var extent := _source_size() * content.scale
	for axis in 2:
		if extent[axis] <= map_viewport.size[axis]:
			candidate[axis] = 0.0 if axis == 1 else (map_viewport.size[axis] - extent[axis]) * 0.5
		else:
			candidate[axis] = clampf(candidate[axis], map_viewport.size[axis] - extent[axis], 0.0)
	return candidate

func _zoom_at(factor: float, anchor: Vector2) -> void:
	if sign_tooltip != null: sign_tooltip.dismiss()
	var next_zoom := clampf(factor, MIN_ZOOM, MAX_ZOOM)
	if is_equal_approx(next_zoom, zoom_factor):
		return
	if _game_settings != null and is_visible_in_tree(): _game_settings.request_smooth_frames()
	var local_anchor := anchor - map_viewport.position
	var map_position := (local_anchor - content.position) / content.scale
	zoom_factor = next_zoom
	content.scale = Vector2.ONE * _fit_scale() * zoom_factor
	content.position = local_anchor - map_position * content.scale
	_clamp_position()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and sign_tooltip != null: sign_tooltip.dismiss()
	if is_save_browser_open() or is_system_menu_open():
		accept_event()
		return
	if Engine.is_editor_hint() or definition.is_empty():
		return
	if is_world_map_open() or is_map_panel_open() or is_exit_open() or (event_state != null and event_state.is_active()):
		accept_event()
		return
	if event is InputEventMouse and not map_viewport.get_rect().has_point(event.position):
		_end_drag()
		_clear_hover()
		accept_event()
		return
	if event is InputEventMouse:
		_cursor_position = event.position
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_cancel_recenter()
				_pointer_down = true
				_dragging = false
				_suppress_click = false
				_press_position = event.position
				_drag_delta = Vector2.ZERO
			else:
				if _pointer_down and not _dragging and not _suppress_click and event.position.distance_to(_press_position) <= 6.0:
					_select_destination(event.position)
				_end_drag()
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			_suppress_click = true
			var direction := float(preload("res://scripts/settings/settings_input.gd").wheel_step(event.button_index))
			_zoom_at(zoom_factor * pow(ZOOM_STEP, direction), event.position)
			accept_event()
	elif event is InputEventMouseMotion and _pointer_down:
		# Also recover if the mouse was released outside the game window.
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_end_drag()
			return
		if not _dragging:
			_drag_delta += event.relative
			if _drag_delta.length() <= 6.0:
				_refresh_cursor()
				return
			_dragging = true
			if _cursor_can_pan(): get_node("/root/CursorManager").begin_drag(self, false)
			mouse_default_cursor_shape = Control.CURSOR_MOVE
			content.position += _drag_delta
		else:
			content.position += event.relative
		_clamp_position()
		accept_event()
	_refresh_cursor()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_stop_layer_chime()
		_set_location_names(false)
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED:
		achievement_controller.reset_tick()
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_on_foreground_changed(false)

func _on_foreground_changed(focused: bool) -> void:
	if focused or not is_inside_tree() or not is_node_ready(): return
	_set_location_names(false)
	if is_instance_valid(inventory_screen): inventory_screen.cancel_item_drag()
	if is_instance_valid(world_map): world_map.cursor_cancel_drag()
	_end_drag()
	_clear_hover()

func _end_drag() -> void:
	_cancel_recenter()
	_dragging = false
	_pointer_down = false
	if not Engine.is_editor_hint() and is_inside_tree():
		get_node("/root/CursorManager").end_drag(self)
		if get_viewport().gui_is_dragging(): get_node("/root/CursorManager").cancel_drag()
	_refresh_cursor()

func _resume_fullscreen_parent() -> void:
	if _cultivation_adjusting:
		_cultivation_adjusting = false
		if cultivation_session!=null: cultivation_session.suspend("inventory",false,WorldCalendar.current_day(loadout.calendar))
		cultivation_progress_dialog.show()
		status_header.map_title.hide()
		return
	player.play()


func _refresh_world_quest_markers() -> void:
	var targets := []
	for entry: Dictionary in QuestTracking.ordered(loadout.quest_tracking,QuestTracking.entries(loadout)):
		targets.append_array(QuestTracking.targets(entry))
	world_map.show_quest_targets(targets,false)

func diagnostic_context() -> Dictionary:
	var opened: Array = []
	for panel in ["system_menu", "save_browser", "world_map", "character", "companion", "task", "breakthrough", "inventory", "technique", "exit"]:
		if call("is_" + panel + "_open"): opened.append(panel)
	return {"map": definition.get("id", ""), "node": travel.current_node_id if travel != null else "", "travel_mode": travel.mode if travel != null else "", "travel_paused": travel.paused if travel != null else false, "panels": opened, "event": event_state.active_id if event_state != null else "", "startup_error": startup_error}
