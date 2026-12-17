class_name MapRestDialog
extends "res://scripts/map/map_large_dialog.gd"

signal rest_requested
signal warehouse_requested
signal cancelled

# Same authored canvas and native-pixel typography as chest observation.
const INK := Color("fbf4bf")
const GOLD := Color("ffda69")
const START_IDLE := preload("res://assets/tanchuang-huifu-kaishi1.webp")
const START_HOVER := preload("res://assets/tanchuang-huifu-kaishi2.webp")
const WAREHOUSE_IDLE := preload("res://assets/tanchuang-huifu-cangku1.webp")
const WAREHOUSE_HOVER := preload("res://assets/tanchuang-huifu-cangku2.webp")
# Native 1536x901 common recovery artwork. The transparent trim uses the same
# canvas/crop as the backing, preserving center alignment and authored margins.
const COMMON_FRAME_ART := preload("res://assets/tanchuang-tongyong-2jibiankuang.webp")
const COMMON_INNER_FRAME := Rect2(76,82,1381,748)
const ILLUSTRATION_FADE := preload("res://scripts/map/map_rest_illustration.gdshader")

var canvas: Control
var backing: TextureRect
var illustration: TextureRect
var empty_title_icon: TextureRect
var title_icon: TextureRect
var rest_icon: TextureRect
var inner_frame: TextureRect
var heading: Label
var description: Label
var location_kind: Label
var note: Label
var percentage: Label
var days: Label
var duration_caption: Label
var warning: Label
var start_button: TextureButton
var start_label: Label
var warehouse_button: TextureButton
var warehouse_label: Label
var later_button: Button
var later_caption: Label
var warehouse_hint: Label
var error_label: Label
var food_button: Button
var food_icon: TextureRect
var food_plus: Label
var food_caption: Label
var food_effects: Label
var food_arrow: Label
var food_choice: MapFoodChoiceDialog
var selected_food_id := ""
var _food_state: MapLoadoutState
var _busy := false
var _geometry: Array[Control] = []
var _kai := SystemFont.new()
var _hei := SystemFont.new()
var _fangsong := FontVariation.new()
var _bold_kai := FontVariation.new()

