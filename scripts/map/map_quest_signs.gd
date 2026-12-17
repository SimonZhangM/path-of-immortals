extends RefCounted
## Temporary story overlays leave each authored sign and its animation intact.
## Multiple quest controllers on the same map share one per-point overlay so
## main-quest red signs take priority over side/commission yellow signs and
## original sign visibility is restored only when every overlay withdraws.
const SHARED_META := &"_quest_sign_shared"
var entries := {}
var motion: MapSignMotion

func configure(points: Node, sign_motion: MapSignMotion) -> void:
	motion = sign_motion
	for point: MapRoutePoint in points.get_children():
		var shared := _shared_state(point)
		entries[point.point_id] = {"point":point,"original":shared.original,"overlay":shared.overlay,"was_visible":shared.was_visible}

func _shared_state(point: MapRoutePoint) -> Dictionary:
	if point.has_meta(SHARED_META):
		var existing: Variant = point.get_meta(SHARED_META)
		if existing is Dictionary: return existing
	var original: Sprite2D = point.get_node_or_null("Sign") as Sprite2D
	var state := {
		"owners": {},
		"original": original,
		"was_visible": original.visible if original != null else true,
		"original_hidden": false,
		"overlay": null,
	}
	point.set_meta(SHARED_META, state)
	return state

func show_task_at(point_ids: Array[String], category: String) -> void:
	# Only main quests use red. All other current task categories use yellow.
	var optional_points: Array[String] = []
	if category!="main": optional_points = point_ids
	show_at(point_ids,optional_points)

func show_at(point_ids: Array[String], optional_point_ids: Array[String] = []) -> void:
	var owner_id := get_instance_id()
	for id: String in entries:
		var entry: Dictionary = entries[id]
		var point: MapRoutePoint = entry.point
		var shared := _shared_state(point)
		if id in point_ids:
			shared.owners[owner_id] = id in optional_point_ids
		else:
			shared.owners.erase(owner_id)
		var any_show: bool = not shared.owners.is_empty()
		var effective_optional := true
		for owner_optional: bool in shared.owners.values():
			if not owner_optional:
				effective_optional = false
				break
		var overlay: Sprite2D = shared.overlay if is_instance_valid(shared.overlay) else null
		if any_show and overlay != null and overlay.get_meta("optional",false) != effective_optional:
			motion.unregister_story_sign(id, overlay)
			var old_icon := overlay.get_node_or_null("StoryIcon")
			if old_icon != null:
				overlay.remove_child(old_icon)
				old_icon.queue_free()
			overlay.set_meta("optional", effective_optional)
			overlay.add_child(_make_icon(effective_optional))
			motion.register_story_sign(id, overlay)
		if any_show and overlay == null:
			overlay = _make_sign(effective_optional)
			point.add_child(overlay)
			overlay.hide()
			motion.register_story_sign(id, overlay)
			shared.overlay = overlay
		entry.overlay = overlay
		if any_show:
			# A harvest can respawn while the story still owns this point.
			# Remember the newly available sign, but show it only after the story.
			if shared.original != null and (not shared.original_hidden or shared.original.visible):
				shared.was_visible = shared.original.visible
				shared.original.hide()
				shared.original_hidden = true
			if overlay != null and not overlay.visible:
				overlay.show()
		else:
			if overlay != null and overlay.visible:
				overlay.hide()
			if shared.original != null and shared.original_hidden:
				var retired: bool = motion != null and motion.signs.has(id) and bool(motion.signs[id].finished)
				shared.original.visible = shared.was_visible and not retired
				shared.original_hidden = false
		entry.was_visible = shared.was_visible

func _make_sign(optional := false) -> Sprite2D:
	# Preserve the shared task sign geometry and icon pivot with the new frame.
	var sign := Sprite2D.new()
	sign.name = "QuestSign"
	sign.set_meta("quest_sign", true)
	sign.set_meta("optional",optional)
	sign.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var frame := AtlasTexture.new()
	frame.atlas = load("res://assets/map-dot4.webp")
	frame.region = Rect2(31,28,313,317)
	sign.texture = frame
	sign.position = Vector2(0,-223.928571)
	sign.scale = Vector2.ONE*0.84497521
	sign.add_child(_make_icon(optional))
	return sign

func _make_icon(optional := false) -> Sprite2D:
	var icon := Sprite2D.new()
	icon.name = "StoryIcon"
	var art := AtlasTexture.new()
	art.atlas = load("res://assets/map-icon-juqing-feizhuxian.webp" if optional else "res://assets/map-icon-juqing.webp")
	art.region = Rect2(56,8,190,284) if optional else Rect2(62,8,182,284)
	icon.texture = art
	icon.scale = Vector2.ONE*0.715186134
	return icon
