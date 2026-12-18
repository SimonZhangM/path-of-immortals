extends Node2D
## Header-local ornaments. The shared 1920-wide canvas scales with the UI.
const Frames := preload("res://scripts/presentation/player_portrait_frames.gd")
const IVORY := Color("fff8d4")
const AMBER := Color("ffb845")
const PEARL := Color("fffef7")
# Lower jewel centres in the six aligned portrait textures, in realm order.
const JEWELS := [
	Vector2(316, 636), Vector2(314, 618), Vector2(313, 612),
	Vector2(316, 615), Vector2(313, 622), Vector2(314, 616),
]
const SPAN := {"rim": 3.55, "left": 2.28, "right": 2.12, "facet": 1.52}

var wires := {}
var rim := ShaderMaterial.new()
var current := ShaderMaterial.new()
var surface := ColorRect.new()
var bar: ResourceBar
var center: Vector2
var gem: Vector2
var tier := 0
var k := 1.0
var slot := ""
var age := 0.0
var rng := RandomNumberGenerator.new()
var events := []
var delay := 0.83
var last := ""
var clock := 0.0

func configure(view) -> void:
	name = "HeaderAmbient"
	z_index = 1
	bar = view.bars.cultivation
	surface.name = "SlowCurrent"
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	current.shader = preload("map_header_current.gdshader")
	surface.material = current
	bar.resized.connect(_resize_current)
	_resize_current()
	rim.shader = preload("map_header_rim.gdshader")
	view.portrait_frame.material = rim
	update_geometry(view.portrait_frame, int(view.state.growth.get("realm", 0)))
	wires.left = wire([
		Vector2(-4, 7), Vector2(16, 10), Vector2(41, -6), Vector2(49, 13),
		Vector2(72, 5), Vector2(83, 24), Vector2(68, 38),
		Vector2(58, 54), Vector2(35, 37), Vector2(49, 25),
		Vector2(55, 19), Vector2(63, 24), Vector2(57, 30)])
	wires.right = wire([
		Vector2(433, 2), Vector2(453, 2), Vector2(480, 0), Vector2(488, 5),
		Vector2(501, 10), Vector2(499, 27), Vector2(489, 25),
		Vector2(477, 25), Vector2(482, 15), Vector2(487, 18),
		Vector2(493, 21), Vector2(482, 1), Vector2(493, 4),
		Vector2(503, 5), Vector2(504, 22), Vector2(515, 21)])
	wires.facet = wire([
		Vector2(507.3, 31), Vector2(506.8, 44), Vector2(513, 52.5), Vector2(523, 55.3),
		Vector2(513, 57.5), Vector2(509, 63), Vector2(508.5, 73)])

func update_geometry(art: TextureRect, realm: int) -> void:
	tier = clampi(realm, 0, JEWELS.size() - 1)
	var affine := get_global_transform().affine_inverse() * art.get_global_transform()
	center = affine * (art.size * 0.5)
	k = art.size.x / Frames.SOURCE_SIZE.x * affine.x.length()
	gem = center + (JEWELS[tier] - Frames.SOURCE_CENTER) * k
	rim.set_shader_parameter("jewel", JEWELS[tier])

func _resize_current() -> void:
	current.set_shader_parameter("extent", bar.size)

func _schedule() -> void:
	# Sample without replacement. Don't repeat the last cue across two cycles.
	if events.is_empty():
		events = SPAN.keys()
	var options := events.duplicate()
	options.erase(last)
	last = options[rng.randi_range(0, options.size() - 1)]
	events.erase(last)
	slot = last
	age = 0.0
	delay = rng.randf_range(8.0, 15.0)

func _clear_light() -> void:
	slot = ""
	rim.set_shader_parameter("light", 0.0)
	rim.set_shader_parameter("arrival", 0.0)
	queue_redraw()

func suspend() -> void:
	_clear_light()
	surface.hide()
	delay = rng.randf_range(8.0, 15.0)

func advance(delta: float) -> void:
	clock += delta
	surface.visible = bar.display_ratio > 0.0
	if surface.visible:
		current.set_shader_parameter("clock", clock)
		current.set_shader_parameter("progress", bar.display_ratio)
	delay -= delta
	age += delta
	if delay <= 0.0:
		_schedule()
	if slot.is_empty():
		return
	if age >= SPAN[slot]:
		_clear_light()
		return
	if slot == "rim":
		var tip := Frames.SOURCE_CENTER + Vector2.from_angle(angle_at(age)) * 272.0
		rim.set_shader_parameter("tip", tip)
		rim.set_shader_parameter("light", intensity(age) * (0.64 + tier * 0.062))
		rim.set_shader_parameter("arrival", bloom(age))
	queue_redraw()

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
		draw_circle(point, r * s, Color(c, amount * (0.028 + 0.021 * i)), true, -1, true)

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
	draw_circle(p, 1.3, Color(PEARL, w), true, -1, true)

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

func angle_at(sec: float) -> float:
	var v = clampf(sec / 2.81, 0.0, 1.0)
	v = lerpf(v, smoothstep(0.0, 1.0, v), 0.4)
	return PI * 0.5 - TAU * (1.0 - v) * 0.91

func intensity(sec):
	return smoothstep(0.0, 0.45, sec) * (1.0 - smoothstep(2.54, 2.91, sec))

