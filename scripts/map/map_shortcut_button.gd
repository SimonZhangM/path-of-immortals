extends Button
## Texture-backed round entry; only the visible circle receives clicks.
const CANVAS_SIDE := 314.0
const FRAME_DIAMETER := 240.0

# Node2D keeps the rim centered on a fractional position without a second GUI snap.
class RoundBackdrop extends Node2D:
	func _draw() -> void:
		var side := Vector2.ONE * CANVAS_SIDE
		draw_rect(Rect2(-side * 0.5, side), Color.WHITE)

var art: Texture2D
var art_offset := Vector2.ZERO
var backdrop: Shader
var _backdrop_rect: RoundBackdrop
var red_dot: Texture2D
var unread := false
var toggle := false
var collapsed := false
var hover_amount := 0.0:
	set(value):
		hover_amount = value
		if _backdrop_rect != null:
			_backdrop_rect.material.set_shader_parameter("hover_amount", value)
		queue_redraw()
var _hover_tween: Tween

func _ready() -> void:
	if backdrop != null:
		_backdrop_rect = RoundBackdrop.new()
		_backdrop_rect.name = "SharedRoundBackdrop"
		_backdrop_rect.show_behind_parent = true
		var paint := ShaderMaterial.new()
		paint.shader = backdrop
		_backdrop_rect.material = paint
		add_child(_backdrop_rect)
		resized.connect(align_visuals)
		align_visuals()
	focus_mode=Control.FOCUS_NONE
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	mouse_entered.connect(func(): _hover_to(1.0))
	mouse_exited.connect(func(): _hover_to(0.0))
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			if _hover_tween!=null: _hover_tween.kill()
			hover_amount=0.0)

func align_visuals() -> void:
	if _backdrop_rect == null: return
	var center := size * 0.5
	# Godot rounds each button's top-left corner independently, even on a shared axis.
	if get_viewport().gui_snap_controls_to_pixels and scale.x > 0.0:
		center.x += (position.x - roundf(position.x)) / scale.x
	_backdrop_rect.position = center
	_backdrop_rect.scale = Vector2.ONE * (size.x / FRAME_DIAMETER)
	queue_redraw()

func _has_point(point: Vector2) -> bool:
	return point.distance_to(size*0.5)<=size.x*0.5+3.0

func _hover_to(value: float) -> void:
	if _hover_tween!=null: _hover_tween.kill()
	if not is_inside_tree(): return
	_hover_tween=create_tween()
	_hover_tween.tween_property(self, "hover_amount", value, 0.14)

func _draw() -> void:
	var center := _backdrop_rect.position if _backdrop_rect != null else size * 0.5
	var gold := Color("f6d57f")
	if toggle:
		var direction := -1.0 if collapsed else 1.0
		var points := PackedVector2Array([center+Vector2(-5,-2*direction),center+Vector2(0,3*direction),center+Vector2(5,-2*direction)])
		draw_polyline(points,gold,2,true)
	elif art!=null:
		# Foregrounds and the shared rim use the same 314px canvas and 240px circle.
		var side := size.x * CANVAS_SIDE / FRAME_DIAMETER
		draw_texture_rect(art,Rect2(center-Vector2.ONE*side*0.5+art_offset,Vector2.ONE*side),false,Color.WHITE.lerp(Color(1.12,1.1,1.04),hover_amount))
	if unread and red_dot!=null:
		var dot_size := size.x*0.26
		draw_texture_rect(red_dot,Rect2(Vector2(size.x*0.76,-size.x*0.02),Vector2.ONE*dot_size),false)
