extends "breeze.gd"

const Architecture := preload("architecture.gd")
var _face := ShaderMaterial.new()

func _ready() -> void:
	super._ready()
	if not has_node("Banners"):
		return
	var shapes := Architecture.new()
	var solid := MeshInstance2D.new()
	solid.name = "Architecture"
	solid.texture = _background.texture
	solid.z_index = 4
	_face.shader = preload("near.gdshader")
	_face.set_shader_parameter(&"detail", shapes.build(solid))
	_face.set_shader_parameter(&"weights", ImageTexture.create_from_image(_wind_grid))
	_wind_grid = null
	solid.material = _face
	add_child(solid)
	# One mesh, one material, two passes. The second pass only covers the
	# front threads and the section on top of the wall in the main hall.
	_cloth.set_shader_parameter(&"hems", shapes.streamers())
	var silk := MeshInstance2D.new()
	silk.name = "NearBanners"
	silk.mesh = $Banners.mesh
	silk.material = _cloth
	silk.texture = _background.texture
	silk.z_index = 4
	add_child(silk)
	silk.set_instance_shader_parameter(&"near_pass", true)
	_background.ready.connect(_place_lights, CONNECT_ONE_SHOT)
	_update_wind()

func _place_lights() -> void:
	# Keep the original flames burning on the lamps and offering stands.
	for light in _background.get_children():
		if light is Sprite2D and light.material != null and light.material.shader == _background.FLAME_SHADER:
			var wick: Vector4 = light.get_instance_shader_parameter(&"wick")
			if Vector2(wick.x, wick.y) == Vector2(1560.5, 868):
				# N34: erase the painted glow behind the sign. Only the flame
				# belongs in front. Both draws follow the same visibility switch.
				var fire := light.duplicate(0) as Sprite2D
				fire.position = Vector2.ZERO
				fire.z_index = 4
				light.add_child(fire)
				light.set_instance_shader_parameter(&"lamp_pass", 1)
				fire.set_instance_shader_parameter(&"wick", wick)
				fire.set_instance_shader_parameter(&"lamp_pass", 2)
				continue
			if wick.y >= 320. and wick.y <= 960. and wick.x >= 1048. and wick.x <= 2191.:
				light.z_index = 4

func _update_wind() -> void:
	super._update_wind()
	if _face.shader != null:
		_face.set_shader_parameter(&"phase", _time / CYCLE)
