extends Control

signal dismissed

const DURATION := 1.5
const FADE_DURATION := 0.5
const RANKS := [
	"base.cultivation.mortal", "base.cultivation.qi_refining", "base.cultivation.foundation",
	"base.cultivation.golden_core", "base.cultivation.nascent_soul", "base.cultivation.spirit_transformation",
]
# Extents of the lettering in each untrimmed painting, measured from the center.
const TEXT_EDGE := [
	Vector2(0.524, 0.53), Vector2(0.47, 0.42), Vector2(0.527, 0.54),
	Vector2(0.41, 0.393), Vector2(0.547, 0.534), Vector2(0.52, 0.56),
]
var _aura := preload("res://scripts/ui/victory_aura.gd").new()
var _rim := preload("res://scripts/ui/victory_rim.gd").new()
var _gilding := ShaderMaterial.new()
var _fade: Tween
var _tier := 0
var artwork: TextureRect
var timer: Timer
var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/victory_banners.json"))

func _init() -> void:
	name = "VictoryBanner"
	z_index = 45
	mouse_filter = MOUSE_FILTER_STOP
	hide()
	var shade := ColorRect.new()
	shade.name = "VictoryShade"
	shade.color = Color(0, 0, 0, 0.5)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_aura)
	artwork = TextureRect.new()
	artwork.name = "VictoryArtwork"
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	artwork.texture_filter = TEXTURE_FILTER_LINEAR
	_gilding.shader = preload("res://scripts/ui/victory_gilding.gdshader")
	artwork.material = _gilding
	artwork.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(artwork)
	add_child(_rim)
	timer = Timer.new()
	timer.one_shot = true
	timer.ignore_time_scale = true
	timer.wait_time = DURATION
	add_child(timer)
	timer.timeout.connect(dismiss)
	resized.connect(_layout)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "battle_decorations", _set_decorations)

func _set_decorations(enabled: bool) -> void:
	_rim.visible = enabled
	_aura.visible = enabled
	artwork.material = _gilding if enabled else null
	if enabled and visible:
		_rim.prepare(_tier)
		_aura.prepare(_tier)

func present(rank_id: String) -> void:
	reset()
	_tier = maxi(0, RANKS.find(rank_id))
	artwork.texture = BattleActionButton.trimmed_art(paths[RANKS[_tier]])
	if _rim.visible:
		_rim.prepare(_tier)
		_aura.prepare(_tier)
	_gilding.set_shader_parameter("title_bounds", TEXT_EDGE[_tier])
	_animate(0.0)
	modulate.a = 0.0
	show()
	_layout()
	var total := FADE_DURATION + DURATION
	_fade = create_tween().set_ignore_time_scale(true).set_parallel()
	_fade.tween_property(self, "modulate:a", 1.0, FADE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade.tween_callback(timer.start).set_delay(FADE_DURATION)
	_fade.tween_method(_animate, 0.0, total, total)

func _animate(age: float) -> void:
	if not _rim.visible: return
	_gilding.set_shader_parameter("age", age)
	_aura.t = age
	_rim.t = age
	_aura.queue_redraw()
	_rim.queue_redraw()

func reset() -> void:
	if _fade != null:
		_fade.kill()
		_fade = null
	timer.stop()
	hide()

func _layout() -> void:
	# Enlarge both dimensions by 50%, preserving the previous visual center.
	artwork.size = Vector2(size.x * 0.44, size.y * 0.34) * 1.5
	artwork.position = Vector2(size.x * 0.5, size.y * 0.43) - artwork.size * 0.5
	if artwork.texture != null:
		_rim.fit(artwork)
		_aura.transform = _rim.transform

func dismiss() -> void:
	if not visible: return
	reset()
	dismissed.emit()

func _input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		get_viewport().set_input_as_handled()
		if event.pressed: dismiss()
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()
