extends Node2D
const ParticleDot := preload("res://scripts/presentation/particle_dot.gd")
## One transient per readout. Only the material eases, never the Range or the label.
const GAIN_SPAN := 0.86
const KEYS := ["hp", "stamina", "spirit", "cultivation"]
const INK := [
	Color("ff385a"), Color("85ed4e"), Color("248cff"),
	Color("ffb42b"), Color("18c6ff"), Color("ffa728"),
]
const LIGHT := [
	Color("ffd1b8"), Color("e1ff97"), Color("83faff"),
	Color("fff3a1"), Color("9dfaff"), Color("ffeb85"),
]
var bars: Array[ResourceBar] = []
var counters: Array[TextureRect] = []
var labels: Array[Label] = []
var slots := {}
var previous := []
var limits := []
var previous_rank := ""
var previous_layer := 0
var serial := 0

func configure(view, stones: TextureRect, experience: TextureRect) -> void:
	name = "HeaderResourceFeedback"
	z_index = 3
	for key in KEYS:
		bars.append(view.bars[key])
		labels.append(view.values[key])
	counters.assign([stones, experience])
	labels.append_array([view.spirit_stones_value, view.experience_value])

func _finish(j: int) -> void:
	if j < bars.size():
		bars[j].set_display_ratio(bars[j].ratio)
	labels[j].self_modulate = Color.WHITE
	slots.erase(j)

func reset() -> void:
	for j in slots.keys():
		_finish(j)
	previous.clear()
	queue_redraw()

func record(state: MapPlayerStatus) -> void:
	var layer := int(state.growth.get("layer", 1))
	var new_stage := state.cultivation_rank_id != previous_rank or layer != previous_layer
	var now := [state.resources.hp, state.resources.stamina, state.resources.spirit,
		state.cultivation_progress, state.spirit_stones, state.experience]
	var maximum := [state.maxima.hp, state.maxima.stamina, state.maxima.spirit, state.cultivation_required]
	for j in now.size():
		# Refreshes during load, equipment changes and level rollover have no delta.
		if previous.is_empty() or (j < bars.size() and maximum[j] != limits[j]) or (j == 3 and new_stage):
			_finish(j)
			continue
		if now[j] == previous[j]:
			continue
		var gain: bool = now[j] > previous[j]
		var prior: Dictionary = slots.get(j, {})
		var reduced: bool = not prior.is_empty() and prior.elapsed < 0.34 and prior.plus == gain
		var old := 0.0
		var goal := 0.0
		var power := 1.0
		if j < bars.size():
			old = shown(prior) if not prior.is_empty() else clampf(previous[j] / maxf(1.0, maximum[j]), 0.0, 1.0)
			goal = bars[j].ratio
			bars[j].set_display_ratio(old)
			power = clampf(0.60 + absf(goal - old) * 1.25, 0.53, 1.0)
		serial += 1
		var span := GAIN_SPAN if gain else 0.68
		if j == 3 and gain:
			span = 1.03
		slots[j] = {
			"a": old, "b": goal, "plus": gain, "elapsed": 0.0, "span": span,
			"power": power * (0.66 if reduced else 1.0), "seed": serial * 1.781,
		}
	previous = now
	limits = maximum
	previous_rank = state.cultivation_rank_id
	previous_layer = layer
	queue_redraw()

func shown(e: Dictionary) -> float:
	var t := smoothstep(0.01, 0.63 if e.plus else 0.53, e.elapsed / e.span)
	return lerpf(e.a, e.b, t)

func advance(delta: float) -> void:
	if slots.is_empty():
		return
	for j in slots.keys():
		var e: Dictionary = slots[j]
		e.elapsed += delta
		var u: float = e.elapsed / e.span
		if u >= 1.0:
			_finish(j)
			continue
		if j < bars.size():
			bars[j].set_display_ratio(shown(e))
		var light: float = e.power * exp(-pow((u - 0.48) / 0.26, 2.0)) * (0.70 if e.plus else 0.28)
		labels[j].self_modulate = Color.WHITE.lerp(Color(1.50, 1.38, 1.26, 1), light)
	queue_redraw()

func glow(p, r, ink, a):
	if a <= 0.003:
		return
	for i in 7:
		var w = 1.0 - i * 0.134
		ParticleDot.draw(self, p, r * w, Color(ink, a * (0.039 + 0.014 * i)))

