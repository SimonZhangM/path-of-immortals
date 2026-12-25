extends Control
## Live character data and independent artwork aligned to the archived test canvas.
signal close_requested
signal techniques_requested
const LAYOUT_PATH := "res://data/ui/character_panel_layout.json"
const Inventory = preload("res://scripts/map/map_inventory_screen.gd")
const UiFonts = preload("res://scripts/ui/ui_fonts.gd")
const ART_SCALE := 1.025
const CONTENT_OFFSET := Vector2(0, 50)
const TECHNIQUE_TITLE_OFFSET := Vector2.ZERO
const PROFILE_TITLE_OFFSET := Vector2(-24, 14)
const RANK_DESCRIPTION_OFFSET_Y := -3.0
var background_art: TextureRect
var layout_reference: Dictionary
var text_canvas: Control
var art_canvas: Control
var side_masks: Dictionary = {}
var side_art: Dictionary = {}
var root_orbs: Dictionary = {}
var root_locks: Dictionary = {}
var ambience := preload("map_character_ambient.gd").new()
var headings: Dictionary = {}
var _technique_title_origin := Vector2.ZERO
var _profile_title_origin := Vector2.ZERO
var detail_values: Dictionary = {}
var rank_value: Label
var rank_progress_frame: Panel
var rank_progress: ResourceBar
var rank_description: Label
var technique_empty: Label
var technique_jump_button: Button
var return_button: BattleActionButton
var _font: SystemFont
var _status: MapPlayerStatus
var _loadout: MapLoadoutState

func _init() -> void:
	name = "MapCharacterScreen"
	z_index = 25
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	hide()
	layout_reference = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	background_art = TextureRect.new()
	background_art.name = "CharacterArtwork"
	background_art.texture = load(layout_reference.artwork)
	background_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_art.stretch_mode = TextureRect.STRETCH_SCALE
	background_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	background_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background_art)
	_build_art_layers()
	ambience.configure(self)
	_build_text()
	_build_return_button()
	resized.connect(_layout)

func _build_art_layers() -> void:
	art_canvas = Control.new()
	art_canvas.name = "CharacterDecorations"
	art_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in ["left_mask", "right_mask"]:
		var mask := ColorRect.new()
		mask.name = id.to_pascal_case()
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(mask)
		var shader := ShaderMaterial.new()
		shader.shader = preload("res://scripts/map/map_character_mask.gdshader")
		shader.set_shader_parameter("opacity", float(layout_reference.future_masks.opacity))
		var fade_power := float(layout_reference.future_masks.left_fade_power if id == "left_mask" else layout_reference.future_masks.fade_power)
		shader.set_shader_parameter("fade_power", fade_power)
		shader.set_shader_parameter("from_right", id == "right_mask")
		mask.material = shader
		side_masks[id] = mask
	add_child(art_canvas)
	for id: String in layout_reference.side_art:
		var spec: Dictionary = layout_reference.side_art[id]
		var art := _art(load(spec.texture))
		art.name = id.to_pascal_case()+"Artwork"
		art_canvas.add_child(art)
		_place(art, spec.rect)
		side_art[id] = art
	var orb_config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/root_selection_panel.json"))
	var root_shader := preload("res://scripts/map/map_character_root_locked.gdshader")
	var diagram_material := ShaderMaterial.new()
	diagram_material.shader = root_shader
	side_art.right.material = diagram_material
	var lock_texture: Texture2D = load(layout_reference.root_lock.texture)
	var lock_atlas := AtlasTexture.new()
	lock_atlas.atlas = lock_texture
	lock_atlas.region = Rect2(preload("res://scripts/map/map_texture_metrics.gd").inspect(lock_texture).visible_rect)
	for element: String in layout_reference.root_orbs:
		var spec: Dictionary = layout_reference.root_orbs[element]
		var texture: Texture2D = load(orb_config.orb_textures[element])
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(preload("res://scripts/map/map_texture_metrics.gd").inspect(texture).visible_rect)
		var orb := _art(atlas)
		orb.name = element.to_pascal_case()+"RootOrb"
		art_canvas.add_child(orb)
		var diameter := float(spec.diameter)
		orb.size = Vector2.ONE * diameter
		orb.position = Vector2(spec.center[0], spec.center[1]) - orb.size * 0.5
		var locked_material := ShaderMaterial.new()
		locked_material.shader = root_shader
		locked_material.set_shader_parameter("orb_diameter", diameter)
		orb.material = locked_material
		root_orbs[element] = orb
		var lock := _art(lock_atlas)
		lock.name = element.to_pascal_case()+"RootLock"
		lock.size = Vector2.ONE * float(layout_reference.root_lock.diameter)
		lock.position = Vector2(spec.center[0], spec.center[1] + diameter * 0.5 + float(layout_reference.root_lock.center_offset_y)) - lock.size * 0.5
		lock.z_index = 1
		lock.hide()
		art_canvas.add_child(lock)
		root_locks[element] = lock

