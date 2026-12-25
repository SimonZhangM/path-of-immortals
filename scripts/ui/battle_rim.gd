extends "res://scripts/entry/root_particles/brush.gd"
## Shared battle clock and curve sampling for both sides. InventoryView drives the clock.
const OPENING_SECONDS := 0.5 # Duel emblem fade in MainUI.
const FADE_SECONDS := 0.85

var lines: Array[Curve2D] = []
var curve_spacing := 1.5

func _init() -> void:
	reset()

func fit(art_size: Vector2, source_size: Vector2) -> void:
	scale = art_size / source_size

func reset() -> void:
	t = -OPENING_SECONDS
	hide()

# Only the view clock advances the rim. A paused board keeps its last drawing.
func advance(delta: float) -> void:
	t += delta
	if t <= 0.0: return
	show()
	modulate.a = smoothstep(0.0, FADE_SECONDS, t)
	queue_redraw()

func _curve(knots: Array) -> Curve2D:
	var curve := Curve2D.new()
	curve.bake_interval = curve_spacing
	for i in knots.size():
		var h: Vector2 = (knots[mini(i + 1, knots.size() - 1)] - knots[maxi(i - 1, 0)]) / 6.0
		curve.add_point(knots[i], -h, h)
	return curve

func _age(peak: float, period := 20.0) -> float:
	return fposmod(t - peak + period * 0.5, period) - period * 0.5

func _lane(points: Array) -> void:
	lines.append(_curve(points))
