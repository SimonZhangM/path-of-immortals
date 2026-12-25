extends "res://scripts/entry/start_menu_landscape.gd"
## Fields and foreground are baked offline by tools/start_menu_coast/bake.gd.
const ASSETS := "res://assets/start_menu_coast/"
const GOLD := Color(1.0, 0.811, 0.39)

var _cloth: ShaderMaterial
var _pollen: Array[Vector4] = []

func _init() -> void:
	name = "Coast"

func _build() -> void:
	_weather.shader = preload("res://scripts/entry/start_menu_coast.gdshader")
	_weather.set_shader_parameter("fields", load(ASSETS + "fields.png"))
	_cloth = ShaderMaterial.new()
	_cloth.shader = preload("res://scripts/entry/start_menu_coast_layers.gdshader")
	var figure := MeshInstance2D.new()
	figure.name = "Figure"
	figure.mesh = load(ASSETS + "figure.res")
	figure.texture = load(ASSETS + "figure.png")
	figure.material = _cloth
	figure.scale = FRAME / _photo.texture.get_size()
	figure.show_behind_parent = true
	add_child(figure)
	# Same twelve seeds as the approved scene (samples 36 through 47).
	var rng := RandomNumberGenerator.new()
	rng.seed = 318723
	for i in 48:
		var sample := Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		if i >= 36: _pollen.append(sample)

func _process(delta: float) -> void:
	super._process(delta)
	_cloth.set_shader_parameter("seconds", _seconds)

func _draw() -> void:
	for i in _pollen.size():
		var s := _pollen[i]
		var phase := fposmod(_seconds / PERIOD * (2 if i % 3 else 1) + s.w, 1.0)
		var point := Vector2(646 + s.x * 282, 461 + s.y * 73)
		point += Vector2(27 * phase + 3 * sin(phase * TAU + s.y * 8), -29 * phase)
		var radius := 0.64 + 0.86 * s.z
		var alpha := 0.62 * pow(sin(PI * phase), 1.5)
		if alpha < 0.014: continue
		var halo := Vector2(5.2, 4.2) * radius
		var dot := Vector2(1.25, 1.25) * radius
		draw_texture_rect(_glow, Rect2(point - halo, 2 * halo), false, Color(GOLD, alpha * 0.43))
		draw_texture_rect(_core, Rect2(point - dot, 2 * dot), false, Color(GOLD.lerp(PALE, 0.53), alpha))
