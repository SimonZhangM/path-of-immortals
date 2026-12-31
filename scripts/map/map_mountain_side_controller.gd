extends Node
## Adapter for the existing dialogue, picture, receipt and yellow-sign widgets.
const Quests = preload("res://scripts/quests/mountain_side_quests.gd")
var map: Control
var signs: RefCounted
var current_id := ""
var retry_scene := ""
const Ali = Quests.Ali
var pool_departure := {}
var crossing := false
var _door_exit: Dictionary = {}
var _passage_sign: Sprite2D
var _passage_origin: Vector2
var cavern
var _array_view
var _revival
var _route_chats
const PAIR_INPUT := [Quests.SHEN,Quests.BOAT,Quests.PRESCRIPTION,Quests.FOX,Quests.SPRING]
const ChoiceStyle = preload("res://scripts/map/map_task_choice_style.gd")
var choices: HBoxContainer
var reply_row: HBoxContainer
var reply_ready_at := 0
var deferral_line := -1
var clinic_notice := false
var parcel_notice := false
var revisit_options := false
var revisit_scene := "invite"

func _ready() -> void:
	if not map.startup_error.is_empty(): return
	map.startup_error = Quests.configuration_error()
	if not map.startup_error.is_empty(): return
	var registry := MapEventRegistry.new()
	for id: String in Quests.IDS:
		for key: String in Quests.data.quests[id].scenes:
			if Quests.data.quests[id].scenes[key].location.map_id!=map.definition.id: continue
			var event := Quests.event(id,key)
			registry.events[event.id] = event
			for memory: String in event.get("memories",{}):
				if not event.memories[memory].has("page"): continue
				var alternate := event.duplicate(true)
				Quests.Memories.apply(alternate,[memory])
				registry.events[alternate.id] = alternate
	map.startup_error = map.dialogue.prepare(registry)
	if not map.startup_error.is_empty(): return
	signs = preload("res://scripts/map/map_quest_signs.gd").new()
	signs.configure(map.content.get_node("Points"),map.sign_motion)
	if map.definition.id in ["base.map.quyu.qingshizhen","base.map.quyu.qinglanshandao"]:
		_route_chats = preload("res://scripts/map/map_fox_route_chats.gd").new()
		map.startup_error = _route_chats.prepare(map,Quests.data)
		if not map.startup_error.is_empty(): return
	elif map.definition.id==Ali.SHRINE:
		_door_exit = map.exits_by_point[Quests.DOOR]
		_passage_sign = map.content.get_node("Points/N23/PassageSign")
	elif map.definition.id==Quests.GARDEN:
		_route_chats = preload("res://scripts/map/dongtian/visits.gd").new()
		map.startup_error = _route_chats.prepare(map,Quests.data)
		if not map.startup_error.is_empty(): return
		_passage_sign = map.content.get_node("Points/N01/Sign")
		map.travel.route_checkpoint_reached.connect(_on_arch_stop)
		_revival = load("res://scripts/map/dongtian/revival.gd").new()
		_revival.mount(map,Quests.data.quests[Quests.BRIDGE].revival,Quests.garden_stage(map.loadout.quests))
		if not map.startup_error.is_empty(): return
	if _passage_sign!=null:
		_passage_origin = _passage_sign.position
		map.travel.node_arrived.connect(_place_passage_sign)
		map.travel.departed.connect(func(_point: String): _place_passage_sign(""))
	if map.definition.id==Ali.MAP:
		cavern = load("res://scripts/map/biluolingyuan/spirit/cavern.gd").new()
		cavern.mount(map)
		map.travel.departed.connect(_left_pool)
		map.travel.route_checkpoint_reached.connect(_pool_halfway)
	map.loadout.changed.connect(refresh_signs)
	choices = ChoiceStyle.create_row(map.dialogue)
	choices.z_index = 45
	choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(choices)
	for index in 2:
		var button := Button.new()
		ChoiceStyle.apply(button)
		button.get_theme_stylebox("focus").modulate_color = Color(1.2,1.2,1.2)
		choices.add_child(button)
		button.pressed.connect(_on_choice_pressed.bind(index))
	choices.hide()
	map.resized.connect(_layout_choices)
	map.dialogue.resized.connect(_layout_choices)
	refresh_signs()

