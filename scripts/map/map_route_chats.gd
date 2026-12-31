extends MapEventRegistry
## Conversations on a path save the line and original destination, not a quest.

func available(_state: MapLoadoutState, _point: String) -> bool:
	return false

func can_begin(_map: Control, _event: Dictionary, _resuming: bool) -> bool:
	return true

func update_narrative(_narrative: Dictionary) -> void:
	pass

func try_chat(map: Control, point: String, clicked: bool) -> bool:
	# node_arrived also fires between two legs. Pause the existing journey
	# at that boundary, never replan it or stop it for an ordinary chat.
	if map.travel.current_node_id!=point or not map.travel.map_position.is_equal_approx(map.travel.node_positions[point]): return false
	var state: MapLoadoutState = map.loadout
	if not available(state,point): return false
	var id: String = by_point[point]
	var heard: Dictionary = state.narrative.get("map_dialogues",{})
	# Loading a save only resumes an unfinished conversation at this exact point.
	if not heard.has(id) and not clicked and map.travel.last_arrival.get("to")!=point: return false
	var line := int(heard.get(id,0))
	var event: Dictionary = events[id]
	if line<0 or line>=event.lines.size(): return false
	if not can_begin(map,event,heard.has(id)): return false
	if not heard.has(id):
		var destination: String = map.travel.destination_id if map.travel.mode!="idle" else ""
		var issue := _record(state,map.inventory_save_path,event,line,destination)
		if not issue.is_empty():
			map.status_header.show_save_notice(issue)
			return true
	map.event_state.active_id = id
	map.event_state._active_snapshot = event
	map.event_state.phase = "dialogue"
	map.travel.paused = true
	map._end_drag()
	map._clear_hover()
	_present(map,event,line)
	return true

func advance(map: Control) -> void:
	var event: Dictionary = events[map.event_state.active_id]
	var line: int = map.event_state.line_index+1
	var destination: String = map.loadout.narrative.get("map_dialogue_destination","")
	var issue := _record(map.loadout,map.inventory_save_path,event,line)
	if not issue.is_empty():
		map.dialogue.show_error(issue)
		return
	if line==event.lines.size():
		var completed: String = map.event_state.advance()
		# Hand over the existing travel lock without briefly returning to the map.
		if event.has("encounter_id") and map._start_registered_event(event.point_id,"arrival",true,false,true): return
		map._present_event_progress(completed)
		# Only a reload loses the in-memory route. Recheck access normally.
		if map.travel.mode=="idle" and not destination.is_empty():
			map.travel.request_destination(destination)
	else:
		_present(map,event,line)

func _present(map: Control, event: Dictionary, line: int) -> void:
	map.event_state.line_index = line
	var text := DialogueJournal.render_event_line(event,line,map.loadout.narrative)
	map.dialogue.present(event,text,event.line_speakers[line],"dialogue",line)

func _record(state: MapLoadoutState, path: String, event: Dictionary, line: int, destination := "") -> String:
	if state.map_location.get("point_id")!=event.point_id: return "请回到原处与阿璃说话。"
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	update_narrative(next.narrative)
	if not next.narrative.has("map_dialogues"): next.narrative.map_dialogues = {}
	next.narrative.map_dialogues[event.id] = -1 if line==event.lines.size() else line
	if line==event.lines.size() or line==0:
		next.narrative.erase("map_dialogue_destination")
	if not destination.is_empty(): next.narrative.map_dialogue_destination = destination
	var issue := MapLoadoutStore.save(next,path)
	if not issue.is_empty(): return issue
	return state.restore(next.snapshot())
