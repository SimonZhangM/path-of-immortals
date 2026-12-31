extends Node
## Reuses the map dialogue/reward views and modal gate; no second dialogue UI.
## Preserve the original short opening beat regardless of avatar loop length.
const WAKE_INTRO_SECONDS := 1.3
var map: Control
var model: GDScript = preload("res://scripts/quests/quest_story.gd")
var waiting_idle := false
var retry_begin := ""
var signs: RefCounted
var recovery_dialog: MapExitDialog
const ReplyStyle = preload("res://scripts/map/map_task_choice_style.gd")
var reply_row: HBoxContainer

func _event(scene: String) -> Dictionary:
	if model in [HomecomingQuest,MerchantRoadQuest,QinglanDepartureQuest]:
		return model.event(scene,map.loadout)
	return model.event(scene)

func _ready() -> void:
	if not map.startup_error.is_empty():
		set_process(false)
		return
	var cfg_error: String = model.configuration_error()
	if not cfg_error.is_empty():
		map.startup_error = cfg_error
		set_process(false)
		return
	var registry := MapEventRegistry.new()
	for scene: String in model.data.scenes:
		var event: Dictionary = _event(scene)
		registry.events[event.id] = event
	var dialogue_error: String = map.dialogue.prepare(registry)
	if not dialogue_error.is_empty():
		map.startup_error = dialogue_error
		set_process(false)
		return
	if model in [QuestStory,FishingNetQuest,MerchantRoadQuest]:
		signs = preload("res://scripts/map/map_quest_signs.gd").new()
		signs.configure(map.content.get_node("Points"), map.sign_motion)
	map.loadout.changed.connect(refresh_signs)
	refresh_signs()

func refresh_signs() -> void:
	if signs==null: return
	var points: Array[String] = []
	if model==MerchantRoadQuest:
		for location: Dictionary in [MerchantRoadQuest.data.road,MerchantRoadQuest.data.shop]:
			if map.definition.id==location.map_id and not MerchantRoadQuest.arrival(map.loadout,location.map_id,location.point_id).is_empty(): points.append(location.point_id)
		signs.show_task_at(points,"side")
		return
	if model==FishingNetQuest:
		if map.definition.id==FishingNetQuest.data.dock.map_id:
			for location: Dictionary in [FishingNetQuest.data.dock,FishingNetQuest.data.reef]:
				if not FishingNetQuest.arrival(map.loadout,location.map_id,location.point_id).is_empty(): points.append(location.point_id)
		signs.show_task_at(points,"side")
		return
	if map.definition.id==model.data.shop.map_id and (model.actionable_shop(map.loadout) or HomecomingQuest.available(map.loadout)):
		points.append(model.data.shop.point_id)
	if map.definition.id==HomecomingQuest.data.home.map_id and (HomecomingQuest.guidance_available(map.loadout) or HomecomingQuest.preparation_available(map.loadout) or HomecomingQuest.rejoice_available(map.loadout)):
		points.append(HomecomingQuest.data.home.point_id)
	signs.show_task_at(points,"main")

func _process(_delta: float) -> void:
	# Staged loading disables this node until the loading cover has disappeared.
	if not map._location_active or MapPresentation.transitioning or not map.is_visible_in_tree(): return
	if map.is_changing_realm(): return
	if not map.startup_error.is_empty() or map.event_state.is_active(): return
	if map.is_map_panel_open() or map.is_world_map_open() or map.is_system_menu_open() or map.is_save_browser_open() or map.is_exit_open(): return
	set_process(false)
	var saved: Dictionary = model.story(map.loadout)
	if model==QuestStory and saved.wake_pending and map.definition.id==model.data.home.map_id and map.travel.current_node_id==model.data.home.point_id:
		waiting_idle = true
		occupy("wake","quest_idle")
		map.travel.stop_at_current_node()
		map.travel.paused = true
		map.player.stop()
		map.player.play("idle")
		map.player.set_frame_and_progress(0,0.0)
		var intro_timer := Timer.new()
		intro_timer.one_shot = true
		intro_timer.wait_time = WAKE_INTRO_SECONDS
		intro_timer.ignore_time_scale = true
		add_child(intro_timer)
		intro_timer.timeout.connect(_idle_finished)
		intro_timer.timeout.connect(intro_timer.queue_free)
		intro_timer.start()
	else:
		try_arrival(map.travel.current_node_id)