func flare(p, r, ink, hot, a, angle = 0.0):
	if a < 0.002:
		return
	glow(p, r * 1.45, ink, a)
	glow(p, r * 0.55, hot, a * 0.75)
	for j in 4:
		var v = Vector2.from_angle(angle + PI * 0.25 * j) * r * (0.36 if j % 2 else 1.0 if j == 0 else 0.77)
		var n = v.normalized().orthogonal() * minf(r * 0.23, 1.06)
		draw_polygon([p - v, p - n, p + v, p + n], [Color(hot, 0.0), Color(Color.WHITE, a), Color(hot, 0.0), Color(Color.WHITE, a)])
	ParticleDot.draw(self, p, minf(1.46, r * 0.3), Color(Color.WHITE, a))

func line_light(pts, ink, hot, a, scale1 = 1.0):
	if a <= 0.004:
		return
	for l in 3:
		var colors = PackedColorArray()
		for i in pts.size():
			var q = i / float(pts.size() - 1)
			colors.append(Color([ink, ink.lerp(hot, 0.60), hot][l], a * pow(q, 1.35) * [0.105, 0.27, 0.96][l]))
		draw_polyline_colors(pts, colors, [6.2, 2.75, 1.07][l] * scale1, true)

func petal(p, angle, r, ink, hot, a, is_crystal = false):
	if r < 0.1 or a < 0.01:
		return
	var x = Vector2.from_angle(angle) * r
	var y = x.orthogonal() * (0.55 if is_crystal else 0.43)
	draw_polygon([p - x, p - y, p + x, p + y], [Color(ink, a), Color(hot, a), Color(Color.WHITE, a), Color(ink, a)])
	draw_line(p - x, p + x, Color(hot, a * 0.78), 0.69, true)

func draw_bar(j, e, u):
	var bar = bars[j]
	var b = get_global_transform().affine_inverse() * bar.get_global_rect()
	var start = b.position + Vector2(2.0, b.size.y * 0.5)
	var w = b.size.x - 4.0
	var x0 = w * e.a
	var x1 = w * e.b
	var x = w * shown(e)
	var bright = LIGHT[j]
	var ink = INK[j]
	var d = absf(x1 - x0)
	var p = start + Vector2(clampf(x, 2.0, w - 1.0), 0.0)
	var amp = smoothstep(0.0, 0.13, u) * (1.0 - smoothstep(0.55, 1.0, u)) * e.power
	var plus = e.plus
	var lead = amp * (1.0 if plus else 0.65)
	var envelope = exp(-pow((u - (0.55 if plus else 0.33)) / 0.185, 2.0))
	# A veil over the changed part of the track fades once the new tip rests.
	var segment = absf(x - x0)
	if segment > 1.0:
		for layer in 3:
			var strip = PackedVector2Array()
			var shades = PackedColorArray()
			for k in 21:
				var f = k / 20.0
				var dx = lerpf(x0, x, f)
				var tint = bright if plus else ink
				var weight = (0.045 + 0.91 * f * f) * (0.11 if layer == 0 else 0.22 if layer == 1 else 0.58)
				strip.append(start + Vector2(dx, 0.0))
				shades.append(Color(tint, weight * lead))
			draw_polyline_colors(strip, shades, [11.0, 7.5, 2.1][layer], true)
	# Coloured filaments follow the moving tip. Resource identities remain legible
	# even in the absence of a colour change.
	if plus:
		var n = 3 if j == 2 else 2
		for lane in n:
			var points = PackedVector2Array()
			var reach = minf(x, minf(94.0, 20.0 + d * 0.73))
			for k in 39:
				var f = k / 38.0
				var dx = x - reach * (1.0 - f)
				var dy = 0.0
				match j:
					0: dy = (lane * 2.0 - 1.0) * sin(PI * f) * (2.4 + 1.1 * cos(8.0 * f - u * 9.0))
					1: dy = sin(f * PI) * (lane * 2.0 - 1.0) * (2.3 + 4.2 * sin(u * PI))
					2: dy = (2.45 + 4.85 * sin(f * PI)) * sin(8.4 * f - 8.6 * u + lane * TAU / 3.0) * (1.0 - f * 0.65)
					3: dy = (lane * 2.0 - 1.0) * sin(PI * f) * sin(f * 6.1 + u * 9.0) * 4.25
				points.append(start + Vector2(dx, dy))
			line_light(points, ink, bright, lead * (0.93 if lane == 0 else 0.68))
		if j == 1:
			for k in 2:
				var q = clampf((u - 0.11 * k) / 0.79, 0.0, 1.0)
				var arc = PackedVector2Array()
				for v in 39:
					arc.append(p + Vector2.from_angle(v * TAU / 38.0) * Vector2(18.0, 8.0) * (0.5 + q))
				draw_polyline(arc, Color(bright, sin(PI * q) * amp * 0.38), 1.0, true)
	# Motes stay within the strip of space below the labels.
	var count = [14, 11, 14, 18][j] if plus else 10
	for i in count:
		var seed = fposmod(i * 0.618 + e.seed, 1.0)
		var drift = fposmod(i * 0.2973 + e.seed * 0.73, 1.0)
		var q = (u - 0.27 * fposmod(i * 0.185 + e.seed * 0.82, 1.0)) / 0.71
		if q <= 0.0 or q >= 1.0:
			continue
		var side = 1.0 if i % 3 else -1.0
		var v = Vector2(0.0, side * (6.4 + 13.0 * drift) * (1.0 if side > 0.0 else 0.55))
		var pt
		if plus:
			var off = minf(x - 1.0, (7.0 + minf(d, 86.0) * seed) * (1.0 - q))
			pt = p - Vector2(off, 0) + v * pow(1.0 - q, 0.82)
			pt.y += 2.2 * sin(TAU * drift + q * 3.0) * sin(PI * q)
			if j == 2:
				pt.y += sin(q * TAU + i) * 3.0 * (1.0 - q)
			if j == 3:
				pt.x += 4.0 * sin(i * 4.7 + q * 5.0) * (1.0 - q)
		else:
			var behind = minf(d * 0.88, 57.0) * seed
			pt = p + Vector2(behind * q, 0.0) + v * pow(q, 0.72)
			pt.x += q * 6.0 * sin(i + q * 3.0)
			pt.y += q * 2.5 * sin(drift * TAU + q * 3.0)
			pt.x = clampf(pt.x, start.x, start.x + w)
		var a = sin(PI * q) * e.power * (1.0 if plus else 0.81)
		var r = (0.65 + seed * 0.80) * sqrt(a)
		glow(pt, 4.5 * r, ink, a * 0.72)
		if j == 1 or (j == 3 and i % 3 == 0):
			petal(pt, i + q * 2.0, 2.35 * r, ink, bright, a)
		elif j == 3 and i % 4 == 1:flare(pt, 3.8 * r, ink, bright, a)
		else:
			ParticleDot.draw(self, pt, r, Color(bright, a))
			ParticleDot.draw(self, pt, 0.52 * r, Color(Color.WHITE, a))
	glow(p, 12.0, ink, lead * 0.8)
	flare(p, 3.5 + envelope * (7.0 if j == 3 else 4.8), ink, bright, lead, 0.11 * sin(PI * u))
	if j == 3 and plus:
		flare(p, 9.0, ink, bright, exp(-pow((u - 0.73) / 0.105, 2.0)) * 0.86, 0.18)

