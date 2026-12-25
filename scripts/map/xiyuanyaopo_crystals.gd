extends Sprite2D
const Options := preload("res://scripts/settings/game_settings.gd")
## The two blue deposits in the 2896 × 1629 painting share a local clock.

const PERIOD := 12.0
var _glints: Array[Sprite2D] = []
var glints := ShaderMaterial.new()
var _particles := true
var elapsed := 0.0

func _ready() -> void:
	glints.shader = preload("res://scripts/map/pangenyouku_crystal.gdshader")
	# Main and secondary facet positions, then peak seconds, scale and blue tint.
	_add_deposit(&"WestCrystal", Vector4(238, 1019, 206, 1074), Vector4(1.30, 7.80, 1.32, 0))
	_add_deposit(&"EastCrystal", Vector4(2564, 771, 2596, 797), Vector4(4.16, 10.23, 1.23, 0))
	visibility_changed.connect(_sync_processing)
	Options.watch_effect(self, "map_particles", _set_particles)

func _add_deposit(node_name: StringName, facets: Vector4, schedule: Vector4) -> void:
	var first := Vector2(facets.x, facets.y)
	var second := Vector2(facets.z, facets.w)
	var bounds := Rect2(first, second - first).abs().grow(ceilf(78.0 * schedule.z))
	var light := Sprite2D.new()
	light.name = node_name
	light.centered = false
	light.texture = texture
	light.position = bounds.position
	light.region_enabled = true
	light.region_rect = bounds
	light.material = glints
	light.set_instance_shader_parameter(&"facets", facets)
	light.set_instance_shader_parameter(&"schedule", schedule)
	add_child(light)
	_glints.append(light)

func _set_particles(enabled: bool) -> void:
	_particles = enabled
	for light in _glints: light.visible = enabled
	_sync_processing()

func _sync_processing() -> void:
	set_process(is_visible_in_tree() and _particles)

func _process(delta: float) -> void:
	elapsed = fposmod(elapsed + delta, PERIOD)
	glints.set_shader_parameter(&"elapsed", elapsed)
