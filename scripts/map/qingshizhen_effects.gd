extends Sprite2D
## Local effects below the routes and people on the 3321 × 1862 town background.

const PERIOD := 24.0
const CRYSTAL_RECT := Rect2(970, 264, 96, 98)
# Impact center, half-width, drop count and peak height in source pixels.
const SPLASHES := [
	[Vector2(541, 435), 8.0, 8, 8.0],
	[Vector2(1059, 111), 15.0, 22, 11.0],
	[Vector2(1043, 133), 11.0, 7, 5.0],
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
		spread = rng.randf_range(15.0, 28.0)

var elapsed := 0.0
var crystal: Sprite2D
var spray: Node2D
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

	var glints := ShaderMaterial.new()
	glints.shader = preload("res://scripts/map/qingshizhen_crystal.gdshader")
	crystal = Sprite2D.new()
	crystal.name = "TrainingCrystal"
	crystal.material = glints
	crystal.texture = texture
	crystal.centered = false
	crystal.position = CRYSTAL_RECT.position
	crystal.region_enabled = true
	crystal.region_rect = CRYSTAL_RECT
	add_child(crystal)

	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spray = Node2D.new()
	spray.name = "SprayAndMotes"
	spray.material = blend
	spray.draw.connect(_draw_particles)
	add_child(spray)
	visibility_changed.connect(_sync_processing)
	_sync_processing()

func _sync_processing() -> void:
	set_process(is_visible_in_tree())

func _process(delta: float) -> void:
	elapsed = fposmod(elapsed + delta, PERIOD)
	set_instance_shader_parameter(&"elapsed", elapsed)
	crystal.set_instance_shader_parameter(&"elapsed", elapsed)
	spray.queue_redraw()

func _draw_particles() -> void:
	for drop in drops:
		var t := fposmod(drop.phase + elapsed * drop.cycles / 12.0, 1.0)
		var velocity := drop.travel - Vector2(0, 4.0 * drop.height * (1.0 - 2.0 * t))
		var p := drop.start + drop.travel * t - Vector2(0, 4.0 * drop.height * t * (1.0 - t))
		var fade := sin(PI * t)
		var radius := drop.radius * fade
		spray.draw_line(p - velocity * 0.054, p, Color(0.78, 0.95, 1.0, 0.68 * fade), radius, true)
		spray.draw_circle(p, radius, Color(0.99, 1.0, 1.0, 0.90 * fade), true, -1, true)
	for i in motes.size():
		var mote := motes[i]
		var t := fposmod(mote.phase + elapsed * mote.cycles / 12.0, 1.0)
		var angle := mote.angle + TAU * t * 0.44
		var fade := sin(PI * t)
		var offset_x := sin(angle) * mote.spread * (0.64 + 0.42 * fade)
		var p := Vector2(1017.5 + offset_x, 339.0 - t * 59.0 + cos(angle) * 3.8)
		var radius := mote.radius * fade
		spray.draw_circle(p, radius * 2.6, Color(0.14, 0.75, 1.0, 0.19 * fade), true, -1, true)
		spray.draw_circle(p, radius, Color(0.80, 0.98, 1.0, 0.95 * fade), true, -1, true)
		if i % 5 == 1:
			var edge := Color(0.32, 0.88, 1.0, 0.0)
			var core := Color(1.0, 1.0, 1.0, 0.98 * fade)
			for direction in [Vector2.RIGHT, Vector2.DOWN]:
				var arm: Vector2 = direction * radius * 3.4
				spray.draw_polyline_colors([p - arm, p, p + arm], [edge, core, edge], 0.76, true)