func draw_balance(mid: Vector2, j, e, u):
	var ink = INK[j]
	var hot = LIGHT[j]
	var plus = e.plus
	var count = 11 if plus else 7
	for i in count:
		var seed = fposmod(i * 0.618 + e.seed, 1.0)
		var q = (u - 0.19 * fposmod(i * 0.367 + 0.12, 1.0)) / 0.63
		if q <= 0.0 or q >= 1.0:
			continue
		var rise = 1 if i % 2 else -1
		var a = sin(q * PI) * e.power * (1.0 if plus else 0.65)
		var points = PackedVector2Array()
		var angle = 0.0
		for l in 16:
			var f = clampf(q - (1.0 - l / 15.0) * 0.34, 0.0, 1.0)
			var t = 1.0 - pow(f, 1.45) if plus else 1.0 - pow(1.0 - f, 1.72)
			angle = PI + rise * (0.06 + seed * 1.48 + (1.0 - t) * 1.03)
			var pos = mid + Vector2.from_angle(angle) * Vector2(35.0 + seed * 9.0, 12.0 + seed * 4.0) * (0.23 + t * 0.76)
			points.append(pos)
		var pt = points[-1]
		if i % 3 == 0:
			line_light(points, ink, hot, a * 0.72, 0.78)
		glow(pt, 5.8, ink, a * 0.8)
		if j == 4 or i % 3 == 1:
			petal(pt, angle + 1.0, 3.6 * sqrt(a), ink, hot, a, j == 4)
		else:
			flare(pt, 2.2 + 2.0 * seed, ink, hot, a * 0.98)
	var pulse = exp(-pow((u - (0.64 if plus else 0.20)) / 0.167, 2.0)) * (0.94 if plus else 0.44) * e.power
	glow(mid, 16.0, ink, pulse * 0.8)
	var offset = Vector2(3, -5) if j == 4 else Vector2(-1, -4)
	flare(mid + offset, 10.0 * sqrt(pulse), ink, hot, pulse, 0.13)

func _draw():
	for j in slots:
		var e = slots[j]
		var u = e.elapsed / e.span
		if u <= 0.0 or u >= 1.0:
			continue
		if j < 4:
			draw_bar(j, e, u)
		else:
			var icon := counters[j - 4]
			draw_balance(to_local(icon.get_global_rect().get_center()), j, e, u)
