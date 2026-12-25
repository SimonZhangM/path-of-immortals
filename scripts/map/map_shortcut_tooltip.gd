extends Control
## Fixed-size artwork shared by all map shortcut descriptions.
const SettingsInput = preload("res://scripts/settings/settings_input.gd")
const Settings = preload("res://scripts/settings/game_settings.gd")
const KEY_FONT_SIZE := 14
const ART_SCALE := 0.8 * 0.9
const POINTER_CENTER := Vector2(1, 49) * ART_SCALE
var title_label: Label
var body_label: Label
var shortcut_label: Label
var content: Control
var rows: VBoxContainer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var background := TextureRect.new()
	background.texture = load("res://assets/UI-map-icon-info.webp")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = background.texture.get_size() * ART_SCALE
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 23)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(content)
	rows = VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override("separation", 4)
	content.add_child(rows)
	content.resized.connect(_layout_content)
	rows.sort_children.connect(_center_content_ink)
	var title_row := HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("separation", 10)
	rows.add_child(title_row)
	title_label = Label.new()
	var serif := preload("res://scripts/ui/ui_fonts.gd").simsun(700)
	var bold := FontVariation.new()
	bold.base_font = serif
	bold.variation_embolden = 0.8
	title_label.add_theme_font_override("font", bold)
	title_label.add_theme_font_size_override("font_size", 18)
	title_label.add_theme_color_override("font_color", Color("f3dca1"))
	title_row.add_child(title_label)
	shortcut_label = Label.new()
	shortcut_label.add_theme_font_size_override("font_size", KEY_FONT_SIZE)
	shortcut_label.add_theme_color_override("font_color", Color("f3dca1"))
	shortcut_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shortcut_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shortcut_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var key_style := StyleBoxFlat.new()
	key_style.bg_color = Color("071b26")
	key_style.border_color = Color("b99b51")
	key_style.set_border_width_all(1)
	key_style.set_corner_radius_all(3)
	key_style.content_margin_left = 5
	key_style.content_margin_right = 5
	shortcut_label.add_theme_stylebox_override("normal", key_style)
	title_row.add_child(shortcut_label)
	body_label = Label.new()
	body_label.add_theme_font_override("font", load("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf"))
	body_label.add_theme_font_size_override("font_size", 15)
	body_label.add_theme_color_override("font_color", Color("b5c4c7"))
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(body_label)
	hide()

func present(entry: Dictionary) -> void:
	title_label.text = entry.title
	body_label.text = entry.description
	shortcut_label.text = SettingsInput.action_label(entry.action)
	shortcut_label.visible = bool(Settings.value("shortcut_hints", true)) and not shortcut_label.text.is_empty()
	show()
	_layout_content.call_deferred()

func _layout_content() -> void:
	if rows == null: return
	if shortcut_label.visible and content.size.x > 0:
		var available := floorf(content.size.x) - title_label.get_combined_minimum_size().x
		available -= title_label.get_parent().get_theme_constant("separation")
		available -= shortcut_label.get_theme_stylebox("normal").get_minimum_size().x
		var font := shortcut_label.get_theme_font("font")
		var pixels := KEY_FONT_SIZE
		while pixels > 10 and font.get_string_size(shortcut_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > available:
			pixels -= 1
		shortcut_label.add_theme_font_size_override("font_size", pixels)
	rows.size = Vector2(content.size.x, rows.get_combined_minimum_size().y)
	rows.position = Vector2.ZERO
	rows.queue_sort()

func _center_content_ink() -> void:
	if title_label.text.is_empty(): return
	var top := INF
	var bottom := -INF
	for label in [title_label, body_label]:
		var font: Font = label.get_theme_font("font")
		var font_size: int = label.get_theme_font_size("font_size")
		var ink := CooldownRing.ink_vertical_bounds(font, label.text, font_size)
		var baseline: float = label.position.y + font.get_ascent(font_size)
		if label == title_label: baseline += label.get_parent().position.y
		top = minf(top, baseline + ink.x)
		bottom = maxf(bottom, baseline + ink.y + (label.get_line_count() - 1) * font.get_height(font_size))
	# The painted frame spans source y=8..96; its center differs from the canvas.
	# Glyph atlas bounds include faint raster padding; 1.5 design pixels aligns
	# the visible strokes at both 1080p and 2K while retaining the same frame.
	rows.position.y = 52.0 * ART_SCALE + 1.5 - content.position.y - (top + bottom) * 0.5
