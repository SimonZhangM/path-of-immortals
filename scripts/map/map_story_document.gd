extends Control
## Readable story documents; the quest controller owns progress and persistence.
signal continued
const FONT = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
const TITLE_EMBOLDEN := 0.7
var panel: PanelContainer
var title: Label
var body: Control
var action: Button
var error_label: Label
var _letter_controls: Array = []
var _small_center: CenterContainer
var _small_panel: PanelContainer

func _init() -> void:
	name = "StoryDocument"
	z_index = 46
	mouse_filter = MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.01,0.02,0.03,0.7)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = PanelContainer.new()
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/UI-tanchuang-letter-bg.webp")
	style.set_content_margin_all(0)
	panel.add_theme_stylebox_override("panel",style)
	add_child(panel)
	var content := Control.new()
	panel.add_child(content)
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var kai := SystemFont.new()
	kai.font_names = PackedStringArray(["KaiTi","楷体","STKaiti","serif"])
	# The installed KaiTi has a regular face only; use explicit synthetic weight.
	var title_font := FontVariation.new()
	title_font.base_font = kai
	title_font.variation_embolden = TITLE_EMBOLDEN
	title.add_theme_font_override("font",title_font)
	title.add_theme_font_size_override("font_size",36)
	title.add_theme_color_override("font_color",Color("493014"))
	content.add_child(title)
	body = RichTextLabel.new()
	body.bbcode_enabled = false
	body.add_theme_font_override("normal_font",FONT)
	body.add_theme_font_size_override("normal_font_size",23)
	body.add_theme_color_override("default_color",Color("2d2416"))
	body.add_theme_constant_override("line_separation",4)
	content.add_child(body)
	error_label = Label.new()
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.add_theme_color_override("font_color",Color("8b2520"))
	error_label.hide()
	content.add_child(error_label)
	action = Button.new()
	var choice_style = preload("res://scripts/map/map_task_choice_style.gd")
	choice_style.apply(action)
	action.custom_minimum_size = choice_style.DEFAULT_SIZE*0.8
	action.add_theme_font_size_override("font_size",19)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var button_style: StyleBoxTexture = action.get_theme_stylebox(state)
		button_style.content_margin_left *= 0.8
		button_style.content_margin_right *= 0.8
		button_style.content_margin_bottom *= 0.8
	action.focus_mode = FOCUS_NONE
	action.pressed.connect(func(): continued.emit())
	content.add_child(action)
	_letter_controls = [panel,title,body,action,error_label]
	_small_center = CenterContainer.new()
	_small_center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_small_center)
	_small_center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_small_panel = preload("res://scripts/map/map_small_interaction_panel.gd").new()
	_small_panel.action.pressed.connect(func(): continued.emit())
	_small_center.add_child(_small_panel)
	_small_center.hide()
	resized.connect(_layout)
	hide()

func present(document: Dictionary) -> void:
	var small: bool = document.get("layout","")=="small"
	_letter_controls[0].visible = not small
	_small_center.visible = small
	panel = _small_panel if small else _letter_controls[0]
	title = _small_panel.title if small else _letter_controls[1]
	body = _small_panel.body if small else _letter_controls[2]
	action = _small_panel.action if small else _letter_controls[3]
	error_label = _small_panel.error_label if small else _letter_controls[4]
	title.text = document.title
	body.text = document.body
	if body is RichTextLabel: body.scroll_to_line(0)
	action.text = document.get("button","继续")
	error_label.hide()
	show()
	_layout()
	# Text wrapping and the centered container publish their minima after layout.
	_layout.call_deferred()

func show_error(message: String) -> void:
	error_label.text = message
	error_label.show()

func _layout() -> void:
	if _small_center!=null and _small_center.visible:
		var factor := minf(size.x/2560.0,size.y/1440.0)
		if is_inside_tree():
			var pixels := get_viewport_transform().get_scale().abs()
			factor = minf(factor,1.0/maxf(pixels.x,pixels.y))
		_small_panel.layout_for(factor)
		return
	var factor := minf(size.x/1920.0,size.y/1080.0)
	panel.scale = Vector2.ONE*factor
	panel.size = Vector2(880,880.0*1189.0/1323.0)
	var art_scale := panel.size.x/1323.0
	title.position = Vector2(190,78)*art_scale+Vector2(2,0)
	title.size = Vector2(943,96)*art_scale
	var character_width := FONT.get_string_size("字",HORIZONTAL_ALIGNMENT_LEFT,-1,body.get_theme_font_size("normal_font_size")).x
	# Remove the unused fraction of a CJK column before centering the text block.
	var requested_width := 1133.0*art_scale+character_width
	var body_width := floorf(requested_width/character_width)*character_width
	body.position = Vector2((panel.size.x-body_width)/2,230.0*art_scale)
	body.size = Vector2(body_width,635.0*art_scale)
	action.size = preload("res://scripts/map/map_task_choice_style.gd").DEFAULT_SIZE*0.8
	action.position = Vector2((panel.size.x-action.size.x)/2+2,panel.size.y-126)
	error_label.position = Vector2(body.position.x,panel.size.y-165)
	error_label.size = Vector2(body.size.x,38)
	panel.position = (size-panel.size*factor)*0.5