func _layout_choices() -> void:
	if choices!=null: ChoiceStyle.layout(choices,map)
	if reply_row!=null and reply_row.visible: ChoiceStyle.layout(reply_row,map)

func _show_reply(label: String) -> void:
	if reply_row==null:
		reply_row = ChoiceStyle.create_row(map.dialogue)
		reply_row.z_index = 45
		reply_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map.add_child(reply_row)
		var button := Button.new()
		ChoiceStyle.apply(button)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_answer_reply)
		reply_row.add_child(button)
	reply_row.get_child(0).text = label
	reply_row.show()
	reply_ready_at = Time.get_ticks_msec()+300
	_layout_choices.call_deferred()

func _answer_reply() -> void:
	if not ChoiceStyle.can_choose(reply_row) or not owns_dialogue(): return
	var error := _command("reply")
	if not error.is_empty():
		map.dialogue.show_error(error)
		return
	reply_row.hide()
	present()

func handle_choice_input(event: InputEvent) -> bool:
	if reply_row!=null and reply_row.visible:
		# Ignore the key that revealed the question and any auto-repeat. Mouse
		# confirmation uses the button's own press/release, never the dialogue.
		if not event is InputEventKey: return false
		map.get_viewport().set_input_as_handled()
		if event.pressed and not event.echo and Time.get_ticks_msec()>=reply_ready_at:
			if event.keycode in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER] or event.is_action("dialogue_continue",true): _answer_reply()
		return true
	if choices==null or not choices.visible: return false
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed):
		if revisit_options: finish()
		elif not map.event_state._active_snapshot.has("choice_keys"): _choose("defer")
		map.get_viewport().set_input_as_handled()
		return true
	if event is InputEventKey:
		if current_id in PAIR_INPUT:
			return ChoiceStyle.handle_pair_input(choices,event,func(first: bool): _on_choice_pressed(0 if first else 1))
		if event.keycode not in [KEY_TAB,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]: map.get_viewport().set_input_as_handled()
		return true
	return false

func _show_revisit_options(id: String, menu: Dictionary, scene := "invite") -> void:
	revisit_options = true
	revisit_scene = scene
	current_id = id
	var event := Quests.event(id,scene)
	event.illustration = {}
	map.event_state.active_id = event.id
	map.event_state._active_snapshot = event
	map.event_state.phase = "dialogue_paused"
	map.travel.paused = true
	map._end_drag()
	map._clear_hover()
	map.dialogue.present(event,menu.prompt,"base.map_player.chen_yu","dialogue_paused")
	choices.get_child(0).text = menu.visit
	choices.get_child(1).text = menu.resume
	choices.show()
	if id==Quests.SHEN: choices.get_child(0).grab_focus()
	_layout_choices.call_deferred()

func _on_choice_pressed(index: int) -> void:
	if not ChoiceStyle.can_choose(choices): return
	if not revisit_options:
		var keys: Array = map.event_state._active_snapshot.get("choice_keys",[])
		if keys.is_empty(): _choose("agree" if index==0 else "defer")
		else: _choose("choose",keys[index])
		return
	if index==0:
		finish()
		map._start_registered_event(map.travel.current_node_id,"click",true)
	else:
		revisit_options = false
		choices.hide()
		begin(revisit_scene)

func _command(action: String, key := "") -> String:
	var path: String = map.inventory_save_path
	var before: int = map.loadout.revision
	var was_complete := Quests.completed(map.loadout,current_id)
	var error := Quests.command(map.loadout,path,current_id,action,key,pool_departure)
	if error.is_empty() and not path.is_empty() and map.loadout.revision==before+1:
		map._mark_saved_revision(path,before+1)
	if error.is_empty() and not was_complete and Quests.completed(map.loadout,current_id):
		var join_message: String = Quests.data.quests[current_id].get("join_message","")
		if not join_message.is_empty(): map.status_header.show_save_notice(join_message)
	return error

