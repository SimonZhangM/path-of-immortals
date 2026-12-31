extends Control
## Data-driven vertical entry rail; its anchor never follows the map camera.
signal entry_requested(action: String)
signal collapsed_changed(collapsed: bool)
const State = preload("res://scripts/map/map_shortcut_state.gd")
const RoundButton = preload("res://scripts/map/map_shortcut_button.gd")
class BagGlow extends "res://scripts/map/map_header_feedback.gd":
	const GAIN := {"seed":1.781, "plus":true, "power":1.0}
	var elapsed := 0.0

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= GAIN_SPAN:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		# Use the header's gold gain trail in the button's local coordinates.
		draw_balance(Vector2.ZERO, 5, GAIN, elapsed / GAIN_SPAN)

var buttons: Dictionary = {}
var player_gender := "male":
	set(value):
		if player_gender == value: return
		player_gender = value
		for button: RoundButton in buttons.values():
			var entry: Dictionary = button.get_meta("entry")
			if entry.has("icon_by_gender"):
				button.art = _entry_icon(entry)
				button.queue_redraw()
var toggle_button: Button
var tooltip: Control
var hover_timer: Timer
var collapsed := false
var _hovered := ""
var _visible_ids: Array = []
var _motion: Tween
var _animating := false
var _interactive := true
var _particles_enabled := true
var _bag_glow: BagGlow

func _ready() -> void:
	name="MapShortcutBar"
	# Match the map header and hanging plaque beneath modal shades.
	z_index = 30
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for entry: Dictionary in State.config.entries: add_entry(entry)
	toggle_button=RoundButton.new()
	toggle_button.toggle=true
	toggle_button.backdrop = load(State.config.backdrop)
	toggle_button.size=Vector2.ONE*float(State.config.toggle_diameter)
	add_child(toggle_button)
	toggle_button.pressed.connect(func():
		if not _interactive: return
		set_collapsed(not collapsed,true)
		collapsed_changed.emit(collapsed))
	hover_timer=Timer.new()
	hover_timer.one_shot=true
	hover_timer.wait_time=float(State.config.tooltip_delay)
	add_child(hover_timer)
	hover_timer.timeout.connect(_show_hint)
	tooltip=preload("res://scripts/map/map_shortcut_tooltip.gd").new()
	add_child(tooltip)
	resized.connect(_layout)
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			dismiss_hint()
			_stop_bag_glow())
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _toggle_particles)
	_layout()

func _toggle_particles(enabled: bool) -> void:
	_particles_enabled = enabled
	if not enabled: _stop_bag_glow()

func _stop_bag_glow() -> void:
	if is_instance_valid(_bag_glow):
		_bag_glow.hide()
		_bag_glow.queue_free()

func play_bag_reward() -> void:
	var button: Control = buttons.get("base.map_shortcut.bag")
	if not _particles_enabled or collapsed or button == null or not button.is_visible_in_tree(): return
	_stop_bag_glow()
	_bag_glow = BagGlow.new()
	_bag_glow.name = "QuestBagGlow"
	_bag_glow.position = button.size * 0.5
	_bag_glow.scale = Vector2(1.45, 1.85)
	button.add_child(_bag_glow)

func _entry_icon(entry: Dictionary) -> Texture2D:
	return load(entry.get("icon_by_gender", {}).get(player_gender, entry.icon))

func add_entry(entry: Dictionary) -> void:
	if buttons.has(entry.id): return
	var button := RoundButton.new()
	button.name=entry.id.get_slice(".",2)
	button.art = _entry_icon(entry)
	var icon_offset: Array = entry.get("icon_offset",[0,0])
	button.art_offset=Vector2(float(icon_offset[0]),float(icon_offset[1]))
	button.backdrop = load(entry.get("backdrop", State.config.backdrop))
	button.red_dot=load(State.config.red_dot)
	button.size=Vector2.ONE*float(State.config.icon_diameter)
	button.set_meta("entry",entry.duplicate(true))
	add_child(button)
	buttons[entry.id]=button
	button.mouse_filter = _entry_mouse_filter()
	button.pressed.connect(func():
		if not _interactive or _animating: return
		dismiss_hint()
		entry_requested.emit(entry.action))
	button.mouse_entered.connect(func():
		if not _interactive or _animating or collapsed: return
		dismiss_hint()
		_hovered=entry.id
		hover_timer.start())
	button.mouse_exited.connect(func():
		if _hovered==entry.id: dismiss_hint())

