extends Node
const ChoiceStyle = preload("res://scripts/map/map_task_choice_style.gd")
## Adapter for the existing map modal, dialogue and reward views.
var map: Control
var signs: RefCounted
var choices: HBoxContainer
var retry_begin := ""
var _pending_trip := {}
var _gate_signature := ""
var _parcel_deferred := false
var parcel_retry: MapExitDialog
var completion_notice: Control

func _ready() -> void:
	if not map.startup_error.is_empty():
		set_process(false)
		return
	var cfg_error := RiverQuest.configuration_error()
	if not cfg_error.is_empty():
		map.startup_error = cfg_error
		set_process(false)
		return
	var registry := MapEventRegistry.new()
	for id: String in RiverQuest.data.scenes:
		var event := RiverQuest.event(id,map.loadout)
		registry.events[event.id] = event
	var dialogue_error: String = map.dialogue.prepare(registry)
	if not dialogue_error.is_empty():
		map.startup_error = dialogue_error
		set_process(false)
		return
	signs = preload("res://scripts/map/map_quest_signs.gd").new()
	signs.configure(map.content.get_node("Points"), map.sign_motion)
	choices = ChoiceStyle.create_row(map.dialogue)
	choices.name = "RiverStoryChoices"
	choices.z_index = 45
	choices.add_theme_constant_override("separation",20)
	choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(choices)
	choices.hide()
	map.resized.connect(_layout_choices)
	map.dialogue.resized.connect(_layout_choices)
	map.dialogue.picture.layout_changed.connect(_layout_choices)
	if map.definition.id==RiverQuest.RIVER:
		map.travel.route_checkpoint_reached.connect(_on_route_checkpoint)
	map.loadout.changed.connect(refresh)
	refresh()

func _on_route_checkpoint(id: String, trip: Dictionary) -> void:
	if id!="washed_path" or map.event_state.is_active() or not RiverQuest.washed_path_available(map.loadout): return
	var scene: Dictionary = RiverQuest.data.scenes.washed_path
	if trip.from!=scene.point_id or trip.to!=scene.to_point: return
	_pending_trip = trip
	begin(id)
	map.player.present(map.travel)

