class_name MapStatusHeader
extends Control

const HeaderAmbient := preload("map_header_ambient.gd")
const HeaderFeedback := preload("map_header_feedback.gd")
const UiFonts := preload("res://scripts/ui/ui_fonts.gd")
const BASE_WIDTH := 1920.0
const PORTRAIT_FRAME_TOP := -1.0 # Shared canvas includes transparent padding above the rim.
const DEFAULT_TITLE_IMAGE := "res://assets/map-title-qshw-complete.webp"
const MAP_TITLE_OFFSET_Y := -6.0
const MAP_TITLE_OFFSET_X := 3.0
const MAP_TITLE_CENTER_X := 60.48
static var plaque_layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_plaque_layout.json"))

static func map_title_axis_x(viewport_width: float) -> float:
	return MAP_TITLE_CENTER_X * viewport_width / BASE_WIDTH + MAP_TITLE_OFFSET_X
const PLAYER_FRAMES = preload("res://scripts/presentation/player_portrait_frames.gd")
const RESOURCE_PATHS := ["res://assets/map-head.webp", "res://assets/map-head3.webp",
	"res://assets/UI-player-status-health.webp", "res://assets/UI-player-status-stamina.webp", "res://assets/UI-player-status-spirit.webp",
	"res://assets/UI-player-status-level.webp", "res://assets/UI-player-status-coin.webp", "res://assets/UI-player-status-exp.webp"]

static func startup_textures(title_image: String) -> Array:
	var paths: Array = RESOURCE_PATHS.duplicate()
	paths.append(title_image if not title_image.is_empty() else DEFAULT_TITLE_IMAGE)
	paths.append_array(PLAYER_FRAMES.paths.values())
	paths.append_array(PLAYER_FRAMES.all_portrait_paths())
	return paths

const LEFT_REGION := Rect2(7, 45, 887, 231)
const LEFT_TIP := Vector2(803, 173.5)
const LEFT_SCALE := (887.0 * 0.64 - 5.0) / 887.0
# Preserve source aspect while narrowing by 5px, then move left5/down2.
const LEFT_ORIGIN := Vector2(-35.32, -19.12)
const CONNECTION_Y := LEFT_ORIGIN.y + LEFT_TIP.y * LEFT_SCALE
const LINE_OVERLAP := 3.0
const LINE_COLOR := Color("d9bb72")
const TEXT_BRIGHTENING := 0.30
const LINE_WIDTH := 1.2
# Positions in the header's 1920-wide artwork.
const NAME_AXIS := 304.0
const NAME_MAX_WIDTH := 200.0
const RANK_START := 394.0
const RANK_RIGHT := 484.0
const SAVE_NOTICE_NORMAL_BG := Color("0a1c26e3")
const SAVE_NOTICE_NORMAL_BORDER := Color("c4a45acc")
const SAVE_NOTICE_NORMAL_TEXT := Color("f6e7c1")
const SAVE_NOTICE_ERROR_BG := Color("1f1114e6")
const SAVE_NOTICE_ERROR_BORDER := Color("d97a6ccc")
const SAVE_NOTICE_ERROR_TEXT := Color("ffb8a8")
var state: MapPlayerStatus
var bars: Dictionary = {}
var values: Dictionary = {}
var hero_name: Label
var hero_rank: Label
var portrait_frame: TextureRect
var portrait: TextureRect
var _frame_rank_id := ""
var _portrait_gender := ""
var _portrait_group: Control
var _portrait_group_origin := Vector2.ZERO
var calendar_readout: MapCalendarReadout
var identity_container: Control
var rank_container: Control
var date_container: CenterContainer
var cultivation_caption: Label
var resource_row: HBoxContainer
var spirit_stones: Label
var experience: Label
var spirit_stones_value: Label
var experience_value: Label
var map_title: TextureRect
var _map_title_origin := Vector2.ZERO
var _map_title_art_rect := Rect2()
var content: Control
var left_art: TextureRect
var background_art: TextureRect
var connection: Line2D
var fill: Polygon2D
var outline: PackedVector2Array
var settings_button: MapHeaderUtilityButton
var tasks_button: MapHeaderUtilityButton
var locator_button: MapHeaderUtilityButton
var _locator_glow: Node2D
var _save_notice_host: CenterContainer
var _save_notice_panel: PanelContainer
var _save_notice_style: StyleBoxFlat
var _save_notice: Label
var _save_notice_tween: Tween
var _save_notice_is_error := false
var _stones_icon: TextureRect
var _experience_icon: TextureRect
var _ambient: HeaderAmbient
var _feedback: HeaderFeedback
var _effects_active := false
var _particles_enabled := true
var _growth_active := false

