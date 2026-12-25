extends Control
## A small deterministic UI particle field. It never advances gameplay time.
var progress := 0.0
var phase := 0.0
var track := Rect2()

func _ready() -> void:
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", set_visible)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive

func update_effect(value: float, seconds: float, rect: Rect2) -> void:
	if not visible: return
	progress = value
	phase = seconds
	track = rect
	queue_redraw()

func _draw() -> void:
	if progress <= 0.001 or track.size.x <= 0.0: return
	var head := Vector2(track.position.x + track.size.x * progress, track.get_center().y)
	# The crest uses its own artwork below the frame; only loose sparks cross it.
	for index in 38:
		var seed := float(index)
		var life := 0.8 + fmod(seed * 0.371, 0.9)
		var age := fmod(phase / life + seed * 0.618034, 1.0)
		var spread := sin(seed * 12.9898)
		var offset := Vector2(-age * (35.0 + fmod(seed * 17.3, 70.0)), spread * (9.0 + age * 64.0) - age * 15.0)
		var point := head + offset
		var alpha := sin(age * PI) * 0.78
		var radius := 0.85 + fmod(seed * 0.73, 1.7)
		draw_circle(point, radius * 3.2, Color(0.1, 0.6, 0.9, alpha * 0.08))
		draw_circle(point, radius, Color(0.48, 0.94, 1.0, alpha))
		if index % 7 == 0:
			draw_line(point - Vector2(radius * 2.5, 0), point + Vector2(radius * 2.5, 0), Color(0.7, 1.0, 1.0, alpha), 0.8, true)
			draw_line(point - Vector2(0, radius * 3.2), point + Vector2(0, radius * 3.2), Color(0.7, 1.0, 1.0, alpha), 0.8, true)
