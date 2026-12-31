extends "res://scripts/map/map_quest_story_controller.gd"
## Only story progress is durable. Turning back at an exit is a local remark.
var document: Control
var remark := false
var _falls_exit: Dictionary = {}
var _nest_growl: AudioStreamPlayer

func _ready() -> void:
	# Keep the validated destination for save switches on the same map.
	_falls_exit = map.exits_by_point.get(OldLampQuest.data.places.falls.point_id,{})
	super._ready()
	if not map.startup_error.is_empty() or map.definition.id != OldLampQuest.data.places.nest.map_id: return
	var cue: Dictionary = OldLampQuest.data.scenes.shadow.get("encounter_sound", {})
	var path: String = cue.get("file", "")
	var stream := load(path) as AudioStreamWAV if ResourceLoader.exists(path, "AudioStreamWAV") else null
	var gain: float = cue.get("gain_db", INF)
	if stream == null or stream.loop_mode != AudioStreamWAV.LOOP_DISABLED or not (gain >= -80 and gain <= 0):
		map.startup_error = "兽巢剧情音效需要单次 WAV 和有效增益。"
		return
	_nest_growl = AudioStreamPlayer.new()
	_nest_growl.name = "NestGrowl"
	_nest_growl.stream = stream
	_nest_growl.bus = &"Effects"
	_nest_growl.volume_db = gain
	add_child(_nest_growl)

func refresh_signs() -> void:
	var places: Dictionary = OldLampQuest.data.places
	if map.definition.id==places.falls.map_id:
		var point: String = places.falls.point_id
		if (OldLampQuest.accepted(map.loadout) or OldLampQuest.stone_open(map.loadout)) and not _falls_exit.is_empty():
			map.exits_by_point[point] = _falls_exit
			map.sign_motion.restore(point)
		else:
			map.exits_by_point.erase(point)
			map.sign_motion.complete(point,false)
		return
	if map.definition.id!=places.rocks.map_id: return
	if signs==null:
		signs = preload("res://scripts/map/map_quest_signs.gd").new()
		signs.configure(map.content.get_node("Points"),map.sign_motion)
	var points: Array[String] = []
	if OldLampQuest.story(map.loadout).stage=="return": points.append(places.rocks.point_id)
	signs.show_task_at(points,"encounter")

func _say(key: String) -> bool:
	map.travel.stop_at_current_node()
	remark = true
	occupy(key)
	var speech := OldLampQuest.event(key)
	map.dialogue.present(speech,speech.lines[0],OldLampQuest.PLAYER,"dialogue",0)
	return true

# Actual arrivals/clicks only. Loading a save or entering at N08 must not
# produce an exit warning; the inherited startup handler resumes scenes only.
func try_arrival(point_id: String, clicked := false) -> bool:
	if point_id==OldLampQuest.data.places.falls.point_id and QinglanDepartureQuest.arrival(map.loadout,map.definition.id,point_id).begins_with("fox_falls"):
		return map.qinglan_departure_controller.try_arrival(point_id,clicked)
	return super.try_arrival(point_id,clicked)

func interact(point_id: String, clicked: bool) -> bool:
	if map.event_state.is_active(): return owns_dialogue()
	if try_arrival(point_id,clicked): return true
	var places: Dictionary = OldLampQuest.data.places
	var stage: String = OldLampQuest.story(map.loadout).stage
	if point_id==places.other.point_id:
		var scene := OldLampQuest.east_scene(map.loadout)
		if scene=="east_retry": return _say(scene)
		if not scene.is_empty():
			begin(scene)
			return true
	if point_id==places.falls.point_id and clicked and stage=="blocked": return _say("retry")
	if not OldLampQuest.cave_locked(map.loadout): return false
	if point_id in [places.entry.point_id,places.other.point_id] and OldLampQuest.data.scenes.has("exit_"+stage):
		return _say("exit_"+stage)
	if point_id==places.nest.point_id and stage=="deep" and OldLampQuest.nest_waiting(map.loadout):
		return _say("waiting")
	return false

func begin(scene: String) -> void:
	map.travel.stop_at_current_node()
	super.begin(scene)

func present() -> void:
	var saved := OldLampQuest.story(map.loadout)
	if saved.active=="letter":
		occupy("letter","dialogue_paused")
		map.dialogue.dismiss()
		if document==null:
			document = preload("res://scripts/map/map_story_document.gd").new()
			map.add_child(document)
			document.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			document.continued.connect(advance)
		document.present(OldLampQuest.data.letter,true)
		return
	if document!=null: document.hide()
	if saved.reward_pending:
		occupy(saved.active,"reward")
		map._ensure_event_views()
		map.dialogue.dismiss()
		if saved.active=="bury":
			map.reward_dialog.present_experience(map.loadout.growth,int(OldLampQuest.data.experience))
			return
		map.reward_dialog.present(OldLampQuest.reward_record(map.loadout),"关键物品",false,false)
		map.reward_dialog.card.loadout = map.loadout
		map.reward_dialog.card.mouse_filter = Control.MOUSE_FILTER_STOP
		return
	super.present()

func reading() -> bool:
	return document!=null and document.visible

func handle_document_input(event: InputEvent) -> bool:
	if not reading(): return false
	if event is InputEventKey:
		if event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: advance()
	elif not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT): return false
	map.get_viewport().set_input_as_handled()
	return true

func advance() -> void:
	if remark:
		remark = false
		finish()
		return
	if reading():
		if not document.can_continue(): return
		var error := _story_command("advance")
		if not error.is_empty(): document.show_error(error)
		else: present()
		return
	var before: String = OldLampQuest.story(map.loadout).active
	super.advance()
	if owns_dialogue(): return
	match before:
		"break","east_guide": map._try_open_exit(map.travel.current_node_id)
		"shadow":
			# Only leaving the saved shadow dialogue opens the first encounter.
			if not map._start_registered_event(map.travel.current_node_id,"arrival",true): return
			if map.event_state.phase != "encounter" or map.event_state.active_id != OldLampQuest.data.nest_event: return
			if OldLampQuest.story(map.loadout).stage == "fight":
				map.encounter_dialog.hidden.connect(_nest_growl.stop, CONNECT_ONE_SHOT)
				_nest_growl.play()