func _choose(action: String, key := "") -> void:
	var error := _command(action,key)
	if not error.is_empty():
		map.dialogue.show_error(error)
		return
	choices.hide()
	if action=="defer" and Quests.story(map.loadout,current_id).deferred:
		deferral_line = 0
		_present_deferral()
	elif Quests.story(map.loadout,current_id).active.is_empty(): finish()
	else: present()

func _present_deferral() -> void:
	var event := Quests.current_event(map.loadout,current_id)
	map.event_state.phase = "dialogue"
	map.dialogue.present(event,DialogueJournal.render_text(event.defer_lines[deferral_line],map.loadout.narrative),event.defer_speakers[deferral_line],"dialogue",map.event_state.line_index)

func _place_passage_sign(occupied: String) -> void:
	# Clear the player on landing. Keep the usual sign height when standing elsewhere.
	var point := _passage_sign.get_parent() as MapRoutePoint
	_passage_sign.position = _passage_origin
	if occupied==point.point_id: _passage_sign.position.y -= 84.0/point.scale.y

func _refresh_door() -> void:
	var returned: bool = Quests.story(map.loadout,Quests.BRIDGE).get("returned",false)
	var door := _passage_sign.get_parent() as MapRoutePoint
	_passage_sign.visible = returned
	if returned:
		map.exits_by_point[Quests.DOOR] = _door_exit
		door.location_note = _door_exit.title.replace(" ","")
	else:
		map.exits_by_point.erase(Quests.DOOR)
		door.location_note = map.event_registry.events[Quests.DOOR_ENCOUNTER].title

func refresh_signs() -> void:
	if signs==null: return
	if _passage_sign!=null and map.travel.mode=="idle": _place_passage_sign(map.travel.current_node_id)
	var points := Quests.marker_points(map.loadout,map.definition.id)
	if map.definition.id==Quests.GARDEN:
		var stage := Quests.garden_stage(map.loadout.quests)
		if stage.has("title_image") and stage.title_image!=map.definition.title_image:
			_revival.apply_stage(map,stage)
		var target := Quests.garden_target(map.loadout)
		if not target.is_empty(): points.append(target)
		_refresh_arch_stop()
		map._present_exploration()
	if map.definition.id==Ali.SHRINE:
		_refresh_door()
		for key: String in Quests.data.quests[Quests.BRIDGE].scenes:
			var location: Dictionary = Quests.data.quests[Quests.BRIDGE].scenes[key].location
			if location.map_id==map.definition.id and Quests.scene_ready(map.loadout,Quests.BRIDGE,key):
				points.append(location.point_id)
	var optional := points.duplicate()
	if map.definition.id==RiverQuest.TOWN:
		optional.erase(Quests.FoxReturn.route_target(map.loadout,Quests.data.quests[Quests.FOX]))
	signs.show_at(points,optional)
	if map.definition.id!=Ali.MAP: return
	if Ali.target(map.loadout)==Ali.SHORE:
		map.travel.set_route_checkpoint("ali_shadow",Ali.ROUTE,0.5)
	else:
		map.travel.remove_route_checkpoint("ali_shadow",Ali.ROUTE)

func _refresh_arch_stop() -> void:
	var route: Dictionary = Quests.data.quests[Quests.BRIDGE].scenes.arch.arch_route
	var saved := Quests.story(map.loadout,Quests.BRIDGE)
	if saved.has("approaching_crest"):
		map.travel.set_route_checkpoint("garden_arch",route.route_id,route.crest)
	elif saved.active.is_empty() and Quests.scene_ready(map.loadout,Quests.BRIDGE,"arch"):
		map.travel.set_route_checkpoint("garden_arch",route.route_id,route.steps)
	else:
		map.travel.remove_route_checkpoint("garden_arch",route.route_id)

func _on_arch_stop(id: String, trip: Dictionary) -> void:
	if id!="garden_arch" or trip.from!=Quests.GARDEN_ENTRY or map.event_state.is_active(): return
	if trip.to!=Quests.garden_target(map.loadout): return
	map.travel.paused = true
	map.player.present(map.travel)
	current_id = Quests.BRIDGE
	begin("arch")

