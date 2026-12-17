extends "res://scripts/map/map_quest_story_controller.gd"
## Idle startup resumes only persisted dialogue; a new chapter needs a click/arrival.
var arrival_pending := false
var route_pending: Dictionary = {}
var route_restored := false
const ChoiceStyle = preload("res://scripts/map/map_task_choice_style.gd")
var choices: HBoxContainer
var fight_button: Button
var _trial_starting := false
var _choice_fade: Tween
var document: Control
var storage_notice: Control

func _event(scene: String) -> Dictionary:
	return QinglanDepartureQuest.event(scene,map.loadout)

func _ready() -> void:
	super._ready()
	if not map.startup_error.is_empty(): return
	map.travel.route_checkpoint_reached.connect(_route_checkpoint_reached)
	signs = preload("res://scripts/map/map_quest_signs.gd").new()
	signs.configure(map.content.get_node("Points"),map.sign_motion)
	choices = ChoiceStyle.create_row(map.dialogue)
	choices.z_index = 45
	choices.add_theme_constant_override("separation",20)
	choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(choices)
	for caption: String in ["开始考核","先做准备"]:
		var button := Button.new()
		button.text = caption
		ChoiceStyle.apply(button)
		button.set_meta("cursor_hover", func(_point: Vector2) -> int:
			return GameCursorManager.State.INTERACT if _trial_starting or not button.disabled else GameCursorManager.State.FORBIDDEN)
		choices.add_child(button)
		if caption=="开始考核":
			fight_button = button
			button.pressed.connect(start_trial)
		else: button.pressed.connect(finish)
	choices.hide()
	map.resized.connect(_layout_choices)
	map.dialogue.resized.connect(_layout_choices)
	refresh_signs()

func refresh_signs() -> void:
	if signs!=null: signs.show_task_at(QinglanDepartureQuest.marker_points(map.loadout,map.definition.id),"main")
	var trigger: Dictionary = QinglanDepartureQuest.data.get("route_triggers",{}).get("reunion",{})
	if trigger.is_empty(): return
	if QinglanDepartureQuest.route_available(map.loadout,map.definition.id):
		map.travel.set_route_checkpoint("qinglan_reunion",trigger.route_id,float(trigger.progress))
	else:
		map.travel.remove_route_checkpoint("qinglan_reunion",trigger.route_id)

func _route_checkpoint_reached(checkpoint_id: String, resume: Dictionary) -> void:
	if checkpoint_id!="qinglan_reunion" or not QinglanDepartureQuest.route_available(map.loadout,map.definition.id): return
	if map.event_state.is_active(): return
	route_pending = resume.duplicate(true)
	route_restored = true
	map.player.present(map.travel)
	begin("reunion")

func begin(scene: String) -> void:
	if scene=="garden_return" and QinglanDepartureQuest.story(map.loadout).active.is_empty():
		occupy(scene)
		var failure:=QinglanDepartureQuest.command(map.loadout,map.inventory_save_path,"garden_crossed",scene,map.travel.last_arrival)
		retry_begin=scene if not failure.is_empty() else ""
		if not failure.is_empty():
			var entry:=QinglanDepartureQuest.event(scene,map.loadout)
			map.dialogue.present(entry,"返岸进度未保存。请重试。"+failure,entry.line_speakers[0])
			return
		present()
		return
	if scene!="reunion" or route_pending.is_empty():
		super.begin(scene)
		return
	occupy(scene)
	var error := QinglanDepartureQuest.command(map.loadout,map.inventory_save_path,"begin_route",scene,route_pending)
	retry_begin = scene if not error.is_empty() else ""
	if not error.is_empty():
		var event := QinglanDepartureQuest.event(scene,map.loadout)
		map.dialogue.present(event,DialogueJournal.render_event_line(event,0,map.loadout.narrative)+"\n"+error,event.line_speakers[0])
		return
	present()

func record_arrival(point_id: String) -> void:
	arrival_pending = not QinglanDepartureQuest.arrival(map.loadout,map.definition.id,point_id).is_empty()
	if arrival_pending: set_process(true)

func _process(delta: float) -> void:
	# Completing main three at home merely exposes the red sign. It never chains
	# into this chapter, including a reload on the same untouched node.
	if QinglanDepartureQuest.story(map.loadout).active.is_empty() and not arrival_pending:
		set_process(false)
		return
	super._process(delta)

