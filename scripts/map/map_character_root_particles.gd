extends "res://scripts/entry/root_particles/elements.gd"
## Uses the same canvas and active element IDs as the character screen orbs.
const HEART := Vector2(2269, 799.5)
const AMBER := Color("ff9821")
const SUN := Color("ffe499")
const WHEEL := "res://data/ui/root_selection_effects.json"
const FACETS := [
	[Vector2(-32,14), Vector2(-42,-13), Vector2(-54,-36)],
	[Vector2(21,13), Vector2(40,-6), Vector2(55,-29)],
	[Vector2(-15,2), Vector2(-6,-46), Vector2(7,-77)]]
var active: Array[String] = []
var _slots := {}
var _mask := ShaderMaterial.new()

func configure(orbs: Dictionary, locks: Dictionary) -> void:
	name = "CharacterRootParticles"
	_mask.shader = preload("map_character_root_particles.gdshader")
	material = _mask
	var wheel: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WHEEL))
	for spec: Dictionary in wheel.elements:
		var orb: TextureRect = orbs[spec.id]
		var rect := orb.get_rect()
		var k := rect.size.x / float(spec.radii[0] + spec.radii[1])
		_slots[spec.id] = {
			"center": rect.get_center(), "r": rect.size.x * 0.5,
			"source": Vector2(spec.center[0], spec.center[1]), "k": k,
			"lock": locks[spec.id],
		}

func set_active(ids: Array[String]) -> void:
	if ids == active:
		return
	active = ids
	t = 0.0
	fit_locks()
	queue_redraw()

func fit_locks() -> void:
	# A halo near a neighbouring orb can extend beyond its own rim. Refit only
	# after a change of roots or layout, including the lock's screen-pixel offset.
	var blocked := PackedVector4Array()
	var half_width := 0.0
	for id: String in _slots:
		if id in active:
			continue
		var slot: Dictionary = _slots[id]
		var c := to_global(slot.center)
		var lock: Rect2 = slot.lock.get_global_rect()
		half_width = lock.size.x * 0.5
		blocked.append(Vector4(c.x, c.y, slot.r * global_scale.x, lock.get_center().y))
	_mask.set_shader_parameter("count", blocked.size())
	blocked.resize(_slots.size())
	_mask.set_shader_parameter("blocked", blocked)
	_mask.set_shader_parameter("lock_half", half_width)

func advance(delta: float) -> void:
	if active.is_empty():
		return
	t += delta
	queue_redraw()

func beat() -> float:
	return 6.0 if active.size() <= 1 else 4.5

func target() -> String:
	return "" if active.is_empty() else active[int(t / beat()) % active.size()]

func _draw() -> void:
	if active.is_empty():
		return
	var phase := fposmod(t, beat())
	var focus := target()
	var point: Vector2 = _slots[focus].center
	_link(point, _slots[focus].r, PALETTE[focus], phase)
	for j in active.size():
		var id := active[j]
		var slot: Dictionary = _slots[id]
		var hue: Color = PALETTE[id]
		var lift := smoothstep(1.6, 2.35, phase) * (1.0 - smoothstep(3.35, 4.19, phase)) if id == focus else 0.0
		var weight := 1.0 if active.size() == 1 else 0.58 / sqrt(0.58 * active.size()) + 0.38 * lift
		_orbit(slot.center, slot.r, hue, j, weight)
		if id == "metal":
			if id == focus:
				draw_set_transform(slot.center, 0.0, Vector2.ONE * (slot.r / 92.0))
				_crystal(phase)
		else:
			# Use the creation screen's painted landmarks in each orb's local space.
			var k: float = slot.k
			draw_set_transform(slot.center - slot.source * k, 0.0, Vector2.ONE * k)
			element(id, hue, 0.43 * weight + 0.49 * lift)
		draw_set_transform(Vector2.ZERO, 0.0)

func _link(center: Vector2, r: float, hue: Color, phase: float) -> void:
	var dir := HEART.direction_to(center)
	var breath := 0.5 + 0.5 * cos(TAU * (phase - 0.68) / beat())
	glow(HEART, 109.0, AMBER, 0.11 + 0.38 * breath)
	glow(HEART, 47.0, SUN, 0.15 + 0.46 * breath)
	star(HEART, 15.0 + 21.0 * breath, SUN, 0.28 + 0.66 * breath, 0.0, 1.2)
	for side: float in [-1.0, 1.0]:
		var angle := dir.angle() + PI + side * PI * smoothstep(0.01, 2.2, phase)
		comet(HEART, 72.0, angle, side * 1.24, GOLD, bell(phase - 1.19, 0.62) * 0.79, 1.48)
	var u := clampf((phase - 0.68) / 1.64, 0.0, 1.0)
	var end := center - dir * r
	star(end, 28.0, hue, bell(phase - 2.27, 0.28))
	if u <= 0.0 or u >= 1.0:
		return
	var col := GOLD.lerp(hue, smoothstep(0.06, 0.92, u))
	var head := (HEART + dir * 32).lerp(end, u)
	var power := pow(sin(PI * u), 0.57)
	silk([head - dir * 49, head - dir * 24, head], col, power, 2.0, true)
	star(head, 20.0, col, power, dir.angle() + PI * 0.5, 1.55)
	for i in 7:
		var q := fposmod(u * 2.0 + 0.618 * i, 1.0)
		mote(head + dir.orthogonal() * sin(i * 5.0 + q) * 12.0 * q - dir * q * 42.0,
			1.8, col, power * sin(PI * q))

func _orbit(center: Vector2, r: float, hue: Color, j: int, weight: float) -> void:
	var angle := TAU * t / 12.0 + 0.37 + 2.4 * j
	var pulse := weight * (0.77 + 0.16 * cos(TAU * t / 6.0 + j))
	comet(center, r, angle, 1.46, hue, pulse, 2.27, 1.3)
	star(center + radial(angle) * r, 21.0, hue, pulse, -0.23, 1.34)
	for i in 14:
		var q := fposmod(t * (3 + i % 3) / 12.0 + i * 0.618 + j * 0.311, 1.0)
		var a := TAU * i / 14.0 + angle + q * 0.3
		var p := center + radial(a) * (r - 1.0 + (12.0 + 8.0 * sin(i * 5.0)) * q)
		mote(p, 1.78 + 0.64 * sin(i * 3.27), hue, 0.81 * sin(q * PI) * weight)

func _crystal(phase: float) -> void:
	for i in 3:
		var u := clampf((phase - 2.10 - 0.27 * i) / 0.84, 0.0, 1.0)
		var path: Array = FACETS[i]
		var p: Vector2 = path[0].bezier_interpolate(path[1], path[1], path[2], u)
		var a := sin(PI * u)
		glow(p, 38.0, GOLD, a * 0.74)
		var d := Vector2(12, 4 - i * 3)
		silk([p - d, p, p + d], SUN, a, 1.6)
		var shine := bell(phase - (2.94 + 0.27 * i), 0.24)
		star(path[2], (22.0 + 4.0 * i) * sqrt(shine), GOLD, shine, 0.18, 1.37)
