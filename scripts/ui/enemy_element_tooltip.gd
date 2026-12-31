extends "res://scripts/ui/battle_badge_tooltip.gd"

const Frames := preload("res://scripts/presentation/enemy_portrait_frames.gd")
const FAVORABLE := Color("98efc6")
const UNFAVORABLE := Color("ffa08c")

func configure(enemy: PartyMemberState, player_rank: int) -> void:
	name = "EnemyElementTooltip"
	_setup(414)
	var registry := enemy._registry
	var id: String = enemy.definition.element
	var target := id.trim_prefix("base.element.")
	var info := registry.get_element(id)
	var kind := str(info.name) + "系"
	var title := _row()
	_icon(title, load(Frames.geometry.attribute_icons[id]), 50)
	_text(title, kind, 27, Color(info.color).lightened(0.32), true)
	var source := _text(title, enemy.definition.name + " · 本体属性", 16, INK)
	source.size_flags_horizontal = SIZE_EXPAND_FILL
	source.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_line()
	var active := mini(player_rank, T01CombatRules.rank(enemy)) >= T01CombatRules.COUNTER_MIN_RANK
	if not active:
		_text(_content, "本场相克未生效，双方均需达到炼气期。", 17, GOLD)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 7)
	_content.add_child(grid)
	for caption in ["我方攻击属性", "相克关系", "护甲", "气血"]:
		_cell(grid, caption, 18, GOLD, true)
	for direction: int in [1, -1]:
		var attacks := HBoxContainer.new()
		attacks.alignment = BoxContainer.ALIGNMENT_CENTER
		attacks.add_theme_constant_override("separation", 0)
		grid.add_child(attacks)
		for attack: String in T01CombatRules.COUNTERS:
			if T01CombatRules.element_relation(attack, target) != direction: continue
			var attack_id := "base.element." + attack
			if attacks.get_child_count(): attacks.add_spacer(false).custom_minimum_size.x = 8
			_icon(attacks, load(Frames.geometry.attribute_icons[attack_id]), 37)
			_text(attacks, registry.get_element(attack_id).name, 20, INK, true)
		var color := FAVORABLE if direction == 1 else UNFAVORABLE
		if not active: color = INK
		_cell(grid, "克制" + kind if direction == 1 else "被" + kind + "克制", 18, color)
		for step in [T01CombatRules.COUNTER_ARMOR_STEP, T01CombatRules.COUNTER_HP_STEP]:
			var rate := 1.0 + direction * float(step) if active else 1.0
			_cell(grid, "%d%%" % roundi(rate * 100), 19, color)
	_line()
	_text(_content, "仅列直接属性伤害的基础倍率，灵盾不受相克影响。", 15, INK)

func _cell(grid: GridContainer, caption: String, pixels: int, color: Color, heading := false) -> void:
	var label := _text(grid, caption, pixels, color, heading)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
