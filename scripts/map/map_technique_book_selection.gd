extends ColorRect
const ParticleDot := preload("res://scripts/presentation/particle_dot.gd")
## Draw the selected book's frame below BookContent. Only the active card owns one.

const PERIOD := 8.0
# Order matches the school indices in the shader.
const INKS := {
	"metal": ["4a2c12", "c68727", "ffe394", "fff8c1"],
	"wood": ["041f23", "0d814a", "a3ff93", "ffe584"],
	"water": ["001539", "005ee2", "41deff", "d3faff"],
	"fire": ["300609", "e53402", "ff9c2c", "ffdd80"],
	"earth": ["251409", "a0591a", "ffc144", "ffdf79"],
	"wind": ["032233", "008e98", "64ffe9", "d9ffff"],
	"thunder": ["100831", "6220e8", "d190ff", "f0e2ff"]
}

class Mote:
	var offset: float
	var start: float
	var radius: float
	var drift: float
	var cycles: int

	func _init(rng: RandomNumberGenerator) -> void:
		offset = rng.randf()
		start = rng.randf()
		radius = rng.randf_range(0.38, 1.02)
		drift = rng.randf_range(6.0, 18.0)
		cycles = rng.randi_range(2, 4)

var phase := 0.0
var shade := ShaderMaterial.new()
var motes: Array[Mote] = []
var pale: Color
var bright: Color
var sparks := Node2D.new()

func configure(school: String) -> void:
	name = "BookSelection"
	mouse_filter = MOUSE_FILTER_IGNORE
	shade.shader = preload("res://scripts/map/map_technique_book_selection.gdshader")
	var index := INKS.keys().find(school)
	shade.set_shader_parameter("school", index)
	for i in 4:
		var value := Color(INKS[school][i])
		shade.set_shader_parameter(["depth", "dye", "gleam", "enamel"][i], Vector3(value.r, value.g, value.b))
	pale = Color(INKS[school][2])
	bright = Color(INKS[school][3]).lerp(Color.WHITE, 0.45)
	material = shade
	resized.connect(_resize_frame)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_resize_frame()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7985 + index
	for i in 54:
		motes.append(Mote.new(rng))
	add_child(sparks)
	sparks.draw.connect(_draw_motes)
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sparks.material = blend
	visibility_changed.connect(_sync_processing)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _toggle_particles)

func _toggle_particles(enabled: bool) -> void:
	sparks.visible = enabled
	_sync_processing()

func _resize_frame() -> void:
	shade.set_shader_parameter("bounds", size)
	sparks.queue_redraw()

func _sync_processing() -> void:
	set_process(is_visible_in_tree() and sparks.visible)

func _process(delta: float) -> void:
	phase = fposmod(phase + delta / PERIOD, 1.0)
	shade.set_shader_parameter("phase", phase)
	sparks.queue_redraw()

# Walk the straight edges and quarter arcs by distance, mirrored after half a lap.
func _orbit(t: float, inset: float) -> Vector2:
	var b := size * 0.5 - Vector2.ONE * 16.0
	var r := 16.0 - inset
	var turn := r * PI * 0.5
	var half_length := 2.0 * (b.x + b.y + turn)
	var arc := fposmod(t, 1.0) * half_length * 2.0
	var side := 1.0 if arc < half_length else -1.0
	arc = fmod(arc, half_length)
	var pos: Vector2
	if arc < 2.0 * b.x:
		pos = Vector2(arc - b.x, -b.y - r)
	elif arc < 2.0 * b.x + turn:
		var angle := (arc - 2.0 * b.x) / r
		pos = Vector2(b.x, -b.y) + r * Vector2(sin(angle), -cos(angle))
	elif arc < half_length - turn:
		pos = Vector2(b.x + r, arc - 2.0 * b.x - turn - b.y)
	else:
		pos = b + Vector2.from_angle((arc - half_length + turn) / r) * r
	return size * 0.5 + side * pos

func _draw_motes() -> void:
	for i in motes.size():
		var m := motes[i]
		var u := fposmod(m.offset + phase * m.cycles, 1.0)
		var trailing := i % 3 == 0
		var t := m.start + (u * 0.114 if trailing else phase + u * 0.062)
		var alpha := sin(u * PI)
		var inset := 4.5 + alpha * m.drift * 0.59
		var v := _orbit(t, inset)
		var radius := m.radius * alpha
		if trailing:
			sparks.draw_polyline_colors([_orbit(t - 0.018, inset), _orbit(t - 0.009, inset), v],
				[Color(pale, 0), Color(pale, alpha * 0.18), Color(bright, alpha * 0.60)], radius * 1.1, true)
		ParticleDot.draw(sparks, v, 3.2 * radius, Color(pale, 0.07 * alpha))
		ParticleDot.draw(sparks, v, radius, Color(bright, alpha * 0.9))
		if i % 9 == 0:
			for dir: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
				var ray := dir * 4.4 * radius
				sparks.draw_polyline_colors([v - ray, v, v + ray],
					[Color(pale, 0), Color(bright, alpha * 0.91), Color(pale, 0)], 0.7, true)
