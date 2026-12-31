extends Node
## UI commands persist tracking through the same candidate-save-publish boundary.
var map: Control
var tracker: Control
var markers: Node2D
var _marker_depth: int
var _marker_signature := ""
var _shown := false
var _tracking_paused := false
var _reveal_tween: Tween
# Sliding the panel follows the open/close animation only. Occlusion is visual.
const OBSCURED_ALPHA := 0.24
var _reveal := 0.0
var _overlap_alpha := 1.0
var last_error := ""
var navigation = preload("res://scripts/quests/quest_navigation.gd").new()

func _ready() -> void:
	tracker = preload("res://scripts/map/map_task_tracker.gd").new()
	map.add_child(tracker)
	markers = Node2D.new()
	markers.name = "QuestTargetMarkers"
	_marker_depth = map.content.get_node("Points").z_index + 1
	markers.z_index = mini(_marker_depth, map.player.z_index)
	map.content.add_child(markers)
	# At equal depth draw after the road signs, then draw the player last.
	map.content.move_child(markers, map.player.get_index())
	tracker.hide_requested.connect(func(): set_shown(false))
	tracker.list_requested.connect(func():
		if available(): map.set_task_open(true))
	tracker.locate_requested.connect(func(entry: Dictionary):
		if available(): locate(entry))
	map.status_header.tasks_button.pressed.connect(toggle_shown)
	map.loadout.changed.connect(refresh)
	map.loadout.map_shortcuts_changed.connect(refresh)
	map.event_state.encounter_changed.connect(func(_event_id: String): refresh())
	map.resized.connect(_layout)
	var settings := map.get_node_or_null("/root/GameSettings")
	if settings != null and not settings.settings_changed.is_connected(_hint):
		settings.settings_changed.connect(_hint)
	_hint()
	_shown = bool(map.loadout.quest_tracking.shown)
	tracker.visible = _shown
	_set_reveal(1.0 if _shown else 0.0)
	refresh()
	_layout()

func _hint() -> void:
	map.status_header.tasks_button.tooltip_text = preload("res://scripts/settings/settings_input.gd").caption("任务追踪","map_task_tracker")

func available() -> bool:
	return map.can_use_region_header_action()

func can_toggle() -> bool:
	return not _tracking_paused and map.can_use_region_header_action(true)

func _sync_visibility() -> void:
	if _tracking_paused:
		if not tracker.visible: return
		if _reveal_tween != null: _reveal_tween.kill()
		_shown = false
		tracker.hide()
		_set_reveal(0.0)
		return
	var shown := bool(map.loadout.quest_tracking.shown)
	if shown == _shown: return
	_shown = shown
	if _reveal_tween != null: _reveal_tween.kill()
	var target := 1.0 if shown else 0.0
	var current := _reveal
	tracker.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if shown else Control.MOUSE_BEHAVIOR_DISABLED
	tracker.show()
	_reveal_tween = create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_reveal_tween.tween_method(_set_reveal, current, target, 0.15 * absf(target - current))
	if not shown: _reveal_tween.tween_callback(tracker.hide)

func _set_reveal(amount: float) -> void:
	_reveal = amount
	if is_zero_approx(amount): _overlap_alpha = 1.0
	tracker.modulate.a = _reveal * _overlap_alpha
	_layout()

func sync_player_overlap(bounds: Rect2, delta: float) -> void:
	# Street crossings can change the player's depth after the markers are built.
	var depth := mini(_marker_depth, map.player.z_index)
	if markers.z_index != depth: markers.z_index = depth
	if not _shown or not tracker.is_visible_in_tree(): return
	var target := 1.0
	if tracker.get_rect().intersects(bounds):
		# The card and its buttons are children of the tracker and remain usable.
		var hovered := tracker.get_viewport().gui_get_hovered_control()
		if hovered == null or (hovered != tracker and not tracker.is_ancestor_of(hovered)):
			target = OBSCURED_ALPHA
	if _overlap_alpha == target: return
	_overlap_alpha = move_toward(_overlap_alpha, target, delta * 6.0)
	tracker.modulate.a = _reveal * _overlap_alpha