func _resume_arch() -> bool:
	var saved := Quests.story(map.loadout,Quests.BRIDGE)
	var arch: Dictionary = Quests.data.quests[Quests.BRIDGE].scenes.arch
	var west: String = arch.location.point_id
	var leaving: bool = "arch" in saved.done and west not in map.loadout.map_visited.get(Quests.GARDEN,[])
	if not leaving and saved.active!="arch": return false
	var route: Dictionary = arch.arch_route
	var at_crest: bool = leaving or (saved.line>=route.crest_line and not saved.has("approaching_crest"))
	var trip := {"route_id":route.route_id,"from":Quests.GARDEN_ENTRY,"to":west,"destination":west,
		"progress":route.crest if at_crest else route.steps}
	if not map.travel.restore_route_checkpoint(trip): return false
	map.player.present(map.travel)
	_place_passage_sign("")
	if leaving or saved.has("approaching_crest"):
		map.travel.paused = false
	else:
		current_id = Quests.BRIDGE
		present()
	return true

func _left_pool(point: String) -> void:
	if point!=Ali.POOL or Ali.target(map.loadout)!=Ali.SHORE: return
	pool_departure = map.loadout.snapshot()

func _pool_halfway(id: String, trip: Dictionary) -> void:
	if id!="ali_shadow" or trip.from!=Ali.POOL or trip.to!=Ali.SHORE: return
	if map.event_state.is_active() or Ali.target(map.loadout)!=Ali.SHORE: return
	if pool_departure.is_empty(): _left_pool(Ali.POOL)
	map.travel.paused = true
	map.player.present(map.travel)
	current_id = Ali.ID
	begin("shadow")

func _run_pool_battle() -> void:
	if MapPresentation.transitioning: return
	map.dialogue.dismiss()
	map.event_state.active_id = Ali.BATTLE
	map.event_state._active_snapshot = Ali.data.battle.duplicate(true)
	map.event_state.phase = "encounter"
	map.travel.paused = true
	# No encounter popup. Fade out in the warning's own frame.
	map._start_encounter_battle(true)

func battle_error(message: String) -> void:
	# The outgoing attempt has not consumed the last warning.
	current_id = Ali.ID
	present()
	map.dialogue.show_error(message)

func _enter_array() -> void:
	await _enter_passage(map.exits_by_point[Ali.ARRAY])

func _enter_passage(exit: Dictionary) -> void:
	if crossing: return
	crossing = true
	map.dialogue.dismiss()
	var error: String = await preload("res://scripts/map/map_transfer.gd").run(map,exit)
	if not error.is_empty() and is_instance_valid(map):
		crossing = false
		map.exit_dialog.hide()
		present()
		map.dialogue.show_error(error)

func _process(_delta: float) -> void:
	if not map._location_active or MapPresentation.transitioning or not map.is_visible_in_tree(): return
	if not map.startup_error.is_empty() or map.event_state.is_active(): return
	if map.is_map_panel_open() or map.is_world_map_open() or map.is_system_menu_open() or map.is_save_browser_open() or map.is_exit_open(): return
	set_process(false)
	if _passage_sign!=null: _place_passage_sign(map.travel.current_node_id)
	if not QinglanDepartureQuest.arrival(map.loadout,map.definition.id,map.travel.current_node_id).is_empty(): return
	if map.travel.current_node_id==Quests.GARDEN_ENTRY and _resume_arch(): return
	if map.travel.current_node_id==Ali.ENTRANCE and Ali.ready(map.loadout,"form") and not map.loadout.narrative.flags.get(Ali.INTRO,false):
		_local_dialogue({"id":"base.map_event.ali.observe.intro","type":"dialogue","presentation":Quests.data.presentation,
			"speaker_id":"base.map_player.chen_yu","lines":[Ali.data.observations.intro],"story_flags_on_complete":[Ali.INTRO]})
		return
	try_arrival(map.travel.current_node_id)