func bloom(sec):
	return exp(-pow((sec - 2.87) / 0.28, 2.0)) * (0.66 + 0.054 * tier)

func portrait():
	var phase = angle_at(age)
	var energy = intensity(age)
	var amount = 0.64 + 0.07 * tier
	var radius = 271.5 * k
	var finish = bloom(age)
	if energy > 0.003:
		var head = center + Vector2.from_angle(phase) * radius
		var tail = PackedVector2Array()
		var curl = PackedVector2Array()
		for i in 49:
			var q = i / 48.0
			var a = angle_at(age - (1.0 - q) * (0.50 + 0.025 * tier))
			var radial = Vector2.from_angle(a)
			tail.append(center + radial * radius)
			curl.append(center + radial * (radius + sin(PI * q) * (3.35 + 2.1 * sin(phase * 2.0 + q * 5.0))))
		filament(tail, amount * energy, 1.0)
		if tier >= 2:
			filament(curl, energy * 0.75 * amount, 0.87)
		sparkle(head, (5.7 + 0.62 * tier) * (0.92 + 0.09 * cos(phase * 3.0)), energy * (0.87 + 0.02 * tier), 0.10 * sin(phase), 1.26)
		for i in (4 + 3 * tier):
			var q = fposmod(1.30 * age + 0.618034 * i, 1.0)
			var born = age - q / 1.30
			if born < 0.0:
				continue
			var a = angle_at(born) + 0.09 * q
			var p = center + Vector2.from_angle(a) * (radius + 0.7 + q * (5.0 + tier * 0.66 + sin(i * 5.0) * 4.0))
			var a1 = energy * sin(q * PI) * amount
			var size_px = (0.58 + 0.71 * absf(sin(4.3 * i))) * sqrt(a1)
			glow(p, 3.3, a1 * 0.70)
			draw_circle(p, size_px, Color(IVORY, a1), true, -1, true)
		for side in [0.0, -PI]:
			var amount1 = exp(-pow((phase - side) / 0.31, 2.0))
			sparkle(center + Vector2.from_angle(side) * radius, 5.0, amount1 * 0.67)
	if finish > 0.002:
		glow(gem, 13.5, finish * 0.62, Color("ffca5c"))
		sparkle(gem, (7.0 + 0.88 * tier) * sqrt(finish), finish, -0.08 + 0.16 * (age - 2.58), 1.15)
		for i in 2 + tier:
			var q = clampf((age - 2.69 - i * 0.038) / 0.59, 0.0, 1.0)
			var p = gem + Vector2.from_angle(-0.38 - 2.42 * fmod(i * 0.618 + 0.18, 1.0)) * (2.0 + 10.0 * q)
			draw_circle(p, 0.81, Color(IVORY, 0.78 * sin(q * PI)), true, -1, true)

func ornament():
	var path:Curve2D = wires[slot]
	var u = age / SPAN[slot]
	var facet = slot == "facet"
	var q = smoothstep(0.0, 0.89, u) * 0.44 + 0.56 * minf(1.0, u / 0.89)
	var amp = smoothstep(0.0, 0.19, u) * (1.0 - smoothstep(0.71, 0.99, u))
	var length = path.get_baked_length()
	var pts = PackedVector2Array()
	var p = path.sample_baked(q * length)
	for i in 41:
		pts.append(path.sample_baked(maxf(0.0, q * length - (1.0 - i / 40.0) * (17.0 if facet else 31.0))))
	filament(pts, 0.96 * amp, 1.06)
	glow(p, 9.2, amp * 0.82, AMBER)
	if facet:
		var glint = exp(-pow((u - 0.49) / 0.17, 2.0))
		var center1 = Vector2(508.5, 55.2)
		var tail = PackedVector2Array()
		for pt in pts:
			tail.append(Vector2(2.0 * center1.x - pt.x, pt.y))
		filament(tail, amp * 0.75, 0.85)
		sparkle(center1, 14.7 * sqrt(glint), glint, -0.04 + 0.14 * (u - 0.48), 1.29)
		for i in 4:
			var q1 = clampf((u - 0.42 - 0.03 * i) / 0.42, 0.0, 1.0)
			var pos = center1 + Vector2.from_angle(PI * (0.25 + i * 0.5)) * (4.0 + 9.0 * q1)
			draw_circle(pos, 0.8, Color(IVORY, sin(PI * q1) * 0.88), true, -1, true)
	else:
		sparkle(p, 5.2 + 1.6 * sin(q * 11.0), amp * 0.95, 0.08 * sin(q * 6.0))
		for i in 7:
			var t1 = fposmod(u * 3.3 + i * 0.618, 1.0)
			var pos = path.sample_baked(maxf(0.0, q * length - t1 * 23.0)) + Vector2.from_angle(i * 5.1 + t1 * 1.4) * (2.0 + 3.8 * t1)
			var a = sin(PI * t1) * amp
			draw_circle(pos, 0.90 + 0.27 * cos(i * 8.0), Color(IVORY, a), true, -1, true)
		var tailglint = exp(-pow((u - 0.84) / 0.093, 2.0))
		sparkle(path.sample_baked(length), 7.0 * sqrt(tailglint), tailglint * 0.90)

func _draw():
	if slot == "rim":
		portrait()
	elif not slot.is_empty(): ornament()
