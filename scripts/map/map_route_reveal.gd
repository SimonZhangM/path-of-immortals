extends "res://scripts/entry/root_particles/brush.gd"
## Draw in the route's original coordinates. The parent's leaf shader or
## foreground meshes must be able to occlude every mote, even the leading spark.
var path: Curve2D
var length: float
var backwards: bool
var duration: float
var target: MapRoutePoint
var original: Color
var road: MapRoute
var home: Color

static func travel_time(distance: float) -> float:
	return clampf(0.51 + distance * 0.00063, 0.6, 0.9)

static func front(u: float) -> float:
	return u - 0.043 * sin(TAU * u)

func mount(edge: MapRoute, reverse: bool, dot: MapRoutePoint) -> void:
	road = edge
	path = edge.curve
	length = path.get_baked_length()
	backwards = reverse
	duration = travel_time(length)
	target = dot
	if dot: original = dot.modulate
	home = road.self_modulate
	use_parent_material = true
	road.add_child(self)
	_update_reveal()
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "map_particles", _on_particles_changed)

func _on_particles_changed(enabled: bool) -> void:
	if enabled or is_queued_for_deletion(): return
	# Retire only the transient light. _exit_tree restores the road and point.
	set_process(false)
	hide()
	queue_free()

func _process(delta: float) -> void:
	t += delta
	if not road.exploration_full or road.unopened or not is_visible_in_tree() or t >= duration + 0.45:
		hide()
		queue_free()
		return
	_update_reveal()

func _update_reveal() -> void:
	road.self_modulate = Color(home, home.a * lerpf(0.28, 1.0, smoothstep(0.0, duration * 0.97, t)))
	if is_instance_valid(target):
		target.modulate = Color(original, original.a * lerpf(0.32, 1.0, smoothstep(duration - 0.27, duration, t)))
	queue_redraw()

func _exit_tree() -> void:
	if is_instance_valid(road): road.self_modulate = home
	if is_instance_valid(target): target.modulate = original

func at(d: float) -> Vector2:
	return path.sample_baked(length - d if backwards else d)

func _draw() -> void:
	var u := clampf(t / duration, 0.0, 1.0)
	var head := length * front(u)
	var tail := minf(110.0, length * 0.36)
	var power := smoothstep(0.0, 0.115, t) * (1.0 - smoothstep(duration - 0.045, duration + 0.085, t))
	if power > 0.01 and head > 1.0:
		var line := PackedVector2Array()
		var offset := PackedVector2Array()
		for j in 31:
			var f := j / 30.0
			var d := head - minf(head, tail) * (1.0 - f)
			var pos := at(d)
			var normal := (at(minf(d + 3.0, length)) - at(maxf(d - 3.0, 0.0))).normalized().orthogonal()
			line.append(pos)
			offset.append(pos + normal * (5.0 * sin(f * PI) * sin(7.0 * f + 6.0 * u)))
		silk(line, Color("eb8810"), power, 3.55, true)
		silk(offset, Color("ffce50"), power, 1.1, true)
		silk(line, GOLD, power, 2.8, true)
		silk(line, IVORY, power, 1.0, true)
		var p := line[-1]
		glow(p, 33.0, Color("ffac18"), 0.95 * power)
		star(p, 21.0, IVORY, power, 0.17 + u * 0.29, 1.0)
		mote(p, 3.2, IVORY, power)
	# Embers detach only behind the front. Their positions never run back up the path.
	for j in 24:
		var birth := (0.055 + 0.88 * (j + 0.28 * sin(j * 44.0)) / 24.0) * duration
		var age := (t - birth) / (0.23 + 0.15 * fmod(j * 0.617, 1.0))
		if age < 0.0 or age >= 1.0: continue
		var v := birth / duration
		var p := at(length * front(v))
		p += Vector2(sin(j * 36.1) * 14.0, -13.0 - 13.0 * sin(j * 8.1)) * age
		mote(p, 1.52 + 0.65 * sin(j * 33.0), Color("ffcd4d"), sin(PI * pow(age, 0.72)))
	if not is_instance_valid(target): return
	var age := clampf((t - duration + 0.047) / 0.44, 0.0, 1.0)
	if age <= 0.0 or age >= 1.0: return
	var center := at(length)
	var a := sin(PI * pow(age, 0.7))
	var r := 18.0 + 16.0 * (1.0 - pow(1.0 - age, 2.0))
	glow(center, 46.0, GOLD, 0.46 * a)
	draw_arc(center, r, 0.0, TAU, 56, Color(IVORY, 0.82 * a * (1.0 - age)), 1.4, true)
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 24:
			var theta := (i / 23.0 - 0.5) * 2.75 + age * 1.12 - 0.92
			pts.append(center + side * radial(theta) * 18.6)
		silk(pts, GOLD, a, 1.95)
	star(center + Vector2(12, -14), 15.0, IVORY, a, 0.35)
	for i in 7:
		mote(center + radial(i * TAU / 7.0 + 0.22) * (r + i%3 * age * 5.0), 1.15, GOLD, a)
