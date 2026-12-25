extends Control
## UI-only recipe list. The caller supplies already-owned, authored recipes.
signal recipe_confirmed(recipe: Dictionary)

const AlchemyPanel = preload("res://scripts/map/map_alchemy_panel.gd")
const Tag = preload("res://scripts/map/map_alchemy_tag.gd")
const Metrics = preload("res://scripts/map/map_texture_metrics.gd")
const DESIGN_SIZE := Vector2(1448,1086)
const HARMONY = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
const ART := "res://assets/tanchuang-tongyong-liandanfang-liandan-danfang"
# Persist these source-art slots when the baked card frames are removed.
const CARD_RECTS := [Rect2(74,242,414,198),Rect2(522,242,414,198),Rect2(970,242,414,198),Rect2(74,462,414,198),Rect2(522,462,414,198),Rect2(970,462,414,198)]
const DETAIL_RECT := Rect2(74,718,1308,216)
const MATERIAL_FRAME_EDGE := 110.0
const THREE_MATERIAL_STEP := 144.0*0.85
const TWO_MATERIAL_STEP := 250.0*0.5
const CATEGORIES := ["全部","回复调养","增益辅助","净化解厄"]
const GOLD := Color("f3d58c")
var canvas: Control
var backing: TextureRect
var state: MapLoadoutState
var recipes: Array = []
var filtered: Array = []
var selected_id := ""
var category := "全部"
var quality := ""
var page := 0
var cards: Array[Button] = []
var contents: Array[Control] = []
var card_frames: Array[TextureRect] = []
var filters: Array[Button] = []
var filter_categories: Array = CATEGORIES.duplicate()
var quality_filter: OptionButton
var detail: Control
var empty_label: Label
var page_label: Label
var previous_button: Button
var next_button: Button
var confirm_button: Button
var confirm_disabled: ColorRect
var cancel_button: Button
var error_label: Label
var _font: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()

func _init() -> void:
	name = "AlchemyRecipePicker"
	z_index = 65
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0.01,0.02,0.03,0.55)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(canvas)
	backing = _image(canvas,ART+".webp",Rect2(Vector2.ZERO,DESIGN_SIZE),false)
	_label(canvas,"请选择要炼制的丹方",Rect2(565,115,320,48),28,true)
	_label(canvas,"丹方分类：",Rect2(74,174,135,44),25).add_theme_font_override("font",HARMONY)
	_rebuild_filters()
	_label(canvas,"品级筛选：",Rect2(1047,174,126,44),24).add_theme_font_override("font",HARMONY)
	quality_filter = OptionButton.new()
	quality_filter.alignment = HORIZONTAL_ALIGNMENT_CENTER
	quality_filter.add_item("全部品级")
	for value in MapItemQuality.QUALITIES: quality_filter.add_item(value)
	quality_filter.add_theme_font_override("font",HARMONY)
	quality_filter.add_theme_font_size_override("font_size",24)
	quality_filter.add_theme_color_override("font_color",Color("fff0cf"))
	quality_filter.add_theme_stylebox_override("normal",_box(false))
	quality_filter.add_theme_stylebox_override("hover",_box(true))
	quality_filter.get_popup().add_theme_font_override("font",HARMONY)
	quality_filter.get_popup().add_theme_font_size_override("font_size",24)
	_place(canvas,quality_filter,Rect2(1173,174,211,44))
	quality_filter.item_selected.connect(func(index):
		quality = "" if index==0 else MapItemQuality.QUALITIES[index-1]
		page = 0
		_refresh())
	for index in CARD_RECTS.size():
		var button := _button("",CARD_RECTS[index],24)
		button.name = "RecipeCard%d"%index
		button.pressed.connect(func(): _select_slot(index))
		cards.append(button)
		button.add_theme_stylebox_override("hover",_selection())
		# Separate art layer/coordinates survive removal of baked cards later.
		var frame := TextureRect.new()
		frame.mouse_filter = MOUSE_FILTER_IGNORE
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_place(canvas,frame,CARD_RECTS[index])
		canvas.move_child(frame,button.get_index())
		card_frames.append(frame)
		var content := Control.new()
		content.mouse_filter = MOUSE_FILTER_IGNORE
		content.clip_contents = true
		_place(canvas,content,CARD_RECTS[index])
		contents.append(content)
	set_card_frame(load(ART+"-dfrq.webp"))
	empty_label = _label(canvas,"暂无可选丹方",Rect2(100,424,1248,70),30,true)
	previous_button = _button("",Rect2(496,661,130,26),20)
	next_button = _button("",Rect2(825,661,130,26),20)
	# Use the same Label geometry as the page number, without Button text insets.
	_label(previous_button,"‹ 上页",Rect2(0,0,130,26),20,true).name = "PageCaption"
	_label(next_button,"下页 ›",Rect2(0,0,130,26),20,true).name = "PageCaption"
	page_label = _label(canvas,"",Rect2(640,661,170,26),20,true)
	# Align visible HarmonyOS glyphs to the painted plaque centers, including font bearings.
	for column in [["丹药信息",Rect2(211,703,170,32)],["炼制信息",Rect2(640,703,170,32)],["所需材料",Rect2(1069,703,170,32)]]:
		var caption := _label(canvas,column[0],column[1],26,true)
		caption.add_theme_font_override("font",HARMONY)
	previous_button.pressed.connect(func(): page-=1; _refresh())
	next_button.pressed.connect(func(): page+=1; _refresh())
	detail = Control.new()
	detail.mouse_filter = MOUSE_FILTER_IGNORE
	_place(canvas,detail,Rect2(Vector2.ZERO,DESIGN_SIZE))
	cancel_button = _button("",Rect2(463,955,238,53),28)
	cancel_button.pressed.connect(hide)
	confirm_button = _button("",Rect2(743,955,241,53),28)
	confirm_button.pressed.connect(_confirm)
	confirm_disabled = ColorRect.new()
	confirm_disabled.color = Color(0.01,0.025,0.035,0.6)
	confirm_disabled.mouse_filter = MOUSE_FILTER_IGNORE
	_place(canvas,confirm_disabled,Rect2(743,955,241,53))
	error_label = _label(canvas,"",Rect2(100,1010,1248,32),20,true)
	error_label.add_theme_color_override("font_color",AlchemyPanel.SHORT)
	resized.connect(_layout)

