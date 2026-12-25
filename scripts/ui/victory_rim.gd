extends "res://scripts/entry/root_particles/brush.gd"
## Coordinates before transparent borders are trimmed, in a 660 x 220 art grid.
## Upper and lower rims end at different finials on the late-realm paintings.
const RIMS := [
	[[330, 46, 348, 43, 359, 48, 385, 49, 441, 50, 519, 51, 532, 55, 546, 79, 561, 86, 574, 90, 590, 99, 624, 100, 647, 100],
	 [330, 168, 347, 165, 427, 162, 518, 161, 533, 156, 545, 135, 561, 130, 578, 126, 595, 125, 617, 111, 642, 102]],
	[[330, 47, 347, 43, 379, 61, 396, 59, 431, 61, 479, 59, 495, 56, 503, 69, 505, 85, 520, 81, 536, 68, 564, 60, 588, 51],
	 [330, 151, 345, 154, 365, 151, 436, 149, 478, 149, 494, 145, 504, 134, 521, 111, 548, 90, 572, 86, 626, 72, 651, 55]],
	[[330, 23, 352, 24, 368, 28, 388, 36, 403, 48, 418, 57, 435, 47, 451, 40, 475, 37, 498, 46, 515, 69, 531, 65, 550, 54, 577, 36],
	 [330, 190, 358, 188, 381, 179, 399, 165, 416, 155, 441, 154, 462, 150, 481, 142, 499, 144, 537, 157, 580, 174, 608, 187]],
	[[330, 29, 359, 34, 390, 49, 412, 68, 427, 75, 454, 70, 494, 76, 535, 76, 554, 81, 565, 92, 609, 94, 652, 105],
	 [330, 178, 348, 181, 376, 165, 405, 156, 433, 146, 469, 151, 510, 146, 538, 136, 551, 125, 582, 110, 623, 114, 651, 106]],
	[[330, 24, 347, 19, 377, 37, 398, 29, 414, 25, 438, 46, 469, 37, 503, 35, 531, 51, 550, 55, 578, 65, 604, 55, 619, 38],
	 [330, 166, 348, 155, 374, 146, 407, 143, 465, 148, 507, 132, 542, 140, 566, 132, 577, 110, 588, 99, 608, 79, 628, 80, 657, 105]],
	[[330, 22, 345, 13, 365, 11, 383, 21, 399, 39, 414, 48, 432, 46, 451, 39, 469, 28, 491, 24, 512, 29, 545, 45, 564, 48, 582, 31],
	 [330, 182, 349, 180, 372, 177, 396, 166, 415, 161, 439, 169, 457, 164, 477, 155, 495, 151, 509, 142, 527, 127]]
]

var rails: Array[Curve2D] = []
var tier: int

func fit(art: TextureRect) -> void:
	var tex := art.texture as AtlasTexture
	var zoom := minf(art.size.x / tex.region.size.x, art.size.y / tex.region.size.y)
	position = art.get_rect().get_center() - tex.region.get_center() * zoom
	scale = tex.atlas.get_size() * zoom / Vector2(660, 220)

func prepare(rank_index: int) -> void:
	tier = rank_index
	rails.clear()
	for raw: Array in RIMS[tier]:
		var rail := Curve2D.new()
		rail.bake_interval = 1.25
		for j in range(0, raw.size(), 2):
			var p := Vector2(raw[j], raw[j + 1])
			var a := Vector2(raw[maxi(j - 2, 0)], raw[maxi(j - 2, 0) + 1])
			var b := Vector2(raw[mini(j + 2, raw.size() - 2)], raw[mini(j + 2, raw.size() - 2) + 1])
			var tangent := (b - a).normalized()
			rail.add_point(p, -tangent * p.distance_to(a) * 0.29, tangent * p.distance_to(b) * 0.29)
		rails.append(rail)

func _draw() -> void:
	for k in rails.size():
		var rail := rails[k]
		var p := rail.get_point_position(0)
		var accent := Color("ffe7a8") if tier == 3 else Color("ffb941")
		var charge := bell(t - 0.405 - k * 0.045, 0.145)
		glow(p, 42.0, accent, 0.77 * charge)
		star(p, 27.0 * charge, IVORY, charge, 0.0, 1.42)
		for s: float in [-1.0, 1.0]:
			draw_set_transform(Vector2(660.0, 0.0) if s < 0 else Vector2.ZERO, 0.0, Vector2(s, 1.0))
			sweep(rail, k, s, accent)
			draw_set_transform(Vector2.ZERO)

func sweep(rail: Curve2D, k: int, s: float, accent: Color) -> void:
	var v := (t - 0.365 - k * 0.046) / 0.765
	if v < 0.0 or v > 1.99: return
	var u := clampf(v, 0.0, 1.0)
	var power := smoothstep(0.0, 0.095, v) * (1.0 - smoothstep(0.98, 1.06, v))
	var length := rail.get_baked_length()
	var head := u * length
	if power > 0.015:
		var line := PackedVector2Array()
		for j in 46:
			line.append(rail.sample_baked(head - minf(101.0, head) * (1.0 - j / 45.0)))
		silk(line, accent, power, 2.95, true)
		silk(line, IVORY, power, 1.08, true)
		var pos := line[-1]
		glow(pos, 26.0, accent, 0.83 * power)
		star(pos, 13.8, IVORY, power, 0.0, 0.9)
		mote(pos, 2.65, WHITE, power)
	var sign_y := 2.0 * k - 1
	for j in 32:
		var seed_value := j * 12.991 + s * 0.67 + k * 5.91
		var f := (j + 0.45 + 0.36 * sin(seed_value * 3.0)) / 32.0
		var age := (v - f) / (0.23 + 0.17 * (0.5 + 0.5 * sin(seed_value)))
		if age < 0.0 or age > 1.0: continue
		var pos := rail.sample_baked(length * f)
		pos += Vector2(8.0 + 6.0 * cos(seed_value * 4.0), sign_y * (6.0 + 14.0 * absf(sin(seed_value * 9.0)))) * age
		var a := sin(PI * pow(age, 0.62))
		if j%6 == 3:
			star(pos, 5.6, accent, a, 0.34)
		else:
			mote(pos, 1.12 + 0.55 * cos(j * 5.4), accent, a)
	var tip := rail.get_point_position(rail.point_count - 1)
	var finish := bell(v - 1.03, 0.104)
	glow(tip, 24.0, accent, finish * 0.73)
	star(tip, 21.0 * finish, IVORY, finish, 0.06, 1.2)
	# Outward momentum decays, with independent ballistic fall after detachment.
	for j in 12:
		var h := j * 2.399 + s * 0.65 + k * 0.9
		var age := (v - 0.96 - 0.043 * sin(h)) / (0.44 + 0.25 * absf(sin(h * 4.1)))
		if age <= 0.0 or age >= 1.0: continue
		var d := Vector2(27.0 + 27.0 * cos(h), -13.0 + 31.0 * sin(h))
		var pos := tip + d * (1.0 - pow(1.0 - age, 2.0)) + Vector2.DOWN * 18.0 * age * age
		var a := sin(PI * pow(age, 0.64))
		if j%3 == 1: shard(pos, d.normalized() * 2.9, accent, a, 0.31)
		else: mote(pos, 1.25 + 0.57 * sin(h * 8.0), accent, a)
