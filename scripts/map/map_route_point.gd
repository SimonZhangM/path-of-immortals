@tool
class_name MapRoutePoint
extends Sprite2D

@export var point_id: String = ""
@export var location_note: String = ""
## Move only the Alt plaque in map units when a long name would cross the edge.
@export var nameplate_offset_x := 0.0
const NAMEPLATE_ART := preload("res://assets/map-ui-didian.png")
const NAMEPLATE_FONT := preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
const NAMEPLATE_REGION := Rect2(29, 19, 206, 82)
const NAME_FONT_SIZE := 42
var _nameplate: NinePatchRect
var _location_names_requested := false

func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _ready() -> void:
	if Engine.is_editor_hint(): return
	for child in get_children():
		_watch_sign(child)
	child_entered_tree.connect(_watch_sign)

func _is_sign_node(child: Node) -> bool:
	return child is Sprite2D and (child.name in [&"Sign", &"QuestSign"] or bool(child.get_meta("quest_sign", false)))

func _watch_sign(child: Node) -> void:
	if _is_sign_node(child) and not child.visibility_changed.is_connected(_refresh_held_name):
		child.visibility_changed.connect(_refresh_held_name, CONNECT_DEFERRED)
		child.tree_exited.connect(_refresh_held_name, CONNECT_DEFERRED)
		if _location_names_requested: _refresh_held_name.call_deferred()

func _refresh_held_name() -> void:
	if _location_names_requested and is_inside_tree(): show_location_name(true)

func show_location_name(enabled: bool) -> void:
	_location_names_requested = enabled
	if enabled:
		var any_visible := false
		for child in get_children():
			if _is_sign_node(child) and (child as Sprite2D).is_visible_in_tree():
				any_visible = true
				break
		enabled = any_visible
	var caption := location_note.strip_edges()
	if caption.is_empty(): return
	if enabled and _nameplate == null:
		_nameplate = NinePatchRect.new()
		_nameplate.name = "LocationNameplate"
		_nameplate.texture = NAMEPLATE_ART
		_nameplate.region_rect = NAMEPLATE_REGION
		_nameplate.patch_margin_left = 30
		_nameplate.patch_margin_right = 30
		_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Points are at z=2 and the player at z=3 in MapContent.
		_nameplate.z_index = 2
		add_child(_nameplate)
		var label := Label.new()
		var text_material := ShaderMaterial.new()
		text_material.shader = preload("res://scripts/map/map_nameplate_text.gdshader")
		label.material = text_material
		label.texture_filter = TEXTURE_FILTER_LINEAR
		label.oversampling_with_scale = OVERSAMPLING_WITH_SCALE_DISABLED
		label.text = caption
		label.add_theme_font_override("font", NAMEPLATE_FONT)
		label.add_theme_font_size_override("font_size", NAME_FONT_SIZE)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nameplate.add_child(label)
		_nameplate.size = Vector2(maxf(NAMEPLATE_REGION.size.x, label.get_minimum_size().x + 46), NAMEPLATE_REGION.size.y)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# Use map units for legibility across the different route-dot scales.
		var sx := scale.x if absf(scale.x) > 0.001 else 0.001
		var sy := scale.y if absf(scale.y) > 0.001 else 0.001
		_nameplate.scale = Vector2(0.54 / sx, 0.54 / sy)
		_nameplate.position = get_rect().get_center() - _nameplate.size * _nameplate.scale * 0.5
		_nameplate.position.x += nameplate_offset_x / sx
	if _nameplate != null:
		_nameplate.visible = enabled
		self_modulate.a = 0.0 if enabled else 1.0

func present_exploration(revealed: bool, visited: bool) -> void:
	visible = revealed
	# Material affects this Sprite only: child road signs retain their own colors.
	if visited:
		material = null
	elif material == null:
		var gray := ShaderMaterial.new()
		gray.shader = preload("res://scripts/map/map_unvisited_point.gdshader")
		material = gray

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray(["请为地图节点填写稳定的Point Id。移动节点只需修改Position。"] if point_id.is_empty() else [])
