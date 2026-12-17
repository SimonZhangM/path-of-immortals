extends Control
## Authored location artwork with data-positioned captions; no gameplay inference.
signal cancelled
signal marker_requested(marker_id: String)
const TextureMetrics = preload("res://scripts/map/map_texture_metrics.gd")
const HARMONY = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")

var canvas: Control
var return_button: Button
var progress_notice: Label
var labels: Dictionary = {}
var icons: Dictionary = {}
var marker_buttons: Dictionary = {}
var plates: Dictionary = {}
var detail_layer: Control
var detail_panel: PanelContainer
var detail_title: Label
var detail_body: Label
var detail_close: Button
var _detail_content: Control
var _geometry: Array[Control] = []
var _source_size := Vector2.ONE
var _native_content := Rect2()
var _kai := SystemFont.new()
var _description_font := FontVariation.new()
var _glyph_bounds: Dictionary = {}

func _init() -> void:
	name = "MapLocationView"
	z_index = 42
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_kai.font_names = PackedStringArray(["KaiTi", "楷体", "STKaiti", "serif"])
	_description_font.base_font = _kai
	_description_font.spacing_glyph = -1
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0.01,0.02,0.03,0.65)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(canvas)
	progress_notice = Label.new()
	progress_notice.mouse_filter = MOUSE_FILTER_IGNORE
	progress_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progress_notice.add_theme_color_override("font_color",Color("fff3cd"))
	progress_notice.add_theme_color_override("font_outline_color",Color("162f35"))
	progress_notice.add_theme_constant_override("outline_size",3)
	add_child(progress_notice)
	_build_detail()
	resized.connect(_layout)

func _ready() -> void:
	get_viewport().size_changed.connect(_layout)

func present(event: Dictionary) -> void:
	progress_notice.text = ""
	dismiss_detail()
	for child in canvas.get_children():
		canvas.remove_child(child)
		child.queue_free()
	_geometry.clear()
	labels.clear()
	icons.clear()
	marker_buttons.clear()
	plates.clear()
	var config: Dictionary = event.presentation
	_source_size = Vector2(config.source_size[0],config.source_size[1])
	_native_content = _rect(config.native_content_rect) if config.has("native_content_rect") else Rect2()
	var background := _image(Rect2(Vector2.ZERO,_source_size))
	background.texture = load(config.background)
	_caption("title",event.title,_rect(config.title_rect),int(config.title_font_size))
	_caption("description",event.description,_rect(config.description_rect),int(config.description_font_size))
	for marker: Dictionary in config.markers:
		if marker.has("plate_image"):
			var plate := _image(_rect(marker.plate_rect))
			plate.texture = load(marker.plate_image)
			plate.set_meta("source_rotation",int(marker.get("plate_rotation",0)))
			plates[marker.id] = plate
		elif marker.has("plate_rect"):
			var plate := Panel.new()
			plate.mouse_filter = MOUSE_FILTER_IGNORE
			plate.add_theme_stylebox_override("panel",_panel_style(Color("123d49f2"),Color("d7b76d")))
			_place(plate,_rect(marker.plate_rect))
		var text: String = marker.text
		if marker.get("vertical_text",false): text = "\n".join(text.replace("\n","").split(""))
		_caption(marker.id,text,_rect(marker.text_rect),int(marker.font_size),true)
		if not marker.get("icon_pending",false):
			var texture: Texture2D = load(marker.icon)
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = TextureMetrics.solid_rect(texture).grow(1).intersection(Rect2(Vector2.ZERO,texture.get_size()))
			var icon := _image(_rect(marker.icon_rect))
			icon.texture = atlas
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icons[marker.id] = icon
		if marker.has("rest") or marker.has("inspect"):
			var button := Button.new()
			button.focus_mode = FOCUS_NONE
			button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			for state in ["normal","hover","pressed","disabled","focus"]:
				button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
			if marker.has("plate_rect") and not marker.has("plate_image"):
				button.add_theme_stylebox_override("hover",_panel_style(Color(1,0.9,0.6,0.12),Color("ffe4a0")))
				button.add_theme_stylebox_override("pressed",_panel_style(Color(0,0,0,0.18),Color("fff1c0")))
			if plates.has(marker.id):
				var plate: TextureRect = plates[marker.id]
				button.mouse_entered.connect(func(): plate.modulate=Color(1.15,1.15,1.15))
				button.mouse_exited.connect(func(): plate.modulate=Color.WHITE)
			_place(button,_rect(marker.button_rect))
			if marker.has("inspect"):
				button.pressed.connect(func(): _show_detail(marker))
			else:
				button.pressed.connect(func(): marker_requested.emit(marker.id))
			marker_buttons[marker.id] = button
	return_button = Button.new()
	return_button.name = "ReturnToSect"
	return_button.focus_mode = FOCUS_NONE
	return_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	return_button.tooltip_text = "返回宗门总图"
	for state in ["normal","hover","pressed","disabled","focus"]:
		return_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	_place(return_button,_rect(config.return_rect))
	return_button.pressed.connect(func(): cancelled.emit())
	show()
	_layout()

static func _panel_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	return style

func _build_detail() -> void:
	detail_layer = Control.new()
	detail_layer.mouse_filter = MOUSE_FILTER_STOP
	detail_layer.z_index = 1
	add_child(detail_layer)
	detail_layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.01,0.02,0.03,0.52)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	detail_layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = MOUSE_FILTER_IGNORE
	detail_layer.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	detail_panel = preload("res://scripts/map/map_small_interaction_panel.gd").new()
	center.add_child(detail_panel)
	_detail_content = detail_panel.content
	detail_title = detail_panel.title
	detail_body = detail_panel.body
	detail_close = detail_panel.action
	detail_close.pressed.connect(dismiss_detail)
	detail_layer.hide()

