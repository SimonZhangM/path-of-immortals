extends "map_panel_brush.gd"
## A single stage-local overlay for the three full-screen columns.
## The art is retained by CanvasItem. Only live highlights need per-frame drawing.
const Motif := preload("map_panel_motif.gd")
const ENTRY_END := 0.56
const BOOK_DELAY := 0.59

var panels: Array[Control] = []
var shapes: Array[Motif] = []
var pivots: Array[Motif] = []
var _particles_enabled := true
var layout_pending := false
var t := 0.0
var stamp := -100.0
var endtime := 0.0
var final_clear := false
var rng := RandomNumberGenerator.new()
var corner := -1
var start := 0.8
var duration := 1.75
var direction := 1
var only_star := false
var element := ""
var book_id := ""
var hue0 := JADE
var hue1 := JADE
var backwards := false
var bulk := false
var idle_star := 0.0
var previous_stamp := -100.0
var previous_backwards := false
var previous_bulk := false
var task_corners: Array[int] = []
var previous_task_corner := -1

func _init() -> void:
	name = "PanelCorners"
	# Above the content and its borders, below the header and modal dialogs.
	z_index = 4

func _ready() -> void:
	# Godot enables _process when entering the tree, including for hidden screens.
	visibility_changed.connect(_restart)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _toggle_particles)

func _toggle_particles(enabled: bool) -> void:
	_particles_enabled = enabled
	_restart()

func bind(page: String, left: Control, middle: Control, right: Control) -> void:
	if kind == page and panels == [left, middle, right]:
		return
	kind = page
	panels = [left, middle, right]
	# The warehouse grid and inventory sidebar each have an extra container.
	for panel in panels:
		var node := panel
		while node != get_parent():
			if not node.item_rect_changed.is_connected(_request_layout):
				node.item_rect_changed.connect(_request_layout)
			node = node.get_parent() as Control
	if shapes.is_empty():
		for i in 12:
			var motif := Motif.new()
			motif.z_index = -1
			add_child(motif)
			shapes.append(motif)
			if kind == "technique":
				var pivot := Motif.new()
				pivot.rotor = true
				pivot.position = Vector2(9, 9)
				motif.add_child(pivot)
				pivots.append(pivot)
	for motif in shapes:
		motif.kind = kind
		motif.queue_redraw()
	_restart()

func _request_layout() -> void:
	if not layout_pending and is_visible_in_tree():
		layout_pending = true
		_layout.call_deferred()

func _layout() -> void:
	layout_pending = false
	if not is_visible_in_tree() or panels.is_empty():
		return
	var stage_transform := get_global_transform()
	if is_zero_approx(stage_transform.determinant()):
		return
	var to_local_stage := stage_transform.affine_inverse()
	for column in panels.size():
		var rect := to_local_stage * panels[column].get_global_rect()
		for side in 4:
			var flip := Vector2(-1 if side % 2 else 1, -1 if side >= 2 else 1)
			var motif := shapes[column * 4 + side]
			motif.position = rect.get_center() - rect.size * 0.5 * flip
			motif.scale = flip * (0.77 if rect.size.x < 320 else 1.0)
	queue_redraw()

func _restart() -> void:
	if not _particles_enabled:
		set_process(false)
		for motif in shapes: motif.modulate.a = 1.0
		for pivot in pivots: pivot.rotation = 0.0
		_apply_color(hue1)
		_layout()
		queue_redraw()
		return
	var running := is_visible_in_tree() and not shapes.is_empty()
	set_process(running)
	if not running:
		return
	t = 0.0
	stamp = -100.0
	previous_stamp = -100.0
	endtime = 0.0
	final_clear = false
	idle_star = 0.0
	for motif in shapes:
		motif.modulate.a = 0.0
	if kind == "bag":
		corner = rng.randi_range(0, 11)
		start = 0.8
		duration = 1.75
		direction = 1
		only_star = false
	elif kind == "technique":
		_start_book()
	_layout()