func set_interactive(value: bool) -> void:
	if _interactive == value: return
	_interactive = value
	if not value: dismiss_hint()
	for button: Control in buttons.values():
		button.mouse_filter = _entry_mouse_filter()
	toggle_button.mouse_filter = Control.MOUSE_FILTER_STOP if value else Control.MOUSE_FILTER_IGNORE

func _entry_mouse_filter() -> Control.MouseFilter:
	return Control.MOUSE_FILTER_STOP if _interactive and not _animating else Control.MOUSE_FILTER_IGNORE

func refresh(record: Dictionary) -> void:
	var ids: Array = []
	for id: String in buttons:
		var button: Button=buttons[id]
		if id in record.get("unlocked",[]): ids.append(id)
		button.unread=id in record.get("unread",[])
		button.queue_redraw()
	if ids!=_visible_ids:
		_visible_ids=ids
		dismiss_hint()
		_layout()
	var next_collapsed := bool(record.get("collapsed",false))
	if collapsed!=next_collapsed: set_collapsed(next_collapsed,false)

func set_collapsed(value: bool, animate: bool) -> void:
	collapsed=value
	if collapsed: _stop_bag_glow()
	dismiss_hint()
	if _motion!=null: _motion.kill()
	_animating=animate and is_visible_in_tree()
	toggle_button.collapsed=value
	toggle_button.queue_redraw()
	if not _animating:
		_layout()
		return
	_motion=create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var factor := _factor()
	var anchor := _anchor()
	for id: String in buttons:
		var button: Control=buttons[id]
		if id not in _visible_ids:
			button.hide()
			continue
		button.show()
		button.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var index := _visible_ids.find(id)
		var center := anchor if value else _entry_center(index)
		_motion.tween_property(button,"position",center-button.size*factor*0.5,0.24)
		_motion.tween_property(button,"modulate:a",0.0 if value else 1.0,0.24)
	_motion.tween_property(toggle_button,"position",_toggle_center()-toggle_button.size*factor*0.5,0.24)
	_motion.finished.connect(func():
		_animating=false
		_layout())

func _factor() -> float:
	return _viewport_factor() * float(State.config.get("group_scale",1.0))

func _viewport_factor() -> float:
	return minf(size.x/1920.0,size.y/1080.0)

func _anchor() -> Vector2:
	return Vector2(MapStatusHeader.map_title_axis_x(size.x),size.y-float(State.config.bottom_center)*_viewport_factor())

func _entry_center(index: int) -> Vector2:
	return _anchor()-Vector2(0,(_visible_ids.size()-1-index)*float(State.config.icon_step)*_factor())

func _toggle_center() -> Vector2:
	if collapsed: return _anchor()
	return _entry_center(0)-Vector2(0,58*_factor())

func _layout() -> void:
	if toggle_button==null: return
	if _motion!=null: _motion.kill()
	_animating=false
	var factor := _factor()
	for id: String in buttons:
		var button: Control=buttons[id]
		button.scale=Vector2.ONE*factor
		button.visible=id in _visible_ids and not collapsed
		button.modulate.a=0.0 if collapsed else 1.0
		button.mouse_filter = _entry_mouse_filter()
		button.position=(_anchor() if collapsed else _entry_center(_visible_ids.find(id)))-button.size*factor*0.5
		button.align_visuals()
	toggle_button.scale=Vector2.ONE*factor
	toggle_button.position=_toggle_center()-toggle_button.size*factor*0.5
	toggle_button.align_visuals()
	toggle_button.visible=not _visible_ids.is_empty()
	if tooltip!=null:
		tooltip.scale=Vector2.ONE*_viewport_factor()
		dismiss_hint()

func dismiss_hint() -> void:
	_hovered=""
	if hover_timer!=null: hover_timer.stop()
	if tooltip!=null: tooltip.hide()

func _show_hint() -> void:
	if not _interactive or _hovered.is_empty() or not buttons.has(_hovered) or collapsed or _animating or not is_visible_in_tree(): return
	var button: Control=buttons[_hovered]
	if not button.is_visible_in_tree(): return
	tooltip.present(button.get_meta("entry"))
	var center := button.position+button.size*button.scale*0.5
	var factor := _viewport_factor()
	tooltip.position = Vector2(
		center.x + float(State.config.icon_diameter) * 0.5 * _factor() + 10 * factor,
		center.y - tooltip.POINTER_CENTER.y * factor)
	tooltip.position.y = clampf(tooltip.position.y, 4 * factor, maxf(4 * factor, size.y - (tooltip.size.y + 4) * factor))