func set_shown(shown: bool) -> void:
	if not can_toggle() or map.loadout.quest_tracking.shown==shown: return
	var next: Dictionary = map.loadout.quest_tracking.duplicate(true)
	next.shown = shown
	last_error = QuestTracking.commit(map.loadout,next,map.inventory_save_path)
	if last_error.is_empty(): map._saved_loadout_revision = map.loadout.revision
	else: push_warning(last_error)
	_sync_visibility()

func toggle_shown() -> void:
	set_shown(not map.loadout.quest_tracking.shown)

func toggle_task(id: String) -> void:
	if not map.is_task_open(): return
	var result := QuestTracking.toggle(map.loadout.quest_tracking,id,QuestTracking.entries(map.loadout))
	last_error = result.error
	if last_error.is_empty():
		last_error = QuestTracking.commit(map.loadout,result.tracking,map.inventory_save_path)
		if last_error.is_empty(): map._saved_loadout_revision = map.loadout.revision
	map.task_screen.detail_body.set_tracking_error(last_error)

func refresh() -> void:
	var entries := QuestTracking.ordered(map.loadout.quest_tracking,QuestTracking.entries(map.loadout))
	_tracking_paused = not entries.is_empty() and entries[0].get("pause_tracking_on_map","")==map.definition.id
	if _tracking_paused: entries.clear()
	tracker.display(entries)
	tracker.set_list_available(map._shortcut_available("map_tasks"))
	_sync_visibility()
	var targets := []
	for entry: Dictionary in entries: targets.append_array(_available_markers(entry))
	var signature := JSON.stringify(targets)
	if signature!=_marker_signature:
		_marker_signature = signature
		_refresh_markers(targets)
	_layout.call_deferred()

func _available_markers(entry: Dictionary) -> Array:
	var events: Dictionary = map.event_state.registry.events if map.event_state!=null else {}
	var targets: Array = navigation.markers_for(entry,map.definition.id,events)
	if map.event_state==null: return targets
	# Resource targets follow event availability, not sprite visibility: a
	# fading sign or a quest overlay must not keep an exhausted target marked.
	# Authored story destinations and transit guidance are independent of the
	# ordinary service/event at that point and retain their existing behavior.
	return targets.filter(func(target: Dictionary):
		if not RiverQuest.point_allowed(map.loadout,target.point_id): return false
		if target.get("story_target",false): return true
		var event_id: String = map.event_state.registry.by_point.get(target.point_id,"")
		var event: Dictionary = map.event_state.registry.events.get(event_id,{})
		return event.get("type","") not in ["encounter","gathering","chest"] or map.event_state.target_available(target.point_id))

func _layout() -> void:
	var factor: float = minf(map.size.x/1920.0,map.size.y/1080.0)
	tracker.scale = Vector2.ONE*factor
	tracker.maximum_height = maxf(376,(map.size.y-MapStatusHeader.height_for_width(map.size.x))/factor-32)
	var slide := 8.0 * (1.0 - _reveal)
	tracker.position = Vector2(map.size.x-(404+16-slide)*factor,MapStatusHeader.height_for_width(map.size.x)+16*factor)