func refresh() -> void:
	if map.definition.id==RiverQuest.RIVER:
		var path: Dictionary = RiverQuest.data.scenes.washed_path
		if RiverQuest.washed_path_available(map.loadout) and map.travel.current_node_id==path.point_id:
			map.travel.set_route_checkpoint("washed_path",path.route_id,path.progress)
		else:
			map.travel.remove_route_checkpoint("washed_path",path.route_id)
	var gates := RiverQuest.gates(map.loadout,map.definition.id,map.travel.adjacency,map.travel.current_node_id)
	var sect_gates := QinglanDepartureQuest.access_gates(map.loadout,map.definition.id,map.travel.adjacency,map.travel.current_node_id)
	gates.routes.merge(sect_gates.routes,true)
	gates.points.merge(sect_gates.points,true)
	if QinglanDepartureQuest.garden_route_closed(map.loadout,map.definition.id):
		gates.routes[QinglanDepartureQuest.data.garden_route_id] = true
	# Merge gates before publishing them so independent quest adapters cannot overwrite each other.
	for point_id: String in map.event_registry.guarded_points:
		var guard: Dictionary = map.event_registry.events[map.event_registry.guarded_points[point_id]]
		if MapEventRegistry.Offering.passage_open(map.loadout,guard): continue
		gates.points[point_id] = true
		for edge: Dictionary in map.travel.adjacency[guard.point_id]:
			if edge.to==point_id: gates.routes[edge.id] = true
	if map.definition.id==MountainSideQuests.GARDEN:
		var garden := MountainSideQuests.story(map.loadout,MountainSideQuests.BRIDGE)
		if "memory" not in garden.done:
			gates.points[MountainSideQuests.GARDEN+".point.n05"] = true
			gates.routes[MountainSideQuests.GARDEN+".route.r04"] = true
		if not MountainSideQuests.completed(map.loadout,MountainSideQuests.BRIDGE):
			for n in [6,7,8,9]:
				var branch := MountainSideQuests.GARDEN+".point.n%02d"%n
				gates.points[branch] = true
				for edge: Dictionary in map.travel.adjacency.get(branch,[]): gates.routes[edge.id] = true
	if map.definition.id==FishingNetQuest.data.reef.map_id and not FishingNetQuest.route_open(map.loadout):
		gates.routes[FishingNetQuest.data.route_id] = true
		gates.points[FishingNetQuest.data.reef.point_id] = true
	var signature := JSON.stringify(gates)
	if signature!=_gate_signature:
		_gate_signature = signature
		map.travel.blocked_routes = gates.routes
		map.travel.hidden_points = gates.points
		if RiverQuest.detour_active(map.loadout,map.definition.id) and (gates.points.has(map.travel.destination_id) or gates.points.has(map.travel.pending_destination_id)):
			map.travel.stop_at_current_node()
		map._exploration_presented = false
		if map.exploration!=null: map._visit_exploration(map.travel.current_node_id)
	var points: Array[String] = []
	var optional_points: Array[String] = []
	if map.definition.id==RiverQuest.RIVER:
		if RiverQuest.enabled(map.loadout) and (not RiverQuest.done(map.loadout,"injured") or RiverQuest.allowed(map.loadout,"medicine") or RiverQuest.allowed(map.loadout,"return_jade") or RiverQuest.allowed(map.loadout,"pickup")):
			points.append(RiverQuest.data.scenes.injured.point_id)
		if RiverQuest.allowed(map.loadout,"fox_release"):
			var release_point: String = RiverQuest.data.scenes.fox_release.point_id
			if release_point not in points: points.append(release_point)
			optional_points.append(release_point)
	elif map.definition.id==RiverQuest.TOWN:
		for id in ["invite_doctor","clinic_arrival","gift_book","gift_board","closing"]:
			if RiverQuest.allowed(map.loadout,id): points.append(RiverQuest.data.scenes[id].point_id)
	elif map.definition.id==RiverQuest.SHRINE:
		for id in ["root_discovery","mirror","fox_notice","array","wood_door","stone_door"]:
			var scene: Dictionary = RiverQuest.data.scenes[id]
			if scene.get("optional",false): optional_points.append(scene.point_id)
			if RiverQuest.allowed(map.loadout,id): points.append(scene.point_id)
		if RiverQuest.done(map.loadout,"fox_notice") and not RiverQuest.done(map.loadout,"fox_rescue"): points.append(RiverQuest.data.scenes.fox_notice.point_id)
	if map.definition.id==RiverQuest.TOWN and points.is_empty() and HerbQuest.has_clinic_marker(map.loadout):
		points.append(HerbQuest.data.clinic.point_id)
		optional_points.append(HerbQuest.data.clinic.point_id)
	signs.show_at(points,optional_points)
	# A single idle-frame path owns automatic collection. A failed attempt stays
	# deferred across refreshes until an explicit retry or a fresh map load.
	if RiverQuest.story(map.loadout).parcels.is_empty():
		_parcel_deferred = false
	elif not _parcel_deferred:
		set_process(true)

