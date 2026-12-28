extends Control
## The map owns the transaction. The panel only presents its committed result.
signal recipe_selection_requested
signal craft_requested(recipe_id: String, batches: int)
signal presentation_changed

const FRAME := Rect2(32,32,1474,840)
const GOLD := Color("f3d58c")
const ENOUGH := Color("86e79a")
const SHORT := Color("ef8e85")
const PILL_EDGE := 64.0 * 1.1
const MATERIAL_EDGE := 86.0 * 0.95
const CENTERS := [Vector2(686,532),Vector2(892,420),Vector2(1098,532)]
const NAME_RECTS := [Rect2(618,581,135,27),Rect2(821,471,143,27),Rect2(1030,581,136,27)]
const START_RECT := Rect2(1204,744,208,51)
const FURNACE_RECT := Rect2(606,362,582,416)
const TWO_MATERIAL_FURNACE := preload("res://assets/tanchuang-tongyong-liandanfang-liandan-2cailiao.webp")
const THREE_MATERIAL_FURNACE := preload("res://assets/tanchuang-tongyong-liandanfang-liandan-3cailiao.webp")
const Metrics = preload("res://scripts/map/map_texture_metrics.gd")
static var _quality_suffix_regex: RegEx

var state: MapLoadoutState
var recipe: Dictionary = {}
var batches := 1
var execution_available := false
var busy := false
var recipe_label: Label
var choose_button: Button
var minus_button: Button
var plus_button: Button
var batch_label: Label
var batch_duration: Label
var furnace: TextureRect
var material_holders: Array[Control] = []
var material_names: Array[Label] = []
var material_counts: Array[HBoxContainer] = []
var material_ids: Array[String] = ["","",""]
var pill_holder: Control
var pill_name: Label
var pill_tags: HFlowContainer
var effect_scroll: ScrollContainer
var effects: RichTextLabel
var unit_cost: Label
var total_cost: Label
var start_button: TextureButton
var start_label: Label
var result: Dictionary = {}
var _gathering := false
var form_controls: Array[Control] = []
var result_controls: Array[Control] = []
var result_pill: Control
var result_name: Label
var result_multiply: Label
var result_quantity: Label
var result_body: Label
var result_recipe: Label
var result_chance: Label
var result_batches: Label
var again_button: TextureButton
var again_label: Label
var error_label: Label
var _font: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()

