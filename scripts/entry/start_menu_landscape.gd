extends Node2D
## Start-menu landscapes share the same crop, visibility, and presentation clock.
const Settings = preload("res://scripts/settings/game_settings.gd")
const PERIOD := 12.0
const FRAME := Vector2(960, 540)
const PALE := Color(1.0, 0.975, 0.845)

var _photo: TextureRect
var _weather: ShaderMaterial
var _seconds := 0.0
var _glow: Texture2D
var _core: Texture2D

func _ready() -> void:
	_photo = get_parent() as TextureRect
	_photo.resized.connect(_fit)
	visibility_changed.connect(_sync_visibility)
	Settings.watch_effect(self, "ui_particles", set_visible)
	_sync_visibility()

func _sync_visibility() -> void:
	var active := is_visible_in_tree()
	set_process(active)
	if not active:
		if _photo.material == _weather: _photo.material = null
		return
	if _weather == null:
		_weather = ShaderMaterial.new()
		_build()
		_weather.set_shader_parameter("randoms", load("res://assets/start_menu_coast/noise.png"))
		_build_lights()
	_photo.material = _weather
	_fit()

func _build() -> void:
	pass

func _fit() -> void:
	# Use the same source crop as TextureRect.STRETCH_KEEP_ASPECT_COVERED.
	var source := _photo.texture.get_size()
	var ratio := _photo.size / source
	var covered := source * maxf(ratio.x, ratio.y)
	scale = covered / FRAME
	position = (_photo.size - covered) * 0.5

func _process(delta: float) -> void:
	_seconds = fmod(_seconds + delta, PERIOD)
	_weather.set_shader_parameter("seconds", _seconds)
	queue_redraw()

func _build_lights() -> void:
	var halo := Image.create_empty(96, 96, false, Image.FORMAT_RGBA8)
	var dot := Image.create_empty(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var r := Vector2(x - 47.5, y - 47.5).length() / 48.0
			halo.set_pixel(x, y, Color(1, 1, 1, maxf(0.0, exp(-5.7 * r * r) - 0.004)))
			dot.set_pixel(x, y, Color(1, 1, 1, 1.0 - smoothstep(0.23, 0.92, r)))
	halo.generate_mipmaps()
	dot.generate_mipmaps()
	_glow = ImageTexture.create_from_image(halo)
	_core = ImageTexture.create_from_image(dot)

func _light(p: Vector2, w: float, h: float, color: Color, alpha: float) -> void:
	if alpha < 0.006: return
	var half_size := Vector2(w, h)
	draw_texture_rect(_glow, Rect2(p - half_size, 2 * half_size), false, Color(color, alpha))

func _fleck(p: Vector2, r: float, color: Color, alpha: float, height_factor := 1.25) -> void:
	if alpha < 0.025: return
	_light(p, 5.2 * r, 5.2 * r, color, alpha * 0.43)
	var half_size := Vector2(1.25 * r, height_factor * r)
	draw_texture_rect(_core, Rect2(p - half_size, 2 * half_size), false, Color(color.lerp(PALE, 0.53), alpha))

func _blink(p: Vector2, r: float, tint: Color, light: float) -> void:
	if light < 0.014: return
	_light(p, r * 1.84, r * 1.84, tint, 0.38 * light)
	_light(p, r * 1.55, r * 0.159, tint, 0.92 * light)
	_light(p, r * 0.13, r * 1.3, tint, 0.8 * light)
	_fleck(p, r * 0.26, PALE, light)
