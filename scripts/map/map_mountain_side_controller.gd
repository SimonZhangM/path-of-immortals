extends Node
## Adapter for the existing dialogue, picture, receipt and yellow-sign widgets.
const Quests = preload("res://scripts/quests/mountain_side_quests.gd")
var map: Control
var signs: RefCounted
var current_id := ""
var retry_scene := ""
const ChoiceStyle = preload("res://scripts/map/map_task_choice_style.gd")
var choices: HBoxContainer
var deferral_line := -1
var clinic_notice := false

func _ready() -> void:
	map.startup_error = Quests.configuration_error()
	if not map.startup_error.is_empty(): return
	var registry := MapEventRegistry.new()
	for id: String in Quests.IDS:
		for key: String in Quests.data.quests[id].scenes:
			if Quests.data.quests[id].scenes[key].location.map_id!=map.definition.id: continue
			var event := Quests.event(id,key)
			registry.events[event.id] = event
	map.startup_error = map.dialogue.prepare(registry)
	if not map.startup_error.is_empty(): return
	signs = preload("res://scripts/map/map_quest_signs.gd").new()
	signs.configure(map.content.get_node("Points"),map.sign_motion)
	map.loadout.changed.connect(refresh_signs)
	choices = ChoiceStyle.create_row(map.dialogue)
	choices.z_index = 45
	choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(choices)
	for action: String in ["agree","defer"]:
		var button := Button.new()
		ChoiceStyle.apply(button)
		choices.add_child(button)
		button.pressed.connect(_choose.bind(action))
	choices.hide()
	map.resized.connect(_layout_choices)
	map.dialogue.resized.connect(_layout_choices)
	refresh_signs()

func _layout_choices() -> void:
	if choices!=null: ChoiceStyle.layout(choices,map)

func handle_choice_input(event: InputEvent) -> bool:
	if choices==null or not choices.visible: return false
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed):
		_choose("defer")
		map.get_viewport().set_input_as_handled()
		return true
	if event is InputEventKey:
		if event.keycode not in [KEY_TAB,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]: map.get_viewport().set_input_as_handled()
		return true
	return false

func _choose(action: String) -> void:
	var error := Quests.command(map.loadout,map.inventory_save_path,current_id,action)
	if not error.is_empty():
		map.dialogue.set_line_text(error,false)
		return
	choices.hide()
	if action=="defer":
		deferral_line = 0
		_present_deferral()
	else: present()

func _present_deferral() -> void:
	var event := Quests.current_event(map.loadout,current_id)
	map.event_state.phase = "dialogue"
	map.dialogue.present(event,event.defer_lines[deferral_line],event.defer_speakers[deferral_line],"dialogue",map.event_state.line_index)

func refresh_signs() -> void:
	if signs!=null: signs.show_task_at(Quests.marker_points(map.loadout,map.definition.id),"side")

func _process(_delta: float) -> void:
	if not map._location_active or MapPresentation.transitioning or not map.is_visible_in_tree(): return
	if not map.startup_error.is_empty() or map.event_state.is_active(): return
	if map.is_breakthrough_open() or map.is_inventory_open() or map.is_character_open() or map.is_task_open() or map.is_technique_open() or map.is_world_map_open() or map.is_system_menu_open() or map.is_save_browser_open() or map.is_exit_open(): return
	set_process(false)
	if not QinglanDepartureQuest.arrival(map.loadout,map.definition.id,map.travel.current_node_id).is_empty(): return
	try_arrival(map.travel.current_node_id)

func owns_dialogue() -> bool:
	return map.event_state.active_id.begins_with(Quests.PREFIX)

func try_arrival(point: String, clicked := false) -> bool:
	if map.event_state.is_active(): return owns_dialogue()
	var next := Quests.interaction(map.loadout,map.definition.id,point,clicked)
	if next.is_empty(): return false
	current_id = next.id
	begin(next.scene)
	return true

func try_outing_arrival(point: String, clicked := false, include_invitation := false) -> bool:
	if map.event_state.is_active(): return owns_dialogue()
	var next := Quests.interaction(map.loadout,map.definition.id,point,clicked)
	if not next.is_empty() and next.id in Quests.CHARACTERS and (Quests.outing_away(map.loadout,next.id) or (include_invitation and clicked and not Quests.story(map.loadout,next.id).active.is_empty())):
		return try_arrival(point,clicked)
	if Quests.outing_away(map.loadout,Quests.QINGHE) and map.loadout.map_location==Quests.data.quests[Quests.QINGHE].scenes.invite.location:
		if clicked:
			clinic_notice = true
			var event := Quests.event(Quests.QINGHE,"invite")
			map.event_state.active_id = event.id
			map.event_state._active_snapshot = event
			map.event_state.phase = "dialogue"
			map.travel.paused = true
			map._end_drag()
			map._clear_hover()
			map.dialogue.present(event,"（门边还挂着清禾留下的纸条。今日约好了出门走走，先陪她把这段路走完吧。）","base.map_player.chen_yu")
		return true
	return false

