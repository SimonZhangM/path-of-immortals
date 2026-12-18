class_name MapTechniqueBookCard
extends Button

var book_id := ""
var element_id := ""
var preview_art: TextureRect
var status: Label
var primary_tag: Label
var selection: ColorRect

func _show_selection(active: bool) -> void:
	if active:
		selection = preload("res://scripts/map/map_technique_book_selection.gd").new()
		add_child(selection)
		move_child(selection, 0)
		selection.configure(element_id.get_slice(".", 2))
	elif selection != null:
		selection.hide()
		selection.queue_free()
		selection = null

func set_preview_texture(texture: Texture2D) -> void:
	preview_art.texture = texture

func configure(book: Dictionary, color: Color, group: ButtonGroup, stage: int = 0) -> void:
	book_id = book.id
	element_id = "base.element." + String(book.element)
	name = "Book_" + book_id.get_slice(".", 2)
	toggle_mode = true
	button_group = group
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(241, 94)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("081b28e6")
	normal.border_color = Color("304956")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.set_content_margin_all(0)
	add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = Color(color, 0.65)
	add_theme_stylebox_override("hover", hover)
	# Keep a background while pressing a new card, before its toggle is committed.
	add_theme_stylebox_override("pressed", normal)
	add_theme_stylebox_override("hover_pressed", hover)
	toggled.connect(_show_selection)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color(color, 0.7)
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(6)
	focus.set_expand_margin_all(2)
	add_theme_stylebox_override("focus", focus)
	var margin := MarginContainer.new()
	margin.name = "BookContent"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 10)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)
	preview_art = TextureRect.new()
	preview_art.name = "BookPreview"
	preview_art.custom_minimum_size = Vector2(62, 74)
	preview_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	preview_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(preview_art)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_theme_constant_override("separation", 8)
	row.add_child(content)
	var title := Label.new()
	title.name = "BookName"
	title.text = book.name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_override("font", preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf"))
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_shadow_color", Color.BLACK)
	title.add_theme_constant_override("shadow_offset_x", 1)
	title.add_theme_constant_override("shadow_offset_y", 1)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(title)
	# Display the same achieved stage as the inventory mastery background.
	var badges := HBoxContainer.new()
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badges.add_theme_constant_override("separation", 5)
	content.add_child(badges)
	status = Label.new()
	status.name = "Comprehension"
	status.text = CultivationDescription.mastery_caption(stage)
	status.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.add_theme_font_override("font", ItemTooltip.summary_body_font())
	status.add_theme_font_size_override("font_size", 14)
	status.add_theme_color_override("font_color", Color("c6dfc8"))
	var badge := StyleBoxFlat.new()
	badge.bg_color = Color("183c3be8")
	badge.border_color = Color("729e91")
	badge.set_border_width_all(1)
	badge.set_corner_radius_all(4)
	badge.corner_detail = 1
	badge.content_margin_left = 8
	badge.content_margin_right = 8
	badge.content_margin_top = 3
	badge.content_margin_bottom = 3
	badge.shadow_color = Color("83bca72b")
	badge.shadow_size = 1
	status.add_theme_stylebox_override("normal", badge)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badges.add_child(status)
	primary_tag = status.duplicate() as Label
	primary_tag.name = "PrimaryTag"
	primary_tag.text = "修炼中"
	var gold := badge.duplicate() as StyleBoxFlat
	gold.bg_color = Color("332b18ef")
	gold.border_color = Color("b29757")
	primary_tag.add_theme_stylebox_override("normal", gold)
	primary_tag.add_theme_color_override("font_color", Color("f7dc95"))
	badges.add_child(primary_tag)
	primary_tag.hide()

func refresh_learning(knowledge: CultivationKnowledge) -> void:
	status.text = CultivationDescription.mastery_caption(knowledge.level(book_id), knowledge.is_admitted(book_id))
	primary_tag.visible = knowledge.primary_book_id == book_id