func try_arrival(point_id: String, clicked := false) -> bool:
	if map.event_state.is_active(): return owns_dialogue()
	if QinglanDepartureQuest.story(map.loadout).active.is_empty() and not QinglanDepartureQuest.point_allowed(map.loadout,map.definition.id,point_id): return false
	if point_id==QinglanDepartureQuest.data.battle.point_id:
		if QinglanDepartureQuest.training_ready(map.loadout) and (clicked or not map.loadout.narrative.flags.get(QinglanDepartureQuest.TRAINING_SEEN,false)):
			arrival_pending = false
			map.travel.stop_at_current_node()
			var had_training_seen: bool = map.loadout.narrative.flags.get(QinglanDepartureQuest.TRAINING_SEEN,false)
			var error := QinglanDepartureQuest.introduce_training(map.loadout,map.inventory_save_path)
			if error.is_empty() and not had_training_seen and map.loadout.narrative.flags.get(QinglanDepartureQuest.TRAINING_SEEN,false):
				map._saved_loadout_revision = map.loadout.revision
			_prepare_trial_encounter()
			map.event_state._active_snapshot.title = QinglanDepartureQuest.data.trial_rules.training_title
			map.event_state._active_snapshot.presentation.training_background = QinglanDepartureQuest.data.trial_rules.training_background
			map._present_event_progress()
			map.encounter_dialog.error_label.text = error
			return true
		if clicked and QinglanDepartureQuest.can_start_trial(map.loadout):
			show_trial_choice()
			return true
	var saved := QinglanDepartureQuest.story(map.loadout)
	if saved.active=="reunion" and not saved.get("route_resume",{}).is_empty():
		if saved.location.map_id!=map.definition.id: return false
		if not route_restored:
			if not map.travel.restore_route_checkpoint(QinglanDepartureQuest.clamp_route_resume(map.loadout,saved.route_resume,map.travel.adjacency)): return false
			route_restored = true
			map.player.present(map.travel)
			map.content.position = map.map_viewport.size*0.5-map.travel.map_position*map.content.scale
			map._clamp_position()
		present()
		return true
	var scene := QinglanDepartureQuest.arrival(map.loadout,map.definition.id,point_id)
	if scene.is_empty(): return false
	arrival_pending = false
	begin(scene)
	return true

func try_exit(point_id: String) -> bool:
	if not QinglanDepartureQuest.is_gate(map.definition.id,point_id): return false
	return try_arrival(point_id)

func record_peak_entry(event: Dictionary) -> void:
	var before: int = QinglanDepartureQuest.story(map.loadout).visited_peaks.size()
	var error := QinglanDepartureQuest.record_peak_visit(map.loadout,map.inventory_save_path,event.id)
	if not error.is_empty():
		map.location_view.progress_notice.text = "游览记录暂未保存，请重新进入："+error
		return
	var after: int = QinglanDepartureQuest.story(map.loadout).visited_peaks.size()
	if after==before: return
	map._saved_loadout_revision = map.loadout.revision
	map.location_view.progress_notice.text = QinglanDepartureQuest.data.exploration.complete_hint if QinglanDepartureQuest.all_peaks_visited(map.loadout) else "已游览%s（%d/%d）"%[event.title.get_slice("·",1),after,QinglanDepartureQuest.data.exploration.peaks.size()]
	refresh_signs()

func present() -> void:
	var saved := QinglanDepartureQuest.story(map.loadout)
	if saved.active.is_empty(): return
	occupy(saved.active,"reward" if saved.reward_pending else "dialogue")
	map.event_state.line_index = int(saved.line)
	map._saved_loadout_revision = map.loadout.revision
	var event := QinglanDepartureQuest.event(saved.active,map.loadout)
	if saved.reward_pending:
		map._ensure_event_views()
		map.dialogue.present(event,DialogueJournal.render_event_line(event,int(saved.line),map.loadout.narrative),event.line_speakers[saved.line],"dialogue_paused",int(saved.line))
		map.reward_dialog.present(QinglanDepartureQuest.reward_record(map.loadout),"灵石",false,false,false)
		map.reward_dialog.card.loadout = map.loadout
		return
	var notice: Dictionary = event.get("notices",{}).get(str(saved.line),{})
	if not notice.is_empty():
		map.event_state.phase = "dialogue_paused"
		var preceding := maxi(0,int(saved.line)-1)
		map.dialogue.present(event,DialogueJournal.render_event_line(event,preceding,map.loadout.narrative),event.line_speakers[preceding],"dialogue_paused",preceding)
		if storage_notice==null:
			storage_notice = load("res://scripts/map/map_exit_dialog.gd").new()
			storage_notice.name = "MotherStorageBagNotice"
			storage_notice.z_index = 100
			map.add_child(storage_notice)
			storage_notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			storage_notice.confirmed.connect(advance)
		storage_notice.present_notice(notice.text)
		return
	if storage_notice!=null: storage_notice.hide()
	var page: Dictionary = event.get("documents",{}).get(str(saved.line),{})
	if not page.is_empty():
		map.event_state.phase = "dialogue_paused"
		map.dialogue.dismiss()
		if document==null:
			document = preload("res://scripts/map/map_story_document.gd").new()
			map.add_child(document)
			document.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			document.continued.connect(advance)
		document.present(page,true)
		return
	if document!=null: document.hide()
	map.dialogue.present(event,DialogueJournal.render_event_line(event,int(saved.line),map.loadout.narrative),event.line_speakers[saved.line],"dialogue",int(saved.line))