func _idle_finished() -> void:
	if not waiting_idle: return
	waiting_idle = false
	if not is_instance_valid(map) or not map._location_active or not map.is_visible_in_tree() or not map.startup_error.is_empty() or MapPresentation.transitioning:
		return
	if map.is_map_panel_open() or map.is_world_map_open() or map.is_system_menu_open() or map.is_save_browser_open() or map.is_exit_open():
		if map.event_state.active_id == model.PREFIX + "wake" and map.event_state.phase == "quest_idle":
			map.event_state.active_id = ""
			map.event_state.phase = ""
			map.event_state._active_snapshot = {}
			map.travel.paused = false
		set_process(true)
		return
	begin("wake")

func owns_dialogue() -> bool:
	return map.event_state.active_id.begins_with(model.PREFIX)

func occupy(scene: String, phase := "dialogue") -> void:
	map.event_state.active_id = model.PREFIX+scene
	map.event_state._active_snapshot = _event(scene)
	map.event_state.phase = phase
	map.travel.paused = true
	map._end_drag()
	map._clear_hover()

func try_arrival(point_id: String, clicked := false) -> bool:
	if map.event_state.is_active(): return owns_dialogue()
	# A quest's authoritative marker targets also authorize arrival interaction.
	# Do not infer eligibility from a visible sprite or auto-open unmarked chats.
	var marked: bool = model.has_method("marker_points") and point_id in model.marker_points(map.loadout,map.definition.id)
	var scene: String = model.interaction(map.loadout,map.definition.id,point_id) if (clicked or marked) and model.has_method("interaction") else model.arrival(map.loadout,map.definition.id,point_id)
	if scene.is_empty(): return false
	begin(scene)
	return true

# Reopening the same cursor is a no-op. Presentation alone cannot certify
# that an unrelated pending discovery reached the working file.
func _story_command(action: String, scene := "", route: Dictionary = {}) -> String:
	var before: int = map.loadout.revision
	var path: String = map.inventory_save_path
	var error: String
	if route.is_empty():
		error = model.command(map.loadout,path,action,scene)
	else:
		error = model.command(map.loadout,path,action,scene,route)
	# A commit publishes one restore. A listener may already have dirtied the next revision.
	if error.is_empty() and not path.is_empty() and map.loadout.revision == before + 1:
		map._mark_saved_revision(path,before + 1)
	return error

func begin(scene: String) -> void:
	if model==QuestStory and scene!="wake" and scene!=QuestStory.arrival(map.loadout,map.definition.id,map.travel.current_node_id): return
	if model==FishingNetQuest and scene=="returning" and FishingNetQuest.net_unit(map.loadout).is_empty() and not FishingNetQuest.story(map.loadout).net_returned:
		occupy(scene)
		_show_recovery("请将渔网放回行囊，再交给许伯。")
		return
	occupy(scene)
	var error: String = _story_command("begin",scene)
	retry_begin = scene if not error.is_empty() else ""
	if not error.is_empty():
		var event: Dictionary = _event(scene)
		map.dialogue.present(event,DialogueJournal.render_event_line(event,0,map.loadout.narrative),event.line_speakers[0])
		map.dialogue.show_error(error)
		return
	present()

func _show_recovery(message: String) -> void:
	if recovery_dialog==null:
		recovery_dialog = MapExitDialog.new()
		map.add_child(recovery_dialog)
		recovery_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		recovery_dialog.confirmed.connect(_confirm_recovery)
	recovery_dialog.present_notice(message)

