extends "brush.gd"
## A child of RootCombination so rerolls inherit the exact outgoing opacity.
var orbs: Array[TextureRect] = []
var keys: Array[String] = []
var age := -1.0

func set_orbs(next: Array[String]) -> void:
	keys = next
	age = -1.0
	queue_redraw()

func display(time: float, elapsed: float) -> void:
	if keys.is_empty():
		return
	t = time
	age = elapsed
	queue_redraw()

func _draw() -> void:
	var count := keys.size()
	for j in count:
		var orb := orbs[j]
		var hue: Color = PALETTE[keys[j]]
		var p = orb.get_rect().get_center()
		var r = orb.size.x * (0.418 if count > 3 else 0.386)
		draw_set_transform(p, 0.0, Vector2.ONE * (r / 100.0))
		var q = clampf((age - 0.18) / 0.91, 0.0, 1.0)
		var landing = sin(q * PI) if age > 0.0 else 0.0
		var a = 0.91 * t + 2.38 * j
		var f = (0.69 + 0.20 * cos(t * 1.76 + j * 3.17)) * (0.74 if count > 3 else 1.0)
		for i in 2:
			var theta = a + i * PI
			comet(Vector2.ZERO, 102.0, theta, 1.53, hue, f * (1.0 if i == 0 else 0.69), 1.28, 2.5)
			star(radial(theta) * 102.0, 16.0 - 3.0 * i, hue, f, theta * 0.18)
		for i in 14:
			var u = fposmod(t * (0.44 + 0.17 * sin(i)) + i * 0.61 + 0.3 * j, 1.0)
			var theta = i * 2.4 + a * 0.4 + u * 0.95 + 0.16 * cos(i * 3.0)
			var pt = radial(theta) * (98.0 + u * (13.0 + 9.0 * cos(i * 4.4)))
			mote(pt, 1.65 + 0.77 * absf(sin(4.3 * i)), hue, sin(PI * u) * f)
		var flash = bell(age - 0.94, 0.24)
		if age >= 0.0:
			star(Vector2(0, -100.0), 22.0, hue, flash)
		if landing < 0.001:
			continue
		for side in [-1.0, 1.0]:
			var theta = PI * 0.5 + side * PI * smoothstep(0.0, 1.0, q)
			comet(Vector2.ZERO, 102.0, theta, side * minf(1.91, q * PI), hue, landing, 1.95, 5.0)
			star(radial(theta) * 102.0, 22.0, hue, landing)
		for i in 24:
			var u = clampf(q * 1.28 - 0.28 * fposmod(i * 0.618, 1.0), 0.0, 1.0)
			var pt = radial(i * 2.39 + u * 0.81) * (98.0 + (30.0 + 22.0 * sin(6.51 * i)) * (1.0 - u))
			mote(pt, 1.73 + 0.95 * sin(i * 1.7), hue, sin(PI * u) * 0.93)
		draw_set_transform(Vector2.ZERO, 0.0)
