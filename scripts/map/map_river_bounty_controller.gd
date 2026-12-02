extends "res://scripts/map/map_quest_story_controller.gd"
## Shared notice location selects between the one-time bounty and monthly patrol.
const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")
const ChoiceStyle = preload("res://scripts/map/map_task_choice_style.gd")
const MENU_ID := "base.map_event.quest.hewanchuhuan.board_selection"
var choice_dialog: MapExitDialog
var notice_choices: HBoxContainer
var _offers: Array = []

func _event(scene: String) -> Dictionary:
	return Patrol.event(scene,map.loadout) if model==Patrol else super._event(scene)

func _menu_event() -> Dictionary:
	var event := RiverBountyQuest.event("notice")
	event.id = MENU_ID
	event.lines = ["来了？河湾除患、镇外巡护，你想先说哪一桩？"]
	event.line_speakers = ["base.npc.zhoubinghe"]
	return event

func _ready() -> void:
	super._ready()
	if not map.startup_error.is_empty(): return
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
	signs = preload("res://scripts/map/map_quest_signs.gd").new()
	signs.configure(map.content.get_node("Points"),map.sign_motion)
	refresh_signs()

func refresh_signs() -> void:
	if signs==null: return
	var points := RiverBountyQuest.marker_points(map.loadout,map.definition.id)
	for point: String in Patrol.marker_points(map.loadout,map.definition.id):
		if point not in points: points.append(point)
	signs.show_task_at(points,"commission")

func owns_dialogue() -> bool:
	return map.event_state.active_id.begins_with(RiverBountyQuest.PREFIX) or map.event_state.active_id.begins_with(Patrol.PREFIX)

func try_arrival(point_id: String, clicked := false) -> bool:
	if map.event_state.is_active(): return owns_dialogue()
	_offers.clear()
	for candidate: GDScript in [RiverBountyQuest,Patrol]:
		var scene: String = candidate.interaction(map.loadout,map.definition.id,point_id) if clicked else candidate.arrival(map.loadout,map.definition.id,point_id)
		if scene=="reminder" and not OldBenchQuest.arrival(map.loadout,map.definition.id,point_id).is_empty(): continue
		if scene.is_empty(): continue
		if not candidate.story(map.loadout).active.is_empty():
			model = candidate
			begin(scene)
			return true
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
	map.event_state.phase = "dialogue"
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
	leave.pressed.connect(finish)
	notice_choices.add_child(leave)
	notice_choices.show()
	_layout_choices.call_deferred()

func select_notice(index: int) -> void:
	if not notice_choices.visible or index<0 or index>=_offers.size(): return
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
	map._saved_loadout_revision = map.loadout.revision
	map.dialogue.present(event,DialogueJournal.render_text(event.lines[saved.line],map.loadout.narrative),event.line_speakers[saved.line],"dialogue_paused" if saved.choice_pending or saved.reward_pending else "dialogue",int(saved.line))
	if saved.reward_pending:
		map._ensure_event_views()
		map.reward_dialog.present(model.reward_record(map.loadout),"委托报酬",false,false)
		if model==RiverBountyQuest:
			map.reward_dialog.heading.text = "交付凭证"
			map.reward_dialog.accept_button.get_node("AcceptCaption").text = "确认交付"
	if saved.choice_pending:
		if choice_dialog==null:
			choice_dialog = MapExitDialog.new()
			map.add_child(choice_dialog)
			choice_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			choice_dialog.confirmed.connect(func(): choose(true))
			choice_dialog.cancelled.connect(func(): choose(false))
		choice_dialog.present_confirmation("接下本月镇外巡护？" if model==Patrol else "接下清理河湾兽患的悬赏？")

func choose(value: bool) -> void:
	choice_dialog.set_busy(true)
	var error: String = model.command(map.loadout,map.inventory_save_path,"choose_yes" if value else "choose_later")
	if not error.is_empty():
		choice_dialog.error_label.text = error
		choice_dialog.set_busy(false)
		return
	choice_dialog.hide()
	present()

func handle_choice_input(event: InputEvent) -> bool:
	if is_instance_valid(notice_choices) and notice_choices.visible and event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		finish()
		return true
	return choice_dialog.handle_confirmation_input(event) if is_instance_valid(choice_dialog) and choice_dialog.visible else false

func advance() -> void:
	if is_instance_valid(notice_choices) and notice_choices.visible: return
	if model.story(map.loadout).choice_pending: return
	super.advance()

func finish() -> void:
	set_process(false)
	if is_instance_valid(choice_dialog): choice_dialog.hide()
	if is_instance_valid(notice_choices): notice_choices.hide()
	super.finish()
