extends "elements.gd"
## One presentation clock for both halves. Sample the same 30 Hz pose as the core,
## and only light outgoing paths after the roll has published its result.
const Spin := preload("../root_selection_spin.gd")
const Rings := preload("../root_selection_effects.gd")
const Result := preload("result.gd")
const STABLE_AGE := 2.0 # All one-shot bursts have ended.
const FILIGREE := [
	Vector2(611, 108), Vector2(53, 662), Vector2(1192, 662),
	Vector2(610, 1234), Vector2(611, 161), Vector2(610, 1310),
]

var _spin: Spin
var _rings: Rings
var _result: Result
var _source_size: Vector2
var _core: Vector2
var entries: Array[Dictionary] = []
var selected: Array[String] = []
var result_time := -1.0
var turn := -1.0

func configure(config: Dictionary, pivot: Vector2, spin: Spin, rings: Rings, result: Result) -> void:
	name = "RootWheelParticles"
	_core = pivot
	_source_size = Vector2(config.source_size[0], config.source_size[1])
	for rec: Dictionary in config.elements:
		entries.append({
			"id": rec.id, "pos": Vector2(rec.center[0], rec.center[1]),
			"r": (rec.radii[0] + rec.radii[1]) * 0.5,
		})
	_spin = spin
	_rings = rings
	_result = result
	process_priority = _spin.process_priority + 1
	_spin.finished.connect(_reveal)
	get_parent().resized.connect(_resize)
	_resize()
	visibility_changed.connect(_sync_visibility)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _toggle_particles)
	_sync_visibility()

func _toggle_particles(enabled: bool) -> void:
	_result.visible = enabled
	visible = enabled

func _resize() -> void:
	var size: Vector2 = get_parent().size
	if size.x > 0.0 and size.y > 0.0:
		scale = size / _source_size

func _sync_visibility() -> void:
	set_process(is_visible_in_tree())
	# A return shows the completed choice without replaying the arrival.
	result_time = -1.0
	turn = -1.0
	if is_visible_in_tree():
		_sample()

func _reveal(_ids: Array[String]) -> void:
	result_time = 0.0

func _process(delta: float) -> void:
	t += delta
	if result_time >= 0.0:
		result_time += delta
	_sample()

func _sample() -> void:
	turn = float(_spin.frame) / Spin.STEPS if _spin.active else -1.0
	selected = _rings.get_selected_roots()
	if _spin.active or selected.is_empty():
		result_time = -1.0
	elif result_time < 0.0:
		result_time = STABLE_AGE
	_result.display(t, result_time)
	queue_redraw()

func _draw() -> void:
	var spinning = turn >= 0.0
	var collect = sin(PI * turn) if spinning else 0.0
	var energy = bell(result_time - 0.09, 0.165) if result_time >= 0.0 else (smoothstep(0.64, 1.0, turn) * 0.735 if spinning else 0.0)
	var any_choice = not selected.is_empty()
	var weight = 1.0 / sqrt(maxf(1.0, selected.size() * 0.52))
	for j in entries.size():
		var rec = entries[j]
		var color = PALETTE[rec.id]
		var chosen = rec.id in selected
		var landing = bell(result_time - 0.49, 0.21) if chosen and result_time >= 0.0 else 0.0
		var emphasis = (0.81 if not any_choice else 0.48) + 0.16 * sin(t * 1.67 + j * 2.79)
		if chosen:
			emphasis = 1.03 + 0.29 * landing
		element(rec.id, color, emphasis)
		fringe(rec, color, j, emphasis, chosen, landing * weight)
		if spinning or chosen:
			thread(rec, color, j, collect, chosen, weight)
	central(collect, energy)
	filigree()