func _init() -> void:
	name = "AlchemyContent"
	mouse_filter = MOUSE_FILTER_IGNORE
	furnace = TextureRect.new()
	furnace.mouse_filter = MOUSE_FILTER_IGNORE
	furnace.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	furnace.texture = THREE_MATERIAL_FURNACE
	_place(furnace,FURNACE_RECT)
	recipe_label = _label("",Rect2(695,308,474,44),32)
	recipe_label.clip_text = true
	choose_button = _button("选择丹方",Rect2(1228,315,158,45),24)
	choose_button.name = "ChooseAlchemyRecipe"
	choose_button.pressed.connect(func(): if not busy: recipe_selection_requested.emit())
	var count_mask := StyleBoxFlat.new()
	count_mask.bg_color = Color(0,0,0,0.72)
	count_mask.set_corner_radius_all(5)
	count_mask.shadow_color = Color(0,0,0,0.22)
	count_mask.shadow_size = 2
	for index in 3:
		var holder := Control.new()
		holder.mouse_filter = MOUSE_FILTER_IGNORE
		_place(holder,Rect2(CENTERS[index]-Vector2.ONE*MATERIAL_EDGE*0.5,Vector2.ONE*MATERIAL_EDGE))
		material_holders.append(holder)
		material_names.append(_label("",NAME_RECTS[index],20,true))
		# The upper slot sits directly above the furnace lid; keep its numbers
		# in the narrow gap below the nameplate, clear of the gold finial.
		var count_area := CenterContainer.new()
		count_area.mouse_filter = MOUSE_FILTER_IGNORE
		count_area.grow_horizontal = GROW_DIRECTION_BOTH
		_place(count_area,Rect2(NAME_RECTS[index].position+Vector2(-10,23 if index==1 else 29),NAME_RECTS[index].size+Vector2(20,2)))
		count_area.pivot_offset = count_area.size*0.5
		count_area.resized.connect(func(): count_area.pivot_offset = count_area.size*0.5)
		count_area.scale = Vector2.ONE*0.8
		var counts := HBoxContainer.new()
		counts.mouse_filter = MOUSE_FILTER_IGNORE
		counts.add_theme_constant_override("separation",0)
		count_area.add_child(counts)
		# The centered row hugs its text, so the dark backing follows the digit count.
		counts.draw.connect(func(): counts.draw_style_box(count_mask,Rect2(Vector2.ZERO,counts.size).grow_individual(5,0,5,0)))
		for text in ["","／",""]:
			var label := _make_label(text,20)
			label.add_theme_font_override("font",ItemTooltip.summary_body_font())
			label.add_theme_color_override("font_color",Color.WHITE)
			counts.add_child(label)
		material_counts.append(counts)
	_label("炼制批次：",Rect2(678,775,142,32),20,true)
	minus_button = _button("",Rect2(820,779,30,27),20)
	minus_button.name = "AlchemyBatchMinus"
	plus_button = _button("",Rect2(935,779,30,27),20)
	plus_button.name = "AlchemyBatchPlus"
	minus_button.pressed.connect(func(): change_batches(-1))
	plus_button.pressed.connect(func(): change_batches(1))
	batch_label = _label("1",Rect2(851,775,82,32),23,true)
	batch_duration = _label("",Rect2(966,775,142,32),19,true)
	pill_holder = Control.new()
	pill_holder.mouse_filter = MOUSE_FILTER_IGNORE
	_place(pill_holder,Rect2(1201,393,PILL_EDGE,PILL_EDGE))
	pill_name = _label("",Rect2(1280,390,135,35),22)
	ItemTooltip.style_item_title(pill_name,22)
	pill_name.clip_text = true
	pill_tags = HFlowContainer.new()
	pill_tags.mouse_filter = MOUSE_FILTER_IGNORE
	pill_tags.add_theme_constant_override("h_separation",4)
	pill_tags.add_theme_constant_override("v_separation",3)
	_place(pill_tags,Rect2(1280,430,134,33))
	_label("丹药效果",Rect2(1266,463,95,34),21,true)
	effect_scroll = ScrollContainer.new()
	effect_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	effect_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_place(effect_scroll,Rect2(1201,503,212,143))
	effects = RichTextLabel.new()
	effects.name = "AlchemyItemEffects"
	effects.bbcode_enabled = true
	effects.fit_content = true
	effects.scroll_active = false
	effects.size_flags_horizontal = SIZE_EXPAND_FILL
	effects.mouse_filter = MOUSE_FILTER_IGNORE
	effects.add_theme_font_override("normal_font",ItemTooltip.summary_body_font())
	effects.add_theme_font_override("bold_font",ItemTooltip.summary_title_font())
	effects.add_theme_font_size_override("normal_font_size",17)
	effects.add_theme_font_size_override("bold_font_size",17)
	effects.add_theme_color_override("default_color",Color("d8dee7"))
	effect_scroll.add_child(effects)
	unit_cost = _cost_row("单次消耗：",671)
	total_cost = _cost_row("合计消耗：",708)
	start_button = TextureButton.new()
	start_button.name = "StartAlchemy"
	start_button.texture_normal = _trimmed("res://assets/tanchuang-baoxiang-dakai1.webp")
	start_button.texture_hover = _trimmed("res://assets/tanchuang-baoxiang-dakai2.webp")
	start_button.texture_pressed = start_button.texture_hover
	start_button.texture_disabled = start_button.texture_normal
	start_button.ignore_texture_size = true
	start_button.stretch_mode = TextureButton.STRETCH_SCALE
	start_button.focus_mode = FOCUS_NONE
	start_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(start_button,START_RECT)
	_match_button_art(start_button,START_RECT)
	start_label = _label("炼制",START_RECT,27,true)
	start_button.mouse_entered.connect(_refresh_start_color)
	start_button.mouse_exited.connect(_refresh_start_color)
	start_button.pressed.connect(func():
		if can_craft(): craft_requested.emit(recipe.id,batches)
	)
	for child: Control in get_children(): form_controls.append(child)
	_build_result()
	error_label = _label("",Rect2(623,732,562,34),18,true)
	error_label.name = "AlchemyErrorLabel"
	error_label.z_index = 5
	error_label.add_theme_color_override("font_color",SHORT)
	var error_box := StyleBoxFlat.new()
	error_box.bg_color = Color(0.05,0.08,0.11,0.92)
	error_box.border_color = Color(SHORT.r,SHORT.g,SHORT.b,0.75)
	error_box.set_border_width_all(1)
	error_box.set_corner_radius_all(6)
	error_box.content_margin_left = 10
	error_box.content_margin_right = 10
	error_label.add_theme_stylebox_override("normal",error_box)
	error_label.hide()
	refresh()

