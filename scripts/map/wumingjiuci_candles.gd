extends Sprite2D
const Options := preload("res://scripts/settings/game_settings.gd")

const FLAME_SHADER := preload("res://scripts/map/wumingjiuci_candle.gdshader")

# Source pixels: wick x/y, nominal height, static highlight half-width.
const LIGHTS = [
	# Stone door and upper terrace
	Vector4(1000, 74, 13, 3), Vector4(1671, 74, 14, 3),
	Vector4(1048.5, 186, 17, 4), Vector4(1644.5, 188, 16, 3.5),
	Vector4(1051.5, 327, 12, 3),
	# Lion stairs, outer wall lights and two candles on bronze stands
	Vector4(1225.5, 495, 20, 5.5), Vector4(1254.5, 481, 14, 2.5),
	Vector4(1434, 485, 13, 2.5), Vector4(1474.5, 504, 21, 5.5),
	# West offerings
	Vector4(782, 850, 11, 2.6), Vector4(823, 854, 12, 2.5),
	Vector4(779.5, 893, 10, 2.1), Vector4(804, 936, 9, 2.0),
	# Statue and main offering table
	Vector4(1138, 869, 11, 2.4), Vector4(1560.5, 868, 12, 3.0),
	Vector4(1158.5, 943, 14, 2.4), Vector4(1539, 947, 15, 2.6),
	Vector4(1243, 941, 12, 2.1), Vector4(1281, 947, 12, 2.4),
	Vector4(1392, 954, 8, 1.8), Vector4(1406, 946, 10, 2.4), Vector4(1452, 948, 12, 2.8),
	# East of the statue and side chapel
	Vector4(1670, 769, 9, 1.8), Vector4(1686.5, 766, 12, 2.0),
	Vector4(1717.5, 766, 13, 2.1), Vector4(1934.5, 844, 12, 2.5),
	Vector4(2168, 805, 12, 2.1), Vector4(2190.5, 805, 11, 2.0),
	Vector4(2434, 779, 14, 2.2), Vector4(2368, 847, 13, 2.4),
	Vector4(2511.5, 915, 12, 2.1), Vector4(2576.5, 940, 14, 3.1),
	# South gate
	Vector4(1495, 1314, 11, 2.2)
]


func _ready() -> void:
	# Keep one shared material. Only the small rectangle around each wick is shaded.
	var shared := ShaderMaterial.new()
	shared.shader = FLAME_SHADER
	for wick: Vector4 in LIGHTS:
		var radius := ceilf(wick.z * 3.5)
		var center := Vector2(wick.x, wick.y - wick.z * 0.4).floor()
		var flame := Sprite2D.new()
		flame.centered = false
		flame.position = center - Vector2.ONE * radius
		flame.texture = texture
		flame.region_enabled = true
		flame.region_rect = Rect2(flame.position, Vector2.ONE * radius * 2.0)
		flame.material = shared
		flame.set_instance_shader_parameter(&"wick", wick)
		add_child(flame)
		Options.watch_effect(flame, "map_environment", flame.set_visible)