func try_first_slash(point: String) -> void:
	if not map._region_view_active() or map.travel.current_node_id!=point: return
	if map.event_state.is_active() or map.travel.paused or map._has_visible_modal_dialog(): return
	if not OldLampQuest.arrival(map.loadout,map.definition.id,point).is_empty(): return
	if point==Ali.SPRING and Ali.ready(map.loadout,"spring"): return
	var event := Quests.FoxReturn.first_slash_event(Quests.data.quests[Quests.FOX],Quests.data.presentation,map.loadout.narrative)
	if event.is_empty(): return
	if event.has("line_speakers") and not event.line_speakers.is_empty(): event.speakers = Quests.data.speakers
	_local_dialogue(event)

func _local_dialogue(event: Dictionary) -> void:
	var registry := MapEventRegistry.new()
	registry.events[event.id] = event
	var error: String = map.dialogue.prepare(registry)
	if not error.is_empty():
		push_error(error)
		return
	# Use the regular map dialogue path. It saves the seen flag when the last
	# line is closed and keeps that line on screen if the write fails.
	map.event_state.active_id = event.id
	map.event_state._active_snapshot = event
	map.event_state.line_index = 0
	map.event_state.phase = "dialogue"
	map.travel.paused = true
	map._end_drag()
	map._clear_hover()
	map._present_event_progress()

func _observe(point: String, clicked: bool) -> bool:
	var progress := Ali.saved(map.loadout)
	var key := ""
	if point==Ali.ARRAY and clicked and not map.loadout.narrative.flags.get("base.story.biluolingyuan.array_open",false):
		key = "silent" if Ali.has_landed(map.loadout) else "array"
	elif point==Ali.SPRING and Ali.Roster.joined(map.loadout.narrative,Ali.Roster.FOX) and "spring" not in progress.done and Ali.next_step(progress)!="spring" and not map.event_state.target_available(point):
		key = "spring"
	if key.is_empty(): return false
	var event := {"id":"base.map_event.ali.observe."+key,"type":"dialogue","presentation":Quests.data.presentation,
		"speaker_id":"base.map_player.chen_yu","lines":[Ali.data.observations[key]]}
	if key=="array": event.story_flags_on_complete = [Ali.SEEN]
	map.travel.stop_at_current_node()
	_local_dialogue(event)
	return true

func owns_dialogue() -> bool:
	return map.event_state.active_id.begins_with(Quests.PREFIX) or (_route_chats!=null and _route_chats.events.has(map.event_state.active_id))

func try_arrival(point: String, clicked := false) -> bool:
	if map.event_state.is_active(): return owns_dialogue()
	if point==Quests.DOOR and not MapEventRegistry.story_allowed(map.loadout,point): return false
	if _route_chats!=null and _route_chats.try_chat(map,point,clicked): return true
	var next := Quests.interaction(map.loadout,map.definition.id,point,clicked)
	if next.is_empty(): return _observe(point,clicked) if point in [Ali.SPRING,Ali.ARRAY] else false
	if next.id==Ali.ID:
		if next.scene=="shadow":
			var trip := {"route_id":Ali.ROUTE,"from":Ali.POOL,"to":Ali.SHORE,"progress":0.5,"destination":Ali.SHORE}
			if not map.travel.restore_route_checkpoint(trip): return false
			map.player.present(map.travel)
		else:
			map.travel.stop_at_current_node()
	if next.id==Quests.SHEN and clicked:
		var saved := Quests.story(map.loadout,next.id)
		# Keep the residence usable without starting or declining a visit.
		if saved.active.is_empty() or saved.deferred:
			var menu: Dictionary = Quests.data.quests[next.id].door.duplicate()
			if next.scene=="revisit":
				menu.prompt = menu.revisit_prompt
				menu.resume = menu.revisit
			elif saved.deferred:
				menu.prompt = menu.reinvite_prompt
				menu.resume = menu.reinvite
			_show_revisit_options(next.id,menu,next.scene)
			return true
	if next.id in [Quests.GRAIN,Quests.FOX,Quests.BRIDGE]: map.travel.stop_at_current_node()
	current_id = next.id
	begin(next.scene)
	return true