func _ready() -> void:
	var viewport := get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_layout):
		viewport.size_changed.connect(_layout)
	if state != null and not state.changed.is_connected(_on_state_changed):
		state.changed.connect(_on_state_changed)

func _exit_tree() -> void:
	var viewport := get_viewport()
	if viewport != null and viewport.size_changed.is_connected(_layout):
		viewport.size_changed.disconnect(_layout)
	if state != null and state.changed.is_connected(_on_state_changed):
		state.changed.disconnect(_on_state_changed)

func configure(loadout: MapLoadoutState) -> void:
	hide()
	if state!=null and state.changed.is_connected(_on_state_changed): state.changed.disconnect(_on_state_changed)
	state = loadout
	if state!=null and not state.changed.is_connected(_on_state_changed): state.changed.connect(_on_state_changed)
	recipes = []
	selected_id = ""
	category = "全部"
	quality = ""
	page = 0
	quality_filter.select(0)
	filter_categories = CATEGORIES.duplicate()
	_rebuild_filters()
	_refresh()

func _on_state_changed() -> void:
	if visible: _refresh_detail()

# A later card artwork can replace the six baked rectangles without re-layout.
func set_card_frame(texture: Texture2D) -> void:
	var fitted: Texture2D = texture
	if texture != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Metrics.inspect(texture).visible_rect
		fitted = atlas
	for frame in card_frames: frame.texture = fitted

func _rebuild_filters() -> void:
	for button in filters:
		canvas.remove_child(button)
		button.queue_free()
	filters.clear()
	var step := 830.0/filter_categories.size()
	for index in filter_categories.size():
		var caption: String = filter_categories[index]
		var button := _button(caption,Rect2(209+index*step,174,step-11,44),24,true)
		button.add_theme_font_override("font",HARMONY)
		button.pressed.connect(func(): set_category(caption))
		filters.append(button)

func set_recipes(owned_recipes: Array) -> String:
	var ids: Array[String] = []
	for recipe: Variant in owned_recipes:
		if not recipe is Dictionary or recipe.is_empty(): return "丹方数据无效。"
		var error := AlchemyPanel.validate_recipe(recipe,state)
		if not error.is_empty(): return error
		if recipe.id in ids: return "丹方标识重复。"
		ids.append(recipe.id)
		if recipe.has("category") and not recipe.category is String: return "丹方分类无效。"
		if recipe.has("yield_min") or recipe.has("yield_max"):
			if not ContentRegistry._positive_integer(recipe.get("yield_min")) or not ContentRegistry._positive_integer(recipe.get("yield_max")) or recipe.yield_min>recipe.yield_max: return "丹方产量无效。"
	recipes = owned_recipes.duplicate(true)
	filter_categories = CATEGORIES.duplicate()
	if category not in filter_categories: category = "全部"
	_rebuild_filters()
	page = 0
	_refresh()
	return ""

