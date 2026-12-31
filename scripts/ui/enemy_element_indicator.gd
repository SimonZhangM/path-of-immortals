extends Control

const Tooltip := preload("res://scripts/ui/enemy_element_tooltip.gd")
const Frames := preload("res://scripts/presentation/enemy_portrait_frames.gd")
const Armor := preload("res://scripts/ui/armor_type_indicator.gd")

var _enemy: PartyMemberState
var _player_rank: int
var _nameplate: Control
var _outline := PackedVector2Array()

static func supports(enemy: PartyMemberState) -> bool:
	var id: String = enemy.definition.get("element", "")
	return Frames.geometry.attribute_icons.has(id) and T01CombatRules.COUNTERS.has(id.trim_prefix("base.element."))

func configure(enemy: PartyMemberState, player_rank: int, nameplate: Control = null) -> void:
	name = "EnemyElementBadge"
	_enemy = enemy
	_player_rank = player_rank
	_nameplate = nameplate
	tooltip_text = "本体属性 · " + str(enemy._registry.get_element(enemy.definition.element).name) + "系"
	mouse_filter = MOUSE_FILTER_PASS
	if _nameplate == null:
		# The map already draws the element. Follow that texture as the map resizes.
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		if theme == null:
			theme = Theme.new()
			theme.set_stylebox("panel", "TooltipPanel", StyleBoxEmpty.new())
		return
	size = Vector2.ONE * Armor.BADGE_SIDE
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	var radius := size.x * 0.5
	for quarter in 4:
		for point: Vector2 in [Vector2(-0.22,-0.88), Vector2(-0.10,-0.97), Vector2(0,-1), Vector2(0.10,-0.97), Vector2(0.22,-0.88)]:
			_outline.append(point.rotated(quarter * PI * 0.5) * radius)
	_outline.append(_outline[0])
	var icon := TextureRect.new()
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = load(Frames.geometry.attribute_icons[enemy.definition.element])
	var ink := Frames.METRICS.solid_rect(icon.texture)
	var factor := size.x * 0.56 / maxf(ink.size.x, ink.size.y)
	icon.size = icon.texture.get_size() * factor
	icon.position = size * 0.5 - ink.get_center() * factor
	add_child(icon)

func _has_point(point: Vector2) -> bool:
	if _nameplate == null: return Rect2(Vector2.ZERO, size).has_point(point)
	return Geometry2D.is_point_in_polygon(point - size * 0.5, _outline)

func _draw() -> void:
	if _nameplate == null: return
	draw_set_transform(size * 0.5)
	draw_colored_polygon(_outline, Color("0c1d2c"))
	draw_polyline(_outline, Color("060d17",0.8), 3.5, true)
	draw_set_transform(size * 0.5, 0, Vector2.ONE * 0.94)
	draw_polyline(_outline, Color("ffefa3") if get_viewport().gui_get_hovered_control() == self else Color("d69a4a"), 2.5, true)
	draw_polyline(_outline.slice(0, 6), Color("ffe8a7"), 1.4, true)
	draw_set_transform(size * 0.5, 0, Vector2.ONE * 0.81)
	draw_polyline(_outline, Color("8c7955"), 1.0, true)

func _make_custom_tooltip(_text: String) -> Object:
	var tip := Tooltip.new()
	tip.configure(_enemy, _player_rank)
	if _nameplate != null: tip.anchor_to(_nameplate, SIDE_BOTTOM)
	else: tip.anchor_to(self, SIDE_TOP)
	return tip
