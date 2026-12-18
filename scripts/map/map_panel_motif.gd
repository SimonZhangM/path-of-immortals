extends "map_panel_brush.gd"

var rotor := false

func ruyi(k, h):
	# Border fillet, brass clasp and returning cloud hook.
	var ps = path(k * 8.0 + h * 8.0, k * 20.0 + h * 5.0, k * 24.0 - h * 3.0, k * 38.0 + h * 2.0)
	ps.append_array(path(k * 38.0 + h * 2.0, k * 53.0 + h * 8.0, k * 44.0 + h * 14.0, k * 38.0 + h * 11.0))
	ps.append_array(path(k * 38.0 + h * 11.0, k * 32.0 + h * 8.0, k * 40.0 + h * 3.0, k * 42.0 + h * 8.0))
	stroke(ps, NAVY, 3.7)
	stroke(ps, LIT, 1.35)
	var key = path(k * 12.0 + h * 13.0, k * 22.0 + h * 25.0, k * 26.0 + h * 4.0, k * 33.0 + h * 8.0)
	key.append_array(path(k * 33.0 + h * 8.0, k * 30.0 + h * 1.0, k * 23.0 + h * 7.0, k * 25.0 + h * 10.0))
	stroke(key, NAVY, 3.2)
	stroke(key, GOLD, 1.66)
	stroke(path(k * 12.0 + h * 13.0, k * 22.0 + h * 20.0, k * 19.0 + h * 5.0, k * 32.0 + h * 4.0), GOLD, 1.0)
	var rope = path(k * 38.0 + h * 3.0, k * 57.0 + h * 1.0, k * 62.0 + h * 8.0, k * 80.0 + h * 5.0)
	rope.append_array(path(k * 80.0 + h * 5.0, k * 89.0 + h * 4.0, k * 93.0 + h, k * 105.0 + h))
	stroke(rope, Color(GOLD, 0.96), 1.0)
	kite(k * 70.0 + h * 5.0, k, h, 8.0, 3.0, GOLD)
	kite(k * 70.0 + h * 5.0, k, h, 4.0, 1.5, LIT)
	dot(k * 85.0 + h * 6.0, 1.0, LIT)
	dot(k * 110.0 + h, 1.7, LIT)

func seal(p):
	# Round coin, cut square well, four chiseled glints.
	dot(p, 11.7, NAVY)
	dot(p, 10.8, BRASS)
	dot(p, 9.3, LIT)
	dot(p, 8.3, Color("a65b1e"))
	dot(p, 6.8, Color("f4bc55"))
	draw_rect(Rect2(p - Vector2(3.6, 3.6), Vector2(7.2, 7.2)), LIT)
	draw_rect(Rect2(p - Vector2(2.6, 2.6), Vector2(5.2, 5.2)), NAVY)
	for j in 4:
		var ang = j * PI * 0.5
		draw_arc(p, 7.3, ang + 0.1, ang + 1.06, 9, LIT, 1.3, true)
		dot(p + Vector2.from_angle(ang + 0.76) * 5.6, 0.84, LIT)

func runes(k, h):
	var a = path(k * 18.0 + h * 9.0, k * 42.0 - h * 11.0, k * 53.0 + h * 16.0, k * 85.0 + h * 4.0)
	var b = path(k * 15.0 + h * 9.0, k * 34.0 + h * 18.0, k * 69.0 - h * 6.0, k * 97.0 + h)
	stroke(a, NAVY, 2.9)
	stroke(a, LIT, 1.1)
	stroke(b, hue.lerp(GOLD, 0.44), 1.15)
	for i in 3:
		var d = k * (29.0 + 4.0 * i) + h * 5.0
		stroke([d - h * 2.0 + k, d + h * 2.5 - k], GOLD, 1.38)
	kite(k * 67.0 + h * 4.4, k, h, 5.8, 3.6, GOLD)
	kite(k * 67.0 + h * 4.4, k, h, 3.7, 2.1, hue)
	dot(k * 100.0 + h, 1.5, LIT)
	dot(k * 106.0 + h, 0.85, GOLD)

func taiji(p, rot):
	dot(p, 13.9, NAVY)
	draw_arc(p, 12.8, 0, TAU, 48, GOLD, 1.1, true)
	for i in 8:
		var a = rot * 0.5 + TAU * i / 8.0
		draw_arc(p, 10.7, a, a + 0.55, 7, LIT, 1.65, true)
	var r = 8.4
	draw_arc(p, r, 0, TAU, 48, hue, 1.0, true)
	var yin = PackedVector2Array([p])
	for i in 25:
		yin.append(p + Vector2.from_angle(rot + PI * i / 24.0) * r)
	draw_colored_polygon(yin, hue.lerp(Color.WHITE, 0.2))
	var d = Vector2.from_angle(rot) * r * 0.5
	dot(p + d, r * 0.5, hue.lerp(Color.WHITE, 0.2))
	dot(p - d, r * 0.5, NAVY)
	dot(p + d, 1.37, NAVY)
	dot(p - d, 1.37, LIT)

func leaf(o, v, w, fill):
	var n = v.normalized().orthogonal() * w
	var a = path(o, o + v * 0.24 + n, o + v * 0.71 + n * 0.39, o + v)
	var b = path(o + v, o + v * 0.64 - n * 0.46, o + v * 0.32 - n, o)
	var ps = a.duplicate()
	ps.append_array(b)
	draw_colored_polygon(ps, fill)
	stroke(a, LIT, 1.0)
	stroke(b, GOLD, 0.72)
	stroke([o, o + v * 0.74], Color(LIT, 0.81), 0.76)