func present(current_id := "") -> void:
	selected_id = current_id
	category = "全部"
	quality = ""
	quality_filter.select(0)
	page = 0
	for i in recipes.size():
		if recipes[i].id==current_id: page = i/6
	_refresh()
	error_label.text = ""
	show()
	_layout()

func set_category(value: String) -> void:
	category = value
	page = 0
	_refresh()

func _refresh() -> void:
	filtered = recipes.filter(func(r): return (category=="全部" or r.get("category","")==category) and (quality.is_empty() or (state != null and state.records.get(r.get("output_item_id",""),{}).get("quality","")==quality)))
	page = clampi(page,0,maxi(0,(filtered.size()-1)/6))
	var on_page := filtered.slice(page*6,page*6+6)
	if not on_page.any(func(r): return r.id==selected_id): selected_id = "" if on_page.is_empty() else str(on_page[0].id)
	for index in filters.size(): filters[index].add_theme_stylebox_override("normal",_box(category==filter_categories[index]))
	for slot in 6:
		_clear(contents[slot])
		var row := page*6+slot
		cards[slot].disabled = row>=filtered.size()
		card_frames[slot].visible = row<filtered.size()
		cards[slot].add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		if row>=filtered.size():
			cards[slot].tooltip_text = ""
			continue
		var recipe: Dictionary = filtered[row]
		cards[slot].tooltip_text = recipe.get("description","")
		_summary(contents[slot],recipe,Vector2.ZERO)
		if recipe.id==selected_id: cards[slot].add_theme_stylebox_override("normal",_selection())
	empty_label.visible = filtered.is_empty()
	empty_label.text = "暂无可选丹方" if recipes.is_empty() else "没有符合筛选条件的丹方"
	page_label.text = "%d / %d" % [page+1,maxi(1,ceili(filtered.size()/6.0))]
	for control in [page_label,previous_button,next_button]: control.visible = filtered.size()>6
	previous_button.disabled = page==0
	next_button.disabled = (page+1)*6>=filtered.size()
	for button in [previous_button,next_button]:
		button.get_node("PageCaption").modulate = Color(1,1,1,0.35) if button.disabled else Color.WHITE
	_refresh_detail()

func _summary(parent: Control, recipe: Dictionary, origin: Vector2, detail_summary := false) -> void:
	if state == null: return
	var record: Dictionary = state.records.get(recipe.get("output_item_id",""),{})
	if record.is_empty(): return
	var art_rect := Rect2(origin+Vector2(17.75,36.5),Vector2(126.5,115)) if detail_summary else Rect2(origin+Vector2(26,22),Vector2(110,100))
	_art(parent,record,art_rect)
	var text_position := Vector2(171,50) if detail_summary else Vector2(158,18)
	var heading := _label(parent,str(recipe.name),Rect2(origin+text_position,Vector2(237,42)),30 if detail_summary else 28)
	heading.add_theme_color_override("font_color",Color("fff0cf"))
	heading.clip_text = true
	heading.size = Vector2(237,42)
	var tags := HBoxContainer.new()
	tags.mouse_filter = MOUSE_FILTER_IGNORE
	tags.add_theme_constant_override("separation",10)
	_place(parent,tags,Rect2(origin+(Vector2(171,104) if detail_summary else Vector2(158,72)),Vector2(241,34)))
	for pair in [[record.quality,MapItemQuality.color(record.quality)],[recipe.get("category","丹药"),ItemTooltip.CLASSIFICATION_COLOR]]:
		var tag := Tag.new()
		tag.configure(pair[0],pair[1],_font)
		tags.add_child(tag)
	if detail_summary: return
	var item := state.registry.item_for_entry(record) if state.registry != null else null
	var text: String = recipe.get("description","")
	if text.is_empty() and item != null: text = ItemTooltip.effect_text(item)
	var prose := _label(parent,text,Rect2(origin+Vector2(28,130),Vector2(368,54)),24)
	prose.add_theme_color_override("font_color",Color("fff0cf"))
	prose.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prose.max_lines_visible = 2
	prose.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	prose.size = Vector2(368,54)