func _claim_parcels() -> void:
	if not map._location_active or not map.is_visible_in_tree() or _parcel_deferred: return
	if RiverQuest.story(map.loadout).parcels.is_empty(): return
	var error := RiverQuest.command(map.loadout,map.inventory_save_path,"claim_parcels")
	if error.is_empty():
		map._saved_loadout_revision = map.loadout.revision
		return
	_parcel_deferred = true
	if parcel_retry==null:
		parcel_retry = MapExitDialog.new()
		parcel_retry.name = "RiverParcelRetry"
		parcel_retry.z_index = 100
		map.add_child(parcel_retry)
		parcel_retry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		parcel_retry.confirmed.connect(_close_parcel_retry.bind(true))
		parcel_retry.cancelled.connect(_close_parcel_retry.bind(false))
	map.event_state.active_id = RiverQuest.PREFIX+"parcel_retry"
	map.event_state.phase = "notice"
	map.travel.paused = true
	map._end_drag()
	map._clear_hover()
	parcel_retry.present_confirmation("包裹未领，重进地图可再试。")
	parcel_retry.confirm_button.get_node("Caption").text = "重试"
	parcel_retry.cancel_button.get_node("Caption").text = "稍后"
	parcel_retry.show_error(error)

func _close_parcel_retry(retry: bool) -> void:
	if not parcel_retry.visible: return
	parcel_retry.hide()
	map.event_state.active_id = ""
	map.event_state.phase = ""
	map.travel.paused = false
	_parcel_deferred = not retry
	set_process(true)

func _process(_delta: float) -> void:
	if not map._location_active or MapPresentation.transitioning or not map.is_visible_in_tree() or not map.startup_error.is_empty(): return
	if map.event_state.is_active(): return
	if map.is_map_panel_open() or map.is_world_map_open() or map.is_system_menu_open() or map.is_save_browser_open() or map.is_exit_open(): return
	var saved := RiverQuest.story(map.loadout)
	if not _parcel_deferred and not saved.parcels.is_empty() and saved.active.is_empty() and not RiverQuest.training_notice_pending(map.loadout):
		if not map.can_save_timed_checkpoint(): return
		_claim_parcels()
	set_process(false)
	try_arrival(map.travel.current_node_id)

func owns_dialogue() -> bool:
	return map.event_state.active_id.begins_with(RiverQuest.PREFIX)

func try_arrival(point: String, manual := false, arrived := false) -> bool:
	if map.event_state.is_active(): return owns_dialogue()
	if not MapEventRegistry.story_allowed(map.loadout,point): return false
	if RiverQuest.training_notice_pending(map.loadout):
		_show_completion_notice()
		return true
	var scene := RiverQuest.arrival(map.loadout,map.definition.id,point,manual,arrived)
	if scene.is_empty(): return false
	if scene=="washed_path":
		# Restore an in-progress line at the same bend, not at the last visited node.
		if not map.travel.restore_route_checkpoint(RiverQuest.washed_path_trip()): return false
		map.player.present(map.travel)
		present()
		return true
	begin(scene)
	return true

func try_exit(point: String) -> bool:
	if map.event_state.is_active(): return owns_dialogue()
	if not MapEventRegistry.story_allowed(map.loadout,point): return false
	if not RiverQuest.exit_blocked(map.loadout,map.definition.id): return false
	if point!=RiverQuest.data.scenes.blocked_exit.point_id: return false
	var scene := RiverQuest.arrival(map.loadout,map.definition.id,point)
	begin("blocked_exit" if scene.is_empty() else scene)
	return true

func occupy(scene: String) -> void:
	map.event_state.active_id = RiverQuest.PREFIX+scene
	map.event_state._active_snapshot = RiverQuest.event(scene,map.loadout)
	map.event_state.phase = "dialogue"
	map.travel.paused = true
	map._end_drag()
	map._clear_hover()

func begin(scene: String) -> void:
	occupy(scene)
	var action := "begin_route" if scene=="washed_path" else "begin"
	var error := RiverQuest.command(map.loadout,map.inventory_save_path,action,scene,_pending_trip)
	retry_begin = scene if not error.is_empty() else ""
	if not error.is_empty():
		var event := RiverQuest.event(scene,map.loadout)
		map.dialogue.present(event,DialogueJournal.render_event_line(event,0,map.loadout.narrative),event.line_speakers[0])
		map.dialogue.show_error(error)
		return
	_pending_trip = {}
	present()