func try_outing_arrival(point: String, clicked := false, include_invitation := false) -> bool:
	if map.event_state.is_active(): return owns_dialogue()
	var next := Quests.interaction(map.loadout,map.definition.id,point,clicked)
	if include_invitation and clicked and next.get("id","") in Quests.REVISIT and next.scene=="invite":
		if next.id==Quests.QINGHE and RiverQuest.doctor_away(map.loadout): return false
		var field: String = Quests.REVISIT[next.id]
		if Quests.story(map.loadout,next.id).deferred and Quests.data.quests[next.id].has(field):
			_show_revisit_options(next.id,Quests.data.quests[next.id][field])
			return true
	if not next.is_empty() and next.id in Quests.CHARACTERS and (Quests.outing_away(map.loadout,next.id) or (include_invitation and clicked and not Quests.story(map.loadout,next.id).active.is_empty())):
		return try_arrival(point,clicked)
	if Quests.outing_away(map.loadout,Quests.QINGHE) and {"map_id":map.definition.id,"point_id":point}==Quests.data.quests[Quests.QINGHE].scenes.invite.location:
		if clicked:
			clinic_notice = true
			var event := Quests.event(Quests.QINGHE,"invite")
			event.illustration = {}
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
	var error := _command("begin",key)
	retry_scene = key if not error.is_empty() else ""
	if not error.is_empty():
		var saved := Quests.story(map.loadout,current_id)
		var resuming: bool = saved.active==key and saved.location==map.loadout.map_location and Quests.scene_ready(map.loadout,current_id,key)
		var line: int = int(saved.line) if resuming else 0
		var event := Quests.current_event(map.loadout,current_id) if resuming else Quests.opening_event(map.loadout,current_id,key)
		if event.is_empty():
			finish()
			map.status_header.show_save_notice(error)
			return
		map.event_state.active_id = event.id
		map.event_state._active_snapshot = event
		map.event_state.line_index = line
		map.event_state.phase = "dialogue"
		map.travel.paused = true
		map._end_drag()
		map._clear_hover()
		if event.has("revival_after_line") and line<=event.revival_after_line:
			_revival.light_mirror(map)
		map.dialogue.present(event,DialogueJournal.render_event_line(event,line,map.loadout.narrative),event.line_speakers[line],"dialogue",line)
		map.dialogue.show_error(error)
		return
	present()