func _refresh_detail() -> void:
	_clear(detail)
	confirm_button.disabled = selected_id.is_empty()
	confirm_disabled.visible = confirm_button.disabled
	if selected_id.is_empty():
		_label(detail,"选择丹方后查看详情",DETAIL_RECT,26,true)
		return
	var recipe: Dictionary = {}
	for row: Dictionary in filtered:
		if row.id==selected_id: recipe = row; break
	if recipe.is_empty() or state == null: return
	var yield_text := "—"
	if recipe.has("yield_min"):
		yield_text = str(int(recipe.yield_min)) if recipe.yield_min==recipe.yield_max else "%d～%d"%[recipe.yield_min,recipe.yield_max]
	var info := VBoxContainer.new()
	info.name = "RecipeCostSummary"
	info.mouse_filter = MOUSE_FILTER_IGNORE
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation",13)
	_place(detail,info,Rect2(540,732,375,188))
	var chance_value: float = recipe.get("success_percent",50)
	var chance_color: Color = AlchemyPanel.ENOUGH if chance_value>80 else (GOLD if chance_value>70 else (AlchemyPanel.SHORT if chance_value<30 else Color.WHITE))
	var chance_text := "成功率：[color=#%s][b]%s[/b]%%[/color]"%[chance_color.to_html(false),str(recipe.success_percent)] if recipe.has("success_percent") else "成功率：—"
	var cost_text := "耗时：[b]%s[/b]日 · 炉资：[b]%s[/b]灵石" % [str(int(recipe.days)) if recipe.has("days") else "—",str(int(recipe.stone_cost)) if recipe.has("stone_cost") else "—"]
	_info_row(info,"chenggonglv",chance_text,GOLD)
	_info_row(info,"gongxiao","成功产量：[b]"+yield_text+"[/b]份",GOLD)
	_info_row(info,"chanliang",cost_text,GOLD)
	_image(detail,ART+"-gongxiao1.webp",Rect2(100,756,38,38))
	_label(detail,"丹药功效：",Rect2(150,756,350,38),27)
	var scroll := ScrollContainer.new()
	scroll.name = "SelectedPillEffects"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preload("res://scripts/ui/ui_scrollbars.gd").apply(scroll)
	_place(detail,scroll,Rect2(100,799,400,125))
	var effects := Label.new()
	var output_record: Dictionary = state.records.get(recipe.get("output_item_id",""),{})
	var output_item := state.registry.item_for_entry(output_record) if not output_record.is_empty() and state.registry != null else null
	effects.text = ItemTooltip.effect_text(output_item) if output_item != null else ""
	effects.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effects.size_flags_horizontal = SIZE_EXPAND_FILL
	effects.add_theme_font_override("font",ItemTooltip.summary_body_font())
	effects.add_theme_font_size_override("font_size",22)
	effects.mouse_filter = MOUSE_FILTER_IGNORE
	scroll.add_child(effects)
	var materials: Array = recipe.get("materials",[])
	var slots: Array = [1155-TWO_MATERIAL_STEP*0.5,1155+TWO_MATERIAL_STEP*0.5] if materials.size()==2 else [1158-THREE_MATERIAL_STEP,1158,1158+THREE_MATERIAL_STEP]
	for i in mini(materials.size(),slots.size()):
		var row: Dictionary = materials[i]
		var center: float = slots[i]
		var record: Dictionary = state.records.get(row.get("item_id",""),{})
		if record.is_empty(): continue
		var square := Control.new()
		square.mouse_filter = MOUSE_FILTER_IGNORE
		_place(detail,square,Rect2(center-MATERIAL_FRAME_EDGE*0.5,752,MATERIAL_FRAME_EDGE,MATERIAL_FRAME_EDGE))
		# Same quality backing/rim as task rewards; body stays approximately 86px.
		MapItemThumbnail.create(square,record,MATERIAL_FRAME_EDGE,-1,0.85)
		_label(detail,record.name,Rect2(center-60,866,120,30),22,true)
		var counts := HBoxContainer.new()
		counts.name = "MaterialCount%d" % i
		counts.alignment = BoxContainer.ALIGNMENT_CENTER
		counts.add_theme_constant_override("separation",0)
		counts.mouse_filter = MOUSE_FILTER_IGNORE
		_place(detail,counts,Rect2(center-60,896,120,29))
		var owned := bag_count(row.item_id)
		for pair in [["需求%d" % int(row.quantity),Color.WHITE],["／",Color.WHITE],[str(owned),AlchemyPanel.ENOUGH if owned>=int(row.quantity) else AlchemyPanel.SHORT]]:
			var label := _label(counts,pair[0],Rect2(),19)
			label.add_theme_color_override("font_color",pair[1])