func _ready() -> void:
	set_process(false)
	visibility_changed.connect(_sync_effects)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _toggle_particles)

func _toggle_particles(enabled: bool) -> void:
	_particles_enabled = enabled
	_sync_effects()
	if _ambient != null and is_instance_valid(portrait_frame):
		portrait_frame.material = _ambient.rim if enabled else null

# The map may spend several frames loading a save after the header is built.
func set_effects_active(active: bool) -> void:
	_effects_active = active
	_sync_effects()

func _sync_effects() -> void:
	var running := _particles_enabled and _effects_active and is_visible_in_tree()
	if running == is_processing():
		return
	set_process(running)
	if not running:
		_ambient.suspend()
		_feedback.reset()
		return
	if _ambient == null:
		_ambient = HeaderAmbient.new()
		content.add_child(_ambient)
		_ambient.configure(self)
		_feedback = HeaderFeedback.new()
		content.add_child(_feedback)
		_feedback.configure(self, _stones_icon, _experience_icon)
	_feedback.record(state)
	if _growth_active:
		_ambient.suspend()

func set_growth_active(active: bool) -> void:
	_growth_active = active
	if active and _ambient != null:
		_ambient.suspend()

func _process(delta: float) -> void:
	_feedback.advance(delta)
	if not _growth_active:
		_ambient.advance(delta)

func show_save_notice(message: String, is_error := false) -> void:
	if _save_notice == null:
		_save_notice_host = CenterContainer.new()
		_save_notice_host.name = "SaveNoticeHost"
		_save_notice_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_save_notice_host)
		_save_notice_host.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_save_notice_panel = PanelContainer.new()
		_save_notice_panel.name = "SaveNoticePanel"
		_save_notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_save_notice_style = StyleBoxFlat.new()
		_save_notice_style.set_border_width_all(1)
		_save_notice_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
		_save_notice_panel.add_theme_stylebox_override("panel", _save_notice_style)
		_save_notice_host.add_child(_save_notice_panel)
		_save_notice = Label.new()
		_save_notice.name = "SaveNoticeLabel"
		_save_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_save_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_save_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_save_notice.add_theme_font_override("font", UiFonts.harmony())
		_save_notice_panel.add_child(_save_notice)
	_save_notice_is_error = is_error
	_apply_save_notice_style()
	if _save_notice_tween != null: _save_notice_tween.kill()
	_save_notice.text = message
	_save_notice_host.show()
	_save_notice_host.modulate.a = 1.0
	_save_notice_tween = create_tween()
	_save_notice_tween.tween_interval(3.0 if is_error else 1.5)
	_save_notice_tween.tween_property(_save_notice_host, "modulate:a", 0.0, 0.3)
	_save_notice_tween.tween_callback(_save_notice_host.hide)

func showing_save_notice(message: String) -> bool:
	return _save_notice!=null and _save_notice_host.visible and _save_notice.text==message

func clear_save_notice_if(message: String) -> void:
	if _save_notice == null or _save_notice.text != message: return
	if _save_notice_tween != null: _save_notice_tween.kill()
	_save_notice_host.hide()
	_save_notice.text = ""

func _apply_save_notice_style() -> void:
	if _save_notice_host == null:
		return
	var scale_f := clampf((size.x if size.x > 0.0 else BASE_WIDTH) / BASE_WIDTH, 0.75, 1.5)
	_save_notice_host.offset_top = roundi(10.0 * scale_f)
	_save_notice_host.offset_bottom = roundi(52.0 * scale_f)
	_save_notice_style.bg_color = SAVE_NOTICE_ERROR_BG if _save_notice_is_error else SAVE_NOTICE_NORMAL_BG
	_save_notice_style.border_color = SAVE_NOTICE_ERROR_BORDER if _save_notice_is_error else SAVE_NOTICE_NORMAL_BORDER
	_save_notice_style.set_corner_radius_all(roundi(6.0 * scale_f))
	_save_notice_style.content_margin_left = roundi(18.0 * scale_f)
	_save_notice_style.content_margin_right = roundi(18.0 * scale_f)
	_save_notice_style.content_margin_top = roundi(6.0 * scale_f)
	_save_notice_style.content_margin_bottom = roundi(6.0 * scale_f)
	_save_notice_style.shadow_size = roundi(6.0 * scale_f)
	_save_notice.add_theme_font_size_override("font_size", roundi(19.0 * scale_f))
	_save_notice.add_theme_color_override("font_color", SAVE_NOTICE_ERROR_TEXT if _save_notice_is_error else SAVE_NOTICE_NORMAL_TEXT)

