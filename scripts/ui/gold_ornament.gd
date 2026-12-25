extends Node2D
const ParticleDot := preload("res://scripts/presentation/particle_dot.gd")
## Shared drawing primitives for the map header and story dialogue.
const IVORY := Color("fff8d4")
const AMBER := Color("ffb845")
const PEARL := Color("fffef7")

func wire(v: Array) -> Curve2D:
	var path = Curve2D.new()
	path.bake_interval = 0.48
	for i in range(0, v.size(), 3):
		path.add_point(v[i], v[i - 1] - v[i] if i else Vector2.ZERO, v[i + 1] - v[i] if i + 1 < v.size() else Vector2.ZERO)
	return path

func glow(point, r, amount, c = AMBER):
	if amount < 0.004:
		return
	for i in 9:
		var s = 1.0 - i * 0.101
		ParticleDot.draw(self, point, r * s, Color(c, amount * (0.028 + 0.021 * i)))

func sparkle(p, r, w, rot = 0.0, tall = 1.0):
	if w < 0.002:
		return
	glow(p, r * 1.25, 0.65 * w)
	glow(p, r * 0.46, 0.8 * w, IVORY)
	for j in 4:
		var ray = Vector2.from_angle(rot + PI * 0.25 * j) * r * (0.32 if j % 2 else tall if j == 2 else 1.0)
		var n = ray.normalized().orthogonal() * (0.82 if j % 2 else 1.0)
		var tip = Color(IVORY, 0.0)
		var hot = Color(PEARL, w * (0.64 if j % 2 else 1.0))
		draw_polygon([p - ray, p - n, p + ray, p + n], [tip, hot, tip, hot])
	ParticleDot.draw(self, p, 1.3, Color(PEARL, w))

func filament(pts, amount, thick = 1.0):
	if amount < 0.003:
		return
	for ix in 3:
		var cols = PackedColorArray()
		var c = [AMBER, IVORY, PEARL][ix]
		for i in pts.size():
			var q = i / float(pts.size() - 1)
			cols.append(Color(c, amount * pow(q, 1.5) * [0.14, 0.4, 1.0][ix]))
		draw_polyline_colors(pts, cols, [7.2, 3.2, 1.3][ix] * thick, true)
