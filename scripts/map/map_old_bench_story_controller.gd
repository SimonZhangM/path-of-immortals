extends "res://scripts/map/map_quest_offer_controller.gd"
var arrived_now := false

func _ready() -> void:
	super._ready()
	if not map.startup_error.is_empty(): return
	signs = preload("res://scripts/map/map_quest_signs.gd").new()
	signs.configure(map.content.get_node("Points"),map.sign_motion)
	refresh_signs()

func refresh_signs() -> void:
	if signs==null: return
	var points := OldBenchQuest.marker_points(map.loadout,map.definition.id)
	signs.show_task_at(points,"side")

func record_arrival(point_id: String) -> void:
	arrived_now = true
	set_process(true)

func try_arrival(point_id: String, clicked := false) -> bool:
	if map.event_state.is_active(): return owns_dialogue()
	var scene := OldBenchQuest.interaction(map.loadout,map.definition.id,point_id) if clicked else OldBenchQuest.arrival(map.loadout,map.definition.id,point_id)
	# Deferred offers reopen on a later real arrival at the yellow marker.
	if arrived_now and scene.is_empty() and point_id in OldBenchQuest.marker_points(map.loadout,map.definition.id):
		scene = OldBenchQuest.interaction(map.loadout,map.definition.id,point_id)
	arrived_now = false
	if scene.is_empty(): return false
	begin(scene)
	return true

func present() -> void:
	var saved := OldBenchQuest.story(map.loadout)
	if saved.active.is_empty(): return
	var event := OldBenchQuest.event(saved.active)
	occupy(saved.active,"reward" if saved.reward_pending else "dialogue")
	map.event_state.line_index = int(saved.line)
	map._saved_loadout_revision = map.loadout.revision
	var paused: bool = saved.reward_pending or saved.choice_pending
	map.dialogue.present(event,DialogueJournal.render_event_line(event,int(saved.line),map.loadout.narrative),event.line_speakers[saved.line],"dialogue_paused" if paused else "dialogue",int(saved.line))
	if saved.reward_pending:
		map._ensure_event_views()
		var handover := OldBenchQuest.handing_over(map.loadout)
		map.reward_dialog.present(OldBenchQuest.reward_record(map.loadout),"关键物品",handover,false,not handover)
		map.reward_dialog.card.loadout = map.loadout
		map.reward_dialog.card.mouse_filter = Control.MOUSE_FILTER_STOP
		if handover and OldBenchQuest.tool_unit(map.loadout).is_empty():
			map.reward_dialog.error_label.text = OldBenchQuest.missing_tool_text(saved.active)
			map.reward_dialog.accept_button.get_node("AcceptCaption").text = "返回取物"
	if saved.choice_pending: _show_offer()

func advance() -> void:
	if is_instance_valid(recovery_dialog) and recovery_dialog.visible: return
	var saved := OldBenchQuest.story(map.loadout)
	if saved.choice_pending or saved.reward_pending: return
	if not retry_begin.is_empty():
		begin(retry_begin)
		return
	var previous: String = saved.active
	var from_reminder: bool = previous=="smith_reminder"
	var error := OldBenchQuest.command(map.loadout,map.inventory_save_path,"advance")
	if not error.is_empty():
		if error.begins_with("请将工具包"):
			_show_recovery(error)
		elif not previous.is_empty() and OldBenchQuest.data.scenes.has(previous):
			map.dialogue.set_line_text(DialogueJournal.render_event_line(OldBenchQuest.event(previous),int(OldBenchQuest.story(map.loadout).line),map.loadout.narrative)+"\n"+error,false)
		return
	if not OldBenchQuest.story(map.loadout).active.is_empty():
		present()
		return
	finish()
	if from_reminder and map.definition.id==OldBenchQuest.data.smith.map_id and map.travel.current_node_id==OldBenchQuest.data.smith.point_id:
		map._try_start_event(map.travel.current_node_id,"click",true)

func begin(scene: String) -> void:
	if scene in ["repair","returning"] and OldBenchQuest.tool_unit(map.loadout).is_empty() and not OldBenchQuest.story(map.loadout).tools_returned:
		occupy(scene)
		_show_recovery(OldBenchQuest.missing_tool_text(scene))
		return
	super.begin(scene)

func _confirm_recovery() -> void:
	if not OldBenchQuest.story(map.loadout).active.is_empty():
		var error := OldBenchQuest.command(map.loadout,map.inventory_save_path,"cancel_missing_tool")
		if not error.is_empty():
			if is_instance_valid(recovery_dialog): recovery_dialog.show_error(error)
			return
	super._confirm_recovery()

func accept_reward() -> void:
	if not OldBenchQuest.story(map.loadout).reward_pending or map.reward_dialog.accept_button.disabled: return
	map.reward_dialog.accept_button.disabled = true
	var action := "cancel_missing_tool" if OldBenchQuest.handing_over(map.loadout) and OldBenchQuest.tool_unit(map.loadout).is_empty() else "accept"
	var error := OldBenchQuest.command(map.loadout,map.inventory_save_path,action)
	if not error.is_empty():
		map.reward_dialog.error_label.text = error
		map.reward_dialog.accept_button.disabled = false
		return
	if action=="accept": map.reward_dialog.pick_sound.play()
	map.reward_dialog.hide()
	if OldBenchQuest.story(map.loadout).active.is_empty(): finish()
	else: present()

func finish() -> void:
	arrived_now = false
	set_process(false)
	super.finish()