func fringe(rec, c, j, amp, chosen, land) -> void:
	var p = rec.pos
	var r = rec.r
	var seed = j * 2.398
	var sign1 = -1.0 if j in [1, 3, 5] else 1.0
	var base = t * (0.62 + 0.062 * j) * sign1 + seed
	# Individual grains have different lifetimes and speeds rather than a rotating sprite.
	for i in (17 if chosen else 9):
		var q = fposmod(t * (0.36 + 0.039 * (i % 5)) + i * 0.618 + seed, 1.0)
		var angle = base * 0.67 + i * 2.399 + sign1 * q * 0.83
		var pos = p + radial(angle) * (r - 3.0 + q * (16.0 + 16.0 * sin(5.0 * i + seed)))
		var a = amp * sin(PI * q) * (0.7 + 0.26 * cos(5.72 * i))
		var s = 1.43 + 1.18 * absf(sin(i * 4.7 + j))
		mote(pos, s, c, a)
		if i % 5 == 0:
			star(pos, 9.0 * sin(PI * q), c, a * 0.93, angle)
	# A glint picks up the original fine rim. Idle accents are staggered.
	var peak = bell(fposmod(t * 0.174 + j * 0.413, 1.0) - 0.5, 0.102)
	var shine = (0.98 if chosen else 0.23 + 0.50 * peak) * amp
	var end = p + radial(base) * (r + 4.0)
	comet(p, r + 4.0, base, 0.94 * sign1, c, shine, 1.13, 4.0)
	if chosen:
		comet(p, r + 8.0, base - 0.16 * sign1, 0.67 * sign1, c, shine * 0.75, 0.82, 6.0)
		comet(p, r + 4.5, base + PI, 0.72 * sign1, c, shine * 0.85, 1.0, 7.0)
		star(end, 20.0 + 3.0 * cos(3.0 * t), c, shine, base * 0.22, 1.28)
		# Several grains lift from the moving tail, with a longer, unbroken light behind.
		var tip = base + PI
		var curl = 10.0 + 4.0 * sin(t * 3.21 + seed)
		comet(p, r + 9.0, tip, 1.48 * sign1, c, 0.88 * shine, 1.34, curl)
		star(p + radial(tip) * (r + 9.0), 15.0, c, shine, tip * 0.12, 1.39)
		for k in 13:
			var u = fposmod(t * 0.73 + k * 0.618 + j * 0.17, 1.0)
			var theta = tip - (u * (0.74 + 0.52 * sin(7.3 * k)) + 0.04) * sign1
			var pt = p + radial(theta) * (r + 9.0 + u * (14.0 + 16.0 * sin(k * 2.9)))
			mote(pt, 2.53 + 0.85 * cos(k * 2.11), c, sin(u * PI) * 0.92)
		var firelight = bell(fposmod(t * 0.42 + seed, 1.0) - 0.5, 0.164)
		var accent = stream_pos(p, r, 1.0, 0.0)
		star(accent, 18.0, c, firelight)
	else:
		star(end, 12.0, c, amp * 0.9 * peak, base * 0.22)
	if not chosen or result_time < 0.0:
		return
	var u = clampf((result_time - 0.32) / 0.65, 0.0, 1.0)
	var theta = (_core - p).angle()
	if u > 0.0 and u < 1.0:
		for side in [-1.0, 1.0]:
			var a = theta + side * PI * (0.44 * u + 0.56 * smoothstep(0.0, 1.0, u))
			var w = sin(PI * pow(u, 0.82))
			comet(p, r + 3.0, a, side * minf(1.82, u * PI), c, w, 1.83, 3.0)
			star(p + radial(a) * (r + 3.0), 19.0, c, w)
	star(p + radial(theta + PI) * (r + 2.0), 22.0, c, bell(result_time - 0.96, 0.14))
	if result_time > 1.4:
		return
	for k in 24:
		var q = (result_time - 0.34 - 0.24 * fposmod(k * 0.618, 1.0)) / 0.8
		if q < 0.0 or q > 1.0:
			continue
		var a = theta + TAU * k / 24.0 + 0.24 * sin(9.1 * k) + q * 0.36
		var pt = p + radial(a) * (r - 5.0 + (21.0 + 25.0 * absf(cos(8.0 * k))) * (1.0 - pow(1.0 - q, 2.0)))
		mote(pt, 1.24 + 1.81 * absf(sin(7.0 * k)), c, sin(q * PI) * 0.96)
	if land > 0.002:
		var pt = p + radial(theta) * (r + 2.0)
		glow(pt, 52.0, c, land * 0.64)
		star(pt, 25.0, c, land)

# The light lives between the core rim and the inside edge of each sphere.
func stream_pos(p: Vector2, r: float, q: float, deflect: float) -> Vector2:
	var d = (p - _core).normalized()
	var axis = _core + d * lerpf(116.0, p.distance_to(_core) - r + 3.0, q)
	return axis + d.orthogonal() * sin(q * PI) * deflect