func advance() -> void:
	if is_instance_valid(completion_notice) and completion_notice.visible: return
	if not retry_begin.is_empty():
		begin(retry_begin)
		return
	var saved := RiverQuest.story(map.loadout)
	if saved.active.is_empty() or saved.reward_pending or RiverQuest.data.scenes[saved.active].has("choices"): return
	var previous: String = saved.active
	var error := RiverQuest.command(map.loadout,map.inventory_save_path,"advance")
	if not error.is_empty():
		map.dialogue.show_error(error)
		return
	if RiverQuest.story(map.loadout).active.is_empty(): finish(previous)
	else: present()

func present() -> void:
	if RiverQuest.training_notice_pending(map.loadout):
		_show_completion_notice()
		return
	var saved := RiverQuest.story(map.loadout)
	if saved.active.is_empty(): return
	occupy(saved.active)
	choices.hide()
	map.event_state.line_index = int(saved.line)
	map._saved_loadout_revision = map.loadout.revision
	var event := RiverQuest.event(saved.active,map.loadout)
	if saved.reward_pending:
		map.event_state.phase = "reward"
		map._ensure_event_views()
		if RiverQuest.awaiting_experience(map.loadout):
			map.dialogue.dismiss()
			map.reward_dialog.present_experience(map.loadout.growth,QuestState.completion_experience(RiverQuest.data.rewards))
			return
		if event.has("handover"):
			map.dialogue.dismiss()
		else:
			map.dialogue.present(event,DialogueJournal.render_event_line(event,int(saved.line),map.loadout.narrative),event.line_speakers[saved.line],"dialogue_paused",int(saved.line))
			map.dialogue.playback.finish_reveal()
			map.dialogue.next_marker.hide()
		var transfer: Dictionary = event.get("handover",event.get("reward",{}))
		var record: Dictionary = MapGatheringRewards.record_for(map.loadout.records,transfer.item_id).duplicate(true)
		record.quantity = transfer.quantity
		map.reward_dialog.present(record,record.name,event.has("handover"),event.has("handover"))
		map.reward_dialog.card.loadout = map.loadout
		map.reward_dialog.card.mouse_filter = Control.MOUSE_FILTER_STOP
		if RiverQuest.needs_jade_recovery(map.loadout):
			map.reward_dialog.accept_button.get_node("AcceptCaption").text = "返回取玉"
			if transfer.item_id in map.loadout.snapshot().owned_units.values():
				map.reward_dialog.error_label.text = "请将温玉佩放回行囊，再来归还。"
			elif saved.parcels.has("injured"):
				map.reward_dialog.error_label.text = "请先领取暂存的温玉佩，再来归还。"
			else:
				map.reward_dialog.error_label.text = "未找到温玉佩，请读取仍有玉佩的存档。"
	else:
		map.dialogue.present(event,DialogueJournal.render_event_line(event,int(saved.line),map.loadout.narrative),event.line_speakers[saved.line],"illustration" if RiverQuest.picture_page(saved)>=0 else "dialogue",int(saved.line))
		if event.has("choices"):
			_show_choices(event.choices,choose)
			map.dialogue.next_marker.hide()

func choose(id: String) -> void:
	if not ChoiceStyle.can_choose(choices): return
	var saved := RiverQuest.story(map.loadout)
	if saved.active!="fox_choice": return
	var error := RiverQuest.command(map.loadout,map.inventory_save_path,"choose",id)
	if not error.is_empty():
		map.dialogue.show_error(error)
		return
	present()

func accept_reward() -> void:
	var saved := RiverQuest.story(map.loadout)
	if not saved.reward_pending or map.reward_dialog.accept_button.disabled: return
	var previous: String = saved.active
	map.reward_dialog.accept_button.disabled = true
	var recover := RiverQuest.needs_jade_recovery(map.loadout)
	var error := RiverQuest.command(map.loadout,map.inventory_save_path,"return_for_jade" if recover else "accept")
	if not error.is_empty():
		map.reward_dialog.error_label.text = error
		map.reward_dialog.accept_button.disabled = false
		return
	map.reward_dialog.hide()
	if recover:
		finish("jade_missing")
		return
	map.reward_dialog.play_transfer_pick()
	if RiverQuest.story(map.loadout).active.is_empty(): finish(previous)
	else: present()

