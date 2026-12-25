extends MultiMeshInstance2D
## The approved motion study was drawn over this 1080p menu rectangle.
## The parent owns entrance opacity, movement and visibility.
const ART := Rect2(48.75, 56.25, 693.75, 322.125)
const PERIOD := 48.0
const ACCENT_PERIOD := 12.0
const SAMPLES := 1024
const PATHS := [
	[ # sea
		Vector2(251, 225), Vector2(263, 162), Vector2(307, 103), Vector2(368, 73),
		Vector2(419, 69), Vector2(475, 94), Vector2(523, 145), Vector2(540, 213),
		Vector2(522, 277), Vector2(465, 336), Vector2(396, 360), Vector2(334, 350),
		Vector2(278, 311),
	],
	[ # curl
		Vector2(265, 192), Vector2(302, 133), Vector2(356, 102), Vector2(415, 92),
		Vector2(487, 112), Vector2(527, 174), Vector2(522, 237), Vector2(495, 284),
		Vector2(449, 317), Vector2(386, 327), Vector2(319, 312), Vector2(276, 265),
	],
	[ # peak
		Vector2(249, 189), Vector2(282, 115), Vector2(349, 69), Vector2(402, 61),
		Vector2(447, 73), Vector2(469, 99),
	],
	[ # foam
		Vector2(569, 205), Vector2(529, 280), Vector2(479, 337), Vector2(427, 365),
		Vector2(376, 371), Vector2(342, 364),
	],
	[ # gold
		Vector2(180, 229), Vector2(128, 230), Vector2(76, 252), Vector2(55, 277),
		Vector2(77, 301), Vector2(138, 306), Vector2(205, 286), Vector2(243, 274),
		Vector2(315, 305), Vector2(376, 324), Vector2(443, 321), Vector2(495, 297),
		Vector2(543, 264), Vector2(598, 241), Vector2(677, 239), Vector2(712, 263),
		Vector2(693, 298), Vector2(654, 317),
	],
	[ # back
		Vector2(651, 300), Vector2(715, 281), Vector2(730, 242), Vector2(695, 215),
		Vector2(625, 206), Vector2(536, 149), Vector2(472, 106), Vector2(410, 97),
		Vector2(332, 116), Vector2(258, 181), Vector2(187, 220), Vector2(121, 239),
		Vector2(81, 272),
	],
	[ # fine
		Vector2(184, 164), Vector2(224, 128), Vector2(275, 103), Vector2(307, 124),
		Vector2(349, 153), Vector2(415, 152), Vector2(465, 133), Vector2(529, 153),
		Vector2(604, 126), Vector2(641, 159),
	],
]
# Count, laps per loop, spread, intensity and occlusion by the lettering.
const STREAMS := [
	[182, [2, 3, 3, 4], 21, 1.05, 1.0],
	[105, [2, 3, 4], 12, 0.79, 1.0],
	[102, [4, 5, 6], 26, 1.10, 1.0],
	[94, [4, 5, 6], 17, 1.0, 1.0],
	[185, [1, 2, 2], 27, 1.37, 0.36],
	[166, [1, 2], 34, 1.41, 2.0],
	[35, [1, 2], 21, 0.82, 0.7],
]
const GLINTS := [
	Vector3(148, 185, 0.024), Vector3(308, 152, 0.142), Vector3(399, 326, 0.259),
	Vector3(595, 115, 0.344), Vector3(704, 292, 0.449), Vector3(96, 301, 0.545),
	Vector3(258, 112, 0.65), Vector3(470, 280, 0.77), Vector3(518, 218, 0.854),
	Vector3(648, 248, 0.939),
]

var _elapsed := 0.0
var _seed := 631
var _light := ShaderMaterial.new()

func _ready() -> void:
	name = "LogoFlow"
	var logo := get_parent() as TextureRect
	var atlas := logo.texture as AtlasTexture
	_light.shader = preload("res://scripts/entry/start_menu_logo_flow.gdshader")
	_light.set_shader_parameter("art", atlas.atlas)
	_light.set_shader_parameter("region", Rect2(atlas.region.position / atlas.atlas.get_size(),
		atlas.region.size / atlas.atlas.get_size()))
	_light.set_shader_parameter("reference_rect", ART)
	material = _light
	logo.resized.connect(_fit.bind(logo))
	_fit(logo)
	visibility_changed.connect(_sync_visibility)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", set_visible)
	_sync_visibility()

func _fit(logo: TextureRect) -> void:
	var ratio := minf(logo.size.x / ART.size.x, logo.size.y / ART.size.y)
	scale = Vector2.ONE * ratio
	position = (logo.size - ART.size * ratio) * 0.5 - ART.position * ratio

func _sync_visibility() -> void:
	if is_visible_in_tree() and multimesh == null: _build_mesh()
	set_process(is_visible_in_tree())