func thread(rec, c, j, pull, chosen, weight) -> void:
	var p = rec.pos
	var r = rec.r
	var s = j * 2.399
	var distance = _core.distance_to(p) - r - 116.0
	var arrival = result_time - 0.032 * (j % 3)
	var out = chosen and result_time >= 0.0
	var pulse = smoothstep(0.01, 0.15, arrival) * (1.0 - smoothstep(0.37, 0.64, arrival)) if out else 0.0
	var strength = pulse * weight if out else pull * 0.87
	var hue = c.lerp(IVORY, 0.22)
	if strength > 0.008:
		for track in 2:
			var path = PackedVector2Array()
			for k in 37:
				var u = k / 36.0
				var twist = sin(6.28 * u + s - t * 9.0) * 8.0 + (8.0 if track == 1 else -8.0)
				if not out:
					twist -= 27.0 * pull
				path.append(stream_pos(p, r, u, twist))
			silk(path, c, strength * (1.0 if track == 0 else 0.72), 1.23 if track == 0 else 0.76)
		var head = smoothstep(0.0, 0.44, arrival) if out else clampf(1.0 - (turn - 0.035 * (j % 3)) * 1.14, 0.0, 1.0)
		var pts = PackedVector2Array()
		for k in 19:
			var u = clampf(head + (1.0 - k / 18.0) * (0.43 if not out else -0.49), 0.0, 1.0)
			pts.append(stream_pos(p, r, u, 7.0 * sin(u * TAU + s - t * 9.0) - (0.0 if out else 27.0 * pull)))
		silk(pts, c, strength, 1.72, true)
		star(pts[-1], 19.0, c, strength, t * 0.81)
		glow(pts[-1], 35.0, c, strength * 0.72)
	# After the reveal the chosen paths breathe intermittently, leaving the geometry visible.
	var drift = 0.0
	if out:
		drift = smoothstep(0.57, 1.18, result_time) * weight * (0.71 + 0.27 * sin(t * 2.27 + j))
		var slow = fposmod(t * 0.42 + s, 1.0)
		var wake = PackedVector2Array()
		for k in 26:
			var v = maxf(0.0, slow - (1.0 - k / 25.0) * 0.53)
			wake.append(stream_pos(p, r, v, 12.0 * cos(4.0 * v - 2.0 * t + s)))
		silk(wake, c, drift * sin(PI * slow), 1.22, true)
		mote(wake[-1], 3.5, c, drift * sin(PI * slow))
	var sparks = clampf(strength + 0.84 * drift, 0.0, 1.0)
	if sparks < 0.004:
		return
	for k in (15 if strength > 0.04 else 6):
		var phase = result_time * (0.48 + 0.046 * (k % 4)) + 0.31 * j if out else t * (1.41 + 0.095 * (k % 5)) + s
		var u = fposmod(phase + k * 0.618, 1.0)
		var q = u if out else 1.0 - u
		var bend = sin(4.1 * k + j + u * 4.8) * (8.0 + 12.0 * cos(5.1 * k)) - (0.0 if out else 27.0 * pull)
		var pt = stream_pos(p, r, q, bend)
		mote(pt, (1.62 + absf(sin(k * 4.2))) * minf(1.0, distance / 115.0), hue, sparks * sin(u * PI))

func central(pull, light) -> void:
	var angle = t * 0.47 + (TAU * turn if turn >= 0.0 else 0.0)
	var warm = Color("ffa820")
	var mag = 0.52 + 0.17 * cos(t * 2.1) + 0.50 * pull
	for side in 2:
		var u = angle + PI * side
		comet(_core, 132.0 + sin(t * 1.7) * 4.0, u, 1.28 + pull * 0.93, warm, mag, 1.21, 6.0 + 5.0 * pull)
		star(_core + radial(u) * (132.0 + sin(t * 1.7) * 4.0), 15.0 + 8.0 * pull, warm, mag + 0.13, u * 0.16)
	for i in 27:
		var q = fposmod(t * (0.245 + 0.16 * sin(4.26 * i)) + 0.618 * i, 1.0)
		var a = i * 2.397 + t * 0.35 + q * 1.07 + t * 0.13 + pull * 0.42
		var p = _core + radial(a) * (127.0 + q * 57.0)
		mote(p, 2.15 + 0.78 * cos(3.77 * i), GOLD, mag * sin(PI * q))
	if pull > 0.005:
		for i in 3:
			var pts = PackedVector2Array()
			for k in 40:
				var q = k / 39.0
				var a = angle + i * TAU / 3.0 + q * 2.49
				pts.append(_core + radial(a) * (148.0 - 125.0 * pow(q, 1.17)))
			silk(pts, GOLD, pull, 1.69)
	var heart = 0.29 + 0.13 * sin(t * 2.12) + 0.55 * light
	glow(_core, 83.0 + 31.0 * light, GOLD, heart * 0.8)
	glow(_core, 32.0 + 50.0 * light, WHITE, 0.9 * heart)
	star(_core, 22.0 + 51.0 * light, IVORY, heart, 0.08 + 0.11 * sin(t * 1.23), 1.36)
	if result_time >= 0.0 and result_time < 0.65:
		var q = result_time / 0.65
		var r = 44.0 + 157.0 * (1.0 - pow(1.0 - q, 2.4))
		for i in 3:
			comet(_core, r, TAU * i / 3.0 + q * 1.2, 2.09, GOLD, sin(q * PI) * 0.89, 1.32)
		for i in 26:
			var a = TAU * i / 26.0 + q * 0.5
			var pos = _core + radial(a) * (r + 23.0 * sin(i * 4.2) * q)
			mote(pos, 2.51, GOLD, sin(q * PI) * 0.91)

func filigree() -> void:
	for i in FILIGREE.size():
		var f = bell(fposmod(t * 0.143 + i * 0.394, 1.0) - 0.5, 0.059)
		star(FILIGREE[i], 22.0, GOLD, f, 0.0, 1.67)