func _show_choices(entries: Array, callback: Callable) -> void:
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	for entry: Dictionary in entries:
		var button := Button.new()
		button.text = entry.text
		ChoiceStyle.apply(button)
		button.pressed.connect(func(): callback.call(entry.id))
		choices.add_child(button)
	var button_size := Vector2(240,93)
	for button: Button in choices.get_children():
		button_size = button_size.max(button.get_combined_minimum_size())
	for button: Button in choices.get_children():
		button.custom_minimum_size = button_size
	choices.show()
	_layout_choices.call_deferred()

func _layout_choices() -> void:
	if choices==null: return
	ChoiceStyle.layout(choices, map)

func finish(previous: String) -> void:
	map.dialogue.dismiss()
	choices.hide()
	map.event_state.active_id = ""
	map.event_state.phase = ""
	map.event_state.line_index = 0
	map.event_state._active_snapshot = {}
	map.travel.paused = false
	map._saved_loadout_revision = map.loadout.revision
	refresh()
	if previous=="washed_path": return
	if previous in ["gift_book","gift_board"] and not _parcel_deferred and not RiverQuest.story(map.loadout).parcels.is_empty():
		# Let the queued claim resume the clinic sequence before opening ordinary services.
		return
	if RiverQuest.training_notice_pending(map.loadout):
		_show_completion_notice()
		return
	if previous=="beasts_gone":
		map.travel.stop_at_current_node()
		map._try_open_exit(map.travel.current_node_id)
		return
	# Dismissed optional visits and blocked exits never reopen in a tight loop.
	if previous in ["fox_call","fox_reminder","fox_leave","blocked_exit","medicine_missing","jade_missing","doctor_away","bringing_back"] or previous.ends_with("_again"): return
	if try_arrival(map.travel.current_node_id): return
	# Resuming a pre-move mirror save must not start a new fight on dismissal.
	if previous == "mirror": return
	if map.travel.hidden_points.has(map.travel.current_node_id): return
	# A story on an encounter node must not consume the ordinary encounter.
	if map.event_state.try_start(map.travel.current_node_id,map.travel.current_node_id,true,"arrival",false,true):
		map.travel.paused = true
		map._present_event_progress()

func _show_completion_notice() -> void:
	if completion_notice==null:
		# Load on demand to avoid a static UI/quest script dependency cycle.
		completion_notice = load("res://scripts/map/map_exit_dialog.gd").new()
		completion_notice.name = "RiverTrainingNotice"
		completion_notice.z_index = 100
		map.add_child(completion_notice)
		completion_notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		completion_notice.confirmed.connect(_confirm_completion_notice)
	map.dialogue.dismiss()
	choices.hide()
	map.event_state.active_id = RiverQuest.PREFIX+"training_notice"
	map.event_state.phase = "notice"
	map.travel.paused = true
	map._end_drag()
	map._clear_hover()
	completion_notice.present_notice(RiverQuest.data.training_notice)

func _confirm_completion_notice() -> void:
	if not is_instance_valid(completion_notice) or not completion_notice.visible: return
	var error := RiverQuest.command(map.loadout,map.inventory_save_path,"acknowledge_training_notice")
	if not error.is_empty():
		completion_notice.error_label.text = error
		return
	completion_notice.hide()
	if RiverQuest.story(map.loadout).active.is_empty(): finish("")
	else: present()

func handle_notice_input(event: InputEvent) -> bool:
	if is_instance_valid(parcel_retry) and parcel_retry.handle_confirmation_input(event): return true
	return is_instance_valid(completion_notice) and completion_notice.handle_confirmation_input(event)