func configure(status: MapPlayerStatus, config: Dictionary, title_image := "") -> String:
	state = status
	name = "MapStatusHeader"
	z_index = 30
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	fill = Polygon2D.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/map/map_header_fill.gdshader")
	paint.set_shader_parameter("left_join_x", LEFT_ORIGIN.x + LEFT_REGION.size.x * LEFT_SCALE)
	fill.material = paint
	content.add_child(fill)
	var background_texture: Texture2D = load("res://assets/map-head.webp")
	background_art = _image("res://assets/map-head.webp", background_texture.get_image().get_used_rect())
	background_art.name = "HeaderBackgroundArtwork"
	background_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background_art.self_modulate.a = 0.3
	connection = Line2D.new()
	connection.default_color = LINE_COLOR
	connection.width = LINE_WIDTH
	connection.antialiased = true
	connection.gradient = Gradient.new()
	# Keep the hanging cord behind head3; the plaque stays fixed with the header.
	if title_image.is_empty(): title_image = DEFAULT_TITLE_IMAGE
	if not ResourceLoader.exists(title_image, "Texture2D"):
		return "地图标题图片不存在。"
	var title_texture := load(title_image) as Texture2D
	# Register the opaque artwork, not faint alpha specks outside the plaque.
	# Keep the full source (including antialiased edges), with calibrated bounds.
	var raw_bounds: Array = plaque_layout.art_bounds.get(title_image.get_file(),plaque_layout.default_bounds)
	var art_bounds := Rect2(raw_bounds[0],raw_bounds[1],raw_bounds[2],raw_bounds[3])
	var visible_size := Vector2(plaque_layout.visible_size[0],plaque_layout.visible_size[1])
	var art_scale := visible_size / art_bounds.size
	var title_region := Rect2(Vector2.ZERO,title_texture.get_size())
	var title_size := title_region.size * art_scale
	_map_title_art_rect = Rect2(art_bounds.position * art_scale,visible_size)
	var title_origin := Vector2(MAP_TITLE_CENTER_X-visible_size.x*0.5,128)-_map_title_art_rect.position
	map_title = _image(title_image, title_region)
	map_title.stretch_mode = TextureRect.STRETCH_SCALE
	map_title.name = "MapTitle"
	_map_title_origin = title_origin
	map_title.position = title_origin
	map_title.size = title_size
	map_title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	left_art = _image("res://assets/map-head3.webp", LEFT_REGION)
	content.add_child(connection)
	var face := PLAYER_FRAMES.portrait_for(state.cultivation_rank_id, state.gender)
	portrait = _image(face.atlas.resource_path, face.region)
	portrait.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var portrait_group := Control.new()
	portrait_group.name = "PortraitGroup"
	portrait_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Scale the complete image/rim around the preceding rim's outer bottom-right.
	portrait_group.scale = Vector2.ONE * 1.05
	portrait_group.position = Vector2(176.1, 116.1) * (1.0 - 1.05) + Vector2(-4, 0)
	_portrait_group = portrait_group
	_portrait_group_origin = portrait_group.position
	content.add_child(portrait_group)
	portrait.reparent(portrait_group, false)
	# Preserve the existing on-screen face diameter when adopting the new canvas.
	var frame_scale := 456.0 * (48.0 / 216.0) / PLAYER_FRAMES.PORTRAIT_SOURCE_SIZE
	portrait.size = Vector2.ONE * PLAYER_FRAMES.PORTRAIT_SOURCE_SIZE * frame_scale
	portrait.position = Vector2(126, 66) - portrait.size * 0.5
	var mask := ShaderMaterial.new()
	mask.shader = preload("res://scripts/ui/portrait_mask.gdshader")
	mask.set_shader_parameter("portrait_size", portrait.size)
	portrait.material = mask
	# Full source preserves the PS-aligned canvas and upper/lower ornaments.
	var rim := _image(PLAYER_FRAMES.path_for(state.cultivation_rank_id), Rect2(Vector2.ZERO, PLAYER_FRAMES.SOURCE_SIZE))
	portrait_frame = rim
	_frame_rank_id = state.cultivation_rank_id
	_portrait_gender = state.gender
	rim.name = "PortraitFrame"
	rim.reparent(portrait_group, false)
	rim.size = PLAYER_FRAMES.SOURCE_SIZE * frame_scale
	rim.position = portrait.position + portrait.size * 0.5 - PLAYER_FRAMES.SOURCE_CENTER * frame_scale
	rim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_fit_portrait_frame_top()
	# Identity follows the supplied 301x91 reference at the 1920px design scale.
	# Name is calligraphic; rank and secondary details use a heavier Song serif.
	identity_container = Control.new()
	identity_container.name = "IdentityContainer"
	identity_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(identity_container)
	identity_container.position = Vector2(NAME_AXIS - 122, 22)
	identity_container.size = Vector2(244, 93)
	hero_name = _label(48, Color("f9f6d3"), false)
	hero_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hero_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	identity_container.add_child(hero_name)
	hero_name.position.x = (identity_container.size.x - NAME_MAX_WIDTH) * 0.5
	hero_name.size = Vector2(NAME_MAX_WIDTH, 62)
	var name_font := FontVariation.new()
	name_font.base_font = hero_name.get_theme_font("font")
	name_font.variation_embolden = 0.4
	hero_name.add_theme_font_override("font", name_font)
	rank_container = Control.new()
	rank_container.name = "RankContainer"
	rank_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(rank_container)
	rank_container.position = Vector2(RANK_START, 22)
	hero_rank = _label(25, Color("ece6b5"), false)
	rank_container.add_child(hero_rank)
	hero_rank.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_identity_serif(hero_rank, 700)
	# The date shares the name axis. Its vertical offset is applied in _layout.
	date_container = CenterContainer.new()
	date_container.name = "GameDateContainer"
	date_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity_container.add_child(date_container)
	date_container.size = Vector2(identity_container.size.x, 22)
	calendar_readout = MapCalendarReadout.new()
	date_container.add_child(calendar_readout)
	var row := HBoxContainer.new()
	resource_row = row
	row.position = Vector2(560, (CONNECTION_Y - 45.0) * 0.5)
	row.size = Vector2(1140, 45)
	row.add_theme_constant_override("separation", 24)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(row)
	var keys := ["hp", "stamina", "spirit", "cultivation"]
	var captions := ["气血", "体力", "灵力", "修为"]
	var colors := [Color("af3549"), Color("8cd259"), Color("5598eb"), Color("cfad66")]
	var icons := ["res://assets/UI-player-status-health.webp", "res://assets/UI-player-status-stamina.webp", "res://assets/UI-player-status-spirit.webp", "res://assets/UI-player-status-level.webp"]
	for i in keys.size():
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL if i == 3 else Control.SIZE_FILL
		column.custom_minimum_size.x = 232 if i < 3 else 0
		column.add_theme_constant_override("separation", 5)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(column)
		var caption_row := HBoxContainer.new()
		caption_row.custom_minimum_size.y = 27
		caption_row.add_theme_constant_override("separation", 7)
		caption_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(caption_row)
		if i < icons.size():
			var icon := TextureRect.new()
			var tex: Texture2D = load(icons[i])
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = tex.get_image().get_used_rect()
			icon.texture = atlas
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			icon.custom_minimum_size = Vector2(27, 27)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			caption_row.add_child(icon)
		var label := _label(22, Color("e4d8b9"), false)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text = captions[i]
		if i == 3:
			cultivation_caption = label
		caption_row.add_child(label)
		var value := _label(20, colors[i].lightened(0.2), false)
		if keys[i] == "hp":
			value.add_theme_color_override("font_color", Color("ff727d"))
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption_row.add_child(value)
		values[keys[i]] = value
		var bar := ResourceBar.new()
		bar.tint = colors[i]
		bar.custom_minimum_size = Vector2(0, 13)
		column.add_child(bar)
		bars[keys[i]] = bar
	var counter_top := (CONNECTION_Y - 57.0) * 0.5
	spirit_stones = _label(20, Color("ece6b5"))
	spirit_stones.position = Vector2(1767, counter_top)
	spirit_stones.size = Vector2(40, 25)
	spirit_stones.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	experience = _label(20, Color("ece6b5"))
	experience.position = Vector2(1767, counter_top + 32)
	experience.size = Vector2(40, 25)
	experience.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	spirit_stones_value = _counter_number(spirit_stones, "灵石  ")
	experience_value = _counter_number(experience, "历练  ")
	_stones_icon = _counter_icon("res://assets/UI-player-status-coin.webp", Vector2(1735, counter_top))
	_experience_icon = _counter_icon("res://assets/UI-player-status-exp.webp", Vector2(1735, counter_top + 32))
	settings_button = MapHeaderUtilityButton.new()
	settings_button.name = "SettingsButton"
	settings_button.position = Vector2(14, 48)
	settings_button.size = Vector2(36, 36)
	settings_button.configure(MapHeaderUtilityButton.Kind.SETTINGS, "系统菜单")
	content.add_child(settings_button)
	tasks_button = MapHeaderUtilityButton.new()
	tasks_button.name = "TaskListButton"
	tasks_button.position = Vector2(1872, 12)
	tasks_button.size = Vector2(36, 36)
	tasks_button.configure(MapHeaderUtilityButton.Kind.TASKS, "任务追踪")
	content.add_child(tasks_button)
	locator_button = MapHeaderUtilityButton.new()
	locator_button.name = "LocatePlayerButton"
	locator_button.size = settings_button.size
	locator_button.position = tasks_button.position + Vector2(0, tasks_button.size.y + 3)
	locator_button.configure(MapHeaderUtilityButton.Kind.LOCATE_PLAYER, "定位角色")
	content.add_child(locator_button)
	_locator_glow = preload("res://scenes/maps/locator_button_glow.tscn").instantiate()
	locator_button.add_child(_locator_glow)
	_locator_glow.position = locator_button.size * 0.5
	# The bright rim spans 83 pixels within the 100-pixel texture.
	_locator_glow.scale = Vector2.ONE * locator_button.size.x / 83.0
	for button: MapHeaderUtilityButton in [tasks_button, locator_button]:
		button.pivot_offset = button.size * 0.5
		button.scale = Vector2.ONE * 0.85
		button.position += Vector2(4, -4)
	state.changed.connect(refresh)
	resized.connect(_layout)
	_layout()
	refresh()
	return ""

