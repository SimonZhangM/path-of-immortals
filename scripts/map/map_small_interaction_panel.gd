extends PanelContainer
## UI-jiaohu-size-small: shared seven-peak short-message layout.
const HARMONY = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
var content: Control
var title: Label
var body: Label
var action: Button
var error_label: Label
var _glyph_bounds := {}

func _init() -> void:
	var detail_art := StyleBoxTexture.new()
	detail_art.texture = load("res://assets/UI-jiaohu-size-small.webp")
	detail_art.set_content_margin_all(0)
	add_theme_stylebox_override("panel",detail_art)
	var frame := ShaderMaterial.new()
	frame.shader = preload("res://scripts/ui/map_small_frame.gdshader")
	frame.set_shader_parameter("key_frame", preload("res://assets/tanchuang-tongyong-2jibiankuang.webp"))
	material = frame
	content = Control.new()
	add_child(content)
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body = Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	for label in [title,body]:
		label.add_theme_font_override("font",HARMONY)
		label.add_theme_color_override("font_color",Color("fff3cd"))
		content.add_child(label)
	action = Button.new()
	action.text = "返回"
	action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	action.focus_mode = FOCUS_NONE
	action.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	action.add_theme_font_override("font",HARMONY)
	action.add_theme_color_override("font_color",Color("fff3cd"))
	for state in ["normal","hover","pressed"]:
		var button_art := StyleBoxTexture.new()
		button_art.texture = load("res://assets/UI-start-button1.webp")
		button_art.set_content_margin_all(0)
		button_art.modulate_color = Color(1.12,1.12,1.12) if state=="hover" else (Color(0.9,0.9,0.9) if state=="pressed" else Color.WHITE)
		action.add_theme_stylebox_override(state,button_art)
	action.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	content.add_child(action)
	action.set_anchors_preset(PRESET_CENTER_BOTTOM)
	error_label = Label.new()
	error_label.add_theme_font_override("font",HARMONY)
	error_label.add_theme_color_override("font_color",Color("ffb9a8"))
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.hide()
	content.add_child(error_label)

func layout_for(factor: float) -> void:
	var panel_art: StyleBoxTexture = get_theme_stylebox("panel")
	custom_minimum_size = panel_art.texture.get_size()*factor
	# Artwork coordinates: inner frame x=70..672, header y=77..179.
	# Use visible strokes so the font's ascent padding does not alter the gaps.
	var title_size := maxi(1,roundi(32.0*factor))
	var body_size := maxi(1,roundi(26.0*factor))
	title.add_theme_font_size_override("font_size",title_size)
	body.add_theme_font_size_override("font_size",body_size)
	var title_ink := ink_bounds(title.text,title_size)
	var body_ink := ink_bounds(body.text,body_size)
	var gap := (102.0*factor-(title_ink.y-title_ink.x))*0.5
	var content_left := 70.0*factor+gap
	var content_width := 602.0*factor-2.0*gap
	title.position = Vector2(content_left,77.0*factor+gap-title_ink.x)
	title.size = Vector2(content_width,HARMONY.get_height(title_size))
	body.position = Vector2(content_left,179.0*factor+gap-body_ink.x)
	body.size = Vector2(content_width,351.0*factor-body.position.y)
	action.add_theme_font_size_override("font_size",roundi(26.0*factor))
	action.custom_minimum_size = Vector2(236,64)*factor
	action.offset_left = -118.0*factor
	action.offset_right = 118.0*factor
	action.offset_top = -164.0*factor
	action.offset_bottom = -100.0*factor
	error_label.position = Vector2(content_left,320.0*factor)
	error_label.size = Vector2(content_width,40.0*factor)
	error_label.add_theme_font_size_override("font_size",maxi(1,roundi(20.0*factor)))

func ink_bounds(text: String, font_size: int) -> Vector2:
	var server := TextServerManager.get_primary_interface()
	var rid: RID = HARMONY.get_rids()[0]
	var top := INF
	var bottom := -INF
	for character in text:
		var glyph := server.font_get_glyph_index(rid,font_size,character.unicode_at(0),0)
		var bounds := _glyph_vertical_bounds(server,rid,font_size,glyph)
		if bounds.y<=bounds.x: continue
		top=minf(top,bounds.x)
		bottom=maxf(bottom,bounds.y)
	if not is_finite(top): return Vector2(0,HARMONY.get_height(font_size))
	return Vector2(top,bottom)+Vector2.ONE*HARMONY.get_ascent(font_size)

func _glyph_vertical_bounds(server: TextServer, rid: RID, font_size: int, glyph: int) -> Vector2:
	var key := "%s:%s:%s" % [rid.get_id(),font_size,glyph]
	if _glyph_bounds.has(key): return _glyph_bounds[key]
	var glyph_scale := Vector2i(font_size,0)
	server.font_render_glyph(rid,glyph_scale,glyph)
	var offset := server.font_get_glyph_offset(rid,glyph_scale,glyph)
	var glyph_size := server.font_get_glyph_size(rid,glyph_scale,glyph)
	var bounds := Vector2(offset.y,offset.y+glyph_size.y)
	var texture_index := server.font_get_glyph_texture_idx(rid,glyph_scale,glyph)
	if texture_index>=0:
		var image := server.font_get_texture_image(rid,glyph_scale,texture_index)
		var region := Rect2i(server.font_get_glyph_uv_rect(rid,glyph_scale,glyph))
		if image!=null and region.has_area():
			var ink_top := region.size.y
			var ink_bottom := 0
			for y in region.size.y:
				for x in region.size.x:
					if image.get_pixel(region.position.x+x,region.position.y+y).a>0.5:
						ink_top=mini(ink_top,y)
						ink_bottom=maxi(ink_bottom,y+1)
						break
			if ink_bottom>ink_top:
				bounds=Vector2(offset.y+ink_top,offset.y+ink_bottom)
	_glyph_bounds[key]=bounds
	return bounds