func present(advanced := false) -> void:
	if map.event_state.phase=="spring_view": return
	var saved := Quests.story(map.loadout,current_id)
	if current_id==Ali.ID and saved.active=="shadow": pool_departure.clear()
	if saved.active.is_empty(): return
	var event := Quests.current_event(map.loadout,current_id)
	map.event_state.active_id = event.id
	map.event_state._active_snapshot = event
	map.event_state.phase = "reward" if saved.reward_pending else "dialogue"
	map.event_state.line_index = int(saved.line)
	map.travel.paused = true
	map._end_drag()
	map._clear_hover()
	# The chest lights with the opening line, including a mid-dialogue restore.
	# Only the successful advance past Ali's line starts the map wave.
	if event.has("revival_after_line") and saved.line<=event.revival_after_line:
		_revival.light_mirror(map)
	elif advanced and current_id==Quests.BRIDGE and event.has("revival_after_line") and saved.line==event.revival_after_line+1:
		map.event_state.phase = "spring_view"
		# Reveal the ground at the player's feet before the first frame of the wave.
		map.dialogue.dismiss(true)
		await _revival.play(map)
		if not is_inside_tree() or map.is_queued_for_deletion(): return
		map.event_state.phase = "dialogue"
	if Quests.missing_parcel(map.loadout,current_id):
		parcel_notice = true
		map.event_state.phase = "dialogue"
		event.illustration = {}
		map.dialogue.present(event,Quests.MISSING_PARCEL,"base.map_player.chen_yu","dialogue")
		return
	if saved.reward_pending and Quests.completion_offer(current_id,saved,event):
		map._ensure_event_views()
		map.dialogue.dismiss()
		choices.hide()
		var def: Dictionary = Quests.data.quests[current_id]
		# The optional receipt for a completed parcel never pays experience twice.
		var xp := Quests.completion_experience(current_id) if saved.active==def.final else 0
		if def.has("completion_reward"):
			var reward: Dictionary = def.completion_reward
			var record := MapGatheringRewards.record_for(map.loadout.records,reward.item_id).duplicate(true)
			record.quantity = int(reward.quantity)
			map.reward_dialog.present_completion(record,true,map.loadout.growth,xp)
		else:
			map.reward_dialog.present_experience(map.loadout.growth,xp)
		return
	var choosing := Quests.choosing(map.loadout,current_id)
	var replying: bool = saved.line==event.get("reply_line",-1)
	if choosing or replying: map.event_state.phase = "dialogue_paused"
	var at_array_view: bool = current_id==Ali.ID and saved.active=="spring" \
		and Ali.jade_collected(map.loadout) and saved.line>event.transfer.line
	var entering_view: bool = at_array_view and _array_view==null
	var animate_array: bool = at_array_view and advanced and (saved.line==event.transfer.line+1 or saved.line==event.array_lift_line)
	var phase: String = "dialogue_paused" if saved.reward_pending or animate_array else map.event_state.phase
	map.dialogue.present(event,DialogueJournal.render_event_line(event,int(saved.line),map.loadout.narrative),event.line_speakers[saved.line],phase,int(saved.line))
	# Restoring or refreshing the current line must not replay its sound.
	if advanced and event.has("line_audio") and saved.line==event.line_audio.line:
		MapPresentation.play_transition_cue(map,event.line_audio)
	choices.visible = choosing
	if entering_view:
		_array_view = load("res://scripts/map/biluolingyuan/spirit/passage.gd").new()
		_array_view.frame_array(map, animate_array)
	if animate_array:
		map.event_state.phase = "spring_view"
		await _array_view.raise_jade(map, entering_view)
		if is_inside_tree() and get_tree().current_scene in [null,map] and not map.is_queued_for_deletion():
			map.event_state.phase = "dialogue"
			advance()
		return
	if replying: _show_reply(event.reply_label)
	if choosing:
		choices.get_child(0).text = event.choice_accept
		choices.get_child(1).text = event.choice_defer
		if current_id in PAIR_INPUT: choices.get_child(0).grab_focus()
		_layout_choices.call_deferred()
	if saved.reward_pending:
		map._ensure_event_views()
		var kind := Quests.transfer_kind(map.loadout,current_id)
		var handover := kind in ["take_item","spend_coins"]
		var category: String = event.transfer.get("category","灵石" if kind.ends_with("coins") else "关键物品")
		var record := Quests.reward_record(map.loadout,current_id)
		if not handover and saved.active==Quests.data.quests[current_id].final and saved.line==event.lines.size()-1:
			map.reward_dialog.present_completion(record,false,map.loadout.growth,Quests.completion_experience(current_id))
		else:
			map.reward_dialog.present(record,category,handover,false,not handover and event.transfer.get("allow_deferral",true))
		map.reward_dialog.card.loadout = map.loadout
		map.reward_dialog.card.mouse_filter = Control.MOUSE_FILTER_STOP
		if kind == "spend_coins":
			var cost: int = Quests.data.quests[current_id].scenes[saved.active].transfer.quantity
			map.reward_dialog.accept_button.get_node("AcceptCaption").text = "……" if map.loadout.spirit_stones < cost else "确认"