func _init() -> void:
	name="MapRestDialog"
	z_index=42
	mouse_filter=MOUSE_FILTER_STOP
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()
	_kai.font_names=PackedStringArray(["KaiTi","楷体","STKaiti","serif"])
	_hei.font_names=PackedStringArray(["SimHei","黑体","Microsoft YaHei","sans-serif"])
	_bold_kai.base_font=_kai
	_bold_kai.variation_embolden=0.8
	var font:=SystemFont.new()
	font.font_names=PackedStringArray(["FangSong","仿宋","STFangsong","serif"])
	_fangsong.base_font=font
	_fangsong.variation_embolden=0.8
	var shade:=ColorRect.new()
	shade.color=Color(0.01,0.02,0.03,0.65)
	shade.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	canvas=Control.new()
	canvas.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(canvas)
	backing=_image(FRAME)
	backing.stretch_mode=TextureRect.STRETCH_SCALE
	# Only bespoke title logos need to cover the generic logo baked into the art.
	empty_title_icon=_image(Rect2(838,100,91,78))
	empty_title_icon.hide()
	title_icon=_image(Rect2(850,108,66,64))
	rest_icon=_image(Rect2(875,371,184,184))
	illustration=_image(Rect2())
	illustration.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	illustration.clip_contents=true
	var fade:=ShaderMaterial.new()
	fade.shader=ILLUSTRATION_FADE
	illustration.material=fade
	inner_frame=_image(FRAME)
	inner_frame.stretch_mode=TextureRect.STRETCH_SCALE
	var inner_atlas:=AtlasTexture.new()
	inner_atlas.atlas=COMMON_FRAME_ART
	inner_atlas.region=FRAME
	inner_frame.texture=inner_atlas
	inner_frame.z_index=illustration.z_index+1
	heading=_label("",Rect2(936,100,270,81),50)
	heading.add_theme_font_override("font",_hei)
	heading.set_meta("center_visible_text",true)
	description=_label("",Rect2(850,184,562,123),26)
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	description.set_meta("center_visible_text",true)
	later_button=Button.new()
	later_button.focus_mode=FOCUS_NONE
	later_button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus"]:
		later_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	_place(later_button,Rect2(1216,110,204,58))
	later_button.pressed.connect(cancel)
	later_caption=_label("稍后再说",Rect2(1216,110,178,58),27,true)
	later_caption.add_theme_font_override("font",_hei)
	later_caption.set_meta("center_visible_text",true)
	location_kind=_label("",Rect2(1026,307,211,36),24,true)
	location_kind.add_theme_font_override("font",_hei)
	location_kind.set_meta("center_visible_text",true)
	var status_heading:=_label("状态恢复",Rect2(1141,378,250,54),34)
	status_heading.add_theme_font_override("font",_hei)
	status_heading.set_meta("center_visible_text",true)
	var recovery_caption:=_label("所有状态均恢复上限的",Rect2(1081,438,215,43),20)
	recovery_caption.set_meta("center_visible_text",true)
	percentage=_label("",Rect2(1287,430,104,60),38)
	percentage.set_meta("center_visible_text",true)
	percentage.add_theme_font_override("font",_bold_kai)
	percentage.add_theme_color_override("font_color",GOLD)
	duration_caption=_label("耗时",Rect2(1121,493,54,25),15,true)
	duration_caption.set_meta("center_visible_text",true)
	days=_label("",Rect2(1121,516,31,33),23,true)
	days.set_meta("center_visible_text",true)
	days.add_theme_color_override("font_color",GOLD)
	var day_unit:=_label("天",Rect2(1142,516,25,33),20,true)
	day_unit.set_meta("center_visible_text",true)
	note=_label("",Rect2(1251,492,129,57),16)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.set_meta("center_visible_text",true)
	warning=_label("状态不满也可以休息，\n但恢复不会超过各上限值。",Rect2(902,687,236,74),18)
	var button_rect:=Rect2(1142,699,270,91)
	start_button=TextureButton.new()
	start_button.texture_normal=START_IDLE
	start_button.texture_hover=START_HOVER
	start_button.texture_pressed=START_HOVER
	start_button.texture_disabled=START_IDLE
	start_button.ignore_texture_size=true
	start_button.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	start_button.focus_mode=FOCUS_NONE
	start_button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	_place(start_button,button_rect)
	start_label=_label("",button_rect,34,true)
	start_label.add_theme_font_override("font",_fangsong)
	start_label.add_theme_color_override("font_color",Color.WHITE)
	start_button.mouse_entered.connect(func():_set_hover(true))
	start_button.mouse_exited.connect(func():_set_hover(false))
	start_button.pressed.connect(request_rest)
	warehouse_button=TextureButton.new()
	warehouse_button.texture_normal=WAREHOUSE_IDLE
	warehouse_button.texture_hover=WAREHOUSE_HOVER
	warehouse_button.texture_pressed=WAREHOUSE_HOVER
	warehouse_button.texture_disabled=WAREHOUSE_IDLE
	warehouse_button.ignore_texture_size=true
	warehouse_button.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	warehouse_button.focus_mode=FOCUS_NONE
	warehouse_button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	var warehouse_rect:=Rect2(850,700,270,91)
	_place(warehouse_button,warehouse_rect)
	warehouse_label=_label("进入仓储",warehouse_rect,34,true)
	warehouse_label.add_theme_font_override("font",_fangsong)
	warehouse_button.mouse_entered.connect(func():_set_warehouse_hover(true))
	warehouse_button.mouse_exited.connect(func():_set_warehouse_hover(false))
	warehouse_button.pressed.connect(func():
		if visible and warehouse_button.visible and not _busy: warehouse_requested.emit()
	)
	warehouse_hint=_label("住所仓储　可存放各类物品",Rect2(875,593,513,80),24,true)
	warehouse_hint.set_meta("center_visible_text",true)
	error_label=_label("",Rect2(850,815,562,23),16,true)
	error_label.add_theme_color_override("font_color",Color("ffb9a8"))
	food_button=Button.new()
	food_button.focus_mode=FOCUS_NONE
	food_button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus"]: food_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	_place(food_button,Rect2(852,594,558,78))
	food_icon=_image(Rect2(879,599,68,68))
	food_plus=_label("+",Rect2(866,596,74,72),52,true)
	food_caption=_label("",Rect2(955,598,440,36),22)
	food_effects=_label("",Rect2(955,632,440,32),20)
	food_effects.add_theme_color_override("font_color",GOLD)
	food_arrow=_label(">",Rect2(1370,608,24,45),30,true)
	food_choice=MapFoodChoiceDialog.new()
	add_child(food_choice)
	food_choice.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	food_choice.food_chosen.connect(func(id: String): selected_food_id=id; _refresh_food())
	food_button.pressed.connect(func():
		if not _busy and _food_state!=null: food_choice.present_food(_food_state,selected_food_id)
	)
	visibility_changed.connect(func():
		if not visible: food_choice.close()
	)
	resized.connect(_layout)