func configure(loadout: MapLoadoutState) -> void:
	state = loadout
	recipe = {}
	batches = 1
	execution_available = false
	busy = false
	_gathering = false
	result = {}
	clear_error()
	_rebuild_recipe()

func show_error(text: String) -> void:
	error_label.text = text
	error_label.visible = result.is_empty() and not text.is_empty()
	if error_label.visible: _fit_label_width(error_label,18)

func clear_error() -> void:
	error_label.text = ""
	error_label.hide()

# Contract for the later recipe picker. Optional cost/chance stay blank until
# authored; missing values never silently become free crafting or 100% success.
func set_recipe(value: Dictionary) -> String:
	if busy: return "正在炼制。"
	var error := validate_recipe(value,state)
	if not error.is_empty(): return error
	recipe = value.duplicate(true)
	batches = 1
	result = {}
	clear_error()
	_rebuild_recipe()
	presentation_changed.emit()
	return ""

static func validate_recipe(value: Dictionary, loadout: MapLoadoutState) -> String:
	if not value.is_empty():
		if loadout==null or not value.get("id") is String or value.id.is_empty(): return "丹方标识无效。"
		if not value.get("name") is String or value.name.strip_edges().is_empty(): return "丹方名称缺失。"
		if not value.get("output_item_id") is String or loadout.records.get(value.output_item_id,{}).get("category")!="pill": return "丹方产物无效。"
		if not value.get("materials") is Array or value.materials.size() not in [2,3]: return "丹方需要两种或三种材料。"
		var ids: Array[String] = []
		for row: Variant in value.materials:
			if not row is Dictionary or not row.get("item_id") is String or not loadout.records.has(row.item_id): return "丹方材料无效。"
			if row.item_id in ids or not ContentRegistry._positive_integer(row.get("quantity")): return "丹方材料数量无效或重复。"
			ids.append(row.item_id)
		if value.has("stone_cost") and not WorldCalendar.integer_between(value.stone_cost,0,1000000): return "单次消耗无效。"
		if value.has("days") and not WorldCalendar.integer_between(value.days,1,1000): return "单次耗时无效。"
		if value.has("success_percent") and (not (value.success_percent is int or value.success_percent is float) or not is_finite(float(value.success_percent)) or value.success_percent<0 or value.success_percent>100): return "成功几率无效。"
	return ""

func _build_result() -> void:
	result_pill = Control.new()
	result_pill.mouse_filter = MOUSE_FILTER_IGNORE
	_place(result_pill,Rect2(978,426,96,96))
	var output_row := HBoxContainer.new()
	output_row.mouse_filter = MOUSE_FILTER_IGNORE
	output_row.alignment = BoxContainer.ALIGNMENT_CENTER
	output_row.add_theme_constant_override("separation",8)
	_place(output_row,Rect2(1101,438,279,70))
	result_name = _make_label("",43)
	result_multiply = _make_label("×",36)
	result_quantity = _make_label("",36)
	var bold_font := FontVariation.new()
	bold_font.base_font = _font
	bold_font.variation_embolden = 1.0
	result_quantity.add_theme_font_override("font",bold_font)
	for label in [result_name,result_multiply,result_quantity]:
		label.add_theme_color_override("font_color",GOLD)
		output_row.add_child(label)
	_label("炼制结果",Rect2(969,560,138,35),24,true).add_theme_color_override("font_color",Color.BLACK)
	result_body = _label("",Rect2(976,605,416,62),24)
	result_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	result_body.add_theme_color_override("font_color",Color.WHITE)
	result_body.add_theme_constant_override("line_spacing",6)
	result_recipe = _label("",Rect2(692,751,190,48),24)
	result_chance = _label("",Rect2(978,751,165,48),24)
	result_batches = _label("",Rect2(1240,751,168,48),24)
	for label in [result_recipe,result_chance,result_batches]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var rect := Rect2(1214,662,184,45)
	again_button = TextureButton.new()
	again_button.name = "AlchemyAgain"
	again_button.texture_normal = _trimmed("res://assets/tanchuang-baoxiang-dakai1.webp")
	again_button.texture_hover = _trimmed("res://assets/tanchuang-baoxiang-dakai2.webp")
	again_button.texture_pressed = again_button.texture_hover
	again_button.texture_disabled = again_button.texture_normal
	again_button.ignore_texture_size = true
	again_button.stretch_mode = TextureButton.STRETCH_SCALE
	again_button.focus_mode = FOCUS_NONE
	again_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(again_button,rect)
	_match_button_art(again_button,rect)
	# Enlarge the fitted artwork from its bottom-left, then shift right 3px.
	again_button.position += Vector2(3,-again_button.size.y*0.2)
	again_button.size *= 1.2
	again_label = _label("再次炼制",Rect2(again_button.position+FRAME.position,again_button.size),24,true)
	again_button.mouse_entered.connect(_refresh_again_color)
	again_button.mouse_exited.connect(_refresh_again_color)
	again_button.pressed.connect(return_to_preparation)
	for child: Control in get_children():
		if child not in form_controls: result_controls.append(child)