func bamboo(k, h):
	var a = path(k * 6.0 + h * 7.0, k * 25.0 + h * 19.0, k * 46.0 + h * 2.0, k * 92.0 + h)
	stroke(a, NAVY, 3.1)
	stroke(a, GOLD, 1.5)
	leaf(k * 10.0 + h * 8.0, k * 22.0 - h * 10.0, 4.8, Color("498688"))
	leaf(k * 19.0 + h * 10.0, k * 25.0 + h * 3.4, 3.85, Color("246462"))
	leaf(k * 34.0 + h * 10.0, k * 21.0 - h * 6.0, 3.1, Color("ce9446"))
	stroke(path(k * 45.0 + h * 7.0, k * 50.0 + h * 13.0, k * 64.0 + h * 4.0, k * 86.0 + h * 4.0), GOLD, 0.94)
	for i in 3:
		dot(k * (64.0 + 5.0 * i) + h * (3.0 + i), 1.42 - i * 0.24, LIT)
	kite(k * 95.0 + h, k, h, 5.0, 1.85, GOLD)

func scroll(p):
	# Two shallow spiral terminals on a turned page.
	draw_colored_polygon([p + Vector2(-10, -10), p + Vector2(9, -5), p + Vector2(5, 5), p + Vector2(-5, 9)], NAVY)
	var coil = PackedVector2Array()
	for i in 51:
		var u = i / 50.0
		coil.append(p + Vector2.from_angle(u * TAU * 1.42 + 1.1) * (11.7 - 10.6 * u))
	stroke(coil, Color("342915"), 3.2)
	stroke(coil, LIT, 1.45)
	dot(p, 2.0, JADE)

func turn(pts):
	var z = PackedVector2Array()
	for p in pts:
		z.append(Vector2(p.y, p.x))
	return z

func filigree():
	var leading = path(Vector2(-3, -3), Vector2(9, 2), Vector2(10, -1), Vector2(19, 1))
	leading.append_array(path(Vector2(19, 1), Vector2(31, 5), Vector2(32, 8), Vector2(47, 4)))
	leading.append_array(path(Vector2(47, 4), Vector2(25, 15), Vector2(28, 2), Vector2(19, 8)))
	leading.append_array(path(Vector2(19, 8), Vector2(15, 11), Vector2(10, 13), Vector2(6, 6)))
	var inner = path(Vector2(12, 12), Vector2(18, 3), Vector2(28, 13), Vector2(21, 14))
	inner.append_array(path(Vector2(21, 14), Vector2(17, 14), Vector2(20, 9), Vector2(22, 12)))
	var twig = path(Vector2(14, 6), Vector2(31, -5), Vector2(39, 1), Vector2(53, 1))
	var curl = path(Vector2(6, 6), Vector2(26, 19), Vector2(40, 5), Vector2(64, 5))
	curl.append_array(path(Vector2(64, 5), Vector2(78, 5), Vector2(81, 1), Vector2(89, 1)))
	for i in 2:
		if i:
			leading = turn(leading)
			inner = turn(inner)
			twig = turn(twig)
			curl = turn(curl)
		draw_colored_polygon(leading, NAVY)
		stroke(leading, Color("24170b"), 2.0)
		stroke(leading, GOLD, 1.15)
		stroke(twig, GOLD, 1.1)
		stroke(inner, LIT, 1.15)
		stroke(curl, Color(GOLD, 0.8), 1.0)
		var k = Vector2.DOWN if i else Vector2.RIGHT
		var j = Vector2.RIGHT if i else Vector2.DOWN
		var p = k * 64.0 + j * 5.0
		draw_colored_polygon([p - 5 * k, p - 2.3 * j, p + 6 * k, p + 2.3 * j], GOLD)
		draw_circle(p, 0.95, LIT)
		draw_circle(k * 96.0 + j, 1.65, LIT, true, -1, true)
		draw_circle(k * 102.0 + j, 1.0, GOLD, true, -1, true)
		var leaf = path(k * 8.0 + j * 5.0, k * 28.0 + j * 3.0, k * 22.0 + j * 10.0, k * 35.0 + j * 8.0)
		stroke(leaf, LIT, 1.5)
	var base = PackedVector2Array([Vector2(-3, -3), Vector2(11, 2), Vector2(16, 16), Vector2(2, 11), Vector2(-3, -3)])
	draw_colored_polygon(base, NAVY)
	stroke(base, BRASS, 2.8)
	stroke(base, LIT, 1.25)
	draw_colored_polygon([Vector2(0, 0), Vector2(9, 4), Vector2(13, 13), Vector2(4, 9)], Color("118296"))
	draw_colored_polygon([Vector2(0, 0), Vector2(9, 4), Vector2(7, 7), Vector2(4, 9)], JADE)
	draw_circle(Vector2(5.1, 4.9), 1.6, Color("fff5d6"), true, -1, true)

func _draw():
	if rotor:
		taiji(Vector2.ZERO, 0.0)
		return
	if kind == "bag":
		filigree()
		return
	for k in [Vector2.RIGHT, Vector2.DOWN]:
		var h = Vector2(k.y, k.x)
		match kind:
			"warehouse":
				ruyi(k, h)
			"technique":
				runes(k, h)
			"tasks":
				bamboo(k, h)
	if kind == "warehouse":
		seal(Vector2(7, 7))
	if kind == "tasks":
		scroll(Vector2(8, 8))