func _confirm_recovery() -> void:
	if is_instance_valid(recovery_dialog): recovery_dialog.hide()
	finish()

func handle_recovery_input(event: InputEvent) -> bool:
	if is_instance_valid(recovery_dialog) and recovery_dialog.visible:
		return recovery_dialog.handle_confirmation_input(event)
	return false

func advance() -> void:
	if reply_row!=null and reply_row.visible: return
	if waiting_idle: return
	if is_instance_valid(recovery_dialog) and recovery_dialog.visible: return
	if model.story(map.loadout).get("reward_pending", false): return
	if not retry_begin.is_empty():
		begin(retry_begin)
		return
	var error: String = _story_command("advance")
	if not error.is_empty():
		map.dialogue.show_error(error)
		return
	if model.story(map.loadout).active.is_empty(): finish()
	else: present()

func present() -> void:
	var saved: Dictionary = model.story(map.loadout)
	if saved.active.is_empty(): return
	occupy(saved.active,"reward" if saved.reward_pending else "dialogue")
	map.event_state.line_index = int(saved.line)
	if saved.reward_pending:
		map._ensure_event_views()
		var rewards: Array = QuestState.definition.rewards if model==QuestStory else model.data.rewards
		var xp := QuestState.completion_experience(rewards)
		if model==HomecomingQuest and saved.active=="rejoice":
			map.dialogue.dismiss()
			map.reward_dialog.present_experience(map.loadout.growth,xp)
			return
		var record: Dictionary = model.reward_record(map.loadout)
		if model in [HomecomingQuest,FishingNetQuest]:
			var event: Dictionary = _event(saved.active)
			map.dialogue.present(event,DialogueJournal.render_event_line(event,int(saved.line),map.loadout.narrative),event.line_speakers[saved.line],"dialogue_paused",int(saved.line))
			var handover: bool = model==FishingNetQuest and FishingNetQuest.handing_over(map.loadout)
			if model==FishingNetQuest and saved.active=="returning" and not handover:
				map.reward_dialog.present_completion(record,false,map.loadout.growth,xp)
			else:
				map.reward_dialog.present(record,"关键物品",handover,false,not handover)
			map.reward_dialog.card.loadout = map.loadout
			map.reward_dialog.card.mouse_filter = Control.MOUSE_FILTER_STOP
			if handover and FishingNetQuest.net_unit(map.loadout).is_empty():
				map.reward_dialog.error_label.text = "请将渔网放回行囊，再交给许伯。"
				map.reward_dialog.accept_button.get_node("AcceptCaption").text = "返回取网"
		else:
			map.dialogue.dismiss()
			map.reward_dialog.present_completion(record,true,map.loadout.growth,xp)
			if model==QuestStory and QuestState.delivery_units(map.loadout).is_empty():
				map.reward_dialog.error_label.text = "行囊中需要苦艾叶、溪露苔各三株。备齐后再来找叶伯。"
				map.reward_dialog.accept_button.get_node("AcceptCaption").text = "返回补药"
			elif model==HerbQuest and not HerbQuest.ready(map.loadout):
				map.reward_dialog.error_label.text = "行囊中需要止血草%d株，请备齐后继续交付。" % HerbQuest.required_quantity()
				map.reward_dialog.accept_button.get_node("AcceptCaption").text = "返回补药"
	else:
		var event: Dictionary = _event(saved.active)
		_present_line(event,int(saved.line))