func _art(texture: Texture2D) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art

func _build_text() -> void:
	_font = preload("res://scripts/ui/ui_fonts.gd").kaiti()
	text_canvas = Control.new()
	text_canvas.name = "CharacterInformation"
	text_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text_canvas)
	var spec: Dictionary = layout_reference.text_layout
	for id: String in spec.headings:
		var heading: Dictionary = spec.headings[id]
		var title := _art(load(heading.texture))
		title.name = id.to_pascal_case()+"Heading"
		text_canvas.add_child(title)
		var box := Rect2(heading.rect[0], heading.rect[1], heading.rect[2], heading.rect[3])
		var art_scale := float(spec.heading_art_scale)
		# Align the visible lettering; keep the full transparent source and its gold colors.
		var ink := preload("res://scripts/map/map_texture_metrics.gd").solid_rect(title.texture)
		title.size = title.texture.get_size() * art_scale
		title.position.y = box.get_center().y - ink.get_center().y * art_scale
		title.position.x = box.get_center().x - ink.get_center().x * art_scale if heading.get("centered", false) else box.position.x - ink.position.x * art_scale
		headings[id] = title
		if id == "technique": _technique_title_origin = title.position
		if id == "profile": _profile_title_origin = title.position

	for id: String in spec.details:
		var detail: Dictionary = spec.details[id]
		var row := HBoxContainer.new()
		row.name = id.to_pascal_case()+"Row"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 0)
		text_canvas.add_child(row)
		_place(row, detail.rect)
		var caption := _label(detail.text, int(spec.detail_font_size), Color("fff0b8"))
		row.add_child(caption)
		var value := _label("", int(spec.detail_font_size), Color("fff9e8"))
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(value)
		detail_values[id] = value
	rank_value = _label("", int(spec.rank_font_size), Color("f5e7af"))
	rank_value.name = "CultivationRankValue"
	text_canvas.add_child(rank_value)
	_place(rank_value, spec.rank_rect)
	rank_progress_frame = Panel.new()
	rank_progress_frame.name = "RealmCultivationFrame"
	rank_progress_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_frame_style := StyleBoxFlat.new()
	bar_frame_style.bg_color = Color("102230e8")
	bar_frame_style.border_color = Color("d8b86ee0")
	bar_frame_style.set_border_width_all(2)
	bar_frame_style.set_corner_radius_all(12)
	bar_frame_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	bar_frame_style.shadow_size = 6
	rank_progress_frame.add_theme_stylebox_override("panel", bar_frame_style)
	text_canvas.add_child(rank_progress_frame)
	rank_progress = preload("res://scripts/map/map_character_progress.gd").new()
	rank_progress.name = "RealmCultivationProgress"
	rank_progress.tint = Color("cfad66")
	rank_progress.mouse_filter = Control.MOUSE_FILTER_PASS
	text_canvas.add_child(rank_progress)
	_place(rank_progress, spec.progress_rect)
	_sync_rank_progress_frame()
	rank_description = _label("", int(spec.description_font_size), Color.WHITE)
	rank_description.name = "CultivationLayerDescription"
	rank_description.add_theme_font_override("font", UiFonts.harmony())
	rank_description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	rank_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_canvas.add_child(rank_description)
	_place(rank_description, spec.description_rect)
	# The primary comes from the saved learning ledger, not the current training session.
	technique_empty = _label(spec.technique_empty_text, int(spec.detail_font_size), Color("fff9e8"))
	technique_empty.name = "PrimaryTechniqueEmpty"
	technique_empty.add_theme_font_override("font", UiFonts.harmony())
	text_canvas.add_child(technique_empty)
	_place(technique_empty, spec.technique_empty_rect)
	_build_technique_jump_button()

