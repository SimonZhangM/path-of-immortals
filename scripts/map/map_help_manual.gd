extends Control
## Hotspots use the approved page artwork's design coordinates.
signal closed

const DESIGN_SIZE := Vector2(1384,762)
const PAGE_DATA := "res://data/ui/help_manual.json"
const Keys = preload("res://scripts/settings/settings_input.gd")

class BindingText extends Control:
	var surface: Texture2D
	var font: Font
	var chip := StyleBoxFlat.new()
	var page: Dictionary
	var bindings: Dictionary
	var changes: Dictionary

	func configure(data: Dictionary) -> void:
		page = data
		bindings = {}
		changes = {}
		for key: Array in page.get("keys",[]):
			var action: String = key[0]
			if action.is_empty(): continue
			var current := Keys.action_label(action)
			bindings[action] = key[1] if current.is_empty() else current
			if bindings[action] != key[1]: changes[action] = current
		visible = not changes.is_empty()
		if visible and surface == null:
			surface = load("res://assets/UI-game-help-key-surface.webp")
			font = load("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
			chip.bg_color = Color("112735")
			chip.border_color = Color("ba975d")
			chip.set_border_width_all(1)
			chip.set_corner_radius_all(5)
		queue_redraw()

	func _clear_art(rect: Rect2) -> void:
		var source := Rect2((rect.position-Vector2(370,480))*1.5,rect.size*1.5)
		draw_texture_rect_region(surface,rect,source)

	func _text(value: String, at: Vector2, pixels: int, width: float, color := Color("f3e4c7"), align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		while pixels > 12 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > width:
			pixels -= 1
		var baseline := (font.get_ascent(pixels)-font.get_descent(pixels))*0.5
		draw_string(font,at+Vector2(0,baseline),value,align,width,pixels,color)

	func _draw() -> void:
		if changes.is_empty() or surface == null or font == null: return
		for row: String in page.get("rows",{}):
			var template: String = page.rows[row]
			if template.format(changes) == template: continue
			var y := 506.0+55.0*int(row)
			_clear_art(Rect2(559,y-22,786,44))
			_text(template.format(bindings),Vector2(564,y),21,774)
		if page.has("caption") and changes.has("dialogue_continue"):
			draw_rect(Rect2(812,440,517,27),Color("11212c"))
			_text(str(page.caption).format(bindings),Vector2(815,454),16,517,Color("e3d3b5"))
		_clear_art(Rect2(375,665,970,51))
		_text("当前按键",Vector2(379,693),23,114,Color("ebc77e"))
		var offset := 505.0
		var keys: Array = page["keys"]
		var needed := 0.0
		for key: Array in keys:
			var value: String = bindings.get(key[0],key[1])
			needed += maxf(50,font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+24)+37+font.get_string_size(key[2],HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		var scale_x := minf(1.0,835.0/maxf(1.0,needed-26.0))
		draw_set_transform(Vector2(505*(1.0-scale_x),0),0,Vector2(scale_x,1))
		for key: Array in keys:
			var value: String = bindings.get(key[0],key[1])
			var width := maxf(50,font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+24)
			draw_style_box(chip,Rect2(offset,675,width,36))
			_text(value,Vector2(offset,693),18,width,Color("fff0c8"),HORIZONTAL_ALIGNMENT_CENTER)
			offset += width+11
			var label_width := ceilf(font.get_string_size(key[2],HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)+1
			_text(key[2],Vector2(offset,693),18,label_width)
			offset += label_width+26

var initial_page := "basic"
var page_index := -1
var pages: Array
var canvas := Control.new()
var art := TextureRect.new()
var binding_text := BindingText.new()
var tabs: Array[Button] = []
var close_button: Button

func _ready() -> void:
	name = "HelpManual"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var shade := ColorRect.new()
	shade.color = Color(0,0,0,0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(canvas)
	canvas.size = DESIGN_SIZE
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(art)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	canvas.add_child(binding_text)
	binding_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	binding_text.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PAGE_DATA))
	pages = parsed.get("pages", []) if parsed is Dictionary else []
	var start_index := 0
	for i in pages.size():
		var tab := _hotspot(pages[i].title,Rect2(32,110+67*i,287,54))
		tab.pressed.connect(show_page.bind(i))
		tabs.append(tab)
		if pages[i].id == initial_page: start_index = i
	close_button = _hotspot("关闭操作说明",Rect2(1307,14,59,55))
	close_button.pressed.connect(closed.emit)
	resized.connect(_layout)
	_layout()
	show_page(start_index)

func _hotspot(title: String, rect: Rect2) -> Button:
	var button := Button.new()
	button.accessibility_name = title
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.position = rect.position
	button.size = rect.size
	var empty := StyleBoxEmpty.new()
	for state in ["normal","hover","pressed","focus"]:
		button.add_theme_stylebox_override(state,empty)
	canvas.add_child(button)
	return button

func show_page(index: int) -> void:
	if index < 0 or index >= pages.size() or index == page_index: return
	var page: Dictionary = pages[index]
	var texture := load(str(page.texture)) as Texture2D
	if texture == null: return
	art.texture = texture
	page_index = index
	binding_text.configure(page)

func _layout() -> void:
	var ratio := 0.8*minf(size.x*0.94/DESIGN_SIZE.x,size.y*0.90/DESIGN_SIZE.y)
	canvas.scale = Vector2.ONE*ratio
	canvas.position = (size-DESIGN_SIZE*ratio)*0.5

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey: return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo: return
	if event.is_action_pressed("ui_cancel"):
		closed.emit()
	elif event.keycode == KEY_LEFT:
		show_page(page_index-1)
	elif event.keycode == KEY_RIGHT:
		show_page(page_index+1)