func _next_corner() -> void:
	var next := rng.randi_range(0, 10)
	corner = next + 1 if next >= corner else next
	start += maxf(rng.randf_range(1.5, 4.0), duration)
	only_star = not only_star and rng.randf() < 0.25
	duration = 0.9 if only_star else 1.75 / rng.randf_range(0.85, 1.15)
	direction = 1 if rng.randf() < 0.5 else -1

func transferred(unit_delta: int) -> void:
	if not _particles_enabled: return
	if kind != "warehouse" or not is_visible_in_tree() or unit_delta == 0:
		return
	previous_stamp = stamp if t < endtime else -100.0
	previous_backwards = backwards
	previous_bulk = bulk
	backwards = unit_delta < 0
	bulk = absi(unit_delta) > 1
	stamp = t
	endtime = stamp + (1.16 if bulk else 1.0)

func show_task(has_entry: bool) -> void:
	if not _particles_enabled: return
	if not is_visible_in_tree():
		return
	previous_stamp = stamp if has_entry and t < endtime else -100.0
	if has_entry:
		previous_task_corner = corner
		# Draw without replacement. Skip the previous corner at the start of a round.
		if task_corners.is_empty():
			task_corners.assign([0, 1, 2, 3])
		var choices := task_corners.duplicate()
		choices.erase(previous_task_corner)
		corner = choices[rng.randi_range(0, choices.size() - 1)]
		task_corners.erase(corner)
	stamp = t if has_entry else -100.0
	endtime = stamp + 1.4
	set_process(true)
	queue_redraw()

func show_book(id: String, school: String, ink: Color) -> void:
	if id == book_id:
		return
	book_id = id
	element = school
	hue1 = ink
	if is_visible_in_tree():
		_start_book()

func _start_book() -> void:
	if not _particles_enabled:
		_apply_color(hue1)
		return
	hue0 = hue1 if t == 0.0 else hue
	stamp = maxf(t, BOOK_DELAY)
	endtime = stamp + 2.64 if not book_id.is_empty() else 0.0
	_apply_color(hue0)

func _apply_color(color: Color) -> void:
	if hue == color:
		return
	hue = color
	for motif in shapes + pivots:
		motif.hue = hue
		motif.queue_redraw()

func _process(delta: float) -> void:
	var entering := t < ENTRY_END
	t += delta
	if entering:
		for j in 12:
			shapes[j].modulate.a = smoothstep(0.0, 0.42, t - (j / 4) * 0.052 - (0.032 if j % 4 > 1 else 0.0))
	var active := t < ENTRY_END or t < endtime
	match kind:
		"bag":
			if t > start + duration:
				_next_corner()
			active = active or t >= start
		"technique":
			if hue != hue1:
				_apply_color(hue0.lerp(hue1, smoothstep(0.0, 0.21, t - stamp)) if t < stamp + 0.21 else hue1)
			for j in pivots.size():
				pivots[j].rotation = t * TAU / 16.0 + j * PI / 4.0
		"warehouse":
			idle_star = fposmod(t, 7.0)
			active = active or _coin_glint()
		"tasks":
			if not active:
				set_process(false)
	if active or final_clear or entering:
		queue_redraw()
	final_clear = active

func _coin_glint() -> bool:
	return t > endtime + 1.0 and idle_star > 0.57 and idle_star < 1.25

func frame(j: int) -> void:
	var m = shapes[j]
	draw_set_transform_matrix(m.transform)

func entry() -> void:
	for j in 12:
		var u = (t - (j / 4) * 0.052 - (0.032 if j % 4 > 1 else 0.0)) / 0.42
		if u <= 0 or u >= 1:
			continue
		frame(j)
		var d = 7.0 + (1.0 - pow(1.0 - u, 1.65)) * 90.0
		for k in [Vector2.RIGHT, Vector2.DOWN]:
			var h = Vector2(k.y, k.x)
			var p = k * d + h * (1.3 + 4.6 * exp(-d * 0.034))
			var a = 0.66 * sin(PI * u)
			draw_polyline_colors([p - k * minf(d - 2.0, 37.0), p], [Color(GOLD, 0.0), Color(LIT, a)], 1.6, true)
			halo(p, 6.0, LIT, a * 0.74)
			dot(p, 1.28, Color(LIT, a))

