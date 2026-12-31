class_name BattleStatusIcons
extends GridContainer

const COLUMNS := 8
const ICON_SIDE := 32.0
const FRAME_SIDE := 34.0
const FRAME_INSET := 2.0
const FrameShader := preload("res://scripts/ui/battle_status_frame.gdshader")
const GLOW_SHAPES := ["upper_left", "leaf", "moss", "embers", "blood", "frost", "sides", "sweep", "ring"]
const BUFF_RIM := Color("#69cfbe")
const DEBUFF_RIM := Color("#ee826a")
const LAYER_FONT_SIZE := 13
const BADGE_HEIGHT := 14.0
const BADGE_PAD_X := 2.0
const SpecialStatuses = preload("res://scripts/presentation/battle_special_status_view.gd")
# The battle layout is scaled by 4/3 at native 2K: 0.375 becomes 0.5px.
const OUTLINE_RADIUS := 0.375
var visibility_revision := 0
var show_all_for_testing := false
var element_buffs_only := false
var show_frames := true
var slots: Dictionary = {}
var counts: Dictionary = {}
static var _textures: Dictionary = {}
static var _frame_materials: Dictionary[String, ShaderMaterial] = {}
var member: PartyMemberState
var manager: GameManager
var _display_order: Array[String] = []

class StatusSlot extends Control:
	var word: String
	var is_buff: bool
	var owner_grid: WeakRef
	var badge_backing: Panel
	func _make_custom_tooltip(_text: String) -> Object:
		var grid = owner_grid.get_ref()
		var tip := BattleStatusTooltip.new()
		tip.configure(word,grid.member,grid.manager)
		return tip

static func _frame_material(definition: Dictionary) -> ShaderMaterial:
	var word := String(definition.name)
	if not _frame_materials.has(word):
		var palette: Dictionary = definition.get("frame", {})
		var material := ShaderMaterial.new()
		material.shader = FrameShader
		material.set_shader_parameter("base_color", Color(palette.get("base", "15181b")))
		material.set_shader_parameter("glow_color", Color(palette.get("glow", "44494d")))
		material.set_shader_parameter("glow_shape", maxi(0, GLOW_SHAPES.find(palette.get("shape", "upper_left"))))
		material.set_shader_parameter("rim_color", BUFF_RIM if definition.kind == "buff" else DEBUFF_RIM)
		material.set_shader_parameter("frame_side", FRAME_SIDE)
		_frame_materials[word] = material
	return _frame_materials[word]

func configure() -> void:
	name = "BattleStatusIcons"
	columns = COLUMNS
	add_theme_constant_override("h_separation",2)
	add_theme_constant_override("v_separation",3)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(0, 0, 0, 0.72)
	badge_style.set_corner_radius_all(3)
	var definitions := ItemTooltip.status_keyword_definitions()
	if not element_buffs_only:
		definitions.append_array(SpecialStatuses.definitions().values())
	var ordered: Array[Dictionary] = []
	for kind in ["buff", "debuff"]:
		for definition: Dictionary in definitions:
			if definition.kind == kind: ordered.append(definition)
	for definition in ordered:
		var word := String(definition.name)
		if element_buffs_only and not T01Definition.is_buff(word): continue
		var slot := StatusSlot.new()
		# Grid order can run right to left, but layer counts stay bottom-right.
		slot.layout_direction = Control.LAYOUT_DIRECTION_LTR
		slot.word = word
		slot.is_buff = definition.kind == "buff"
		slot.owner_grid = weakref(self)
		slot.tooltip_text = word
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot.name = word
		slot.custom_minimum_size = Vector2.ONE * FRAME_SIDE if show_frames else Vector2(ICON_SIDE, ICON_SIDE + 2)
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(slot)
		if show_frames:
			var frame := ColorRect.new()
			frame.name = "Frame"
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.material = _frame_material(definition)
			slot.add_child(frame)
			frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var icon := TextureRect.new()
		icon.name = "Icon"
		var path := String(definition.icon)
		if not _textures.has(path):
			var source := load(path) as Texture2D
			var texture := AtlasTexture.new()
			texture.atlas = source
			texture.region = source.get_image().get_used_rect()
			_textures[path] = texture
		icon.texture = _textures[path]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if show_frames:
			icon.position = Vector2.ONE * FRAME_INSET
			icon.size = Vector2.ONE * (FRAME_SIDE - 2.0 * FRAME_INSET)
		else:
			icon.size = Vector2.ONE * ICON_SIDE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		# Trace the existing alpha silhouette without changing the source artwork.
		for step in 8:
			var outline := TextureRect.new()
			outline.name = "Outline%d" % step
			outline.texture = icon.texture
			outline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			outline.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			outline.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			outline.self_modulate = Color.BLACK
			outline.show_behind_parent = true
			outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.add_child(outline)
			outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			outline.position += Vector2.from_angle(TAU * step / 8.0) * OUTLINE_RADIUS
		if show_frames:
			var backing := Panel.new()
			backing.name = "BadgeBacking"
			backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
			backing.add_theme_stylebox_override("panel", badge_style)
			slot.add_child(backing)
			backing.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			backing.offset_right = -FRAME_INSET
			backing.offset_bottom = -FRAME_INSET
			backing.offset_top = backing.offset_bottom - BADGE_HEIGHT
			backing.hide()
			slot.badge_backing = backing
		var number := Label.new()
		number.name = "Layers"
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		number.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		number.add_theme_font_size_override("font_size",LAYER_FONT_SIZE)
		number.add_theme_color_override("font_color",Color.WHITE)
		number.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
		number.add_theme_constant_override("outline_size",0)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(number)
		number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if show_frames:
			number.offset_right = -(FRAME_INSET + BADGE_PAD_X)
			number.offset_bottom = -1.0
		for step in 8:
			var edge := Label.new()
			edge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			edge.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			edge.add_theme_font_size_override("font_size",LAYER_FONT_SIZE)
			edge.add_theme_color_override("font_color",Color.BLACK)
			edge.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
			edge.add_theme_constant_override("outline_size",0)
			edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			edge.show_behind_parent = true
			number.add_child(edge)
			# The empty parent is laid out later. Full-rect offsets calculated now
			# would retain the child's minimum height and displace its outline.
			edge.size = number.size
			number.resized.connect(func(): edge.size=number.size)
			edge.position = Vector2.from_angle(TAU * step / 8.0) * OUTLINE_RADIUS
		slots[word] = slot
		counts[word] = number
		_display_order.append(word)