func _build_technique_jump_button() -> void:
	technique_jump_button = Button.new()
	technique_jump_button.name = "PrimaryTechniqueJumpButton"
	technique_jump_button.text = "前往功法  ›"
	technique_jump_button.focus_mode = Control.FOCUS_NONE
	technique_jump_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	technique_jump_button.add_theme_font_override("font", UiFonts.harmony())
	technique_jump_button.add_theme_font_size_override("font_size", 32)
	technique_jump_button.add_theme_color_override("font_color", Color("f7e2a8"))
	technique_jump_button.add_theme_color_override("font_hover_color", Color("fff2c6"))
	technique_jump_button.add_theme_color_override("font_pressed_color", Color("fff8dc"))
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var btn_style := StyleBoxFlat.new()
		btn_style.bg_color = Color("0e2536e6") if state_name == "normal" else (Color("183b54f2") if state_name == "hover" else Color("234d68ff"))
		btn_style.border_color = Color("d4b264d8") if state_name == "normal" else Color("f7dc96ff")
		btn_style.set_border_width_all(2)
		btn_style.set_corner_radius_all(8)
		btn_style.content_margin_left = 20
		btn_style.content_margin_right = 18
		btn_style.content_margin_top = 6
		btn_style.content_margin_bottom = 6
		btn_style.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
		btn_style.shadow_size = 5
		technique_jump_button.add_theme_stylebox_override(state_name, btn_style)
	technique_jump_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	technique_jump_button.size = Vector2(215, 58)
	technique_jump_button.pressed.connect(func(): techniques_requested.emit())
	technique_jump_button.hide()
	text_canvas.add_child(technique_jump_button)

func _sync_rank_progress_frame() -> void:
	if rank_progress_frame == null or rank_progress == null:
		return
	rank_progress_frame.position = rank_progress.position - Vector2(5, 5)
	rank_progress_frame.size = rank_progress.size + Vector2(10, 10)

