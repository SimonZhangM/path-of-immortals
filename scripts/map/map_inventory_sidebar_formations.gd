extends Control

signal new_formation_requested
signal action_requested(action: String, formation_id: String)

const VISIBLE_SLOTS := 5
const ART_WIDTH := 196.0
const RULE_WIDTH := 164.0 * 1.1
const FRAME_REGION := Rect2(16, 30, 620, 154)
# Main blue rim inside the cropped source image (excluding its soft outer glow).
const SELECTED_RIM := Rect2(4, 6, 612, 140)

var loadout: MapLoadoutState
var return_rule: TextureRect
var actions_art: TextureRect
var scroll: ScrollContainer
var rows: VBoxContainer
var empty_hint: Label
var preview_active := false
var return_gap := 19.45
var new_button: Button
var selected_id := ""
var action_buttons: Dictionary = {}
var sidebar_icon_paths: Dictionary = {}
const ACTION_RECTS := {
	"preview": Rect2(14, 158, 310, 110),
	"restore": Rect2(354, 158, 310, 110),
	"delete": Rect2(14, 290, 310, 110),
	"configure": Rect2(354, 290, 310, 110),
}

func configure(state: MapLoadoutState, icon_options: Array = []) -> void:
	loadout = state
	for option: Dictionary in icon_options:
		sidebar_icon_paths[option.icon] = option.get("sidebar_icon", option.icon)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return_rule = _art(self, "SidebarReturnRule", "res://assets/UI-chuwudai-left-fengexian.webp")
	actions_art = _art(self, "SidebarFormationActions", "res://assets/UI-chuwudai-left-5buttons.webp")
	# Align the visible five-button group, excluding loose low-alpha export pixels.
	(actions_art.texture as AtlasTexture).region = Rect2(22, 72, 680, 402)
	var actions_material := ShaderMaterial.new()
	actions_material.shader = preload("res://scripts/map/map_formation_actions.gdshader")
	actions_art.material = actions_material
	new_button = Button.new()
	new_button.name = "NewSidebarFormation"
	new_button.disabled = loadout == null
	new_button.focus_mode = Control.FOCUS_NONE
	new_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		new_button.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())
	actions_art.add_child(new_button)
	new_button.pressed.connect(func(): new_formation_requested.emit())
	for action: String in ACTION_RECTS:
		var button := Button.new()
		button.name = "FormationAction_" + action
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())
		actions_art.add_child(button)
		button.pressed.connect(func(): action_requested.emit(action, selected_id))
		action_buttons[action] = button
	scroll = ScrollContainer.new()
	scroll.name = "SidebarFormationScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll)
	_style_scrollbar()
	rows = VBoxContainer.new()
	rows.name = "SidebarFormationRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 0)
	scroll.add_child(rows)
	empty_hint = Label.new()
	empty_hint.text = "暂无预设，点击「新建阵型」"
	empty_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_hint.add_theme_font_size_override("font_size", 14)
	empty_hint.add_theme_font_override("font", preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf"))
	empty_hint.add_theme_constant_override("outline_size", 2)
	empty_hint.add_theme_color_override("font_outline_color", Color("152433"))
	empty_hint.add_theme_color_override("font_color", Color("a1a8ae"))
	add_child(empty_hint)
	resized.connect(_layout)
	if loadout != null:
		loadout.formations_changed.connect(_refresh)
	_refresh()

func _style_scrollbar() -> void:
	var bar := scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color("164955")
	track.set_corner_radius_all(2)
	track.content_margin_left = 2
	track.content_margin_right = 2
	track.expand_margin_left = -2
	track.expand_margin_right = -2
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	for state_name: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var thumb := StyleBoxFlat.new()
		thumb.bg_color = Color("efd18a") if state_name == "grabber" else Color("ffe6a5")
		thumb.set_corner_radius_all(3)
		thumb.content_margin_top = 8
		thumb.content_margin_bottom = 8
		thumb.expand_margin_left = -1
		thumb.expand_margin_right = -1
		bar.add_theme_stylebox_override(state_name, thumb)
	for direction: String in ["decrement", "increment"]:
		var points := "1,9 4,6 7,9" if direction == "decrement" else "1,5 4,8 7,5"
		var marker := Image.new()
		marker.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="8" height="14" viewBox="0 0 8 14"><polyline points="%s" fill="none" stroke="#efd18a" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>' % points, 3.0)
		marker.generate_mipmaps()
		# Keep native scroll behavior while rendering at eight design pixels wide.
		var icon_image := Image.new()
		icon_image.copy_from(marker)
		icon_image.resize(8,14,Image.INTERPOLATE_LANCZOS)
		icon_image.generate_mipmaps()
		var arrow := ImageTexture.create_from_image(icon_image)
		for suffix: String in ["", "_highlight", "_pressed"]:
			bar.add_theme_icon_override(direction + suffix, arrow)

func _art(parent: Node, node_name: String, path: String) -> TextureRect:
	var art := TextureRect.new()
	art.name = node_name
	art.texture = BattleActionButton.trimmed_art(path)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art

func _refresh() -> void:
	if loadout == null or loadout.find_formation(selected_id).is_empty():
		selected_id = ""
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	if loadout != null:
		for entry: Dictionary in loadout.formations:
			var slot := CenterContainer.new()
			slot.name = "SidebarFormation_" + entry.id
			slot.set_meta("formation_id", entry.id)
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rows.add_child(slot)
			var art := _art(slot, "FormationBackground", "res://assets/UI-chuwudai-left-blueframe.webp")
			# Use the complete rounded frame without the detached low-alpha export specks.
			(art.texture as AtlasTexture).region = FRAME_REGION
			var select := Button.new()
			select.name = "SelectFormation"
			select.focus_mode = Control.FOCUS_NONE
			select.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			select.toggle_mode = true
			for state_name in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
				select.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())
			var selected := StyleBoxFlat.new()
			selected.bg_color = Color(0.0, 0.2, 0.25, 0.05)
			selected.border_color = Color("c2fbff")
			selected.set_border_width_all(1)
			selected.shadow_color = Color(0.2, 0.9, 1.0, 0.1)
			selected.shadow_size = 3
			art.add_child(select)
			select.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			var highlight := Panel.new()
			highlight.name = "SelectedRim"
			highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
			highlight.add_theme_stylebox_override("panel", selected)
			select.add_child(highlight)
			var align_rim := func():
				var factor := art.size.x / FRAME_REGION.size.x
				highlight.position = SELECTED_RIM.position * factor
				highlight.size = SELECTED_RIM.size * factor
				selected.set_corner_radius_all(roundi(44 * factor))
			art.resized.connect(align_rim)
			align_rim.call()
			select.pressed.connect(select_formation.bind(entry.id))
			var content := HBoxContainer.new()
			content.mouse_filter = Control.MOUSE_FILTER_IGNORE
			content.add_theme_constant_override("separation", 8)
			art.add_child(content)
			content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			content.offset_left = 8
			content.offset_right = -8
			content.offset_top = 4
			content.offset_bottom = -4
			var icon := _art(content, "SavedFormationIcon", sidebar_icon_paths.get(entry.icon, entry.icon))
			icon.custom_minimum_size = Vector2(30, 30)
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var label := Label.new()
			label.name = "SavedFormationName"
			label.text = entry.name
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.clip_text = true
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.add_theme_font_size_override("font_size", 16)
			label.add_theme_color_override("font_color", Color("fff0b8"))
			label.add_theme_font_override("font", preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf"))
			content.add_child(label)
	empty_hint.visible = rows.get_child_count() == 0
	_refresh_selection()
	_layout()

func set_preview_active(active: bool) -> void:
	if preview_active == active: return
	preview_active = active
	_refresh_selection()

func select_formation(id: String) -> void:
	selected_id = id if loadout != null and not loadout.find_formation(id).is_empty() else ""
	_refresh_selection()

func _refresh_selection() -> void:
	for slot in rows.get_children():
		var button := slot.find_child("SelectFormation", true, false) as Button
		button.set_pressed_no_signal(slot.get_meta("formation_id") == selected_id)
		button.get_node("SelectedRim").visible = button.button_pressed
	for action: String in action_buttons:
		action_buttons[action].disabled = not preview_active if action == "restore" else selected_id.is_empty()
		action_buttons[action].mouse_default_cursor_shape = Control.CURSOR_ARROW if action_buttons[action].disabled else Control.CURSOR_POINTING_HAND
	var mat := actions_art.material as ShaderMaterial
	mat.set_shader_parameter("has_loadout", loadout != null)
	mat.set_shader_parameter("has_selection", not selected_id.is_empty())
	mat.set_shader_parameter("can_restore", preview_active)

func _layout() -> void:
	if actions_art == null:
		return
	return_rule.size = return_rule.texture.get_size() * (RULE_WIDTH / return_rule.texture.get_width())
	return_rule.position = Vector2((size.x - return_rule.size.x) * 0.5, size.y - return_gap - return_rule.size.y * 0.5)
	actions_art.size = actions_art.texture.get_size() * (ART_WIDTH / actions_art.texture.get_width())
	(actions_art.material as ShaderMaterial).set_shader_parameter("art_size", actions_art.size)
	actions_art.position = Vector2((size.x - actions_art.size.x) * 0.5, return_rule.position.y - 12 - actions_art.size.y)
	new_button.position = Vector2(2, 3) * (ART_WIDTH / 680.0)
	new_button.size = Vector2(676, 131) * (ART_WIDTH / 680.0)
	for action: String in action_buttons:
		action_buttons[action].position = ACTION_RECTS[action].position * (ART_WIDTH / 680.0)
		action_buttons[action].size = ACTION_RECTS[action].size * (ART_WIDTH / 680.0)
	scroll.position = Vector2(6, 0)
	scroll.size = Vector2(maxf(0, size.x - 12), maxf(0, actions_art.position.y - 10))
	empty_hint.position = scroll.position
	empty_hint.size = scroll.size
	var pitch := floorf(scroll.size.y / VISIBLE_SLOTS)
	var available_width := minf(ART_WIDTH, scroll.size.x - scroll.get_v_scroll_bar().get_combined_minimum_size().x)
	rows.custom_minimum_size.y = pitch * maxi(VISIBLE_SLOTS, rows.get_child_count())
	for slot: CenterContainer in rows.get_children():
		slot.custom_minimum_size.y = pitch
		var art := slot.get_child(0) as TextureRect
		var art_scale := minf(available_width / art.texture.get_width(), maxf(0, pitch - 2) / art.texture.get_height())
		art.custom_minimum_size = art.texture.get_size() * art_scale