func finish() -> void:
	if _trial_starting: return
	if document!=null: document.hide()
	if storage_notice!=null: storage_notice.hide()
	if choices!=null: choices.hide()
	arrival_pending = false
	route_pending.clear()
	route_restored = false
	set_process(false)
	super.finish()
	if map.mountain_side_controller!=null and map.travel.current_node_id==QinglanDepartureQuest.data.locations.clinic.point_id and "clinic" in QinglanDepartureQuest.story(map.loadout).done:
		map.mountain_side_controller.try_arrival(map.travel.current_node_id)
	if QinglanDepartureQuest.is_gate(map.definition.id,map.travel.current_node_id) and "gate" in QinglanDepartureQuest.story(map.loadout).done:
		map._try_open_exit(map.travel.current_node_id)

func show_trial_choice() -> void:
	_trial_starting = false
	if _choice_fade!=null: _choice_fade.kill()
	for button: Button in choices.get_children(): button.disabled = false
	occupy("trial_intro","dialogue_paused")
	var event := QinglanDepartureQuest.event("trial_intro",map.loadout)
	var replay := QinglanDepartureQuest.trial_replay_ready(map.loadout)
	fight_button.text = "再次挑战" if replay else "开始考核"
	var line: String = QinglanDepartureQuest.data.trial_rules.replay_choice_line if replay else QinglanDepartureQuest.data.trial_rules.choice_line
	map.dialogue.present(event,line,"base.npc.shaodingshan","dialogue_paused")
	fight_button.disabled = false
	choices.show()
	_layout_choices.call_deferred()

func advance() -> void:
	if storage_notice!=null and storage_notice.visible:
		var error := QinglanDepartureQuest.command(map.loadout,map.inventory_save_path,"advance")
		if not error.is_empty():
			storage_notice.show_error(error)
			return
		storage_notice.hide()
		if QinglanDepartureQuest.story(map.loadout).active.is_empty(): finish()
		else: present()
		return
	if document!=null and document.visible:
		if not document.can_continue(): return
		var error := QinglanDepartureQuest.command(map.loadout,map.inventory_save_path,"advance")
		if not error.is_empty():
			document.show_error(error)
			return
		if QinglanDepartureQuest.story(map.loadout).active.is_empty(): finish()
		else: present()
		return
	if QinglanDepartureQuest.story(map.loadout).reward_pending: return
	if (choices!=null and choices.visible) or map.event_state.phase=="encounter": return
	var previous: String = QinglanDepartureQuest.story(map.loadout).active
	super.advance()
	if previous=="garden_visit" and QinglanDepartureQuest.story(map.loadout).active.is_empty():
		# The dialogue authorizes this local escorted crossing, not free flight.
		map.travel.stop_at_current_node()
		map.travel.request_destination(QinglanDepartureQuest.data.locations.garden_landing.point_id)
	if previous=="garden_landing" and QinglanDepartureQuest.story(map.loadout).active.is_empty():
		# The landing dialogue has priority over the first automatic peak view.
		map._start_registered_event(map.travel.current_node_id,"arrival",true)
	if previous=="registration" and QinglanDepartureQuest.story(map.loadout).active.is_empty() and "registration" in QinglanDepartureQuest.story(map.loadout).done:
		# Wait for the player's next destination choice after registration.
		map.travel.stop_at_current_node()

func start_trial() -> void:
	if _trial_starting or not choices.visible or fight_button.disabled or not QinglanDepartureQuest.can_start_trial(map.loadout): return
	_trial_starting = true
	choices.stop_entrance()
	for button: Button in choices.get_children(): button.disabled = true
	map.dialogue.dismiss()
	_prepare_trial_encounter()
	# Keep both controls with the picture through its complete outgoing fade.
	_choice_fade = create_tween().set_ignore_time_scale(true)
	_choice_fade.tween_property(choices,"modulate:a",0.0,map.dialogue.picture.fade_out_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_choice_fade.finished.connect(func():
		choices.hide()
		_trial_starting = false
		map._start_encounter_battle.call_deferred(true))
	map.dialogue.picture.play_after_preparation_frame(_choice_fade)

func _prepare_trial_encounter() -> void:
	map._ensure_event_views()
	map.event_state.active_id = QinglanDepartureQuest.data.battle.id
	map.event_state._active_snapshot = QinglanDepartureQuest.data.battle.duplicate(true)
	map.event_state.phase = "encounter"
	map.travel.paused = true

func battle_error(message: String) -> void:
	show_trial_choice()
	map.dialogue.set_line_text(message,false)

func handle_choice_input(event: InputEvent) -> bool:
	if storage_notice!=null and storage_notice.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			advance()
			map.get_viewport().set_input_as_handled()
			return true
		return storage_notice.handle_confirmation_input(event)
	if document!=null and document.visible:
		if event is InputEventKey:
			if event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: advance()
			map.get_viewport().set_input_as_handled()
			return true
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
			map.get_viewport().set_input_as_handled()
			return true
		return false
	if choices==null or not choices.visible: return false
	if _trial_starting:
		map.get_viewport().set_input_as_handled()
		return true
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed):
		finish()
		map.get_viewport().set_input_as_handled()
		return true
	if event is InputEventKey:
		if event.keycode not in [KEY_TAB,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]: map.get_viewport().set_input_as_handled()
		return true
	return false

func _layout_choices() -> void:
	if choices!=null and not _trial_starting: ChoiceStyle.layout(choices,map)
