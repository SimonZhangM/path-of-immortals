extends Control
## Clipped corners match the recipe reference; palette comes from item UI.
var tint := Color.WHITE

func configure(text: String, color: Color, font: Font) -> void:
	tint = color
	mouse_filter = MOUSE_FILTER_IGNORE
	var text_width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x if font != null else float(text.length()*21)
	custom_minimum_size = Vector2(text_width+24,34)
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if font != null: label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",21)
	label.add_theme_color_override("font_color",tint.lightened(0.45))
	add_child(label)
	label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func _draw() -> void:
	if size.x <= 2.0 or size.y <= 2.0: return
	var cut := minf(7.0,minf(size.x,size.y)*0.4)
	var polygon := PackedVector2Array([Vector2(cut,1),Vector2(size.x-cut,1),Vector2(size.x-1,cut),Vector2(size.x-1,size.y-cut),Vector2(size.x-cut,size.y-1),Vector2(cut,size.y-1),Vector2(1,size.y-cut),Vector2(1,cut)])
	draw_colored_polygon(polygon,Color(tint.darkened(0.84),0.96))
	polygon.append(polygon[0])
	draw_polyline(polygon,Color(tint,0.75),1.5,true)
