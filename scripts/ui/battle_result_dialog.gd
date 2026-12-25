extends MapExitDialog
## Keep the result actions, errors and modal input on the existing dialog.
## Only a combat defeat replaces the small frame with the player's realm art.

const RANKS := preload("res://scripts/ui/battle_victory_banner.gd").RANKS
const Particles := preload("res://scripts/ui/defeat_particles.gd")
const IMPACT_HOLD := 0.235
const END := 2.86
const GRID := Vector2(1086, 362)
static var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/defeat_banners.json"))

var banner := Node2D.new()
var artwork := Sprite2D.new()
var _silver := ShaderMaterial.new()
var _rear := Particles.new()
var _front := Particles.new()
var _fracture := preload("res://scripts/ui/defeat_fracture.gd").new()
var _actions: HBoxContainer
var _normal_shade: Color
var _normal_gap: int
var _rank_id := ""
var _animation: Tween
var _age := 0.0
var _decorations := true

func _init() -> void:
	super()
	use_board_change_art()
	_normal_shade = shade.color
	_actions = confirm_button.get_parent()
	_normal_gap = _actions.get_theme_constant("separation")
	banner.name = "DefeatBanner"
	banner.hide()
	add_child(banner)
	move_child(banner, canvas.get_index())
	_rear.behind = true
	banner.add_child(_rear)
	# Keep the complete transparent canvas so every emission site stays aligned.
	artwork.centered = false
	artwork.texture_filter = TEXTURE_FILTER_LINEAR
	_silver.shader = preload("res://scripts/ui/defeat_silver.gdshader")
	artwork.material = _silver
	banner.add_child(artwork)
	banner.add_child(_front)
	banner.add_child(_fracture)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "battle_decorations", _set_decorations)

func _set_decorations(enabled: bool) -> void:
	_decorations = enabled
	artwork.material = _silver if enabled else null
	_rear.visible = enabled and _rear.tier >= 3
	_front.visible = enabled and _front.tier != 2
	_fracture.visible = enabled and _front.tier == 2

func set_defeat_banner(rank_id: String) -> void:
	if rank_id == _rank_id: return
	_rank_id = rank_id
	if _animation != null:
		_animation.kill()
		_animation = null
	var tier := maxi(0, RANKS.find(rank_id))
	var path: String = paths.get(RANKS[tier], "")
	artwork.texture = load(path) if not rank_id.is_empty() and ResourceLoader.exists(path) else null
	banner.visible = artwork.texture != null
	backing.visible = not banner.visible
	message.visible = not banner.visible
	_actions.add_theme_constant_override("separation", 28 if banner.visible else _normal_gap)
	if not banner.visible:
		shade.color = _normal_shade
		canvas.modulate.a = 1.0
		canvas.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
		_layout()
		return
	artwork.scale = GRID / artwork.texture.get_size()
	_rear.tier = tier
	_front.tier = tier
	_set_decorations(_decorations)
	_animate(-IMPACT_HOLD)
	_animation = create_tween().set_ignore_time_scale(true)
	_animation.tween_method(_animate, -IMPACT_HOLD, END, END + IMPACT_HOLD)

func _animate(age: float) -> void:
	_age = age
	shade.color = Color(0.012, 0.022, 0.046, 0.63 * smoothstep(0.0, 0.44, age))
	banner.modulate.a = smoothstep(0.065, 0.365, age)
	if _decorations: _silver.set_shader_parameter("age", age)
	for layer in [_rear, _front, _fracture]:
		if layer.visible:
			layer.t = age
			layer.queue_redraw()
	canvas.modulate.a = smoothstep(0.70, 1.04, age)
	# Keep the shield over the battlefield, but never let an invisible button fire.
	canvas.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if canvas.modulate.a < 0.35 else MOUSE_BEHAVIOR_INHERITED
	_layout()

func _layout() -> void:
	super()
	if not banner.visible: return
	var fall := 1.0 - clampf((_age - 0.045) / 0.39, 0.0, 1.0)
	var drop := -31.0 * pow(fall, 2.6) + 3.5 * exp(-pow((_age - 0.401) / 0.091, 2.0))
	banner.scale = Vector2.ONE * (size.x * 0.60 / GRID.x)
	banner.position = size * Vector2(0.5, 0.43) + Vector2.DOWN * drop - GRID * banner.scale * 0.5
	canvas.position.y = size.y * 0.674 + (10.0 * (1.0 - canvas.modulate.a) - canvas.size.y * 0.5) * canvas.scale.y
