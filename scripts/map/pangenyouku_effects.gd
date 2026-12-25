extends Sprite2D
const Options := preload("res://scripts/settings/game_settings.gd")
const EffectView := preload("res://scripts/map/effect_view.gd")
const ParticleDot := preload("res://scripts/presentation/particle_dot.gd")
## Local effects on the 2670 x 1780 background, below route and point artwork.

const PERIOD := 24.0
# Pairs of glint positions and (first peak, second peak, size, color index).
const CRYSTALS := [
	[Vector4(1430, 281, 1460, 291), Vector4(0.90, 8.50, 1.04, 0)],
	[Vector4(2369, 580, 2335, 602), Vector4(4.80, 10.66, 1.12, 1)],
	[Vector4(1299, 976, 1331, 997), Vector4(3.37, 9.64, 1.07, 1)],
	[Vector4(1524, 1541, 1549, 1548), Vector4(6.00, 11.78, 1.00, 1)],
	[Vector4(2272, 1127, 2390, 1167), Vector4(2.20, 7.20, 1.66, 2)]
]
# Impact center, half-width, height, droplet count and playback speed.
const SPLASHES := [
	[Vector2(134, 1477), 27, 29, 48, 1.0],
	[Vector2(505, 161), 7, 12, 11, 0.5],
	[Vector2(622, 292), 12, 11, 13, 0.5],
	[Vector2(529, 283), 13, 6, 7, 0.5],
	[Vector2(2182, 1232), 16, 8, 9, 0.5],
	[Vector2(2134, 1299), 17, 11, 13, 0.5],
	[Vector2(2169, 1310), 9, 6, 7, 0.5]
]

class Drop:
	var start: Vector2
	var travel: Vector2
	var height: float
	var cycles: float
	var phase: float
	var radius: float

	func _init(spot: Array, rng: RandomNumberGenerator) -> void:
		var side := rng.randf_range(-1.0, 1.0)
		start = spot[0] + Vector2(spot[1] * side * 0.49, rng.randf_range(-2.0, 2.0))
		travel = Vector2(side * spot[1] * 1.06, rng.randf_range(0.5, 4.0))
		height = spot[2] * rng.randf_range(0.20, 1.0) * (1.1 - 0.3 * absf(side))
		# Quantize the flight count so both full- and half-speed drops loop cleanly.
		cycles = roundf(12.0 / sqrt(height * 0.008)) * 2.0 * spot[4]
		phase = rng.randf()
		radius = rng.randf_range(0.51, 1.17)

var surface := ShaderMaterial.new()
var _glints: Array[Sprite2D] = []
var glints := ShaderMaterial.new()
var _visible_sources: Rect2
var spray: Node2D
var drops: Array[Drop] = []
var _environment := true
var _particles := true
var elapsed := 0.0

func _ready() -> void:
	surface.shader = preload("res://scripts/map/pangenyouku_water.gdshader")
	surface.set_shader_parameter(&"field", preload("res://assets/map-pangenyouku-flow.png"))
	surface.set_shader_parameter(&"randoms", preload("res://assets/map-hepandaotian-ripples.png"))
	material = surface
	var rng := RandomNumberGenerator.new()
	rng.seed = 2176
	for spot in SPLASHES:
		for i in spot[3]:
			drops.append(Drop.new(spot, rng))
	spray = Node2D.new()
	spray.name = "ImpactSpray"
	spray.draw.connect(_draw_spray)
	add_child(spray)
	glints.shader = preload("res://scripts/map/pangenyouku_crystal.gdshader")
	for pair in CRYSTALS:
		_add_crystal(pair[0], pair[1])
	visibility_changed.connect(_sync_processing)
	Options.watch_effect(self, "map_environment", _set_environment)
	Options.watch_effect(self, "map_particles", _set_particles)

func _add_crystal(facets: Vector4, schedule: Vector4) -> void:
	var start := Vector2(facets.x, facets.y)
	var end := Vector2(facets.z, facets.w)
	var bounds := Rect2(start, end - start).abs().grow(ceilf(78.0 * schedule.z))
	var crystal := Sprite2D.new()
	crystal.centered = false
	crystal.texture = texture
	crystal.region_enabled = true
	crystal.position = bounds.position
	crystal.region_rect = bounds
	crystal.material = glints
	crystal.set_instance_shader_parameter(&"facets", facets)
	crystal.set_instance_shader_parameter(&"schedule", schedule)
	add_child(crystal)
	_glints.append(crystal)

func _set_environment(enabled: bool) -> void:
	_environment = enabled
	_sync_processing()

func _set_particles(enabled: bool) -> void:
	_particles = enabled
	if not enabled: spray.hide()
	for light in _glints: light.visible = enabled
	_sync_processing()

func _sync_processing() -> void:
	set_process(is_visible_in_tree() and (_environment or _particles))

func _process(delta: float) -> void:
	elapsed = fposmod(elapsed + delta, PERIOD)
	if _environment: surface.set_shader_parameter(&"elapsed", elapsed)
	if not _particles: return
	glints.set_shader_parameter(&"elapsed", elapsed)
	# Include lateral travel, the highest rebound and the trail in source pixels.
	_visible_sources = EffectView.local_rect(self).grow(44.0)
	var active := false
	for spot in SPLASHES:
		if _visible_sources.grow(spot[1]).has_point(spot[0]):
			active = true
			break
	EffectView.redraw_if_visible(spray, active)

func _draw_spray() -> void:
	for drop in drops:
		if not _visible_sources.has_point(drop.start): continue
		var t := fposmod(drop.phase + elapsed * drop.cycles / PERIOD, 1.0)
		var point := drop.start + t * drop.travel - Vector2(0, 4.0 * drop.height * t * (1.0 - t))
		var trail := (drop.travel - Vector2(0, 4.0 * drop.height * (1.0 - 2.0 * t))) * 0.028
		var fade := sin(t * PI)
		var radius := drop.radius * fade
		spray.draw_line(point - trail, point, Color(0.87, 0.97, 1.0, fade * 0.77), 1.18 * radius, true)
		ParticleDot.draw(spray, point, radius, Color(0.94, 0.99, 1.0, fade * 0.77))