func _layout_technique_jump_button() -> void:
	if technique_jump_button == null or technique_empty == null:
		return
	var font := technique_empty.get_theme_font("font")
	var font_size := technique_empty.get_theme_font_size("font_size")
	var text_width := font.get_string_size(technique_empty.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var max_x: float = technique_empty.position.x + technique_empty.size.x - technique_jump_button.size.x
	var desired_x: float = technique_empty.position.x + text_width + 32.0
	technique_jump_button.position = Vector2(minf(desired_x, max_x), technique_empty.position.y + (technique_empty.size.y - technique_jump_button.size.y) * 0.5)

func _build_return_button() -> void:
	return_button = BattleActionButton.new()
	return_button.name = "ReturnToMap"
	return_button.configure("res://assets/UI-chuwudai-button-return.webp", Vector2(0, 56))
	return_button.size = Vector2(164.0 * 1.44, 56.0 * 1.2)
	return_button.pressed.connect(func(): close_requested.emit())
	add_child(return_button)

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _place(control: Control, rect: Array) -> void:
	control.position = Vector2(rect[0], rect[1])
	control.size = Vector2(rect[2], rect[3])

func bind_state(status: MapPlayerStatus, loadout: MapLoadoutState) -> void:
	_status = status
	_loadout = loadout
	_status.changed.connect(refresh)
	_loadout.changed.connect(refresh)
	refresh()

func refresh() -> void:
	if _status == null or _loadout == null: return
	var artwork_profile: Dictionary = layout_reference.get("artwork_by_gender", {}).get(_status.gender, layout_reference)
	var artwork: String = artwork_profile.get("artwork_by_rank", {}).get(_status.cultivation_rank_id, artwork_profile.artwork)
	if background_art.texture.resource_path != artwork:
		background_art.texture = load(artwork)
		_layout()
	var joined := bool(_loadout.narrative.get("flags", {}).get(QinglanDepartureQuest.JOINED_FLAG, false))
	detail_values.identity.text = "青岚宗·外门弟子" if joined else "未入宗门"
	detail_values.age.text = "%d岁" % _status.age
	detail_values.lifespan.text = "%d年" % _status.lifespan
	var primary := _loadout.knowledge.primary_book_id
	technique_empty.text = layout_reference.text_layout.technique_empty_text if primary.is_empty() else "%s·%s" % [
		_loadout.registry.library.books[primary].name,
		CultivationDescription.mastery_caption(_loadout.knowledge.level(primary), true)]
	technique_empty.add_theme_color_override("font_color", Color("c9be9f") if primary.is_empty() else Color("fff9e8"))
	if technique_jump_button != null:
		var unlocked: bool = _loadout.map_shortcut_available("map_techniques")
		technique_jump_button.visible = unlocked
		technique_jump_button.text = "前往功法  ›" if primary.is_empty() else "查看功法  ›"
		_layout_technique_jump_button()
	rank_value.text = _status.rank_name.replace(" ·", "·").replace("· ", "·")
	var descriptions: Dictionary = layout_reference.layer_descriptions.get(_status.cultivation_rank_id, {})
	rank_description.text = descriptions.get(str(_status.growth.get("layer", 1)), "")
	rank_description.visible = not rank_description.text.is_empty()
	_align_description()
	_refresh_roots()
	var summary: Dictionary = CultivationGrowth.realm_progress(_status.growth) if not _status.growth.is_empty() else {"current": CultivationGrowth.cents(_status.cultivation_progress), "required": CultivationGrowth.cents(_status.cultivation_required), "thresholds": []}
	rank_progress.present(summary)
	var req_cents := maxi(1, int(summary.required))
	var cur_cents := clampi(int(summary.current), 0, req_cents)
	var pct := MapPlayerStatus.progress_percent(cur_cents, req_cents)
	var tip := "本境进度 %d%%（%s / %s）" % [pct, EffectSystem.number_text(float(cur_cents) / 100.0), EffectSystem.number_text(float(req_cents) / 100.0)]
	if _status.cultivation_required == 0:
		tip += "\n修为已圆满"
	else:
		var title := "当前层修为"
		if _status.cultivation_rank_id == "base.cultivation.mortal": title = "引气准备"
		elif _status.growth.get("layer", 1) == 10: title = "突破准备"
		var left := _status.cultivation_required * 100 - CultivationGrowth.cents(_status.cultivation_progress)
		tip += "\n%s %s / %d" % [title, EffectSystem.number_text(_status.cultivation_progress), _status.cultivation_required]
		tip += "（还需 %s）" % EffectSystem.number_text(left / 100.0) if left > 0 else "（已满）"
	rank_progress.tooltip_text = tip

func _refresh_roots() -> void:
	var owned: Array = _status.growth.get("roots", [])
	var active: Array[String] = []
	var regions := PackedVector4Array()
	for element: String in layout_reference.root_orbs:
		var missing := element not in owned
		if not missing:
			active.append(element)
		root_orbs[element].material.set_shader_parameter("locked", missing)
		root_locks[element].visible = missing
		var spec: Dictionary = layout_reference.root_orbs[element]
		var center: Vector2 = Vector2(spec.center[0], spec.center[1]) - side_art.right.position
		regions.append(Vector4(center.x, center.y, float(spec.diameter) * 0.48, 1.0 if missing else 0.0))
	side_art.right.material.set_shader_parameter("locked_regions", regions)
	ambience.roots.set_active(active)

func _align_description() -> void:
	var icon: Array = layout_reference.regions.rank_description_icon
	rank_description.position.y = float(icon[1]) + float(icon[3]) * 0.5 - rank_description.get_line_height(0) * 0.5
	if text_canvas.scale.y > 0:
		rank_description.position.y += RANK_DESCRIPTION_OFFSET_Y / text_canvas.scale.y

func _has_point(point: Vector2) -> bool:
	var header_height := MapStatusHeader.height_for_width(size.x)
	return Rect2(0, header_height, size.x, maxf(0, size.y - header_height)).has_point(point)

func _layout() -> void:
	var source := background_art.texture.get_size()
	var factor := maxf(size.x / source.x, size.y / source.y)
	var original_size := source * factor
	# Keep the previous left/top edges; expand only toward the right and bottom.
	background_art.position = (size - original_size) * 0.5
	background_art.size = original_size * ART_SCALE
	text_canvas.position = background_art.position + CONTENT_OFFSET
	text_canvas.size = Vector2(layout_reference.source_size[0], layout_reference.source_size[1])
	text_canvas.scale = Vector2.ONE * (background_art.size.x / float(layout_reference.source_size[0]))
	if text_canvas.scale.x > 0:
		headings.technique.position = _technique_title_origin + TECHNIQUE_TITLE_OFFSET / text_canvas.scale
		headings.profile.position = _profile_title_origin + PROFILE_TITLE_OFFSET / text_canvas.scale
		var header_scale := size.x / MapStatusHeader.BASE_WIDTH
		rank_progress.position.y = float(layout_reference.text_layout.progress_rect[1]) - 5.0 / text_canvas.scale.y
		rank_progress.size.y = 13.0 * header_scale / text_canvas.scale.y
		rank_progress.match_header_scale(header_scale)
		_sync_rank_progress_frame()
	art_canvas.position = text_canvas.position
	art_canvas.size = text_canvas.size
	art_canvas.scale = text_canvas.scale
	if art_canvas.scale.y > 0:
		ambience.fit_background(background_art)
		for element: String in root_locks:
			var orb_spec: Dictionary = layout_reference.root_orbs[element]
			root_locks[element].position.y = float(orb_spec.center[1]) + float(orb_spec.diameter) * 0.5 + float(layout_reference.root_lock.center_offset_y) - float(layout_reference.root_lock.diameter) * 0.5 - 5.0 / art_canvas.scale.y
		ambience.roots.fit_locks()
	_align_description()
	# Extend to the viewport edges, keeping the archived inner edges as fade endpoints.
	var left_end := clampf(reference_rect("left_mask").end.x, 0.0, size.x)
	var right_start := clampf(reference_rect("right_mask").position.x, 0.0, size.x)
	side_masks.left_mask.position = Vector2.ZERO
	side_masks.left_mask.size = Vector2(left_end, size.y)
	side_masks.right_mask.position = Vector2(right_start, 0)
	side_masks.right_mask.size = Vector2(size.x - right_start, size.y)
	if is_instance_valid(return_button) and size.x > 0.0 and size.y > 0.0:
		var base_head := MapStatusHeader.height_for_width(1920.0)
		var head_height := MapStatusHeader.height_for_width(size.x)
		var inv_factor := minf(size.x / 1920.0, (size.y - head_height) / (1080.0 - base_head))
		var stage_pos := Vector2((size.x - 1920.0 * inv_factor) * 0.5, head_height - base_head * inv_factor + (size.y - head_height - (1080.0 - base_head) * inv_factor) * 0.5)
		var extra_width := maxf(0.0, size.x / inv_factor - 1920.0)
		var sidebar_center_x := Inventory.BODY_SIDE_MARGIN - extra_width * 0.5 + 104.0
		var button_top_y := 146.0 + Inventory.BODY_HEIGHT - 1.0 - return_button.size.y * 285.0 / 324.0
		return_button.scale = Vector2.ONE * inv_factor
		return_button.position = stage_pos + Vector2(sidebar_center_x - return_button.size.x * 0.5, button_top_y) * inv_factor

func reference_rect(id: String) -> Rect2:
	var values: Array = layout_reference.regions[id]
	var source_rect := Rect2(values[0], values[1], values[2], values[3])
	var source_size: Array = layout_reference.source_size
	var factor := background_art.size.x / float(source_size[0])
	return Rect2(background_art.position + source_rect.position * factor, source_rect.size * factor)
