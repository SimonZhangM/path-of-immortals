extends PanelContainer
## One lightweight, non-interactive name tooltip for all visible map signs.
const DELAY_USEC := 600000
var map: Control
var title_label: Label
var hovered_sign: Sprite2D
var started_usec := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	var style := StyleBoxFlat.new()
	style.bg_color = Color("11252bed")
	style.border_color = Color("b99b51")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	add_theme_stylebox_override("panel", style)
	title_label = Label.new()
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.add_theme_font_override("font", preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf"))
	title_label.add_theme_color_override("font_color", Color("f3dca1"))
	add_child(title_label)
	hide()

func dismiss() -> void:
	hovered_sign = null
	started_usec = 0
	hide()

func _process(_delta: float) -> void:
	var allowed: bool = (is_instance_valid(map) and map.is_visible_in_tree() and map.can_process()
		and map.startup_error.is_empty() and not map.showing_location_names and map._cursor_map_available()
		and not MapPresentation.transitioning and not map._pointer_down and not map._dragging
		and get_viewport().gui_get_hovered_control() == map)
	update_hover(map._cursor_position, allowed, Time.get_ticks_usec())

func sign_at(pointer: Vector2) -> Sprite2D:
	if map.sign_motion == null or not map.map_viewport.get_rect().has_point(pointer): return null
	if not map.in_map_sight(pointer): return null
	var global_pointer := map.get_global_transform() * pointer
	# Includes authored Sign sprites and temporary QuestSign overlays. Hidden or
	# undiscovered signs never provide a hover target; animation/zoom are respected.
	for entry: Dictionary in map.sign_motion.signs.values():
		var sign: Sprite2D = entry.sign
		if not is_instance_valid(sign) or not sign.is_visible_in_tree() or entry.finished: continue
		if sign.get_rect().has_point(sign.get_global_transform().affine_inverse() * global_pointer):
			return sign
	return null

func location_name(sign: Sprite2D) -> String:
	var point := sign.get_parent() as MapRoutePoint
	if point == null: return ""
	return point.location_note.strip_edges()

func update_hover(pointer: Vector2, allowed: bool, now_usec: int) -> void:
	var target: Sprite2D = sign_at(pointer) if allowed else null
	if target == null or location_name(target).is_empty():
		dismiss()
		return
	if target != hovered_sign:
		dismiss()
		hovered_sign = target
		started_usec = now_usec
	if now_usec - started_usec < DELAY_USEC: return
	title_label.text = location_name(target)
	title_label.add_theme_font_size_override("font_size", roundi(20 * clampf(map.size.x / 1920.0, 0.75, 1.5)))
	reset_size()
	var bounds: Rect2 = map.map_viewport.get_rect().grow(-6)
	var desired := pointer + Vector2(16, 22)
	if desired.y + size.y > bounds.end.y: desired.y = pointer.y - size.y - 12
	position = Vector2(clampf(desired.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x-size.x)),
		clampf(desired.y, bounds.position.y, maxf(bounds.position.y, bounds.end.y-size.y)))
	show()