func _show_detail(marker: Dictionary) -> void:
	detail_title.text = marker.text.replace("\n","")
	detail_body.text = marker.inspect.description
	detail_layer.show()
	_layout()

func dismiss_detail() -> bool:
	if detail_layer == null or not detail_layer.visible: return false
	detail_layer.hide()
	return true

static func _rect(values: Array) -> Rect2:
	return Rect2(values[0],values[1],values[2],values[3])

func _place(control: Control, rect: Rect2) -> void:
	canvas.add_child(control)
	control.set_meta("source_rect",rect)
	_geometry.append(control)

func _image(rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = MOUSE_FILTER_IGNORE
	_place(image,rect)
	return image

func _caption(id: String, text: String, rect: Rect2, font_size: int, marker_font := false) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP if marker_font or id=="title" else VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",HARMONY if marker_font else (_description_font if id=="description" else _kai))
	label.add_theme_color_override("font_color",Color("fff3cd"))
	label.add_theme_color_override("font_outline_color",Color("162f35"))
	label.add_theme_constant_override("outline_size",2)
	label.add_theme_constant_override("line_spacing",-2)
	label.set_meta("source_font_size",font_size)
	label.set_meta("center_glyphs",marker_font or id=="title")
	label.set_meta("glyph_padding",6.0 if marker_font else 0.0)
	_place(label,rect)
	labels[id] = label

func _layout() -> void:
	if canvas == null or _geometry.is_empty(): return
	var factor := minf(size.x/2560.0,size.y/1440.0)
	var pixels := get_viewport_transform().get_scale().abs() if is_inside_tree() else Vector2.ONE
	var native_scale := 1.0/maxf(pixels.x,pixels.y)
	factor = minf(factor,native_scale)
	detail_panel.layout_for(factor)
	progress_notice.add_theme_font_size_override("font_size",maxi(16,roundi(24*factor)))
	var notice_height := 44*factor
	if _native_content.has_area():
		# Keep the frame at one display pixel per texel. Only transparent padding may overflow.
		var fit := size/_native_content.size
		var zoom := minf(native_scale,minf(fit.x,fit.y))
		factor = 1.0
		canvas.size = _source_size
		canvas.scale = Vector2.ONE*zoom
		canvas.position = ((size*0.5-_native_content.get_center()*zoom)*pixels).round()/pixels
		var frame := Rect2(canvas.position+_native_content.position*zoom,_native_content.size*zoom)
		var notice_y := frame.end.y+6*zoom
		if notice_y+notice_height>size.y:
			notice_y = frame.end.y-64*zoom-notice_height
		progress_notice.position = Vector2(frame.position.x,notice_y)
		progress_notice.size = Vector2(frame.size.x,notice_height)
	else:
		canvas.scale = Vector2.ONE
		canvas.size = _source_size*factor
		canvas.position = ((size-canvas.size)*0.5).round()
		progress_notice.position = Vector2(canvas.position.x,canvas.position.y+canvas.size.y+6*factor)
		progress_notice.size = Vector2(canvas.size.x,notice_height)
	for control in _geometry:
		var rect: Rect2 = control.get_meta("source_rect")
		control.position = (rect.position*factor).round()
		control.size = (rect.size*factor).round()
		if int(control.get_meta("source_rotation",0))==90:
			control.position += Vector2(control.size.x,0)
			control.size = Vector2(control.size.y,control.size.x)
			control.rotation = PI*0.5
		if control is Label:
			var font: Font = control.get_theme_font("font")
			var font_size := maxi(1,roundi(float(control.get_meta("source_font_size"))*factor))
			var available := (rect.size*factor).round()
			while font_size>8:
				var measured := font.get_multiline_string_size(control.text,HORIZONTAL_ALIGNMENT_CENTER,-1,font_size)
				var ink := _caption_ink_bounds(control,font,font_size)
				var padding := float(control.get_meta("glyph_padding",0.0))*factor
				if measured.x<=available.x and ink.y-ink.x<=available.y-2.0*padding: break
				font_size-=1
			control.add_theme_font_size_override("font_size",font_size)
			control.size = (rect.size*factor).round()
			if control.get_meta("center_glyphs",false):
				var ink := _caption_ink_bounds(control,font,font_size)
				# Top alignment avoids Label's minimum line box moving the center
				# when a multiline caption is taller than its authored text area.
				control.position.y = roundf(rect.get_center().y*factor-(ink.x+ink.y)*0.5)

func _detail_ink_bounds(text: String, font_size: int) -> Vector2:
	return detail_panel.ink_bounds(text,font_size)

# Center visible strokes rather than the font's ascent/descent line box.
func _caption_ink_bounds(label: Label, font: Font, font_size: int) -> Vector2:
	var rids := font.get_rids()
	if rids.is_empty(): return Vector2(0,font.get_height(font_size))
	var server := TextServerManager.get_primary_interface()
	var lines := label.text.split("\n")
	var line_height := font.get_height(font_size)
	var spacing := label.get_theme_constant("line_spacing")
	var top := INF
	var bottom := -INF
	for row in lines.size():
		for character in lines[row]:
			var glyph := server.font_get_glyph_index(rids[0],font_size,character.unicode_at(0),0)
			var bounds := _glyph_vertical_bounds(server,rids[0],font_size,glyph)
			if bounds.y<=bounds.x: continue
			var baseline := row*(line_height+spacing)+font.get_ascent(font_size)
			top=minf(top,baseline+bounds.x)
			bottom=maxf(bottom,baseline+bounds.y)
	if not is_finite(top): return Vector2(0,font.get_height(font_size))
	return Vector2(top,bottom)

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

func _gui_input(_event: InputEvent) -> void:
	accept_event()