func _info_row(parent: Control, icon: String, text: String, color: Color) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.custom_minimum_size.y = 38
	row.add_theme_constant_override("separation",12)
	parent.add_child(row)
	var art := _image(row,ART+"-"+icon+".webp",Rect2(0,0,38,38))
	art.custom_minimum_size = Vector2(38,38)
	art.size_flags_vertical = SIZE_SHRINK_CENTER
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("normal_font",_font)
	var bold := FontVariation.new()
	bold.base_font = _font
	bold.variation_embolden = 1.0
	label.add_theme_font_override("bold_font",bold)
	label.add_theme_font_size_override("normal_font_size",27)
	label.add_theme_font_size_override("bold_font_size",27)
	label.add_theme_color_override("default_color",color)
	label.text = text
	row.add_child(label)

func bag_count(item_id: String) -> int:
	if state == null or state.storage == null: return 0
	var count := 0
	for entry: Dictionary in state.storage.entries():
		if entry.item_id==item_id: count+=entry.units.size()
	return count

func _select_slot(slot: int) -> void:
	var index := page*6+slot
	if index>=filtered.size(): return
	selected_id = filtered[index].id
	_refresh()

func _confirm() -> void:
	if confirm_button.disabled: return
	for recipe: Dictionary in filtered:
		if recipe.id==selected_id:
			recipe_confirmed.emit(recipe.duplicate(true))
			return

func handle_modal_input(event: InputEvent) -> bool:
	if not visible: return false
	if quality_filter.get_popup().visible: return true
	var viewport := get_viewport()
	if event is InputEventKey:
		if event.pressed and not event.echo and event.keycode==KEY_ESCAPE: hide()
		if viewport != null: viewport.set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		var point: Vector2 = canvas.get_global_transform_with_canvas().affine_inverse()*event.position
		if event.pressed and not Rect2(Vector2.ZERO,DESIGN_SIZE).has_point(point): hide()
		if viewport != null: viewport.set_input_as_handled()
	return true

func _gui_input(_event: InputEvent) -> void:
	accept_event()

func _layout() -> void:
	var factor := minf(size.x/1920.0,size.y/1080.0)*0.75
	canvas.size = DESIGN_SIZE
	canvas.scale = Vector2.ONE*factor
	canvas.position = ((size-DESIGN_SIZE*factor)*0.5).round()

func _art(parent: Node, record: Dictionary, rect: Rect2) -> void:
	var holder := Control.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	_place(parent,holder,rect)
	var art := MapItemArtwork.new()
	art.configure(record)
	holder.add_child(art)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art.center_visible_at(rect.size*0.5)

func _image(parent: Node, path: String, rect: Rect2, trim := true) -> TextureRect:
	var image := TextureRect.new()
	var texture: Texture2D = (load(path) as Texture2D) if ResourceLoader.exists(path) else null
	if trim and texture != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Metrics.inspect(texture).visible_rect
		texture = atlas
	image.texture = texture
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_place(parent,image,rect)
	return image

func _label(parent: Node, text: String, rect: Rect2, font_size: int, center := false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",_font)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",GOLD)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if center: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(parent,label,rect)
	return label

func _button(text: String, rect: Rect2, font_size: int, framed := false) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font",_font)
	button.add_theme_font_size_override("font_size",font_size)
	button.add_theme_color_override("font_color",Color("fff0cf"))
	button.add_theme_color_override("font_hover_color",Color("fff8e5"))
	button.add_theme_color_override("font_pressed_color",Color("fff8e5"))
	for key in ["normal","pressed","disabled","focus"]: button.add_theme_stylebox_override(key,_box(false) if framed else StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover",_box(true))
	_place(canvas,button,rect)
	return button

func _box(active: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.46,0.33,0.12,0.92) if active else Color(0.06,0.09,0.11,0.92)
	box.border_color = Color("e8c77b") if active else Color("8a7249")
	box.set_border_width_all(2)
	box.set_corner_radius_all(9)
	box.corner_detail = 1
	box.shadow_color = Color(0.95,0.68,0.22,0.18)
	box.shadow_size = 4 if active else 0
	return box

func _selection() -> StyleBoxFlat:
	var box := _box(true)
	box.bg_color = Color(0.40,0.30,0.12,0.035)
	box.border_color = Color("b39a62")
	box.set_border_width_all(2)
	box.set_corner_radius_all(16)
	box.shadow_size = 0
	return box

func _place(parent: Node, control: Control, rect: Rect2) -> void:
	parent.add_child(control)
	control.position = rect.position
	control.size = rect.size
	control.set_meta("source_rect",rect)

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
