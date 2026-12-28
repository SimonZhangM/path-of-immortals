extends Sprite2D
const Options := preload("res://scripts/settings/game_settings.gd")
const EffectView := preload("res://scripts/map/effect_view.gd")
const ParticleDot := preload("res://scripts/presentation/particle_dot.gd")
## Local effects below the routes and people on the 2912 × 1638 town background.

const PERIOD := 24.0
const CRYSTAL_CENTER := Vector2(893, 278)
const CRYSTAL_RECT := Rect2(850, 232, 86, 90)
const WHEEL_RECT := Rect2(70, 901, 166, 182)
# Project the wheel and its two spray emitters from the same local frame.
const WHEEL_ORIGIN := Vector2(52.5, 899.25)
const WHEEL_SCALE := 0.88
# Impact center, half-width, drop count and peak height in source pixels.
const SPLASHES := [
	[Vector2(477, 386), 7.0, 8, 7.0],
	[Vector2(928, 97), 15.0, 22, 9.5],
	[Vector2(918, 117), 10.0, 7, 4.5],
]

class Drop:
	var start: Vector2
	var travel: Vector2
	var height: float
	var cycles: int
	var phase: float
	var radius: float

	func _init(spot: Array, rng: RandomNumberGenerator) -> void:
		var side := rng.randf_range(-1.0, 1.0)
		start = spot[0] + Vector2(side * spot[1] * 0.78, rng.randf_range(-1.0, 2.0))
		travel = Vector2(side * spot[1] * 1.04, rng.randf_range(0.9, 4.0))
		height = rng.randf_range(0.27, 1.0) * spot[3]
		cycles = rng.randi_range(20, 32)
		phase = rng.randf()
		radius = rng.randf_range(0.48, 1.04)

class Mote:
	var phase: float
	var angle: float
	var cycles: int
	var radius: float
	var spread: float

	func _init(rng: RandomNumberGenerator) -> void:
		phase = rng.randf()
		angle = rng.randf_range(0.0, TAU)
		cycles = rng.randi_range(3, 6)
		radius = rng.randf_range(0.57, 1.28)
		spread = rng.randf_range(13.0, 24.0)

@onready var hearth: Sprite2D = $ForgeHearth
@onready var brazier: Sprite2D = $ForgeBrazier
var _environment := true
var _particles := true
var elapsed := 0.0
var _wheel_time := 0.0
var _wheel_sound: AudioStreamPlayer
var _output_latency := 0.0
var crystal: Sprite2D
var _visible_art: Rect2
var spray: Node2D
var wheel: Sprite2D
var wheel_spray: Node2D
var drops: Array[Drop] = []
var motes: Array[Mote] = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 180613
	for spot in SPLASHES:
		for i in spot[2]:
			drops.append(Drop.new(spot, rng))
	for i in 23:
		motes.append(Mote.new(rng))

	crystal = _add_region("TrainingCrystal", CRYSTAL_RECT, preload("res://scripts/map/qingshizhen_crystal.gdshader"))
	crystal.material.set_shader_parameter(&"heart", CRYSTAL_CENTER)

	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spray = Node2D.new()
	spray.name = "SprayAndMotes"
	spray.material = blend
	spray.draw.connect(_draw_particles)
	add_child(spray)

	wheel = _add_region("Waterwheel", WHEEL_RECT, preload("res://scripts/map/qingshizhen_waterwheel.gdshader"))
	wheel.material.set_shader_parameter(&"mill_frame", Vector3(WHEEL_ORIGIN.x, WHEEL_ORIGIN.y, WHEEL_SCALE))
	# Use normal alpha blending over the bright foam at the wheel.
	wheel_spray = Node2D.new()
	wheel_spray.name = "WaterwheelSpray"
	wheel_spray.position = WHEEL_ORIGIN
	wheel_spray.scale = Vector2.ONE * WHEEL_SCALE
	wheel_spray.draw.connect(_draw_wheel_spray)
	add_child(wheel_spray)
	visibility_changed.connect(_sync_processing)
	Options.watch_effect(self, "map_environment", _set_environment)
	Options.watch_effect(self, "map_particles", _set_particles)

func _add_region(label: String, rect: Rect2, shader: Shader) -> Sprite2D:
	var effect := ShaderMaterial.new()
	effect.shader = shader
	var sprite := Sprite2D.new()
	sprite.name = label
	sprite.material = effect
	sprite.texture = texture
	sprite.centered = false
	sprite.position = rect.position
	sprite.region_enabled = true
	sprite.region_rect = rect
	add_child(sprite)
	return sprite

func _set_environment(enabled: bool) -> void:
	_environment = enabled
	hearth.visible = enabled
	brazier.visible = enabled
	wheel.visible = enabled
	_sync_processing()

func _set_particles(enabled: bool) -> void:
	_particles = enabled
	crystal.visible = enabled
	if not enabled:
		spray.hide()
		wheel_spray.hide()
	_sync_processing()

func _sync_processing() -> void:
	set_process(is_visible_in_tree() and (_environment or _particles))

func bind_ambience_clock(key: String, player: AudioStreamPlayer) -> bool:
	if key != "waterwheel" or _wheel_sound != null or absf(player.stream.get_length() - 12.0) > 0.01:
		return false
	_wheel_sound = player
	_output_latency = AudioServer.get_output_latency()
	return true