func set_region_buttons_enabled(enabled: bool) -> void:
	for button: MapHeaderUtilityButton in [tasks_button, locator_button]:
		button.disabled = not enabled
		button.self_modulate = Color.WHITE if enabled else Color("858585")
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	if not enabled: set_locator_glow(false)

func set_locator_glow(active: bool) -> void:
	active = active and not locator_button.disabled
	if _locator_glow.visible == active: return
	_locator_glow.visible = active
	var animation: AnimationPlayer = _locator_glow.get_node("AnimationPlayer")
	if active:
		animation.play(&"breathe")
	else:
		animation.stop()

static func rank_caption(realm_name: String, rank_id: String, layer: int) -> String:
	if rank_id == "base.cultivation.mortal": return realm_name
	var phase: String = ["初", "中", "后", "成"][CultivationGrowth.phase_index(layer)]
	return "%s·%s" % [realm_name.trim_suffix("期"), phase]

func refresh() -> void:
	if _frame_rank_id != state.cultivation_rank_id or _portrait_gender != state.gender:
		_portrait_gender = state.gender
		portrait.texture = PLAYER_FRAMES.portrait_for(state.cultivation_rank_id, state.gender)
	if _frame_rank_id != state.cultivation_rank_id:
		_frame_rank_id = state.cultivation_rank_id
		var atlas := AtlasTexture.new()
		atlas.atlas = load(PLAYER_FRAMES.path_for(_frame_rank_id))
		atlas.region = Rect2(Vector2.ZERO, PLAYER_FRAMES.SOURCE_SIZE)
		portrait_frame.texture = atlas
		_fit_portrait_frame_top()
		if _ambient != null:
			_ambient.update_geometry(portrait_frame, int(state.growth.get("realm", 0)))
	var rank_text := rank_caption(state.rank_name.get_slice("·", 0).strip_edges(),
			state.cultivation_rank_id, int(state.growth.get("layer", 1)))
	if hero_name.text != state.display_name or hero_rank.text != rank_text:
		hero_name.text = state.display_name
		hero_rank.text = rank_text
		_layout_identity()
	calendar_readout.present(state.calendar_record if not state.calendar_record.is_empty() else WorldCalendar.initial())
	spirit_stones.text = "灵石"
	experience.text = "历练"
	spirit_stones_value.text = _counter_text(mini(state.spirit_stones, 999_0000_0000))
	experience_value.text = str(state.experience) if state.experience < 1_000_000 else _counter_text(state.experience)
	spirit_stones_value.tooltip_text = "灵石 " + str(state.spirit_stones)
	experience_value.tooltip_text = "历练 " + str(state.experience)
	var percent := MapPlayerStatus.progress_percent(CultivationGrowth.cents(state.cultivation_progress), state.cultivation_required * 100)
	cultivation_caption.text = "修为 %d%%" % percent if state.cultivation_required > 0 else "修为"
	for key in bars:
		var maximum: int = state.cultivation_required if key == "cultivation" else state.maxima[key]
		var current: float = state.cultivation_progress if key == "cultivation" else state.resources[key]
		# Range treats a collapsed 0..0 interval as full; zero-capacity spirit must be empty.
		bars[key].max_value = maxi(1, maximum)
		bars[key].step = 0.0
		if key == "cultivation" and maximum == 0:
			bars[key].value = bars[key].max_value
			values[key].text = "已圆满"
		else:
			bars[key].value = current
			values[key].text = "%s/%d" % [EffectSystem.number_text(current), maximum]
	if _feedback != null and is_processing():
		_feedback.record(state)