# Record the result immediately. Only the visible page change waits for the lid.
func show_result(produced_quantity: int, completed_batches: int = -1, defer_reveal := false) -> String:
	if recipe.is_empty() or state==null: return "尚未选择丹方。"
	if produced_quantity<0: return "产出数量无效。"
	if completed_batches==-1: completed_batches = batches
	if completed_batches<1 or completed_batches>batches: return "完成批次无效。"
	var record: Dictionary = state.records.get(recipe.get("output_item_id",""),{})
	if record.is_empty(): return "丹方产物无效。"
	result = {"quantity":produced_quantity,"completed":completed_batches,"requested":batches,"recipe":recipe.duplicate(true)}
	clear_error()
	_clear(result_pill)
	var art := MapItemArtwork.new()
	art.configure(record)
	result_pill.add_child(art)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art.center_visible_at(result_pill.size*0.5)
	result_name.text = record.name
	result_quantity.text = str(produced_quantity)
	result_body.text = "炼制成功！\n共获得 %s ×%d。" % [record.name,produced_quantity] if produced_quantity>0 else "炼制失败！\n本次炼制未产出任何丹药。"
	# Clear the top-left corner of the retry button on the longer failure line.
	result_body.position.y = result_body.get_meta("source_rect").position.y - FRAME.position.y - (4.0 if produced_quantity == 0 else 0.0)
	_fit_label_width(result_body,22 if produced_quantity == 0 else 24)
	result_quantity.add_theme_color_override("font_color",Color("ff917e") if produced_quantity == 0 else Color("ffeaad"))
	result_name.add_theme_color_override("font_color",Color("ccbfaf") if produced_quantity == 0 else GOLD)
	if _quality_suffix_regex == null:
		_quality_suffix_regex = RegEx.new()
		_quality_suffix_regex.compile("[（(][^（）()]*品[）)]$")
	result_recipe.text = _quality_suffix_regex.sub(str(recipe.get("name","")).strip_edges(),"").strip_edges()
	result_chance.text = "成丹率：%s%%" % str(recipe.success_percent) if recipe.has("success_percent") else "成丹率：—"
	var chance_color := Color.WHITE
	if recipe.has("success_percent"):
		if recipe.success_percent>70: chance_color = GOLD
		elif recipe.success_percent<30: chance_color = SHORT
	result_chance.add_theme_color_override("font_color",chance_color)
	result_batches.text = "炼制次数：%d" % batches
	_gathering = true
	if not defer_reveal: reveal_result()
	return ""

func reveal_result() -> void:
	if not _gathering: return
	_gathering = false
	refresh()
	if is_visible_in_tree():
		get_node("/root/UiButtonAudio").play_cue(&"alchemy_success" if result.quantity > 0 else &"alchemy_failure")
	presentation_changed.emit()

func return_to_preparation() -> void:
	if busy or result.is_empty(): return
	result = {}
	clear_error()
	refresh()
	presentation_changed.emit()

