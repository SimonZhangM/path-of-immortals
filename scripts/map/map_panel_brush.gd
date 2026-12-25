extends Node2D
const ParticleDot := preload("res://scripts/presentation/particle_dot.gd")
# Coordinates follow the three full-height frames, in 1080p design pixels.
var kind := ""
var hue := Color("6ce2df")
const HONEY = Color("ffbb4e")
const GOLD = Color("dbb46b")
const LIT = Color("fff2ba")
const BRASS = Color("916027")
const NAVY = Color("0c2431")
const JADE = Color("6ce2df")
const PALE = Color("e7ffed")

func path(a, b, c, d):
	var pp = PackedVector2Array()
	for i in 17:
		pp.append(a.bezier_interpolate(b, c, d, i / 16.0))
	return pp

func stroke(pts, c = GOLD, w = 1.1):
	draw_polyline(pts, c, w, true)

func dot(p, r, col):
	ParticleDot.draw(self, p, r, col)

func halo(p, r, col, amt):
	if amt < 0.001:
		return
	for j in 7:
		dot(p, r * (1.0 - j * 0.139), Color(col, amt * (0.041 + j * 0.008)))

func star(p, r, col, amt):
	if amt < 0.001:
		return
	halo(p, r * 1.27, col, amt * 1.28)
	for u in [Vector2.RIGHT, Vector2.DOWN, Vector2(0.39, 0.39), Vector2(-0.39, 0.39)]:
		draw_polyline_colors([p - u * r, p, p + u * r], [Color(col, 0.0), Color(Color.WHITE, amt), Color(col, 0.0)], 1.18, true)
	dot(p, 1.6, Color(LIT, amt))

func kite(p, k, h, r, w, c):
	draw_colored_polygon([p - k * r, p - h * w, p + k * r, p + h * w], c)
# A continuous fillet maps signed length along a vertical edge, around
# the corner and out on the horizontal edge. Arc and line tangents agree.

func rail(x, y):
	var r = 17.0
	var span = r * PI * 0.25
	var z = absf(x)
	var p = Vector2(r + z - span, y)
	if z < span:
		var phi = 0.25 * PI + z / r
		p = Vector2(r, r) - Vector2(cos(phi), sin(phi)) * (r - y)
	if x < 0.0:
		return Vector2(p.y, p.x)
	return p