func advance() -> void:
	if _route_chats!=null and _route_chats.events.has(map.event_state.active_id):
		_route_chats.advance(map)
		return
	if map.event_state.phase=="spring_view": return
	if reply_row!=null and reply_row.visible: return
	if clinic_notice or parcel_notice:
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
	if current_id==Quests.BRIDGE and Quests.crossing_door(map.loadout):
		_enter_passage(_door_exit)
		return
	if current_id==Ali.ID:
		if Ali.battle_ready(map.loadout):
			_run_pool_battle()
			return
		if Ali.crossing(map.loadout):
			_enter_array()
			return
	var previous: String = Quests.story(map.loadout,current_id).active
	var error := _command("advance")
	if not error.is_empty():
		map.dialogue.show_error(error)
		return
	if current_id==Quests.BRIDGE and Quests.story(map.loadout,current_id).has("approaching_crest"):
		# Release only the dialogue. The original journey is still in progress.
		finish()
		return
	if Quests.story(map.loadout,current_id).deferred:
		finish()
		return
	if Quests.story(map.loadout,current_id).active.is_empty():
		var scene: Dictionary = Quests.data.quests[current_id].scenes[previous]
		var continuation: String = scene.get("continues_to","")
		if not continuation.is_empty(): begin(continuation)
		else:
			# The final line has been saved. Keep the map event and travel lock
			# until the camera is back, without adding a visit to the remote point.
			if _array_view!=null:
				map.event_state.phase = "spring_view"
				map.dialogue.dismiss()
				await _array_view.leave_array(map)
				if not is_inside_tree(): return
				_array_view = null
			elif current_id==Ali.ID and previous=="vision":
				map.event_state.phase = "spring_view"
				map.dialogue.dismiss()
				var passage = load("res://scripts/map/biluolingyuan/spirit/passage.gd").new()
				await passage.show_spring(map)
				if not is_inside_tree(): return
			finish()
			# Observation and gathering share this stop. Let normal arrival rules decide.
			if scene.get("resume_gathering",false):
				map._start_registered_event(map.travel.current_node_id,"arrival",true)
	else: present(true)

func accept_reward() -> void:
	if not Quests.story(map.loadout,current_id).reward_pending or map.reward_dialog.accept_button.disabled: return
	map.reward_dialog.accept_button.disabled = true
	var previous: String = Quests.story(map.loadout,current_id).active
	var error := _command("accept")
	if not error.is_empty():
		if Quests.missing_parcel(map.loadout,current_id):
			map.reward_dialog.hide()
			present()
			return
		map.reward_dialog.error_label.text = error
		map.reward_dialog.accept_button.disabled = false
		return
	map.reward_dialog.play_transfer_pick()
	map.reward_dialog.hide()
	if current_id==Quests.BRIDGE and previous=="welcome" and Quests.completed(map.loadout,Quests.BRIDGE):
		# Only the successful receipt plays the tour. A restored save already
		# knows the paths and must never replay the camera or the reward.
		map.event_state.phase = "spring_view"
		await preload("res://scripts/map/dongtian/unfold.gd").new().play(map)
		if not is_inside_tree() or map.is_queued_for_deletion(): return
		finish()
		return
	if current_id==Quests.FOX and QinglanDepartureQuest.story(map.loadout).active=="fox_basket":
		map.dialogue.dismiss()
		map.event_state.phase = "spring_view"
		var message: String = Quests.data.quests[Quests.FOX].join_message
		while is_inside_tree() and map.status_header.showing_save_notice(message):
			await get_tree().process_frame
		if not is_inside_tree() or not map._location_active or current_id!=Quests.FOX: return
		current_id = ""
		map.qinglan_departure_controller.present()
		return
	if Quests.story(map.loadout,current_id).active.is_empty():
		var continuation: String = Quests.data.quests[current_id].scenes[previous].get("continues_to","")
		if not continuation.is_empty(): begin(continuation)
		else: finish()
	else: present(true)

func finish() -> void:
	if _revival!=null: _revival.extinguish()
	revisit_options = false
	clinic_notice = false
	parcel_notice = false
	if choices!=null: choices.hide()
	if reply_row!=null: reply_row.hide()
	deferral_line = -1
	map.dialogue.dismiss()
	map.event_state.active_id = ""
	map.event_state.phase = ""
	map.event_state.line_index = 0
	map.event_state._active_snapshot = {}
	map.travel.paused = false
	current_id = ""
	retry_scene = ""
	set_process(false)
	refresh_signs()