func _process(delta: float) -> void:
	elapsed = fposmod(elapsed + delta, PERIOD)
	# Follow the audible loop, including after a pause. The river and the
	# hearth retain their own clock. Standalone layouts have no mixer.
	if not is_instance_valid(_wheel_sound) or not _wheel_sound.has_stream_playback():
		_wheel_time = elapsed
	elif not _wheel_sound.stream_paused:
		var heard := _wheel_sound.get_playback_position() + AudioServer.get_time_since_last_mix() - _output_latency
		_wheel_time = fposmod(heard, 12.0)
	if _environment:
		set_instance_shader_parameter(&"elapsed", elapsed)
		hearth.set_instance_shader_parameter(&"elapsed", elapsed)
		brazier.set_instance_shader_parameter(&"elapsed", elapsed)
		wheel.set_instance_shader_parameter(&"elapsed", _wheel_time)
	if not _particles: return
	crystal.set_instance_shader_parameter(&"elapsed", elapsed)
	_visible_art = EffectView.local_rect(self).grow(6.0)
	var active := _visible_art.intersects(CRYSTAL_RECT)
	for spot in SPLASHES:
		if _visible_art.grow(spot[1] + 24.0).has_point(spot[0]):
			active = true
			break
	EffectView.redraw_if_visible(spray, active)
	EffectView.redraw_if_visible(wheel_spray, _visible_art.intersects(WHEEL_RECT.grow(12.0)))

func _draw_wheel_spray() -> void:
	# Each of the 18 paddles passes the waterline once per 12-second turn.
	var phase := _wheel_time * 18.0 / 12.0
	for j in 11:
		var t := fposmod(phase + float(j) * 0.382, 1.0)
		var high := 4.0 + float((j * 7) % 9)
		var start := Vector2(112.0 + float(j % 4) * 1.7, 172.0) if j < 4 else Vector2(135.0 + float(j % 6), 165.0 + float(j % 3))
		var dx := 5.0 + float(j % 5) * 1.9
		var fall := 6.0 + float(j % 4)
		var center := start + Vector2(t * dx, t * fall - high * 4.0 * t * (1.0 - t))
		var trail := Vector2(dx, fall - 4.0 * high * (1.0 - 2.0 * t)) * 0.044
		var alpha := sin(PI * t) * 0.88
		wheel_spray.draw_line(center - trail, center, Color(0.80, 0.94, 1.0, alpha * 0.77), 1.18, true)
		ParticleDot.draw(wheel_spray, center, 0.57 + float(j % 4) * 0.16, Color(0.94, 0.99, 1.0, alpha))
	# Short-lived droplets where the paddles enter beside the tree.
	for j in 3:
		var ix := phase + 0.16 + float(j) * 0.34
		var t := fposmod(ix, 1.0) * 1.65
		if t >= 1.0:
			continue
		var angle := fposmod(floorf(ix) + float(j) * 5.0, 18.0) * TAU / 18.0
		var height := 2.4 + 1.6 * sin(angle * 5.0) + 1.1 * cos(3.0 * angle)
		var x := 81.0 + float(j) * 6.0 + 1.35 * cos(angle * 7.0)
		var pos := Vector2(x, 146.8 + (x - 77.0) * 0.36) + Vector2(3.8 * t, 2.5 * t - 4.0 * height * t * (1.0 - t))
		var alpha := sin(PI * t) * (0.47 + 0.18 * sin(angle))
		ParticleDot.draw(wheel_spray, pos, 0.52 + 0.19 * cos(angle * 2.0), Color(0.87, 0.97, 1.0, alpha))

func _draw_particles() -> void:
	var sources := _visible_art.grow(26.0)
	for drop in drops:
		if not sources.has_point(drop.start): continue
		var t := fposmod(drop.phase + elapsed * drop.cycles / 12.0, 1.0)
		var velocity := drop.travel - Vector2(0, 4.0 * drop.height * (1.0 - 2.0 * t))
		var p := drop.start + drop.travel * t - Vector2(0, 4.0 * drop.height * t * (1.0 - t))
		var fade := sin(PI * t)
		var radius := drop.radius * fade
		spray.draw_line(p - velocity * 0.054, p, Color(0.78, 0.95, 1.0, 0.68 * fade), radius, true)
		ParticleDot.draw(spray, p, radius, Color(0.99, 1.0, 1.0, 0.90 * fade))
	if not _visible_art.intersects(CRYSTAL_RECT): return
	for i in motes.size():
		var mote := motes[i]
		var t := fposmod(mote.phase + elapsed * mote.cycles / 12.0, 1.0)
		var angle := mote.angle + TAU * t * 0.44
		var fade := sin(PI * t)
		var offset_x := sin(angle) * mote.spread * (0.64 + 0.42 * fade)
		var p := CRYSTAL_CENTER + Vector2(offset_x, 21.0 - t * 52.0 + cos(angle) * 3.4)
		var radius := mote.radius * fade
		ParticleDot.draw(spray, p, radius * 2.6, Color(0.14, 0.75, 1.0, 0.19 * fade))
		ParticleDot.draw(spray, p, radius, Color(0.80, 0.98, 1.0, 0.95 * fade))
		if i % 5 == 1:
			var edge := Color(0.32, 0.88, 1.0, 0.0)
			var core := Color(1.0, 1.0, 1.0, 0.98 * fade)
			for direction in [Vector2.RIGHT, Vector2.DOWN]:
				var arm: Vector2 = direction * radius * 3.4
				spray.draw_polyline_colors([p - arm, p, p + arm], [edge, core, edge], 0.76, true)
