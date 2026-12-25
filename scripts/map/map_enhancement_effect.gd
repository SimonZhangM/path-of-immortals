extends Control
## Presentation-only motion in the panel's local slot coordinates.
signal revealed
signal finished

const REVEAL_TIME := 0.6
const DURATION := 1.55
const GOLD := Color("f3c66d")
const LIGHT := Color("fff0ba")
var running := false
var exiting := false
var elapsed := 0.0:
	set(value):
		elapsed = value
		queue_redraw()
var input_rects: Array[Rect2] = []
var output_rect := Rect2()
var _tween: Tween
var _frame := StyleBoxFlat.new()

func _init() -> void:
	name = "EnhancementEffect"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 15
	_frame.bg_color = Color.TRANSPARENT
	_frame.set_border_width_all(2)
	_frame.set_corner_radius_all(10)
	_frame.shadow_size = 12
	_frame.anti_aliasing = true
	hide()

func play(sources: Array[Rect2], destination: Rect2) -> void:
	cancel()
	input_rects = sources.duplicate()
	output_rect = destination
	elapsed = 0.0
	if not is_inside_tree():
		revealed.emit()
		finished.emit()
		return
	running = true
	visible = preload("res://scripts/settings/game_settings.gd").value("ui_particles", true)
	_tween = create_tween()
	if _tween == null:
		revealed.emit()
		cancel()
		return
	_tween.tween_property(self, "elapsed", REVEAL_TIME, REVEAL_TIME)
	_tween.tween_callback(revealed.emit)
	_tween.tween_property(self, "elapsed", DURATION, DURATION - REVEAL_TIME)
	_tween.tween_callback(cancel)

func cancel() -> void:
	if is_instance_valid(_tween): _tween.kill()
	_tween = null
	hide()
	if not running: return
	running = false
	finished.emit()

func _enter_tree() -> void:
	exiting = false

func _exit_tree() -> void:
	exiting = true
	cancel()

func _draw() -> void:
	if not running: return
	if elapsed < REVEAL_TIME:
		_draw_gather(elapsed / REVEAL_TIME)
	else:
		_draw_success((elapsed - REVEAL_TIME) / (DURATION - REVEAL_TIME))

func _draw_gather(progress: float) -> void:
	var strength := sin(progress * PI)
	var destination := output_rect.get_center()
	for index in input_rects.size():
		var rect := input_rects[index]
		var source := rect.get_center()
		_frame.border_color = Color(GOLD, strength * 0.72)
		_frame.shadow_color = Color(GOLD, strength * 0.28)
		draw_style_box(_frame, rect.grow(lerpf(7.0, 0.0, progress)))
		_draw_glow(source, rect.size.x * 0.5, strength * 0.18)
		var bend := -32.0 - index * 9.0
		var start := source + Vector2(rect.size.x * 0.25, 0)
		var end := destination - Vector2(output_rect.size.x * 0.2, 0)
		var first := start.lerp(end, 0.32) + Vector2(0, bend)
		var second := start.lerp(end, 0.7) + Vector2(0, bend)
		var track := PackedVector2Array()
		for step in 25:
			track.append(start.bezier_interpolate(first, second, end, float(step) / 24.0))
		draw_polyline(track, Color(GOLD, strength * 0.15), 2.0, true)
		for particle in 12:
			var travel := clampf((progress - float(particle) * 0.022) / 0.72, 0.0, 1.0)
			var alpha := sin(travel * PI) * strength
			var point := start.bezier_interpolate(first, second, end, travel)
			point.y += sin(float(particle) * 2.4) * 5.0 * sin(travel * PI)
			_draw_spark(point, 1.4 + float(particle % 3) * 0.45, alpha)
	_draw_glow(destination, output_rect.size.x * 0.54, progress * 0.34)

func _draw_success(progress: float) -> void:
	var center := output_rect.get_center()
	var fade := 1.0 - progress
	_draw_glow(center, output_rect.size.x * lerpf(0.4, 0.85, progress), fade * 0.55)
	_frame.border_color = Color(LIGHT, fade * 0.9)
	_frame.shadow_color = Color(GOLD, fade * 0.5)
	draw_style_box(_frame, output_rect.grow(sin(progress * PI) * 3.0))
	for ring in 2:
		var travel := clampf((progress - float(ring) * 0.16) / 0.84, 0.0, 1.0)
		var radius := output_rect.size.x * lerpf(0.36, 0.73, travel)
		if radius > 0.0:
			draw_arc(center, radius, 0.0, TAU, 80, Color(GOLD, sin(travel * PI) * fade * 0.7), 1.8, true)
	for particle in 20:
		var angle := TAU * float(particle) / 20.0 + 0.18
		var distance := lerpf(output_rect.size.x * 0.25, output_rect.size.x * 0.78, progress)
		var point := center + Vector2.from_angle(angle) * distance
		point.y -= progress * progress * 12.0
		_draw_spark(point, 1.7 + float(particle % 3) * 0.45, sin(fade * PI * 0.7) * fade)

func _draw_glow(center: Vector2, radius: float, strength: float) -> void:
	if radius <= 0.0 or strength <= 0.0: return
	for layer in range(10, 0, -1):
		var fraction := float(layer) / 10.0
		draw_circle(center, radius * fraction, Color(GOLD, strength * (1.0 - fraction * 0.75) * 0.08))

func _draw_spark(point: Vector2, radius: float, alpha: float) -> void:
	draw_circle(point, radius * 2.8, Color(GOLD, alpha * 0.1))
	draw_circle(point, radius, Color(LIGHT, alpha * 0.9))
	draw_line(point - Vector2(radius * 2.0, 0), point + Vector2(radius * 2.0, 0), Color(LIGHT, alpha * 0.3), 1.0, true)