func silk(pts: PackedVector2Array, col: Color, power: float, width := 1.0) -> void:
	if power < 0.005:
		return
	for w in [10.0, 4.4, 1.44]:
		var cl = PackedColorArray()
		var c = col.lerp(Color.WHITE, 0.38 if w < 2 else 0.0)
		for i in pts.size():
			var x = i / float(pts.size() - 1)
			cl.append(Color(c, power * pow(x, 0.8) * smoothstep(0.0, 0.11, 1.0 - x) * (0.10 if w > 5 else 0.25 if w > 2 else 1.0)))
		draw_polyline_colors(pts, cl, w * width, true)

func thread(u: float, dir: int, c: Color, energy: float, flavor := "", side := 0) -> void:
	if u <= 0 or u >= 1:
		return
	var amp = sin(PI * u) * energy
	var head = dir * lerpf(-150.0, 197.0, u)
	var size1 = 138.0 - side * 31.0
	var pts = PackedVector2Array()
	for i in 65:
		var f = i / 64.0
		var x = head - dir * (1.0 - f) * size1
		var y = 4.2 + (4.75 if side == 0 else 3.2) * sin(x * 0.055 - u * 6.0 + side * PI)
		match flavor:
			"water":
				y = 4.6 + 4.9 * sin(x * 0.049 - u * 4.8) + 1.8 * sin(x * 0.089 - u * 6.0)
			"metal":
				y = 3.5 + 1.5 * sin(x * 0.04 - u * 5.0)
			"earth":
				y = 4.2 + 2.6 * sin(x * 0.05 - u * 3.0)
			"wind":
				y = 4.2 + 5.8 * sin(x * 0.043 - u * 10.0) + 1.2 * cos(x * 0.11)
			"thunder":
				y = 4.0 + 2.4 * sin(x * 0.082 + u * 12.0)
		pts.append(rail(x, y))
	silk(pts, c, amp, 1.1 if side == 0 else 0.84)
	star(pts[59], 7.6 if flavor != "metal" else 10.0, c, amp * (0.96 if side == 0 else 0.48))
	if side == 0:
		for j in [23, 35, 43, 49, 55]:
			var p = pts[j] + Vector2.from_angle(13.0 * j + u * 6.0) * 4.4
			dot(p, 1.1, Color(c.lerp(LIT, 0.55), amp * 0.95))
		if !flavor.is_empty():
			particles(pts, flavor, u, amp, c)

func particles(ps: PackedVector2Array, school_id: String, u: float, e: float, c: Color) -> void:
	for i in 7:
		var q = fposmod(i * 0.391 + u * 1.88, 1.0)
		var alpha = sin(PI * q) * e
		var j = 56 - (i * 11) % 38
		var p = ps[j]
		var k = (ps[j + 1] - ps[j - 1]).normalized()
		var h = k.orthogonal()
		var ink = Color(c.lerp(LIT, 0.45), alpha)
		p += h * (5.5 * sin(i * 4.0 + u * 9.0))
		match school_id:
			"metal":
				var v = k * (5.0 + 8.0 * q)
				draw_polyline_colors([p - v, p, p + v * 0.4], [Color(c, 0.0), Color(LIT, alpha), Color(c, 0.0)], 1.34, true)
			"wood":
				var v = Vector2.from_angle(2.0 * q + i * 3.8)
				var n = v.orthogonal()
				p.y -= 6.0 * q
				var r = 4.6 * sin(q * PI)
				if r > 0.01:
					draw_colored_polygon([p - r * v, p + n * r * 0.5, p + r * v, p - n * r * 0.27], Color(c, alpha))
					draw_line(p - r * v, p + r * v, Color(LIT, alpha), 0.84, true)
			"fire":
				for s in 2:
					var pos = p + Vector2(sin(i + u * 16.0) * 2.0 + s * 4.0, -q * (10.0 + 6.0 * s))
					var trail = pos + Vector2(cos(i * 3.0) * 2.0, 5.0)
					halo(pos, 5.0, Color("ff6716"), alpha)
					draw_polyline_colors([pos, trail], [ink, Color(c, 0.0)], 1.6, true)
					dot(pos, 1.15, Color(LIT, alpha))
			"earth":
				for s in 3:
					var pos = p + Vector2(sin(i * 3.0 + s) * 4.0, cos(i * 7.0 + s) * 3.0 + q * 3.0)
					var scale1 = (1.4 - 0.25 * s) * sin(q * PI)
					if scale1 > 0.02:
						kite(pos, k, h, scale1 * 1.4, scale1, ink)
			"water":
				p += h * (3.0 * sin(i + u * 11.0))
				dot(p, 1.72, Color(c, 0.48 * alpha))
				draw_arc(p, 2.1, -2.6, -0.1, 10, Color(PALE, alpha), 0.88, true)
			"wind":
				if i % 3 == 0:
					silk(path(p - k * 22.0, p + k * 6.0 - h * 14.0, p + k * 18.0 + h * 9.0, p + h * 3.0), PALE, 0.9 * alpha, 0.73)
			"thunder":
				if i % 3 == 0 and q < 0.81:
					var pts = PackedVector2Array()
					for z in 8:
						var off = (4.0 + sin(z * 7.0 + i)) * sin(z * 4.4 + floor(u * 12.0))
						pts.append(p + k * (z - 4) * 5.8 + h * off)
					silk(pts, c.lerp(Color.WHITE, 0.61), alpha * sin(q * PI / 0.81), 0.95)