func begin(key: String) -> void:
	var error := Quests.command(map.loadout,map.inventory_save_path,current_id,"begin",key)
	retry_scene = key if not error.is_empty() else ""
	if not error.is_empty():
		var event := Quests.event(current_id,key)
		map.event_state.active_id = event.id
		map.event_state.phase = "dialogue"
		map.travel.paused = true
		map.dialogue.present(event,event.lines[0]+"\n"+error,event.line_speakers[0])
		return
	present()

func present() -> void:
	var saved := Quests.story(map.loadout,current_id)
	if saved.active.is_empty(): return
	var event := Quests.current_event(map.loadout,current_id)
	map.event_state.active_id = event.id
	map.event_state._active_snapshot = event
	map.event_state.phase = "reward" if saved.reward_pending else "dialogue"
	map.event_state.line_index = int(saved.line)
	map.travel.paused = true
	map._end_drag()
	map._clear_hover()
	map._saved_loadout_revision = map.loadout.revision
	var choosing := Quests.choosing(map.loadout,current_id)
	if choosing: map.event_state.phase = "dialogue_paused"
	map.dialogue.present(event,DialogueJournal.render_text(event.lines[saved.line],map.loadout.narrative),event.line_speakers[saved.line],"dialogue_paused" if saved.reward_pending or choosing else "dialogue",int(saved.line))
	choices.visible = choosing
	if choosing:
		choices.get_child(0).text = event.choice_accept
		choices.get_child(1).text = event.choice_defer
		_layout_choices.call_deferred()
	if saved.reward_pending:
		map._ensure_event_views()
		var kind := Quests.transfer_kind(map.loadout,current_id)
		var handover := kind in ["take_item","spend_coins"]
		map.reward_dialog.present(Quests.reward_record(map.loadout,current_id),"灵石" if kind.ends_with("coins") else "关键物品",handover,false,not handover and event.get("transfer",{}).get("allow_deferral",true))
		map.reward_dialog.card.loadout = map.loadout
		map.reward_dialog.card.mouse_filter = Control.MOUSE_FILTER_STOP
		if kind == "spend_coins":
			var cost: int = Quests.data.quests[current_id].scenes[saved.active].transfer.quantity
			map.reward_dialog.accept_button.get_node("AcceptCaption").text = "……" if map.loadout.spirit_stones < cost else "确认"

func advance() -> void:
	if clinic_notice:
		finish()
		return
	if deferral_line>=0:
		deferral_line += 1
		if deferral_line>=Quests.current_event(map.loadout,current_id).defer_lines.size(): finish()
		else: _present_deferral()
		return
	if choices!=null and choices.visible: return
	if not retry_scene.is_empty():
		begin(retry_scene)
		return
	var previous: String = Quests.story(map.loadout,current_id).active
	var error := Quests.command(map.loadout,map.inventory_save_path,current_id,"advance")
	if not error.is_empty():
		map.dialogue.set_line_text(error,false)
		return
	if Quests.story(map.loadout,current_id).active.is_empty():
		var continuation: String = Quests.data.quests[current_id].scenes[previous].get("continues_to","")
		if not continuation.is_empty(): begin(continuation)
		else: finish()
	else: present()

func accept_reward() -> void:
	if not Quests.story(map.loadout,current_id).reward_pending or map.reward_dialog.accept_button.disabled: return
	map.reward_dialog.accept_button.disabled = true
	var error := Quests.command(map.loadout,map.inventory_save_path,current_id,"accept")
	if not error.is_empty():
		map.reward_dialog.error_label.text = error
		map.reward_dialog.accept_button.disabled = false
		return
	map.reward_dialog.pick_sound.play()
	map.reward_dialog.hide()
	if Quests.story(map.loadout,current_id).active.is_empty(): finish()
	else: present()

func finish() -> void:
	clinic_notice = false
	if choices!=null: choices.hide()
	deferral_line = -1
	map.dialogue.dismiss()
	map.event_state.active_id = ""
	map.event_state.phase = ""
	map.event_state.line_index = 0
	map.event_state._active_snapshot = {}
	map.travel.paused = false
	map._saved_loadout_revision = map.loadout.revision
	current_id = ""
	retry_scene = ""
	set_process(false)
	refresh_signs()
