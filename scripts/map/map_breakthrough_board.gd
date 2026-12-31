extends MapLoadoutBoard
## Shared item rendering and hover descriptions; all equipment edits stay disabled.
var session: RefCounted
var cooldown_overlay: Control
var _cooldowns: Dictionary = {}
var _cooldown_at_usec := 0
const CD_DESIGN_SCALE := 2560.0 / 1920.0
const BattleItemArt := preload("res://scripts/ui/battle_item_artwork.gd")

func _new_board_artwork() -> MapItemArtwork:
	return BattleItemArt.new()

func configure(model: MapLoadoutState) -> void:
	links_enabled = false
	super.configure(model)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	cooldown_overlay = Control.new()
	cooldown_overlay.name = "CooldownOverlay"
	cooldown_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cooldown_overlay.z_index = 2
	add_child(cooldown_overlay)
	cooldown_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cooldown_overlay.draw.connect(_draw_cooldowns)

func bind_session(value: RefCounted) -> void:
	session = value
	session.changed.connect(_refresh_cooldowns)
	_refresh_cooldowns()

func _refresh_cooldowns() -> void:
	var run: RefCounted = session.runtime
	var next: Dictionary = run.cooldown_snapshot() if run!=null else {}
	# A discarded training session can leave the existing item nodes in place.
	for id: String in _cooldowns:
		if not next.has(id) and _items.has(id): _items[id].hide_sweep()
	_cooldowns = next
	_cooldown_at_usec = run.elapsed_usec() if run!=null else 0
	cooldown_overlay.queue_redraw()

func refresh_cooldown_animation() -> void:
	if session!=null and session.phase=="running" and not _cooldowns.is_empty():
		cooldown_overlay.queue_redraw()

func cooldown_state(id: String) -> Dictionary:
	if not _cooldowns.has(id):
		var entry := state.inventory.get_instance(id)
		if entry.is_empty(): return {}
		var item := state.registry.item_for_entry(entry)
		return {"entry":0.0,"remaining":float(0 if item.combat.get("first_ready",false) else item.cooldown_usec),"duration":item.cooldown_usec}
	var current: Dictionary = _cooldowns[id].duplicate()
	var offset := 0.0
	if session!=null and session.runtime!=null:
		offset=maxf(0.0,float(session.runtime.presentation_usec()-_cooldown_at_usec))
	var work := offset*float(current.speed)
	var entry_work := minf(float(current.entry),work)
	current.entry=maxf(0.0,float(current.entry)-entry_work)
	current.remaining=maxf(0.0,float(current.remaining)-(work-entry_work))
	return current

func _draw_cooldowns() -> void:
	if state==null: return
	# Battle is authored at 1080p; this screen uses a 1440p design canvas.
	cooldown_overlay.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*CD_DESIGN_SCALE)
	for id: String in _cooldowns:
		var art: BattleItemArt = _items.get(id)
		if art == null: continue
		var entry := state.inventory.get_instance(id)
		if entry.is_empty(): continue
		var item := state.registry.item_for_entry(entry)
		var cd := cooldown_state(id)
		var footprint := layout.footprint_rect(entry.cell,item.grid_size,size)
		var rect := footprint.grow(-4 * CD_DESIGN_SCALE)
		var progress := 1.0
		if cd.entry > 0:
			progress = 0.0
			var badge_rect := Rect2(rect.position / CD_DESIGN_SCALE, rect.size / CD_DESIGN_SCALE)
			CooldownRing.paint_entry(cooldown_overlay, badge_rect, ceili(cd.entry), cd.entry_duration, CooldownRing.tint(state.registry, item.element))
		elif cd.duration > 0:
			progress = clampf(1.0 - float(cd.remaining) / cd.duration, 0.0, 1.0)
		art.set_sweep_progress(rect, item, state.registry, progress, CD_DESIGN_SCALE)
	cooldown_overlay.draw_set_transform(Vector2.ZERO)

func _ready() -> void:
	super()

func recovery_origin(event: Dictionary) -> Vector2:
	var entry := state.inventory.get_instance(str(event.get("instance_id","")))
	if entry.is_empty(): entry=event.get("entry",{})
	if entry.is_empty(): return Vector2.INF
	var item := state.registry.item_for_entry(entry)
	if item==null: return Vector2.INF
	var center := layout.footprint_rect(entry.cell,item.grid_size,size).get_center()
	return get_global_transform_with_canvas()*center

func _gui_input(_event: InputEvent) -> void:
	pass

func cursor_hover_state(_point: Vector2) -> int:
	return GameCursorManager.State.NORMAL

func _begin_drag(_data: Dictionary) -> void:
	pass

func _can_drop_data(_point: Vector2, _data: Variant) -> bool:
	return false

func _drop_data(_point: Vector2, _data: Variant) -> void:
	pass

func can_request_board_change(_data: Variant) -> bool:
	return false
