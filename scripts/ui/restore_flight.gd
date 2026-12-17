extends TextureRect

# Presentation seconds, independent of the deterministic battle clock.
const MIN_DURATION := 0.30
const MAX_DURATION := 1.50
const TRAVEL_SPEED := 560.0 # Design pixels per second in the battle layout.
const RESOURCE_ICONS := {
	"hp": preload("res://assets/UI-player-status-health.webp"),
	"spirit": preload("res://assets/UI-player-status-spirit.webp"),
	"stamina": preload("res://assets/UI-player-status-stamina.webp")
}
var elapsed := 0.0
var duration := MAX_DURATION
var origin := Vector2.ZERO
var destination: Control

func configure(image: Texture2D, start: Vector2, target: Control) -> void:
	texture = image
	origin = start
	destination = target
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 3 # Above bar art, below the battle readouts and damage labels.
	size = Vector2(36, 36)
	pivot_offset = size * 0.5
	# Lock the timing at launch, but follow the bar if the layout moves.
	var travel_ms := roundi(origin.distance_to(_bar_center()) * 1000.0 / TRAVEL_SPEED)
	duration = clampf(travel_ms / 1000.0, MIN_DURATION, MAX_DURATION)
	advance(0)

func _bar_center() -> Vector2:
	var parent := get_parent() as Control
	return parent.get_global_transform_with_canvas().affine_inverse() * (destination.get_global_transform_with_canvas() * (destination.size * 0.5))

func advance(delta: float) -> void:
	elapsed = minf(duration, elapsed + delta)
	if not is_instance_valid(destination) or not destination.is_visible_in_tree():
		elapsed = duration
		hide()
		return
	var end := _bar_center()
	var t := elapsed / duration
	# A short upward pop, then a smooth arc into the actual bar center.
	var travel := smoothstep(0.12, 1.0, t)
	var center := origin.lerp(end, travel) + Vector2(0, -42 * sin(PI * t))
	position = center - size * 0.5
	scale = Vector2.ONE * lerpf(0.65, 1.0, smoothstep(0, 0.15, t))
	modulate.a = 1.0 - smoothstep(0.88, 1.0, t)
