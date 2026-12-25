extends MapExitDialog
## A blocked route is informational. Its only action follows the cancel path.

const HARMONY = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
const PREFIX := "前往 "
var _route_title := RichTextLabel.new()
var _place_font: SystemFont = preload("res://scripts/ui/ui_fonts.gd").simsun()

func _init() -> void:
	super()
	backing.texture = (backing.texture as AtlasTexture).atlas
	backing.size = Vector2(560, 342)
	backing.position = (DESIGN_SIZE - backing.size) * 0.5
	var frame := ShaderMaterial.new()
	frame.shader = preload("res://scripts/ui/map_travel_frame.gdshader")
	frame.set_shader_parameter("key_frame", preload("res://assets/tanchuang-tongyong-2jibiankuang.webp"))
	frame.set_shader_parameter("chat", preload("res://assets/map-event-chatframe.webp"))
	backing.material = frame
	for label in [heading, message, error_label, confirm_button.get_node("Caption"), cancel_button.get_node("Caption")]:
		label.add_theme_font_override("font", HARMONY)
	heading.add_theme_color_override("font_color", Color("ffe3a0"))
	heading.position.y = 33
	_route_title.position = heading.position
	_route_title.size = heading.size
	_route_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_route_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_route_title.scroll_active = false
	_route_title.mouse_filter = MOUSE_FILTER_IGNORE
	_route_title.add_theme_font_override("normal_font", HARMONY)
	_route_title.add_theme_font_size_override("normal_font_size", heading.get_theme_font_size("font_size"))
	_route_title.add_theme_color_override("default_color", heading.get_theme_color("font_color"))
	canvas.add_child(_route_title)
	message.add_theme_color_override("font_color", Color("fff8e8"))
	error_label.add_theme_font_size_override("font_size", 20)
	error_label.position.x = 38
	error_label.size = Vector2(464, 48)
	confirm_button.position = Vector2(84, 237)
	cancel_button.position.y = confirm_button.position.y

func present(title: String) -> void:
	message.text = "确定离开这里吗？"
	message.position.y = 143
	error_label.position.y = 185
	confirm_button.show()
	cancel_button.position.x = 296
	cancel_button.get_node("Caption").text = "取消"
	super(title)
	# Keep the plain heading for non-route prompts and center both fonts as one line.
	_route_title.clear()
	_route_title.visible = title.begins_with(PREFIX)
	heading.visible = not _route_title.visible
	if _route_title.visible:
		_route_title.push_font_size(message.get_theme_font_size("font_size"))
		_route_title.push_color(Color.WHITE)
		_route_title.add_text(PREFIX)
		_route_title.pop()
		_route_title.pop()
		_route_title.push_font(_place_font)
		_route_title.add_text(title.trim_prefix(PREFIX))
		_route_title.pop()

func show_blocked(hint: String) -> void:
	set_busy(false)
	confirm_button.disabled = true
	confirm_button.hide()
	cancel_button.position.x = (DESIGN_SIZE.x - cancel_button.size.x) * 0.5
	cancel_button.get_node("Caption").text = "我知道了"
	message.text = "暂时无法通行"
	message.position.y = 126
	error_label.position.y = 172
	error_label.text = hint
	_layout()