func _present_line(event: Dictionary, index: int) -> void:
	var asking: bool = event.has("replies") and index==event.choice_line
	if asking: map.event_state.phase = "dialogue_paused"
	map.dialogue.present(event,DialogueJournal.render_event_line(event,index,map.loadout.narrative),event.line_speakers[index],map.event_state.phase,index)
	if not asking:
		if reply_row!=null: reply_row.hide()
		return
	# Each controller owns one prompt. Reuse the shared row so the story menu
	# suspends its entrance and restores the player's focused button.
	if reply_row==null:
		reply_row = ReplyStyle.create_row(map.dialogue)
		reply_row.z_index = 45
		reply_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map.add_child(reply_row)
		for key: String in event.replies:
			var button := Button.new()
			ReplyStyle.apply(button)
			button.get_theme_stylebox("focus").modulate_color = Color(1.2,1.2,1.2)
			button.text = event.replies[key].label
			button.pressed.connect(_answer_story.bind(key))
			reply_row.add_child(button)
		map.resized.connect(_layout_replies,CONNECT_DEFERRED)
		map.dialogue.picture.resized.connect(_layout_replies,CONNECT_DEFERRED)
	if not reply_row.visible:
		reply_row.show()
		reply_row.get_child(0).grab_focus()
	_layout_replies()

func _layout_replies() -> void:
	if reply_row.visible: ReplyStyle.layout(reply_row,map)

func _answer_story(key: String) -> void:
	if not ReplyStyle.can_choose(reply_row) or not owns_dialogue(): return
	var error := _story_command("choose",key)
	if not error.is_empty():
		map.dialogue.show_error(error)
		return
	reply_row.hide()
	present()

func handle_reply_input(event: InputEvent) -> bool:
	if reply_row==null or not reply_row.visible: return false
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		return true
	if not event is InputEventKey: return false
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo or not ReplyStyle.can_choose(reply_row): return true
	var buttons := reply_row.get_children()
	var index := maxi(0,buttons.find(get_viewport().gui_get_focus_owner()))
	match event.keycode:
		KEY_LEFT,KEY_UP: buttons[posmod(index-1,buttons.size())].grab_focus()
		KEY_RIGHT,KEY_DOWN,KEY_TAB: buttons[(index+1)%buttons.size()].grab_focus()
		KEY_SPACE,KEY_ENTER,KEY_KP_ENTER: buttons[index].pressed.emit()
	return true

func accept_reward() -> void:
	if not model.story(map.loadout).reward_pending or map.reward_dialog.accept_button.disabled: return
	map.reward_dialog.accept_button.disabled = true
	var action := "accept"
	if model==QuestStory and QuestState.delivery_units(map.loadout).is_empty():
		action = "return_for_medicine"
	elif model==HerbQuest and not HerbQuest.ready(map.loadout):
		action = "return_for_medicine"
	elif model==FishingNetQuest and FishingNetQuest.handing_over(map.loadout) and FishingNetQuest.net_unit(map.loadout).is_empty():
		action = "return_for_net"
	var error: String = _story_command(action)
	if not error.is_empty():
		map.reward_dialog.error_label.text = error
		map.reward_dialog.accept_button.disabled = false
		return
	if action=="accept": map.reward_dialog.play_transfer_pick()
	map.reward_dialog.hide()
	if model==HomecomingQuest and QinglanDepartureQuest.story(map.loadout).active=="mother":
		map.qinglan_departure_controller.present()
	elif model.story(map.loadout).active.is_empty(): finish()
	else: present()

func finish() -> void:
	if reply_row!=null: reply_row.hide()
	if is_instance_valid(recovery_dialog): recovery_dialog.hide()
	map.dialogue.dismiss()
	map.event_state.active_id = ""
	map.event_state.phase = ""
	map.event_state.line_index = 0
	map.event_state._active_snapshot = {}
	map.travel.paused = false
	refresh_signs()
	# Arrival may contain the area intro followed by its first herb observation.
	if model==QuestStory: try_arrival(map.travel.current_node_id)

func after_gathering() -> void:
	if map.event_state.is_active(): return
	var scene := QuestStory.arrival(map.loadout,map.definition.id,map.travel.current_node_id)
	if scene in QuestStory.story(map.loadout).pending: begin(scene)