func _fit_portrait_frame_top() -> void:
	# Reserve the full shared canvas, so changing realm never shifts the face.
	var top_in_group := portrait_frame.position.y
	_portrait_group.position = _portrait_group_origin
	_portrait_group.position.y = maxf(_portrait_group_origin.y, PORTRAIT_FRAME_TOP - top_in_group * _portrait_group.scale.y)

# Reuse the default plaque's frame until a regional calligraphy texture is supplied.
func set_plaque_text(title: String) -> void:
	var inset := StyleBoxFlat.new()
	inset.bg_color = Color("10283d")
	inset.border_color = Color("a78344")
	inset.set_border_width_all(1)
	inset.set_corner_radius_all(5)
	var font := preload("res://scripts/ui/ui_fonts.gd").kaiti()
	var caption := Label.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_stylebox_override("normal", inset)
	caption.add_theme_font_override("font", font)
	caption.add_theme_font_size_override("font_size", 34)
	caption.add_theme_color_override("font_color", Color("ffda86"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if title.length()==4: caption.add_theme_constant_override("line_spacing",-4)
	caption.text = "\n".join(title.split(""))
	caption.position = _map_title_art_rect.position + Vector2(6, 68)
	caption.size = Vector2(_map_title_art_rect.size.x - 12, 160)
	map_title.add_child(caption)

func get_map_title_art_rect() -> Rect2:
	return map_title.get_global_transform() * _map_title_art_rect

func _layout() -> void:
	# configure() runs before the header has a parent/width. Keep a valid
	# transform until anchoring supplies its real size: a zero scale corrupts
	# inherited oversampling for the buttons and text during staged startup.
	if content == null or size.x <= 0.0:
		return
	var zoom := size.x / BASE_WIDTH
	content.scale = Vector2.ONE * zoom
	content.size = Vector2(BASE_WIDTH, 155)
	date_container.position.y = 71.0 + 1.0 / zoom
	map_title.position = _map_title_origin + Vector2(MAP_TITLE_OFFSET_X, MAP_TITLE_OFFSET_Y) / zoom
	var left_scale := LEFT_SCALE
	left_art.position = LEFT_ORIGIN
	left_art.size = LEFT_REGION.size * left_scale
	background_art.position = Vector2(left_art.get_rect().end.x, 0)
	background_art.size = Vector2(BASE_WIDTH - background_art.position.x, CONNECTION_Y)
	var start := left_art.position + LEFT_TIP * left_scale
	var end := Vector2(BASE_WIDTH, start.y)
	var line_start := start - Vector2(LINE_OVERLAP, 0)
	# Line2D interpolates vertex colors, so give the short fade its own vertices.
	connection.points = PackedVector2Array([line_start, line_start + Vector2(12, 0), line_start + Vector2(64, 0), end])
	var line_length := end.x - connection.points[0].x
	connection.gradient.offsets = PackedFloat32Array([0.0, 12.0 / line_length, 64.0 / line_length, 1.0])
	# Assign colors after offsets: resizing/sorting Gradient points can reorder colors.
	var transparent_gold := connection.default_color
	transparent_gold.a = 0.0
	connection.gradient.colors = PackedColorArray([transparent_gold, transparent_gold, connection.default_color, connection.default_color])
	# Only source artwork may extend below the gold rule; never add a backing there.
	outline = PackedVector2Array([Vector2.ZERO, Vector2(BASE_WIDTH, 0), end, Vector2(0, start.y)])
	fill.polygon = outline
	var height := height_for_width(size.x)
	custom_minimum_size.y = height
	offset_bottom = height
	if _save_notice_host != null:
		_apply_save_notice_style()

static func height_for_width(width: float) -> float:
	return CONNECTION_Y * width / BASE_WIDTH

func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, Vector2(size.x, height_for_width(size.x))).has_point(point)

func _layout_identity() -> void:
	var name_font := hero_name.get_theme_font("font")
	var name_size := 48
	var name_width := name_font.get_string_size(hero_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	if name_width > NAME_MAX_WIDTH:
		name_size = maxi(18, floori(name_size * NAME_MAX_WIDTH / name_width))
		name_width = name_font.get_string_size(hero_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	hero_name.add_theme_font_size_override("font_size", name_size)
	var name_right := NAME_AXIS + minf(NAME_MAX_WIDTH, name_width) * 0.5
	rank_container.position.x = maxf(RANK_START, name_right + 7.0)
	var available := RANK_RIGHT - rank_container.position.x
	rank_container.size = Vector2(available, 62)
	var rank_font := hero_rank.get_theme_font("font")
	var font_size := 25
	while font_size > 1 and rank_font.get_string_size(hero_rank.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available:
		font_size -= 1
	hero_rank.add_theme_font_size_override("font_size", font_size)

func _image(path: String, region: Rect2) -> TextureRect:
	var rect := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = load(path)
	atlas.region = region
	rect.texture = atlas
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(rect)
	return rect

# Truncate in integer units. Rounding up could suggest the player can afford a purchase.
static func _counter_text(amount: int) -> String:
	if amount < 1000: return str(amount)
	var unit := 100_000_000 if amount >= 10_000_000 else 10_000
	var suffix := "亿" if unit == 100_000_000 else "万"
	var whole := amount / unit
	var tenth := amount % unit / (unit / 10)
	if whole >= 100 or tenth == 0: return str(whole) + suffix
	return "%d.%d%s" % [whole, tenth, suffix]

func _counter_number(caption: Label, previous_prefix: String) -> Label:
	var number := _label(20, Color("ece6b5"))
	var prefix_width := caption.get_theme_font("font").get_string_size(previous_prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var zero_width := number.get_theme_font("font").get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	# Keep the old single-zero center fixed, even when the text grows past 40px.
	number.mouse_filter = Control.MOUSE_FILTER_PASS
	number.grow_horizontal = Control.GROW_DIRECTION_BOTH
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.size = Vector2(40, 25)
	number.position = caption.position + Vector2(prefix_width + 15 + zero_width * 0.5 - 20, 0)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return number

func _counter_icon(path: String, origin: Vector2) -> TextureRect:
	var texture: Texture2D = load(path)
	var icon := _image(path, texture.get_image().get_used_rect())
	icon.position = origin
	icon.size = Vector2(25, 25)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return icon

func _identity_serif(label: Label, weight: int) -> void:
	label.add_theme_font_override("font", preload("res://scripts/ui/ui_fonts.gd").serif_noto(weight))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _label(font_size: int, color: Color, attach: bool = true) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", preload("res://scripts/ui/ui_fonts.gd").kaiti())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color.lightened(TEXT_BRIGHTENING))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if attach:
		content.add_child(label)
	return label
