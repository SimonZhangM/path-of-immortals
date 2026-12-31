extends "res://scripts/map/map_quest_offer_controller.gd"
## Only prepare the shared chooser if the second commission is registered.
const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")
const MENU_ID := "base.map_event.quest.hewanchuhuan.board_selection"
var notice_choices: HBoxContainer
var _offers: Array = []

func _event(scene: String) -> Dictionary:
	return model.event(scene,map.loadout)

func _menu_event() -> Dictionary:
	var event := RiverBountyQuest.event("notice")
	event.id = MENU_ID
	event.lines = ["来了？河湾除患、镇外巡护，你想先说哪一桩？"]
	event.line_speakers = ["base.npc.zhoubinghe"]
	return event

func _ready() -> void:
	super._ready()
	if not map.startup_error.is_empty(): return
	signs = preload("res://scripts/map/map_quest_signs.gd").new()
	signs.configure(map.content.get_node("Points"),map.sign_motion)
	refresh_signs()
	if not Patrol.enabled(): return
	map.startup_error = Patrol.configuration_error()
	if not map.startup_error.is_empty(): return
	var registry := MapEventRegistry.new()
	for scene: String in Patrol.data.scenes:
		var event := Patrol.event(scene)
		registry.events[event.id] = event
	registry.events[MENU_ID] = _menu_event()
	map.startup_error = map.dialogue.prepare(registry)
	if not map.startup_error.is_empty(): return
	notice_choices = ChoiceStyle.create_row(map.dialogue)
	notice_choices.name = "CommissionChoices"
	notice_choices.z_index = 45
	map.add_child(notice_choices)
	map.resized.connect(_layout_choices)
	map.dialogue.picture.layout_changed.connect(_layout_choices)

func refresh_signs() -> void:
	if signs==null: return
	var points := RiverBountyQuest.marker_points(map.loadout,map.definition.id)
	for point: String in Patrol.marker_points(map.loadout,map.definition.id):
		if point not in points: points.append(point)
	signs.show_task_at(points,"commission")

func owns_dialogue() -> bool:
	return map.event_state.active_id.begins_with(RiverBountyQuest.PREFIX) or (Patrol.enabled() and map.event_state.active_id.begins_with(Patrol.PREFIX))

func try_arrival(point_id: String, clicked := false) -> bool:
	if not map.startup_error.is_empty() or signs == null: return false
	if map.event_state.is_active(): return owns_dialogue()
	_offers.clear()
	for candidate: GDScript in [RiverBountyQuest,Patrol]:
		if candidate==Patrol and not Patrol.enabled(): continue
		var scene: String = candidate.interaction(map.loadout,map.definition.id,point_id) if clicked else candidate.arrival(map.loadout,map.definition.id,point_id)
		if scene=="reminder" and not OldBenchQuest.arrival(map.loadout,map.definition.id,point_id).is_empty(): continue
		if scene.is_empty(): continue
		var has_active: bool = not candidate.story(map.loadout).active.is_empty() and (candidate!=Patrol or candidate.story(map.loadout).cycle==Patrol.month(map.loadout))
		if has_active:
			model = candidate
			begin(scene)
			return true
		# The route to the coop crosses the mayor's street. Keep new offers
		# on the sign while passing through, without deferring them.
		if scene=="notice" and not clicked and map.is_passing_to_quest_target(): continue
		_offers.append({"model":candidate,"scene":scene})
	if _offers.is_empty(): return false
	if _offers.size()==1:
		model = _offers[0].model
		begin(_offers[0].scene)
	else: _show_notice_choices()
	return true

func _show_notice_choices() -> void:
	var event := _menu_event()
	map.event_state.active_id = MENU_ID
	map.event_state._active_snapshot = event
	map.event_state.phase = "dialogue_paused"
	map.travel.paused = true
	map._end_drag()
	map._clear_hover()
	map.dialogue.present(event,event.lines[0],event.line_speakers[0],"dialogue_paused",0)
	for child in notice_choices.get_children():
		notice_choices.remove_child(child)
		child.queue_free()
	for i in _offers.size():
		var button := Button.new()
		button.text = "镇外巡护" if _offers[i].model==Patrol else "河湾除患"
		ChoiceStyle.apply(button)
		button.pressed.connect(select_notice.bind(i))
		notice_choices.add_child(button)
	var leave := Button.new()
	leave.text = "先离开"
	ChoiceStyle.apply(leave)
	leave.pressed.connect(_leave_board)
	notice_choices.add_child(leave)
	notice_choices.show()
	_layout_choices.call_deferred()

func _leave_board() -> void:
	if not ChoiceStyle.can_choose(notice_choices): return
	var before: int = map.loadout.revision
	var path: String = map.inventory_save_path
	var error := Patrol.leave_board(map.loadout,path)
	if not error.is_empty():
		map.dialogue.show_error(error)
		return
	if not path.is_empty() and map.loadout.revision == before + 1:
		map._mark_saved_revision(path,before + 1)
	finish()

func select_notice(index: int) -> void:
	if not ChoiceStyle.can_choose(notice_choices) or index<0 or index>=_offers.size(): return
	notice_choices.hide()
	model = _offers[index].model
	begin(_offers[index].scene)

func _layout_choices() -> void:
	if notice_choices!=null: ChoiceStyle.layout(notice_choices,map)

func present() -> void:
	if model==RiverBountyQuest and not RiverBountyQuest.enabled(): return
	var saved: Dictionary = model.story(map.loadout)
	if saved.active.is_empty(): return
	var event := _event(saved.active)
	occupy(saved.active,"reward" if saved.reward_pending else "dialogue")
	map.event_state.line_index = int(saved.line)
	map.dialogue.present(event,DialogueJournal.render_text(event.lines[saved.line],map.loadout.narrative),event.line_speakers[saved.line],"dialogue_paused" if saved.choice_pending or saved.reward_pending else "dialogue",int(saved.line))
	if saved.reward_pending:
		map._ensure_event_views()
		map.reward_dialog.present_completion(model.reward_record(map.loadout),false,map.loadout.growth,QuestState.completion_experience(model.data.get("rewards",[])))
		map.reward_dialog.card.loadout = map.loadout
		map.reward_dialog.card.mouse_filter = Control.MOUSE_FILTER_STOP
		if model==RiverBountyQuest:
			map.reward_dialog.heading.text = "交付凭证"
			map.reward_dialog.accept_button.get_node("AcceptCaption").text = "确认交付"
	if saved.choice_pending: _show_offer()

func has_street_choice() -> bool:
	if not ChoiceStyle.can_choose(notice_choices) and not ChoiceStyle.can_choose(choices): return false
	return map.travel.current_node_id == model.board().point_id

func handle_choice_input(event: InputEvent) -> bool:
	if is_instance_valid(notice_choices) and notice_choices.visible:
		var cancel_key: bool = event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE
		var cancel_mouse: bool = event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed
		if cancel_key or cancel_mouse:
			if not (event is InputEventKey and event.echo): _leave_board()
			if map.is_inside_tree(): map.get_viewport().set_input_as_handled()
			return true
		if event is InputEventKey:
			if event.keycode not in [KEY_TAB,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN] and map.is_inside_tree():
				map.get_viewport().set_input_as_handled()
			return true
		return false
	return super.handle_choice_input(event)

func advance() -> void:
	if is_instance_valid(notice_choices) and notice_choices.visible: return
	if model.story(map.loadout).choice_pending: return
	super.advance()

func finish() -> void:
	set_process(false)
	if is_instance_valid(notice_choices): notice_choices.hide()
	super.finish()
