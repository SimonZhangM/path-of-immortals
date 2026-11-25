extends Node
## Adapter for the existing dialogue, picture, receipt and yellow-sign widgets.
const Quests = preload("res://scripts/quests/mountain_side_quests.gd")
var map: Control
var signs: RefCounted
var current_id := ""
var retry_scene := ""
var defer_button: Button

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
	refresh_signs()

func refresh_signs() -> void:
	if signs!=null: signs.show_task_at(Quests.marker_points(map.loadout,map.definition.id),"side")

func _process(_delta: float) -> void:
	if not map._location_active or MapPresentation.transitioning or not map.is_visible_in_tree(): return
	if not map.startup_error.is_empty() or map.event_state.is_active(): return
	if map.is_breakthrough_open() or map.is_inventory_open() or map.is_character_open() or map.is_task_open() or map.is_technique_open() or map.is_world_map_open() or map.is_system_menu_open() or map.is_save_browser_open() or map.is_exit_open(): return
	set_process(false)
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
	map.dialogue.present(event,DialogueJournal.render_text(event.lines[saved.line],map.loadout.narrative),event.line_speakers[saved.line],"dialogue_paused" if saved.reward_pending else "dialogue",int(saved.line))
	if saved.reward_pending:
		map._ensure_event_views()
		var kind := Quests.transfer_kind(map.loadout,current_id)
		var handover := kind in ["take_item","spend_coins"]
		map.reward_dialog.present(Quests.reward_record(map.loadout,current_id),"灵石" if kind.ends_with("coins") else "关键物品",handover,false,not handover)
		map.reward_dialog.card.loadout = map.loadout
		map.reward_dialog.card.mouse_filter = Control.MOUSE_FILTER_STOP
		if kind == "spend_coins":
			var cost: int = Quests.data.quests[current_id].scenes[saved.active].transfer.quantity
			map.reward_dialog.accept_button.get_node("AcceptCaption").text = "……" if map.loadout.spirit_stones < cost else "确认"
		_offer_deferral()

func advance() -> void:
	if not retry_scene.is_empty():
		begin(retry_scene)
		return
	var error := Quests.command(map.loadout,map.inventory_save_path,current_id,"advance")
	if not error.is_empty():
		map.dialogue.set_line_text(error,false)
		return
	if Quests.story(map.loadout,current_id).active.is_empty(): finish()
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
	if is_instance_valid(defer_button): defer_button.hide()
	if Quests.story(map.loadout,current_id).active.is_empty(): finish()
	else: present()

func _offer_deferral() -> void:
	if Quests.transfer_kind(map.loadout,current_id) == "spend_coins":
		if is_instance_valid(defer_button): defer_button.hide()
		return
	if defer_button==null:
		defer_button = Button.new()
		defer_button.position = Vector2(170,465)
		defer_button.size = Vector2(200,40)
		defer_button.add_theme_font_size_override("font_size",22)
		map.reward_dialog.canvas.add_child(defer_button)
		defer_button.pressed.connect(func():
			map.reward_dialog.hide()
			finish())
	defer_button.text = "稍后再来" if Quests.transfer_kind(map.loadout,current_id).ends_with("coins") else "先整理行囊"
	defer_button.show()

func finish() -> void:
	if is_instance_valid(defer_button): defer_button.hide()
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
