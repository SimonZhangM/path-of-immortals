class_name TraitSlot
extends Control

var manager: GameManager
var trait_data: Dictionary = {}
var runtime_key: String = ""
var pulse: float = 0.0
var _icon: AtlasTexture
var _info: PanelContainer

class SupportTooltip extends "res://scripts/ui/battle_badge_tooltip.gd":
	func _init(skill: Dictionary, image: Texture2D, element: String) -> void:
		_setup(266)
		var title := _row()
		_icon(title, image, 36)
		_text(title, skill.name, 24, GOLD, true)
		var kind := _text(title, element + "属性" + skill.damage_type, 16, INK)
		kind.size_flags_horizontal = SIZE_EXPAND_FILL
		kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_line()
		var seconds := String.num(skill.cooldown, 6).trim_suffix(".0")
		var effect := "每 %s 秒自动出手，基础伤害 %d 点。" % [seconds, skill.value]
		_text(_content, effect, 17, INK)

	func place_over(pinned: Control) -> void:
		if not is_inside_tree() or not is_instance_valid(pinned) or not pinned.is_inside_tree(): return
		var popup := get_window() as PopupPanel
		if popup == null: return
		var bounds := pinned.get_viewport_rect()
		var origin := pinned.get_global_transform_with_canvas().origin
		popup.position = Vector2i(origin.clamp(bounds.position, bounds.end - Vector2(popup.size)).round())

# The record table uses the same diamond without the live slot's timer or input.
static func icon_for(trait_id: String) -> AtlasTexture:
	if trait_id != "base.trait.ali.moon_slash": return null
	var icon := AtlasTexture.new()
	icon.atlas = preload("res://assets/UI-companion-ali-ui.png")
	icon.region = Rect2(681, 47, 520, 520)
	icon.filter_clip = true
	return icon

func configure(game: GameManager, definition: Dictionary, key: String, compact := false) -> void:
	manager = game
	trait_data = definition
	runtime_key = key
	custom_minimum_size = Vector2(76, 88)
	tooltip_text = str(trait_data.get("name", "空特质槽"))
	if not trait_data.is_empty():
		tooltip_text += " · %s · %s\n%s" % ["主动" if trait_data["kind"] == "active" else "被动", manager.registry.get_element(trait_data["element"])["name"], trait_data.get("description", "")]
	manager.presentation_events.connect(_on_events)
	if compact:
		custom_minimum_size = Vector2(64, 64)
		size = custom_minimum_size
		_icon = icon_for(definition.id)
		if _icon == null: return
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tooltip_text = definition.name
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_info = _support_tooltip()
		# Keep the skill, both portraits and the replay totals visible above the card.
		_info.position = Vector2(-96, 192)
		_info.z_index = 5
		_info.hide()
		add_child(_info)
		manager.battle_started.connect(_info.hide)
		manager.adjustment_changed.connect(_info.hide)

func _gui_input(event: InputEvent) -> void:
	if _icon != null and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_info.visible = not _info.visible
		accept_event()

func _input(event: InputEvent) -> void:
	if _info == null or not _info.visible: return
	if event is InputEventMouseButton and event.pressed and not get_global_rect().has_point(event.position):
		_info.hide()
	elif event.is_action_pressed("ui_cancel"):
		_info.hide()
		get_viewport().set_input_as_handled()

func _on_events(events: Array[Dictionary]) -> void:
	for event in events:
		if event["kind"] == "trait_activated" and event["key"] == runtime_key:
			pulse = 0.24

func _get_tooltip(_point: Vector2) -> String:
	return "" if _info != null and _info.visible else tooltip_text

func _support_tooltip() -> SupportTooltip:
	return SupportTooltip.new(trait_data, _icon, manager.registry.get_element(trait_data.element).name)

func _make_custom_tooltip(for_text: String) -> Object:
	if _icon != null:
		# Godot can request a custom tooltip even when the pinned card suppresses its text.
		if _info.visible: return null
		var tip := _support_tooltip()
		tip.ready.connect(tip.place_over.bind(_info), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
		return tip
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("0d1520", 0.99)
	box.border_color = CooldownRing.tint(manager.registry, trait_data.get("element", "base.element.none"))
	box.set_border_width_all(1)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", box)
	var label := Label.new()
	label.text = for_text
	label.custom_minimum_size.x = 360
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(label)
	return panel

func _process(delta: float) -> void:
	pulse = maxf(0, pulse - delta)
	queue_redraw()

func _draw() -> void:
	var remaining := 0.0
	if trait_data.get("kind") == "active" and manager.simulation.state.phase == GameState.Phase.BATTLE:
		remaining = clampf(manager.simulation.trait_remaining_usec(runtime_key) / (trait_data.cooldown * 1_000_000.0), 0.0, 1.0)
	if _icon != null:
		draw_texture_rect(_icon, Rect2(Vector2.ZERO, size), false, Color(Color.WHITE * (1.0 + pulse * 2), 1))
		if remaining > 0:
			var half := size.x * .44
			var c := size * .5
			var corners := PackedVector2Array([c + Vector2.UP * half, c + Vector2.RIGHT * half, c + Vector2.DOWN * half, c + Vector2.LEFT * half])
			if remaining >= 1.0:
				draw_colored_polygon(corners, Color("041224b0"))
			else:
				var wedge := PackedVector2Array([c])
				for i in ceili(remaining * 4): wedge.append(corners[i])
				var v := Vector2.UP.rotated(TAU * remaining)
				wedge.append(c + v * half / (absf(v.x) + absf(v.y)))
				draw_colored_polygon(wedge, Color("041224b0"))
		return
	var color := CooldownRing.tint(manager.registry, trait_data.get("element", "base.element.none"))
	var center := size * 0.5
	# A shallow shadow hugs each rim; no shared shaded panel between skills.
	for layer in 5:
		draw_circle(center + Vector2(0, 1.5), 44.0 - layer * 2.0, Color(0.04, 0.05, 0.06, 0.015 + layer * 0.022), true, -1, true)
	draw_circle(center, 34, Color("080f13", 0.92))
	draw_arc(center, 33, 0, TAU, 64, Color("b7985b"), 2, true)
	draw_arc(center, 29, 0, TAU, 64, Color(color, 0.24), 1, true)
	draw_string(get_theme_default_font(), center + Vector2(-34, 5), trait_data.get("name", "—"), HORIZONTAL_ALIGNMENT_CENTER, 68, 17, color)
	if remaining > 0:
		draw_arc(center, 31, -PI * .5, TAU * remaining - PI * .5, 64, color, 3, true)
	if pulse > 0:
		draw_circle(center, 31, Color(1, 1, 1, 0.17 * sin(pulse / 0.24 * PI)))
