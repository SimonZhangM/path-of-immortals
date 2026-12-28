extends "res://scripts/entry/root_particles/brush.gd"
## Coordinates on inv-bg-3. Keep the creek and gilded cloud behind the item well.
const AMBER := Color("ffbd5f")
const HONEY := Color("ffd786")
const CREEK := Rect2(700, 798, 413, 320)
# Each run ends where the painting vanishes behind the pines.
const RUNS := [
	[Vector2(635,1045), Vector2(671,1039), Vector2(687,1021), Vector2(671,1018),
		Vector2(653,1015), Vector2(658,1002), Vector2(681,992), Vector2(704,981), Vector2(738,972), Vector2(762,967)],
	[Vector2(822,957), Vector2(880,945), Vector2(979,943), Vector2(974,893),
		Vector2(971,860), Vector2(909,878), Vector2(908,846), Vector2(907,819), Vector2(967,795), Vector2(996,783)],
	[Vector2(914,871), Vector2(889,871), Vector2(870,862), Vector2(871,847),
		Vector2(873,813), Vector2(941,786), Vector2(999,777), Vector2(1025,774), Vector2(1048,773), Vector2(1069,760)],
	[Vector2(366,1116), Vector2(333,1097), Vector2(293,1092), Vector2(247,1093),
		Vector2(223,1093), Vector2(216,1082), Vector2(239,1078), Vector2(262,1074), Vector2(251,1061), Vector2(195,1056),
		Vector2(163,1053), Vector2(157,1044), Vector2(171,1032)],
]
# Small, separate banks of existing flecks, away from the blank reading area.
const BANKS := [
	Vector2(814,801), Vector2(911,785), Vector2(986,774),
	Vector2(877,939), Vector2(938,1047), Vector2(875,1075),
	Vector2(1043,613), Vector2(249,1092),
]
var runs: Array[Curve2D] = []
var flow: ShaderMaterial
var _in_bag := true
var _particles_enabled := false

func _ready() -> void:
	super._ready()
	name = "StorageLandscape"
	visibility_changed.connect(_sync_processing)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _toggle_particles)

func _toggle_particles(enabled: bool) -> void:
	_particles_enabled = enabled
	set_bag_active(_in_bag)

func set_bag_active(active: bool) -> void:
	_in_bag = active
	visible = _in_bag and _particles_enabled
	_sync_processing()

func _sync_processing() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree() and flow == null:
		_build(get_parent() as TextureRect)

func _fit(backdrop: TextureRect) -> void:
	if backdrop.size.x <= 0.0 or backdrop.size.y <= 0.0: return
	var art := backdrop.texture as AtlasTexture
	scale = backdrop.size / art.region.size
	position = -art.region.position * scale

func _build(backdrop: TextureRect) -> void:
	backdrop.resized.connect(_fit.bind(backdrop))
	_fit(backdrop)
	for line in RUNS:
		var curve := Curve2D.new()
		curve.bake_interval = 1.5
		for i in range(0, line.size(), 3):
			curve.add_point(line[i], line[i-1] - line[i] if i > 0 else Vector2.ZERO,
				line[i+1] - line[i] if i+1 < line.size() else Vector2.ZERO)
		runs.append(curve)
	# Read only the small water region of the shared original. No second full-panel pass.
	var water := Sprite2D.new()
	water.name = "Ravine"
	water.texture = (backdrop.texture as AtlasTexture).atlas
	water.region_enabled = true
	water.region_rect = CREEK
	water.centered = false
	water.show_behind_parent = true
	water.position = CREEK.position
	water.texture_filter = backdrop.texture_filter
	flow = ShaderMaterial.new()
	flow.shader = preload("map_inventory_ravine.gdshader")
	water.material = flow
	add_child(water)

func _process(delta: float) -> void:
	t += delta
	flow.set_shader_parameter("seconds", t)
	queue_redraw()

func reflection(index: int, cycle: float, phase: float, strength: float) -> void:
	# A short, soft highlight winds through a single painted strand. Both ends
	# fade before reaching a tree or a panel edge, with a quiet interval between.
	var q := fposmod(t / cycle + phase, 1.0) * 1.27
	if q >= 1.0: return
	var power := strength * smoothstep(0.0, 0.19, q) * (1.0 - smoothstep(0.79, 1.0, q))
	var curve := runs[index]
	var distance := curve.get_baked_length() * q
	var trail := PackedVector2Array()
	for i in 19:
		trail.append(curve.sample_baked(maxf(0.0, distance + (i - 15) * 2.2), true))
	silk(trail, AMBER, power * 0.56, 0.83)
	var head := curve.sample_baked(distance, true)
	glow(head, 18.0, AMBER, power * 0.38)
	mote(head, 1.67, HONEY, power)
	for i in 3:
		var f := fposmod(t * 0.32 + 0.38 * i + phase, 1.0)
		var p := curve.sample_baked(maxf(0.0, distance - 21.0 * f), true)
		p += Vector2(sin(t + 2.0 * i) * 6.0, -9.5 - 4.0 * i) * f
		mote(p, 0.95 + 0.23 * i, AMBER, power * sin(f * PI) * 0.62)

func _draw() -> void:
	if runs.is_empty(): return
	reflection(0, 10.7, 0.51, 0.43)
	reflection(1, 15.8, 0.18, 0.68)
	reflection(2, 12.2, 0.65, 0.58)
	reflection(3, 14.5, 0.07, 0.36)
	for i in 18:
		var k := i * 2.39996
		var age := t / (4.9 + 1.28 * sin(k)) + 0.618 * i
		var f := fposmod(age, 1.0)
		var a := k + 2.13 * floorf(age)
		var p: Vector2 = BANKS[i % BANKS.size()] + Vector2(25.0 * sin(a), 9.0 * cos(1.41 * a))
		p += Vector2(f * (9.0 + 6.0 * cos(a)) + 3.0 * sin(f * TAU + k), -f * (17.0 + 10.0 * sin(k)))
		var power := (0.42 + 0.13 * cos(2.3 * k)) * pow(sin(f * PI), 1.65)
		mote(p, 1.33 + 0.38 * cos(k), AMBER, power)
