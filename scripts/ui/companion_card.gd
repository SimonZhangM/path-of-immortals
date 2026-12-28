class_name CompanionCard
extends HBoxContainer

const ReplayFormat := preload("res://scripts/presentation/battle_replay_format.gd")
var portrait_card: PartyMemberCard
var slots: Array[TraitSlot] = []
var companion: CompanionState
var plaque: PartyMemberCard.Nameplate
var portrait: TextureRect
var _side: int
var _summary: PanelContainer

func configure(manager: GameManager, member: CompanionState, side: int, index: int) -> void:
	companion = member
	_side = side
	if member.definition.get("role") == "companion":
		_build_support(manager, member, side, index)
		return
	add_theme_constant_override("separation", 6)
	portrait_card = PartyMemberCard.new()
	add_child(portrait_card)
	portrait_card.configure(index, member)
	portrait_card.custom_minimum_size.x = 147
	for slot in 2:
		var view := TraitSlot.new()
		add_child(view)
		view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		view.configure(manager, member.traits[slot] if slot < member.traits.size() else {}, BattleSimulation.trait_key(side, index, slot))
		slots.append(view)

func _process(_delta: float) -> void:
	if portrait_card != null: portrait_card.refresh(companion)

func _build_support(manager: GameManager, member: CompanionState, side: int, index: int) -> void:
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := Control.new()
	box.custom_minimum_size = Vector2(160, 135)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	portrait = TextureRect.new()
	portrait.texture = load(member.definition.portrait)
	portrait.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.size = Vector2(106, 106)
	portrait.position = Vector2(4, 4)
	var mask := ShaderMaterial.new()
	mask.shader = preload("res://scripts/ui/portrait_mask.gdshader")
	mask.set_shader_parameter("portrait_size", portrait.size)
	portrait.material = mask
	box.add_child(portrait)
	plaque = PartyMemberCard.Nameplate.new()
	plaque.caption.text = member.definition.name
	plaque.size = Vector2(96, 32)
	plaque.position = Vector2(9, 103)
	box.add_child(plaque)
	for slot in member.traits.size():
		var view := TraitSlot.new()
		box.add_child(view)
		view.configure(manager, member.traits[slot], BattleSimulation.trait_key(side, index, slot), true)
		view.position = Vector2(125, 57 + (slot - (member.traits.size() - 1) * .5) * 66) - view.size * .5
		slots.append(view)

func show_replay(stats: BattleReplayStats, mode: String) -> void:
	if _summary != null:
		_summary.get_parent().remove_child(_summary)
		_summary.queue_free()
		_summary = null
	if stats == null: return
	var entries := ReplayFormat.companion_lines(companion.traits, stats.companion_metrics(_side, companion.id), mode)
	if entries.is_empty(): return
	# Overlay the gap under the nameplate without widening the leader column.
	_summary = PanelContainer.new()
	_summary.name = "CompanionReplay"
	_summary.mouse_filter = MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("081521df")
	style.set_corner_radius_all(7)
	style.set_content_margin_all(3)
	style.content_margin_left = 8
	style.content_margin_right = 8
	_summary.add_theme_stylebox_override("panel", style)
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	_summary.add_child(line)
	var font := FontVariation.new()
	font.base_font = get_theme_default_font()
	font.variation_embolden = 0.8
	for entry: Dictionary in entries:
		var pair := HBoxContainer.new()
		pair.mouse_filter = MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation", 2)
		line.add_child(pair)
		var icon := TextureRect.new()
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.texture = ReplayFormat.icon(entry.key)
		icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2.ONE * ReplayFormat.ICON_SIDE
		pair.add_child(icon)
		var label := Label.new()
		label.text = entry.text
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", Color.WHITE)
		pair.add_child(label)
	var anchor: Control = plaque if plaque != null else portrait_card
	anchor.add_child(_summary)
	_summary.reset_size()
	_summary.scale = Vector2.ONE * minf(1.0, 158.0 / _summary.size.x)
	_summary.position = Vector2((anchor.size.x - _summary.size.x * _summary.scale.x) * .5, anchor.size.y + 6)

func _draw() -> void:
	if portrait == null: return
	var center := Vector2(57, 57)
	draw_circle(center, 59, Color("53310d"), true, -1, true)
	draw_arc(center, 55, 0, TAU, 96, Color("ba813b"), 4, true)
	draw_arc(center, 56, -.65, 2.0, 48, Color("ffe8a0"), 2, true)
	draw_arc(center, 56, 2.8, 4.5, 48, Color("ffe8a0"), 2, true)
