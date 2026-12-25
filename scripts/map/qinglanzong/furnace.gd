extends Node2D
## Baicao Peak furnace. Both regions use native artwork coordinates below the routes.
const NOISE := preload("res://assets/map-hepandaotian-ripples.png")
const CYCLE := 16.0
var _time := 0.0
var _patches: Array[Sprite2D] = []

func _ready() -> void:
	var bg := get_parent() as Sprite2D
	if not bg or not bg.texture or bg.centered or bg.texture.get_size() != Vector2(2516, 1884):
		push_error("Qinglanzong: check furnace alignment after changing the background")
		set_process(false)
		return
	_patch(bg, "Fire", Rect2(2035, 982, 45, 42), preload("fire.gdshader"))
	_patch(bg, "Smoke", Rect2(2017, 807, 130, 110), preload("smoke.gdshader"))

func _patch(bg: Sprite2D, label: String, rect: Rect2, effect: Shader) -> void:
	var region := Sprite2D.new()
	region.name = label
	region.centered = false
	region.position = rect.position
	region.texture = bg.texture
	region.region_enabled = true
	region.region_rect = rect
	var surface := ShaderMaterial.new()
	surface.shader = effect
	surface.set_shader_parameter(&"randoms", NOISE)
	region.material = surface
	add_child(region)
	_patches.append(region)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_time = fposmod(_time + delta, CYCLE)
	for patch in _patches:
		patch.set_instance_shader_parameter(&"elapsed", _time)