func _place(control: Control, rect: Rect2) -> void:
	control.set_meta("source_rect",rect)
	control.set_meta("default_source_rect",rect)
	_geometry.append(control)
	canvas.add_child(control)

func _image(rect: Rect2) -> TextureRect:
	var art:=TextureRect.new()
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter=MOUSE_FILTER_IGNORE
	_place(art,rect)
	return art

func _label(text: String, rect: Rect2, font_size: int, centered:=false) -> Label:
	var label:=Label.new()
	label.text=text
	label.mouse_filter=MOUSE_FILTER_IGNORE
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_override("font",_kai)
	label.add_theme_color_override("font_color",INK)
	label.set_meta("source_font_size",font_size)
	_place(label,rect)
	return label

func present(event: Dictionary, needs_recovery: bool, state: MapLoadoutState = null) -> void:
	_food_state=state
	if state!=null:
		ItemTooltipHost.bind(food_button,func(_point: Vector2): return selected_food_id,func(_key: String):
			var tooltip := ItemTooltip.new()
			tooltip.configure(state.registry.get_item(selected_food_id),{},-1,0,true)
			return tooltip
		)
	selected_food_id=""
	food_choice.close()
	for control in _geometry: control.set_meta("source_rect",control.get_meta("default_source_rect"))
	var has_food: bool = event.get("allow_food",false)
	for control: CanvasItem in [food_button,food_icon,food_plus,food_caption,food_effects,food_arrow]: control.visible=has_food
	if has_food: _refresh_food()
	warning.text="状态不满也可以休息，\n但恢复不会超过各上限值。" if has_food else "状态不满可以休息，但恢复不会超过各上限值。"
	if not has_food: warning.set_meta("source_rect",Rect2(902,682,490,42))
	var atlas:=AtlasTexture.new()
	atlas.atlas = load(event.presentation.background)
	atlas.region=FRAME
	backing.texture=atlas
	var title_path: String=event.presentation.get("title_icon","")
	var rest_path: String=event.presentation.get("rest_icon","")
	empty_title_icon.visible=event.presentation.get("hide_title_icon",false) or not title_path.is_empty()
	if empty_title_icon.visible:
		var blank_title:=AtlasTexture.new()
		blank_title.atlas=atlas.atlas
		blank_title.region=Rect2(390,100,91,78)
		empty_title_icon.texture=blank_title
	_set_optional_icon(title_icon,title_path)
	_set_optional_icon(rest_icon,rest_path)
	# Both common templates leave this slot empty; never copy a baked legacy icon.
	bind_framed_illustration(illustration, null if event.presentation.illustration.is_empty() else load(event.presentation.illustration))
	heading.text=event.title
	description.text=event.description
	note.text=event.note
	location_kind.text="室内休息点" if event.rest_kind=="indoor" else "室外休息点"
	percentage.text="%d%%" % int(event.recovery_percent)
	days.text=str(int(event.duration_days))
	start_label.text=event.action_label
	var has_warehouse:=not String(event.get("warehouse_id","")).is_empty()
	warehouse_button.visible=has_warehouse
	warehouse_label.visible=has_warehouse
	warehouse_hint.visible=has_warehouse and not has_food
	var start_rect:=Rect2(1142,699,270,91)
	if has_warehouse:
		warning.text="状态不满可以休息，但恢复不会超过各上限值。"
		warning.set_meta("source_rect",Rect2(902,682,490,36))
		# The new template keeps its lower card; describe the existing storage service.
		start_rect=Rect2(1142,722,270,80)
		var warehouse_rect:=Rect2(850,722,270,80)
		warehouse_button.set_meta("source_rect",warehouse_rect)
		warehouse_label.set_meta("source_rect",warehouse_rect)
	start_button.set_meta("source_rect",start_rect)
	start_label.set_meta("source_rect",start_rect)
	error_label.set_meta("source_rect",Rect2(850,802,562,23))
	error_label.text="" if needs_recovery else "当前状态已满，休息仍会度过%d天。" % int(event.duration_days)
	set_busy(false)
	show()
	_layout()