func _refresh_markers(targets: Array) -> void:
	for child in markers.get_children():
		markers.remove_child(child)
		child.queue_free()
	var seen := {}
	for target: Dictionary in targets:
		if target.map_id!=map.definition.id or not map.travel.node_positions.has(target.point_id) or seen.has(target.point_id): continue
		seen[target.point_id] = true
		var anchor := Node2D.new()
		anchor.name = target.point_id.replace(".","_")
		anchor.set_meta("point_id",target.point_id)
		anchor.position = map.travel.node_positions[target.point_id]
		markers.add_child(anchor)
		var art := TextureRect.new()
		var texture: Texture2D = load("res://assets/UI-task-right-map-location.webp")
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = texture.get_image().get_used_rect()
		art.texture = atlas
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.size = Vector2(44,44*atlas.region.size.y/atlas.region.size.x)
		art.position = Vector2(-22,-art.size.y-24)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		anchor.add_child(art)
		var tween := art.create_tween().set_ignore_time_scale(true).set_loops()
		tween.tween_property(art,"position:y",art.position.y-7,0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(art,"position:y",art.position.y,0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func point_at_marker(pointer: Vector2) -> String:
	# Forward pointer artwork clicks to the same route-node interaction, including
	# the normal arrival-then-click rule. Include map pan/zoom and UI transforms.
	var canvas_point: Vector2 = map.get_global_transform_with_canvas()*pointer
	for anchor: Node2D in markers.get_children():
		var art := anchor.get_child(0) as Control
		if art.is_visible_in_tree() and Rect2(Vector2.ZERO,art.size).has_point(art.get_global_transform_with_canvas().affine_inverse()*canvas_point):
			return str(anchor.get_meta("point_id"))
	return ""

func has_targets(entry: Dictionary) -> bool:
	var events: Dictionary = map.event_state.registry.events if map.event_state!=null else {}
	return not navigation.targets_for(entry,map.definition.id,events).is_empty()

func _center_on_nearest(candidates: Array) -> void:
	candidates.sort_custom(func(a: Dictionary,b: Dictionary):
		return map.player.position.distance_squared_to(map.travel.node_positions[a.point_id])<map.player.position.distance_squared_to(map.travel.node_positions[b.point_id]))
	var id: String = candidates[0].point_id
	var point: Vector2 = map.travel.node_positions[id]
	for marker: Node2D in markers.get_children():
		if marker.get_meta("point_id") == id:
			var art := marker.get_child(0) as Control
			point = marker.transform * art.get_rect().get_center()
			break
	map.content.position = map.size * 0.5 - map.map_viewport.position - point * map.content.scale
	map._clamp_position()
	map._end_drag()

func locate_selected(id: String) -> void:
	if not map.is_task_open(): return
	for entry: Dictionary in QuestTracking.entries(map.loadout):
		if entry.id==id: locate(entry)

func locate(entry: Dictionary) -> void:
	var events: Dictionary = map.event_state.registry.events if map.event_state!=null else {}
	var targets: Array = navigation.targets_for(entry,map.definition.id,events)
	if targets.is_empty(): return
	var local := []
	for target: Dictionary in _available_markers(entry):
		if target.map_id==map.definition.id and map.travel.node_positions.has(target.point_id): local.append(target)
	if map.is_task_open(): map.set_task_open(false)
	if not local.is_empty():
		# Several valid gathering nodes: center on the nearest without walking.
		_center_on_nearest(local)
		if map.guides != null: map.guides.located(entry.id)
		return
	var local_all := []
	var remote_targets := []
	var has_suppressed_local := false
	for target: Dictionary in targets:
		if target.map_id==map.definition.id:
			if not bool(target.get("point_marker",true)) or not RiverQuest.point_allowed(map.loadout,target.point_id):
				has_suppressed_local = true
			elif map.travel.node_positions.has(target.point_id):
				local_all.append(target)
		else:
			remote_targets.append(target)
	# If local resource targets are all on cooldown, guide to remote regions first,
	# or center on the nearest local node instead of closing silently.
	if not has_suppressed_local and not remote_targets.is_empty():
		map.set_world_map_open(true)
		if map.is_world_map_open(): map.world_map.show_quest_targets(remote_targets)
		return
	if not local_all.is_empty():
		_center_on_nearest(local_all)
		return
	# An explicitly suppressed local target must not redirect to the world map.
	if has_suppressed_local: return
	map.set_world_map_open(true)
	if map.is_world_map_open(): map.world_map.show_quest_targets(targets)

func _exit_tree() -> void:
	var settings := get_node_or_null("/root/GameSettings")
	if settings != null and settings.settings_changed.is_connected(_hint):
		settings.settings_changed.disconnect(_hint)