func icon_texture(word: String) -> Texture2D:
	if not slots.has(word): return null
	return (slots[word].get_node("Icon") as TextureRect).texture

func recovery_origin(word: String) -> Vector2:
	if not is_inside_tree() or not slots.has(word): return Vector2.INF
	var icon: TextureRect = slots[word].get_node("Icon")
	# Keep the last laid-out position for a final tick that consumed its last layer.
	return icon.get_global_transform_with_canvas() * (icon.size * 0.5)

func refresh(current_member: PartyMemberState) -> void:
	member = current_member
	if member==null:
		hide()
		return
	# The full reference preview must fit above the board in five rows.
	columns = maxi(COLUMNS, ceili(slots.size() / 5.0)) if show_all_for_testing else COLUMNS
	var any_visible := false
	var simulation: BattleSimulation = manager.simulation if is_instance_valid(manager) else null
	var special := SpecialStatuses.snapshot(member, simulation)
	for word: String in slots:
		var layers := T01CombatRules.layers(member,word)
		if word == "毒蚀" and layers == 0: layers = member.toxin_stacks
		var shown := show_all_for_testing or layers > 0
		var text := str(layers) if layers > 0 else ""
		if SpecialStatuses.definitions().has(word):
			shown = show_all_for_testing or special.has(word)
			text = str(special.get(word, {}).get("badge", ""))
		var slot: StatusSlot = slots[word]
		var number: Label = counts[word]
		if slot.visible != shown: visibility_revision += 1
		slot.visible = shown
		number.visible = not text.is_empty()
		if number.text != text:
			number.text = text
			var font := number.get_theme_font("font")
			var font_size := LAYER_FONT_SIZE
			var width := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
			# Fractional shield and armor totals share the same badge size.
			var fit_total := word in ["剑幕", "雷盾", "蓄震"]
			if fit_total:
				while width > FRAME_SIDE - 2 * (FRAME_INSET + BADGE_PAD_X) and font_size > 8:
					font_size -= 1
					width = ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
				number.add_theme_font_size_override("font_size",font_size)
			for edge: Label in number.get_children():
				edge.text = text
				if fit_total: edge.add_theme_font_size_override("font_size",font_size)
			if slot.badge_backing:
				slot.badge_backing.visible = number.visible
				slot.badge_backing.offset_left = slot.badge_backing.offset_right - width - 2.0 * BADGE_PAD_X
		any_visible = any_visible or shown
	# The simulation inserts a status once, keeps its key when stacking, and
	# erases it at zero. Reapplication therefore naturally returns at the end.
	var desired: Array[String] = []
	if not show_all_for_testing:
		for word: String in member.combat_statuses:
			if slots.has(word) and slots[word].visible: desired.append(word)
		if member.toxin_stacks > 0 and not desired.has("毒蚀"): desired.append("毒蚀")
	for word: String in slots:
		if not desired.has(word): desired.append(word)
	if desired != _display_order:
		for index in desired.size(): move_child(slots[desired[index]],index)
		_display_order = desired
	visible = any_visible