func bag() -> void:
	var u = (t - start) / duration
	if u < 0.0 or u >= 1.0:
		return
	frame(corner)
	if !only_star:
		thread(u, direction, JADE, 0.97)
		thread(u, direction, LIT, 0.92, "", 1)
	star(Vector2(6, 6), 12.7, JADE, exp(-pow((u - 0.47) * 9.0, 2)) * (0.86 if only_star else 0.97))

func transfer_point(a: Vector2, b: Vector2, u: float, lane: int) -> Vector2:
	var v = clampf(u, 0.0, 1.0)
	var p = a.lerp(b, v)
	p.y += sin(PI * v) * (-4.2 + lane * 3.4 + sin(v * TAU + lane * 2.0) * 3.1)
	return p

func transfer(sec: float, withdraw: bool, many: bool, fade: float) -> void:
	var u = sec / (1.16 if many else 1.0)
	if u < 0.0 or u >= 1.0 or fade < 0.001:
		return
	var from = 5 if withdraw else 8
	var to = 8 if withdraw else 5
	var coin = Vector2(7.0, 7.0)
	var a = shapes[from].transform * coin
	var b = shapes[to].transform * coin
	var v = (u - 0.115) / 0.51
	draw_set_transform(Vector2.ZERO)
	star(a, 11.0, HONEY, fade * 0.87 * exp(-pow((u - 0.155) * 12.0, 2.0)))
	for lane in (3 if many else 1):
		var head = v - lane * 0.054
		if head < 0.0 or head > 1.46:
			continue
		var amp = smoothstep(0.0, 0.21, head) * (1.0 - smoothstep(0.86, 1.42, head)) * fade
		var pts = PackedVector2Array()
		for j in 43:
			pts.append(transfer_point(a, b, head - 0.44 * (1.0 - j / 42.0), lane))
		silk(pts, LIT if lane == 0 else HONEY, amp * (1.0 if lane == 0 else 0.69), 1.35 if many else 1.0)
		if head < 1.0:
			star(pts[42], 7.0, HONEY, amp * 0.84)
		for j in [7, 14, 23, 35]:
			dot(pts[j] + Vector2(0.0, 3.8 * sin(j * 8.0 + lane + u * 8.0)), 1.14, Color(LIT, amp * 0.85))
	star(b, 15.0 if many else 12.0, HONEY, fade * exp(-pow((u - 0.676) * 9.0, 2.0)))
	frame(to)
	var f = (u - 0.58) / 0.42
	if f > 0.0 and f < 1.0:
		for j in (2 if many else 1):
			var pts = PackedVector2Array()
			var tip = 101.0 * f
			for i in 32:
				var d = tip * (0.22 + 0.78 * i / 31.0)
				pts.append(rail(d * (1.0 if j == 0 else -1.0), 4.0 + 2.4 * sin(d * 0.095 + f * 4.0)))
			silk(pts, HONEY, 0.84 * fade * sin(f * PI))
			dot(pts[-1], 1.44, Color(LIT, sin(f * PI) * fade))

