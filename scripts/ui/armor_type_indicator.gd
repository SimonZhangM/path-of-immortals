extends Control
## Shared display for the inventory attribute row and both battle portraits.
const Tooltip := preload("res://scripts/ui/armor_type_tooltip.gd")
const HEAVY := preload("res://assets/UI-armor-type-heavy-atlas.png")
const ICONS := {
	"无甲": preload("res://assets/UI-armor-type-none.png"),
	"轻甲": preload("res://assets/UI-armor-type-light.png"),
	"重甲": HEAVY,
	"灵甲": preload("res://assets/UI-armor-type-spirit.png")
}
const COLORS := {"无甲":Color("eef3ff"), "轻甲":Color("adf4e3"), "重甲":Color("ffdb92"), "灵甲":Color("92dfff")}
const BADGE_SIDE := 50.0
const PEAK_SCALE := 1.22

var armor_type := ""
var icon := TextureRect.new()
var _value: Label
var _badge: bool
var enemy_side: bool
var _inventory: InventoryState
var _registry: ContentRegistry
var _pulse: Tween

func _init(badge := false, enemy := false) -> void:
	_badge = badge
	enemy_side = enemy
	name = "ArmorTypeBadge" if badge else "ArmorTypeRow"
	mouse_filter = MOUSE_FILTER_PASS
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	icon.name = "ArmorTypeIcon"
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(icon)
	if badge:
		size = Vector2.ONE * BADGE_SIDE
		pivot_offset = size * 0.5
		icon.position = Vector2(5,5)
		icon.size = Vector2(40,40)
	else:
		custom_minimum_size = Vector2(164,33)
		icon.size = Vector2(27,27)
		icon.pivot_offset = icon.size * 0.5
		icon.position = Vector2(5,3)
		var caption := _row_label("甲型",22)
		caption.name = "ArmorTypeCaption"
		caption.offset_left = 39
		caption.offset_right = 101
		caption.add_theme_color_override("font_color",Color("fbf4bf"))
		_value = _row_label("",21)
		_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_value.anchor_left = 1
		_value.anchor_right = 1
		_value.offset_left = -64
		_value.offset_right = 0

func _row_label(text: String, pixels: int) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.text = text
	label.add_theme_font_override("font", UiFonts.kaiti())
	label.add_theme_font_size_override("font_size", pixels)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(label)
	label.anchor_bottom = 1
	return label

func _draw() -> void:
	var hovered := get_viewport().gui_get_hovered_control() == self
	if not _badge:
		if hovered: draw_rect(Rect2(Vector2.ZERO,size), Color("8cd8cd",0.10))
		return
	var center := size * 0.5
	var radius := center.x
	draw_circle(center + Vector2(0,1), radius+1.5, Color("060d17",0.75),true,-1,true)
	if hovered: draw_circle(center, radius+1, Color("ffefa3"),false,1.6,true)
	draw_circle(center, radius, Color("c6974a"),true,-1,true)
	draw_arc(center, radius-1, PI, TAU, 48, Color("ffe8a7"),1.6,true)
	draw_circle(center, radius-2.5, Color("0c1d2c"),true,-1,true)
	draw_circle(center, radius-4, Color("8c7955"),false,0.9,true)

func _has_point(point: Vector2) -> bool:
	if _badge: return point.distance_squared_to(size*0.5) <= size.x*size.x*0.25
	return Rect2(Vector2.ZERO,size).has_point(point)

func update_type(kind: String, inventory: InventoryState, registry: ContentRegistry) -> void:
	_inventory = inventory
	_registry = registry
	if kind.is_empty(): kind = "无甲"
	if kind == armor_type: return
	var changed := not armor_type.is_empty()
	armor_type = kind
	tooltip_text = "甲型 · " + kind
	if kind == "重甲":
		# Only the center sprite of the approved sheet belongs to the heavy class.
		var region := AtlasTexture.new()
		region.atlas = HEAVY
		var side := HEAVY.get_width()/3.0
		region.region = Rect2(side,0,side,HEAVY.get_height())
		region.filter_clip = true
		icon.texture = region
	else:
		icon.texture = ICONS[kind]
	if _value != null:
		_value.text = kind
		_value.add_theme_color_override("font_color",COLORS[kind])
	if changed and is_visible_in_tree():
		pulse()
		get_node("/root/UiButtonAudio").play_cue(&"armor_clasp" if kind in ["轻甲", "重甲"] else &"armor_soft")

func is_pulsing() -> bool:
	return _pulse != null and _pulse.is_running()

func pulse() -> void:
	var target: Control = self if _badge else icon
	if _pulse != null: _pulse.kill()
	target.scale = Vector2.ONE
	target.modulate = Color.WHITE
	_pulse = create_tween()
	_pulse.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pulse.tween_property(target, "scale", Vector2.ONE * PEAK_SCALE, 0.09)
	_pulse.parallel().tween_property(target, "modulate", Color(1.32,1.32,1.32), 0.09)
	_pulse.tween_property(target, "scale", Vector2.ONE, 0.16)
	_pulse.parallel().tween_property(target, "modulate", Color.WHITE, 0.16)

func _make_custom_tooltip(_text: String) -> Object:
	var bodies: PackedStringArray = []
	var parts: PackedStringArray = []
	if _inventory != null:
		for entry: Dictionary in _inventory.get_instances():
			var item := _registry.item_for_entry(entry)
			if item.armor_slot in ["身甲","衣甲"] and item.armor_type == armor_type:
				bodies.append(item.display_name)
			elif enemy_side and "防具部件" in item.tags:
				parts.append(item.display_name)
	# Creature armor is innate. Its defensive organ can have zero capacity.
	if bodies.is_empty() and enemy_side: bodies = parts
	var title := "无护具" if enemy_side else "未穿身甲"
	if not bodies.is_empty(): title = bodies[0]
	if bodies.size() > 1: title += "等%d件" % bodies.size()
	var tip := Tooltip.new()
	tip.configure(armor_type, icon.texture, COLORS[armor_type], title, enemy_side)
	if _badge:
		# The native popup receives its final size and cursor offset after ready.
		tip.ready.connect(_position_battle_tip.bind(tip), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	return tip

func _position_battle_tip(tip: Control) -> void:
	if not is_inside_tree() or not is_instance_valid(tip) or not tip.is_inside_tree(): return
	var popup := tip.get_window() as PopupPanel
	if popup == null: return
	# Both titles have the same top inset. Anchor the top edge to the badge
	# center, ignoring the opening pulse and the different amounts of text.
	var center := get_global_transform_with_canvas() * pivot_offset
	var scale_x := get_parent_control().get_global_transform_with_canvas().get_scale().x
	var offset_x := (BADGE_SIDE * 0.5 + 6) * scale_x
	var origin := center
	origin.x += -offset_x - popup.size.x if enemy_side else offset_x
	var bounds := get_viewport_rect()
	popup.position = Vector2i(origin.clamp(bounds.position, bounds.end - Vector2(popup.size)).round())
