extends Node2D
## Only the short-lived light is drawn in the viewport. The OS owns the pointer.
const GLINT := preload("res://assets/UI-map-cursor-jade-glint.png")
const SHINE_TIME := 0.215
const RIPPLE_TIME := 0.33
var side := 40.0
var _shine := SHINE_TIME
var _ripple := RIPPLE_TIME
var _origin := Vector2.ZERO

func _ready() -> void:
	set_process(false)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func hover(active: bool) -> void:
	_shine = 0.0 if active else SHINE_TIME
	if active:
		set_process(true)
	elif is_processing():
		queue_redraw()

func click(at: Vector2) -> void:
	_origin = at
	_ripple = 0.0
	set_process(true)

func clear() -> void:
	_shine = SHINE_TIME
	_ripple = RIPPLE_TIME
	set_process(false)
	queue_redraw()

func _process(delta: float) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		clear()
		return
	_shine += delta
	_ripple += delta
	queue_redraw()
	if _shine >= SHINE_TIME and _ripple >= RIPPLE_TIME:
		set_process(false)

func _draw() -> void:
	# Hardware cursor sizes are physical pixels, independent of the canvas scale.
	var pixels := Vector2.ONE / get_viewport().get_screen_transform().get_scale()
	if _shine < SHINE_TIME:
		var t := _shine / SHINE_TIME
		var offset := Vector2(58,110).lerp(Vector2(3,4),1.0-pow(1.0-t,2.0))
		draw_set_transform(get_local_mouse_position(),0,pixels*side/200.0)
		_star(offset,15.0+27.0*t,sin(PI*t))
	if _ripple < RIPPLE_TIME:
		var t := _ripple / RIPPLE_TIME
		var radius := 3.0+20.0*(1.0-pow(1.0-t,2.0))
		var alpha := pow(1.0-t,1.6)
		draw_set_transform(_origin,0,pixels*side/40.0)
		draw_arc(Vector2.ZERO,radius,0,TAU,48,Color("ffb826",alpha*0.23),4.5,true)
		draw_arc(Vector2.ZERO,radius,0,TAU,48,Color("ffe9a8",alpha),1.6,true)
		_star(Vector2.ZERO,10.0*(1.0-t),alpha)

func _star(at: Vector2, radius: float, alpha: float) -> void:
	var half := Vector2.ONE*radius/0.9
	draw_texture_rect(GLINT,Rect2(at-half,2*half),false,Color(1,1,1,alpha))
