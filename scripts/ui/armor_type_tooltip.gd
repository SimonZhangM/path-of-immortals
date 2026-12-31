extends "res://scripts/ui/battle_badge_tooltip.gd"

func configure(kind: String, image: Texture2D, tint: Color, body_name: String, enemy_side := false) -> void:
	name = "ArmorTypeTooltip"
	_setup(340)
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