func _process(delta: float) -> void:
	_elapsed = fmod(_elapsed + delta, PERIOD)
	_light.set_shader_parameter("phase", _elapsed / PERIOD)
	# Keep the lettering and stationary glints independent of the slower currents.
	_light.set_shader_parameter("accent_phase", fmod(_elapsed, ACCENT_PERIOD) / ACCENT_PERIOD)

# Bake equal-distance positions and normals once. Only the phase changes per frame.
func _bake_path(image: Image, row: int, points: PackedVector2Array) -> float:
	var curve := Curve2D.new()
	curve.bake_interval = 1.0
	var closed := row < 2
	var n := points.size()
	for i in range(n + int(closed)):
		var prev := points[posmod(i - 1, n) if closed else maxi(0, i - 1)]
		var next := points[(i + 1) % n if closed else mini(n - 1, i + 1)]
		var handle := (next - prev) / 6.0
		curve.add_point(points[i % n], -handle, handle)
	var length := curve.get_baked_length()
	for i in SAMPLES:
		var distance := length * i / (SAMPLES - 1)
		var p := curve.sample_baked(distance)
		var tangent := (curve.sample_baked(distance + 1.0) - curve.sample_baked(distance - 1.0)).normalized()
		image.set_pixel(i, row, Color(p.x, p.y, -tangent.y, tangent.x))
	return length

# Local sequence preserves the sample's distribution without touching gameplay RNG.
func _unit() -> float:
	_seed = (1664525 * _seed + 1013904223) & 0xffffffff
	return float(_seed) / 4294967296.0

func _build_mesh() -> void:
	var paths := Image.create(SAMPLES, PATHS.size(), false, Image.FORMAT_RGBAF)
	var lengths := PackedFloat32Array()
	for track in PATHS.size():
		lengths.append(_bake_path(paths, track, PackedVector2Array(PATHS[track])))
	_light.set_shader_parameter("paths", ImageTexture.create_from_image(paths))
	# Custom data selects artwork, glint, particle or a point in a flowing streak.
	var instances := PackedColorArray([Color(0, 0, 0, 0)])
	for mark in GLINTS:
		instances.append(Color(1, mark.x, mark.y, mark.z))
	var columns := 9 * 2 + 5 * 3 # Two long arcs and three shorter sets of streaks.
	for stream in STREAMS:
		columns += int(stream[0])
	var params := Image.create(columns, 3, false, Image.FORMAT_RGBAF)
	var index := 0
	for track in STREAMS.size():
		var stream: Array = STREAMS[track]
		var laps: Array = stream[1]
		var spread := float(stream[2])
		for i in int(stream[0]):
			var weight := _unit()
			var start := _unit()
			var speed := float(laps[floori(_unit() * laps.size())])
			var offset := (_unit() + _unit() - 1.0) * spread
			var radius := 0.95 + 1.75 * weight * weight
			params.set_pixel(index, 0, Color(start, speed, offset, radius))
			params.set_pixel(index, 1, Color(_unit() * TAU, 3 + floori(_unit() * 7),
				spread * (0.06 + _unit() * 0.18), 4 + _unit() * 9 if weight > 0.86 else _unit() * 3))
			params.set_pixel(index, 2, Color(stream[3] * (0.32 + weight * weight), stream[4], 0, 0))
			instances.append(Color(2, track, index, 0))
			index += 1
	# Start phase, speed, length, lateral offset, amplitude, intensity and width.
	for j in 9:
		var streaks := [
			[j * 0.361, 2 + j % 3, 75 + j * 9, (j - 4) * 2.8, 4, 0.93, 1.6 + j % 3 * 0.46],
			[j * 0.243, 2 + j % 2, 65 + j * 7, (j - 4) * 1.8, 3, 0.56, 1.45],
			[j * 0.23, 4 + j % 2, 75 + j * 10, (j - 2) * 3, 3, 0.88, 1.7],
			[j * 0.23, 5 + j % 2, 83 + j * 10, (j - 2) * 2.9, 3, 0.85, 1.75],
			[j * 0.22, 2, 92 + j * 17, (j - 2) * 5, 5, 1.21, 1.7],
		]
		for track in range(5 if j < 5 else 2):
			var streak: Array = streaks[track]
			var length := float(streak[2])
			params.set_pixel(index, 0, Color(streak[0], streak[1], streak[3], streak[6]))
			params.set_pixel(index, 1, Color(length / lengths[track], streak[4], streak[5], 0))
			for i in ceili(length / 0.9):
				instances.append(Color(3, track, index, i * 0.9 / length))
			index += 1
	_light.set_shader_parameter("params", ImageTexture.create_from_image(params))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_2D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = instances.size()
	batch.custom_aabb = AABB(Vector3.ZERO, Vector3(800, 400, 1))
	for i in instances.size():
		batch.set_instance_transform_2d(i, Transform2D.IDENTITY)
		batch.set_instance_custom_data(i, instances[i])
	multimesh = batch