func _fit_label_width(label: Label, maximum: int) -> void:
	var font_size := maximum
	while font_size>14:
		var width := 0.0
		for line in label.text.split("\n"): width = maxf(width,_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
		if width<=label.size.x: break
		font_size -= 1
	label.add_theme_font_size_override("font_size",font_size)

func _refresh_again_color() -> void:
	again_label.add_theme_color_override("font_color",Color.BLACK if again_button.is_hovered() and not again_button.disabled else Color.WHITE)

func _rebuild_recipe() -> void:
	for holder in material_holders: _clear(holder)
	for label in material_names: label.text = ""
	material_ids = ["","",""]
	_clear(pill_holder)
	_clear(pill_tags)
	pill_name.text = ""
	effects.text = ""
	effect_scroll.scroll_vertical = 0
	recipe_label.text = recipe.get("name","")
	furnace.texture = TWO_MATERIAL_FURNACE if recipe.get("materials",[]).size()==2 else THREE_MATERIAL_FURNACE
	if not recipe.is_empty() and state != null:
		var materials: Array = recipe.get("materials",[])
		var positions: Array = [0,2] if materials.size()==2 else [0,1,2]
		for index in mini(materials.size(),positions.size()):
			var slot: int = positions[index]
			var record: Dictionary = state.records.get(materials[index].get("item_id",""),{})
			if record.is_empty(): continue
			material_ids[slot] = record.id
			material_names[slot].text = record.name
			var art := MapItemArtwork.new()
			art.configure(record)
			material_holders[slot].add_child(art)
			art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			art.center_visible_at(material_holders[slot].size*0.5)
		var pill: Dictionary = state.records.get(recipe.get("output_item_id",""),{})
		if not pill.is_empty():
			var thumb := MapItemThumbnail.create(pill_holder,pill,PILL_EDGE,-1,0.85)
			thumb.pivot_offset = Vector2.ONE*PILL_EDGE*0.5
			thumb.scale = Vector2.ONE*sqrt(0.9)
			pill_name.text = pill.name
			var item := state.registry.item_for_entry(pill) if state.registry != null else null
			var tags: Array = ItemTooltip.classification_tags(item).filter(func(tag): return tag!="丹药" and not str(tag).begins_with("占格")) if item != null else []
			tags.push_front(pill.quality)
			for tag: String in tags:
				var chip := ItemTooltip.chip(tag,ItemTooltip.CLASSIFICATION_COLOR)
				chip.add_theme_font_override("font",ItemTooltip.summary_body_font())
				chip.add_theme_font_size_override("font_size",13)
				pill_tags.add_child(chip)
			effects.text = ItemTooltip._colored(ItemTooltip.effect_text(item),ItemTooltip.highlighted_keywords(),17) if item != null else ""
	refresh()

func bag_count(item_id: String) -> int:
	var count := 0
	if state!=null and state.storage!=null:
		for entry: Dictionary in state.storage.entries():
			if entry.item_id==item_id: count += entry.units.size()
	return count

func change_batches(delta: int) -> void:
	if busy or recipe.is_empty() or not result.is_empty(): return
	batches = clampi(batches+delta,1,MapShop.MAX_QUANTITY)
	clear_error()
	refresh()

func refresh() -> void:
	# Keep the current material slots and counts intact while the herbs enter the kiln.
	if _gathering: return
	batch_label.text = str(batches)
	choose_button.disabled = busy
	minus_button.disabled = busy or recipe.is_empty() or batches<=1
	plus_button.disabled = busy or recipe.is_empty() or batches>=MapShop.MAX_QUANTITY
	batch_duration.text = "%d炉 · 共%d日" % [batches, batches * int(recipe.days)] if recipe.has("days") else "—"
	_fit_label_width(batch_duration,19)
	unit_cost.text = str(int(recipe.stone_cost)) if recipe.has("stone_cost") else "—"
	var total_fee := int(recipe.stone_cost)*batches if recipe.has("stone_cost") else 0
	total_cost.text = str(total_fee) if recipe.has("stone_cost") else "—"
	total_cost.add_theme_color_override("font_color",SHORT if recipe.has("stone_cost") and state!=null and state.spirit_stones<total_fee else Color("f8ecc8"))
	var materials: Array = recipe.get("materials",[])
	for slot in 3:
		material_counts[slot].visible = not material_ids[slot].is_empty()
		if material_ids[slot].is_empty() or materials.is_empty(): continue
		var row_index := slot if materials.size()==3 else (0 if slot==0 else 1)
		if row_index < 0 or row_index >= materials.size(): continue
		var required := int(materials[row_index].get("quantity",0))*batches
		var owned := bag_count(material_ids[slot])
		material_counts[slot].get_child(0).text = "需求%d" % required
		var held_label: Label = material_counts[slot].get_child(2)
		held_label.text = str(owned)
		held_label.add_theme_color_override("font_color",ENOUGH if owned>=required else SHORT)
	start_button.disabled = not can_craft()
	start_button.self_modulate = Color(0.62,0.62,0.62,0.72) if start_button.disabled and not busy else Color.WHITE
	start_label.self_modulate.a = 0.65 if start_button.disabled and not busy else 1.0
	start_button.mouse_default_cursor_shape = CURSOR_ARROW if start_button.disabled else CURSOR_POINTING_HAND
	start_button.tooltip_text = preload("res://scripts/map/map_alchemy.gd").unavailable_reason(state,recipe,batches) if recipe.has("required_realm_order") else ""
	_refresh_start_color()
	# This panel outlives the ritual. A new order must be usable even when
	# the previous result faded the form out and effects are now disabled.
	if result.is_empty():
		furnace.position = FURNACE_RECT.position - FRAME.position
		for control in form_controls: control.modulate.a = 1.0
	elif not busy:
		# A hidden/interrupted reveal also unlocks through set_busy(false).
		for control in result_controls: control.modulate.a = 1.0
		result_pill.scale = Vector2.ONE
		result_pill.modulate = Color.WHITE if result.quantity > 0 else Color(.54,.5,.48,.83)
	for control in form_controls:
		control.visible = result.is_empty()
	for slot in 3: material_counts[slot].visible = result.is_empty() and not material_ids[slot].is_empty()
	for control in result_controls: control.visible = not result.is_empty()
	error_label.visible = result.is_empty() and not error_label.text.is_empty()
	again_button.disabled = busy
	_refresh_again_color()

func can_craft() -> bool:
	if busy or state==null or not execution_available or recipe.is_empty() or not result.is_empty(): return false
	if recipe.has("required_realm_order") and not preload("res://scripts/map/map_alchemy.gd").unavailable_reason(state,recipe,batches).is_empty(): return false
	if not recipe.has_all(["stone_cost","success_percent"]): return false
	if state.spirit_stones<int(recipe.stone_cost)*batches: return false
	for row: Dictionary in recipe.materials:
		if bag_count(row.item_id)<int(row.quantity)*batches: return false
	return true

func _refresh_start_color() -> void:
	start_label.add_theme_color_override("font_color",Color.BLACK if start_button.is_hovered() and not start_button.disabled else Color.WHITE)

func _cost_row(caption: String, y: float) -> Label:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",3)
	_place(row,Rect2(1206,y,204,29))
	var label := _make_label(caption,19)
	label.add_theme_color_override("font_color",GOLD)
	row.add_child(label)
	var coin := TextureRect.new()
	coin.texture = _trimmed("res://assets/tanchuang-jiaoyi-coin.webp")
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.custom_minimum_size = Vector2(18,22)
	coin.size_flags_vertical = SIZE_SHRINK_CENTER
	coin.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(coin)
	var value := _make_label("—",20)
	row.add_child(value)
	return value

func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",_font)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("f8ecc8"))
	return label

func _label(text: String, rect: Rect2, font_size: int, centered := false) -> Label:
	var label := _make_label(text,font_size)
	if centered: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(label,rect)
	return label

func _place(control: Control, rect: Rect2) -> void:
	add_child(control)
	control.position = rect.position-FRAME.position
	control.size = rect.size
	control.set_meta("source_rect",rect)

func _button(text: String, rect: Rect2, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font",_font)
	button.add_theme_font_size_override("font_size",font_size)
	button.add_theme_color_override("font_color",Color("f8ecc8"))
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	for key in ["normal","hover","pressed","focus","disabled"]: button.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.9,0.72,0.32,0.12)
	hover.set_corner_radius_all(4)
	button.add_theme_stylebox_override("hover",hover)
	_place(button,rect)
	return button

func _trimmed(path: String) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	if ResourceLoader.exists(path):
		atlas.atlas = load(path) as Texture2D
	if atlas.atlas != null:
		atlas.region = Metrics.inspect(atlas.atlas).visible_rect
	return atlas

func _match_button_art(button: TextureButton, rect: Rect2) -> void:
	var hover := button.texture_hover as AtlasTexture
	var idle := button.texture_normal as AtlasTexture
	if hover == null or idle == null or hover.atlas == null or idle.atlas == null: return
	var hover_body := Metrics.solid_rect(hover.atlas)
	var idle_body := Metrics.solid_rect(idle.atlas)
	if hover_body.size.x <= 0.0 or hover_body.size.y <= 0.0 or hover.get_width() <= 0 or hover.get_height() <= 0: return
	var ratio := idle_body.size/hover_body.size
	idle.region = Rect2(idle_body.position-(hover_body.position-hover.region.position)*ratio,hover.region.size*ratio)
	var factor := minf(rect.size.x/hover.get_width(),rect.size.y/hover.get_height())
	var draw_size := hover.get_size()*factor
	button.position += (button.size-draw_size)*0.5
	button.size = draw_size

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
