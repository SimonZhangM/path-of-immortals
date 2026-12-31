extends Control
## List presentation only. Display entries never create accepted quests or save data.
signal task_selected(task_id: String)
signal entries_changed
const Tag = preload("res://scripts/map/map_task_category_tag.gd")
const HARMONY = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
const SORT_KEYS := ["accepted_at", "accepted_location", "updated_at", "story"]
const NORMAL_FRAME := "res://assets/UI-task-mid-taskbar1.webp"
const SELECTED_FRAME := "res://assets/UI-task-mid-taskbar2.webp"
const COMPLETED_STAMP := "res://assets/UI-task-right-finished1.webp"
const THUMBNAIL_ASPECT := 460.0 / 307.0
const CONTENT_INSET := 20
const HEADER_ROW_TOP := 30
const TITLE_HEIGHT := 50.0
# Align the visible artwork with the inventory's storage-panel title.
const TITLE_PANEL_INSET := Vector2(12, 12.75)
var definitions: Dictionary
var entries: Array = []
var category_id := "all"
var selected_task_id := ""
var sort_key := "accepted_at"
var _other_sort := "accepted_at"
var sort_button: OptionButton
var scroll: ScrollContainer
var rows: VBoxContainer
var cards: Dictionary = {}

func _init() -> void:
	name = "TaskList"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/task_list.json"))
	entries = definitions.display_entries.duplicate(true)
	var margins := MarginContainer.new()
	margins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge in ["left", "right", "top", "bottom"]:
		margins.add_theme_constant_override("margin_" + edge, CONTENT_INSET)
	margins.add_theme_constant_override("margin_top", HEADER_ROW_TOP)
	add_child(margins)
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Move only the heading down by 10px; retain the task rows' original position.
	column.add_theme_constant_override("separation", 6)
	margins.add_child(column)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_constant_override("separation", 10)
	column.add_child(heading)
	var title_slot := Control.new()
	title_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(title_slot)
	var title_art := TextureRect.new()
	title_art.name = "TaskListTitleArtwork"
	title_art.texture = BattleActionButton.trimmed_art("res://assets/UI-title-renwuliebiao.png")
	title_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	title_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_art.size = title_art.texture.get_size() * (TITLE_HEIGHT / title_art.texture.get_height())
	title_art.position = TITLE_PANEL_INSET - Vector2(CONTENT_INSET, HEADER_ROW_TOP)
	title_slot.add_child(title_art)
	sort_button = OptionButton.new()
	sort_button.name = "TaskSort"
	sort_button.custom_minimum_size = Vector2(174, 40)
	sort_button.fit_to_longest_item = false
	sort_button.focus_mode = Control.FOCUS_NONE
	sort_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sort_button.add_theme_font_override("font", HARMONY)
	sort_button.add_theme_font_size_override("font_size", 18)
	sort_button.add_theme_color_override("font_color", Color("c6d1db"))
	for state in ["normal", "hover", "pressed", "focus"]:
		var sort_box := _box(Color("0c202e"), Color("526472"), 4)
		sort_box.content_margin_left = 6
		sort_box.content_margin_right = 6
		sort_button.add_theme_stylebox_override(state, sort_box)
	for label in ["按接收时间排序", "按接收地点排序", "按更新时间排序"]:
		sort_button.add_item(label)
	var popup := sort_button.get_popup()
	popup.add_theme_font_override("font", HARMONY)
	popup.add_theme_font_size_override("font_size", 18)
	popup.add_theme_stylebox_override("panel", _box(Color("0d2232"), Color("607583"), 4))
	popup.add_theme_stylebox_override("hover", _box(Color("294252"), Color("a58b55"), 3))
	popup.add_theme_constant_override("v_separation", 16)
	sort_button.item_selected.connect(func(index: int): set_sort(SORT_KEYS[index]))
	heading.add_child(sort_button)
	scroll = ScrollContainer.new()
	scroll.name = "TaskRowsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preload("res://scripts/ui/ui_scrollbars.gd").apply(scroll)
	column.add_child(scroll)
	# Reserve space inside the scroll clip for the authored frame's outer edges.
	var frame_padding := MarginContainer.new()
	frame_padding.name = "FrameBleedPadding"
	frame_padding.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame_padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge in ["left", "right", "top", "bottom"]:
		frame_padding.add_theme_constant_override("margin_" + edge, 14)
	scroll.add_child(frame_padding)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 28)
	frame_padding.add_child(rows)
	rows.sort_children.connect(_reveal_selected)
	_refresh_rows()

func set_category(id: String) -> void:
	if id!=category_id:
		if id=="main":
			_other_sort = sort_key
			sort_button.add_item("按剧情顺序排列")
			sort_key = "story"
		elif category_id=="main":
			sort_button.remove_item(SORT_KEYS.find("story"))
			sort_key = _other_sort
		sort_button.select(SORT_KEYS.find(sort_key))
	category_id = id
	_refresh_rows()

func set_sort(key: String) -> void:
	if not SORT_KEYS.has(key) or (key=="story" and category_id!="main"): return
	sort_key = key
	sort_button.select(SORT_KEYS.find(key))
	_refresh_rows()

func set_entries(value: Array) -> void:
	entries = value.duplicate(true)
	_refresh_rows()

func ordered_entries() -> Array:
	var visible_entries := entries.filter(func(entry: Dictionary): return category_id == "all" or entry.category == category_id)
	if sort_key!="story": visible_entries.sort_custom(_comes_before)
	return visible_entries