const BOOK_POWER := {4: 1.0, 7: 0.52, 1: 0.29, 8: 0.32}
const BOOK_OFFSETS := {4: 0.0, 7: 0.33, 1: 0.1, 8: 0.61}

func insight() -> void:
	var dt = t - stamp
	for j in [4, 7, 1, 8]:
		var main = j == 4
		var power: float = BOOK_POWER[j]
		var u: float = (dt - BOOK_OFFSETS[j]) / 1.94
		if u <= 0.0 or u >= 1.0:
			continue
		frame(j)
		if element == "earth":
			u = lerp(u, smoothstep(0.0, 1.0, u), 0.24)
		thread(u, 1, hue, power, element if j in [4, 7] else "")
		thread(u, -1, LIT, power * 0.84, "", 1)
		star(Vector2(9.0, 9.0), 15.0 if main else 10.0, hue, power * exp(-pow((u - 0.48) * 9.0, 2.0)))

func task(cue: float, weight: float, side: int) -> void:
	if side < 0 or t < cue or t >= cue + 1.4:
		return
	for column in [1, 2]:
		var source = column == 1
		var u = (t - cue - (0.0 if source else 0.37)) / (0.79 if source else 1.02)
		if u <= 0.0 or u >= 1.0:
			continue
		frame(column * 4 + side)
		var amp = weight * (0.54 if source else 0.85)
		var sign_dir = -1.0 if source else 1.0
		var h = lerp(u, smoothstep(0.0, 1.0, u), 0.52)
		var pts = PackedVector2Array()
		for k in 49:
			var s = k / 48.0
			var x = lerpf(-97.0, 138.0, h) - 73.0 * (1.0 - s)
			pts.append(rail(sign_dir * x, 4.1 + 2.9 * sin(x * 0.06 - u * 4.0)))
		silk(pts, LIT, amp * sin(PI * u))
		star(Vector2(8, 8), 11.5, LIT, amp * exp(-pow((u - 0.44) * 7.0, 2.0)))
		if !source:
			for k in 3:
				var q = (u - 0.33 - k * 0.065) / 0.52
				if q <= 0.0 or q >= 1.0:
					continue
				var p = Vector2(12.0 + q * (52.0 + 11.0 * k), 5.0 + 4.2 * sin(q * 6.0 + k) + q * 3.0)
				var v = Vector2.from_angle(q * 4.3 + k * 5.0)
				var w = 4.1 * sin(q * PI)
				if w > 0.02:
					kite(p, v, v.orthogonal(), w, w * 0.39, Color(LIT, 0.87 * weight))

func _draw() -> void:
	if not _particles_enabled or shapes.size() != 12:
		return
	if t < ENTRY_END:
		entry()
	match kind:
		"bag":
			bag()
		"warehouse":
			if t - stamp < 0.10 and previous_stamp >= 0.0:
				transfer(t - previous_stamp, previous_backwards, previous_bulk, 1.0 - (t - stamp) / 0.10)
			transfer(t - stamp, backwards, bulk, 1.0)
			if _coin_glint():
				frame(6 if int(t / 7.0) % 2 else 9)
				star(Vector2(7, 7), 9.0, HONEY, 0.61 * pow(sin((idle_star - 0.57) * PI / 0.68), 2))
		"technique":
			if t < endtime:
				insight()
		"tasks":
			if t - stamp < 0.13 and previous_stamp >= 0.0:
				task(previous_stamp, 1.0 - smoothstep(0.0, 0.13, t - stamp), previous_task_corner)
			task(stamp, 1.0, corner)
	draw_set_transform(Vector2.ZERO)
