extends PanelContainer
## The battle and bag themes leave the native popup panel empty.
const GOLD := Color("f1d19a")
const INK := Color("d4e0e4")
var _content := VBoxContainer.new()

func configure(kind: String, image: Texture2D, tint: Color, body_name: String, enemy_side := false) -> void:
	name = "ArmorTypeTooltip"
	custom_minimum_size.x = 340
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("0b202e",0.985)
	panel.border_color = Color("e0bf7d")
	panel.set_border_width_all(1)
	panel.set_content_margin_all(16)
	panel.shadow_color = Color(0,0,0,0.56)
	panel.shadow_size = 5
	add_theme_stylebox_override("panel",panel)
	add_child(_content)
	_content.add_theme_constant_override("separation", 10)
	var title := _row()
	_icon(title,image,50)
	_text(title,kind,27,tint,true)
	var body := _text(title,body_name,16,INK)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_line()
	_entry_rates(kind, enemy_side)
	_heading("受到的伤害倍率")
	var attacks := _row()
	for attack in ["斩击","穿刺","钝击","法术型"]:
		if attacks.get_child_count(): attacks.add_child(VSeparator.new())
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		attacks.add_child(column)
		var rate := EffectSystem.armor_multiplier(attack,kind)
		var color := Color("98efc6") if rate < 1 else Color("ffa08c") if rate > 1 else Color("f8eed6")
		_text(column,"法术" if attack == "法术型" else attack,16,INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_text(column,"%d%%" % roundi(rate*100),18,color).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not enemy_side:
		_line()
		_text(_content,"仅身甲决定甲型，破甲后仍有效。",15,INK)

func _entry_rates(kind: String, enemy_side: bool) -> void:
	var armor := EquipmentMechanics.enemy_entry_armor_ratio(kind) if enemy_side else EquipmentMechanics.player_entry_armor_ratio(kind)
	var barrier := EquipmentMechanics.enemy_entry_barrier_ratio(kind) if enemy_side else EquipmentMechanics.entry_barrier_ratio(kind)
	_text(_content,"首次上阵·按一轮回复量折算后补充",19,GOLD,true)
	var rates := _row()
	_icon(rates,preload("res://assets/UI-player-status-armor.webp"),25)
	_text(rates,"护甲",16,INK)
	_text(rates,"%d%%" % roundi(armor*100),18,Color("ffeaac"))
	rates.add_spacer(false)
	_icon(rates,preload("res://assets/UI-player-status-sheild.webp"),25)
	_text(rates,"灵盾",16,INK)
	_text(rates,"%d%%" % roundi(barrier*100),18,Color("dcc6ff"))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size).grow(-3.5), Color("9c875f",0.48), false, 1)
	var diamond := PackedVector2Array([Vector2(0,-5),Vector2(5,0),Vector2(0,5),Vector2(-5,0)])
	for center: Vector2 in [Vector2(4,4),size - Vector2(4,4)]:
		draw_set_transform(center)
		draw_colored_polygon(diamond,Color("f8d791"))

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",7)
	_content.add_child(row)
	return row

func _heading(caption: String) -> void:
	var row := _row()
	_text(row,caption,19,GOLD,true)
	var rule := HSeparator.new()
	rule.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(rule)

func _line() -> void:
	var line := ColorRect.new()
	line.color = Color("c0a675",0.55)
	line.custom_minimum_size.y = 1
	_content.add_child(line)

func _text(parent: Control, caption: String, pixels: int, color: Color, heading := false) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_override("font", UiFonts.kaiti() if heading else UiFonts.harmony())
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

func _icon(parent: Control, image: Texture2D, side: int) -> void:
	var rect := TextureRect.new()
	rect.texture = image
	rect.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2.ONE * side
	rect.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(rect)