func _comes_before(a: Dictionary, b: Dictionary) -> bool:
	var a_completed := str(a.get("stage_id", "")) == "completed"
	var b_completed := str(b.get("stage_id", "")) == "completed"
	if a_completed != b_completed: return not a_completed
	var av: Variant = a.get(sort_key)
	var bv: Variant = b.get(sort_key)
	var a_missing: bool = av == null or (av is String and av.is_empty())
	var b_missing: bool = bv == null or (bv is String and bv.is_empty())
	if a_missing != b_missing: return not a_missing
	if not a_missing and av != bv:
		if sort_key == "accepted_location": return str(av).naturalnocasecmp_to(str(bv)) < 0
		return float(av) > float(bv)
	if sort_key == "accepted_location":
		var at := float(a.get("accepted_at") if a.get("accepted_at") != null else -1)
		var bt := float(b.get("accepted_at") if b.get("accepted_at") != null else -1)
		if at != bt: return at > bt
	return str(a.id) < str(b.id)

func _refresh_rows() -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	cards.clear()
	for entry: Dictionary in ordered_entries(): _build_card(entry)
	entries_changed.emit()

func select_task(id: String, notify := true) -> void:
	if not id.is_empty() and not cards.has(id): return
	selected_task_id = id
	for key: String in cards:
		cards[key].set_pressed_no_signal(key == id)
		_refresh_card_frame(cards[key])
	if notify:
		_reveal_selected()
		task_selected.emit(id)

func _reveal_selected() -> void:
	if not cards.has(selected_task_id): return
	# Keep the gold frame inside the clip as well as the card itself.
	var card: Button = cards[selected_task_id]
	var top := card.position.y
	var bottom := top + card.size.y + 2.0 * rows.position.y
	if top < scroll.scroll_vertical:
		scroll.scroll_vertical = floori(top)
	elif bottom > scroll.scroll_vertical + scroll.size.y:
		scroll.scroll_vertical = ceili(bottom - scroll.size.y)

func _build_card(entry: Dictionary) -> void:
	var button := Button.new()
	button.name = "TaskCard"
	button.custom_minimum_size.y = 108
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var backing := _box(Color("0f1f2b"), Color.TRANSPARENT, 3)
	backing.set_border_width_all(0)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, backing)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	rows.add_child(button)
	cards[entry.id] = button
	button.set_pressed_no_signal(entry.id == selected_task_id)
	button.pressed.connect(select_task.bind(str(entry.id)))
	var padding := MarginContainer.new()
	padding.name = "TaskTextPadding"
	padding.z_index = 2
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge in ["left", "right", "top", "bottom"]: padding.add_theme_constant_override("margin_"+edge, 12)
	padding.add_theme_constant_override("margin_left", 0)
	button.add_child(padding)
	padding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 10)
	padding.add_child(content)
	var thumbnail := TextureRect.new()
	thumbnail.name = "TaskThumbnail"
	thumbnail.z_index = 1
	thumbnail.texture = load(entry.image) if not str(entry.get("image", "")).is_empty() else null
	thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumbnail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mask := ShaderMaterial.new()
	mask.shader = preload("res://scripts/map/map_task_thumbnail.gdshader")
	mask.set_shader_parameter("corner_radius", 3.0)
	mask.set_shader_parameter("image_opacity", 0.75)
	mask.set_shader_parameter("fade_start", 0.5)
	mask.set_shader_parameter("left_fade_fraction", 0.05)
	mask.set_shader_parameter("vertical_fade_fraction", 0.05)
	thumbnail.material = mask
	button.add_child(thumbnail)
	thumbnail.resized.connect(func(): mask.set_shader_parameter("panel_size", thumbnail.size))
	var frame := TextureRect.new()
	frame.name = "FrameArtwork"
	frame.z_index = 0
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.add_child(frame)
	_refresh_card_frame(button)
	button.resized.connect(func():
		# A wide illustration must not push the text column to the right.
		thumbnail.size = Vector2(button.size.y*THUMBNAIL_ASPECT,button.size.y)
		padding.add_theme_constant_override("margin_left", int(ceil(thumbnail.size.x+10.0)))
		var frame_scale := button.size / Vector2(795,140)
		frame.position = -Vector2(18,16) * frame_scale
		frame.size = frame.texture.get_size() * frame_scale)
	var text_column := VBoxContainer.new()
	text_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_column.add_theme_constant_override("separation", 8)
	content.add_child(text_column)
	var first_line := HBoxContainer.new()
	first_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	first_line.add_theme_constant_override("separation", 14)
	text_column.add_child(first_line)
	var title := _label(entry.title, HARMONY, 26, Color("f0e6ce"))
	title.name = "TaskName"
	first_line.add_child(title)
	var tag := Tag.new(definitions.category_tags[entry.category])
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	first_line.add_child(tag)
	# Completion comes from the supplied quest stage, not the selection or objective checks.
	var stamp_spacer := Control.new()
	stamp_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	first_line.add_child(stamp_spacer)
	var completed_stamp := TextureRect.new()
	completed_stamp.name = "TaskCompletedStamp"
	completed_stamp.texture = load(COMPLETED_STAMP)
	completed_stamp.custom_minimum_size = Vector2(96, 48)
	completed_stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	completed_stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	completed_stamp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	completed_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	completed_stamp.visible = str(entry.get("stage_id", "")) == "completed"
	first_line.add_child(completed_stamp)
	var summary := _label(entry.summary, HARMONY, 18, Color("c5d0d7"))
	summary.name = "TaskSummary"
	summary.clip_text = true
	summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text_column.add_child(summary)

func _refresh_card_frame(button: Button) -> void:
	var frame := button.get_node("FrameArtwork") as TextureRect
	frame.texture = load(SELECTED_FRAME if button.button_pressed else NORMAL_FRAME)

func _label(text: String, font: Font, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _box(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 12
	box.content_margin_right = 12
	return box