func _set_optional_icon(target: TextureRect, path: String) -> void:
	target.texture=null
	target.visible=not path.is_empty()
	if path.is_empty(): return
	var texture: Texture2D=load(path)
	var cropped:=AtlasTexture.new()
	cropped.atlas=texture
	cropped.region=preload("res://scripts/map/map_texture_metrics.gd").solid_rect(texture).grow(1).intersection(Rect2(Vector2.ZERO,texture.get_size()))
	target.texture=cropped

func _refresh_food() -> void:
	var selected: Dictionary = _food_state.records.get(selected_food_id,{}) if _food_state!=null else {}
	food_icon.visible=not selected.is_empty()
	food_plus.visible=selected.is_empty()
	food_arrow.visible=not selected.is_empty()
	food_caption.text="如有，可选择本次进食菜品" if selected.is_empty() else "本次进食：%s ×1" % selected.name
	food_effects.text="可获得额外恢复效果，及特定辅助加成" if selected.is_empty() else MapFood.meal_summary(selected)
	food_effects.set_meta("source_rect",Rect2(955 if selected.is_empty() else 960,632,440 if selected.is_empty() else 400,32))
	# Keep the full recovery and auxiliary bonus on the second line, clear of the arrow.
	var available: float=440.0 if selected.is_empty() else 400.0
	var text_width:=_kai.get_string_size(food_effects.text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
	food_effects.set_meta("source_font_size",mini(20,floori(20.0*available/maxf(text_width,1.0))))
	food_effects.add_theme_color_override("font_color",INK if selected.is_empty() else GOLD)
	if not selected.is_empty(): food_icon.texture=load(selected.icon)
	_layout()

func set_busy(value: bool) -> void:
	_busy=value
	var cursor := CURSOR_ARROW if value else CURSOR_POINTING_HAND
	start_button.disabled=value
	warehouse_button.disabled=value
	later_button.disabled=value
	food_button.disabled=value
	start_button.mouse_default_cursor_shape=cursor
	warehouse_button.mouse_default_cursor_shape=cursor
	later_button.mouse_default_cursor_shape=cursor
	food_button.mouse_default_cursor_shape=cursor
	_set_hover(start_button.is_hovered())
	_set_warehouse_hover(warehouse_button.is_hovered())

func _set_warehouse_hover(hovered: bool) -> void:
	warehouse_label.add_theme_color_override("font_color",Color.BLACK if hovered and not warehouse_button.disabled else Color.WHITE)

func _set_hover(hovered: bool) -> void:
	start_label.add_theme_color_override("font_color",Color.BLACK if hovered and not start_button.disabled else Color.WHITE)

func request_rest() -> void:
	if not visible or start_button.disabled: return
	rest_requested.emit()

func cancel() -> void:
	if food_choice.visible:
		food_choice.close()
		return
	if visible and not _busy: cancelled.emit()

func _layout() -> void:
	if canvas==null: return
	var factor := _frame_scale()
	canvas.size=(FRAME.size*factor).round()
	canvas.position=((size-canvas.size)*0.5).round()
	for control in _geometry:
		var rect: Rect2=control.get_meta("source_rect")
		if control.has_meta("source_font_size"):
			control.add_theme_font_size_override("font_size",maxi(1,roundi(float(control.get_meta("source_font_size"))*factor)))
		control.position=((rect.position-FRAME.position)*factor).round()
		control.size=(rect.size*factor).round()
		if control.get_meta("center_visible_text",false): center_visible_text(control)
	if illustration.material is ShaderMaterial:
		illustration.material.set_shader_parameter("draw_width",illustration.size.x)
	if warning.text.contains("\n"):
		# The baked warning icon is centered at source y=703; align the first line to it.
		var first_line_center:=warning.size.y*0.5-float(warning.get_line_height())*0.5
		warning.position.y=roundf((703.0-FRAME.position.y)*factor-first_line_center)

func _gui_input(_event: InputEvent) -> void:
	accept_event()
