extends Control
## Live character data and independent artwork aligned to the archived test canvas.
const LAYOUT_PATH := "res://data/ui/character_panel_layout.json"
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
var headings: Dictionary = {}
var _technique_title_origin := Vector2.ZERO
var _profile_title_origin := Vector2.ZERO
var detail_values: Dictionary = {}
var rank_value: Label
var rank_progress: ResourceBar
var rank_description: Label
var technique_empty: Label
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
	_build_text()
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
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["KaiTi", "楷体", "STKaiti", "serif"])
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
	rank_progress = preload("res://scripts/map/map_character_progress.gd").new()
	rank_progress.name = "RealmCultivationProgress"
	rank_progress.tint = Color("cfad66")
	rank_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_canvas.add_child(rank_progress)
	_place(rank_progress, spec.progress_rect)
	rank_description = _label("", int(spec.description_font_size), Color.WHITE)
	rank_description.name = "CultivationLayerDescription"
	rank_description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	rank_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_canvas.add_child(rank_description)
	_place(rank_description, spec.description_rect)
	# No persistent primary-technique selection exists yet. A temporary training
	# session's book selection is not the character's primary technique.
	technique_empty = _label(spec.technique_empty_text, int(spec.detail_font_size), Color("fff9e8"))
	technique_empty.name = "PrimaryTechniqueEmpty"
	text_canvas.add_child(technique_empty)
	_place(technique_empty, spec.technique_empty_rect)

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
	rank_value.text = _status.rank_name.replace(" ·", "·").replace("· ", "·")
	var descriptions: Dictionary = layout_reference.layer_descriptions.get(_status.cultivation_rank_id, {})
	rank_description.text = descriptions.get(str(_status.growth.get("layer", 1)), "")
	rank_description.visible = not rank_description.text.is_empty()
	_align_description()
	_refresh_roots()
	if not _status.growth.is_empty():
		rank_progress.present(CultivationGrowth.realm_progress(_status.growth))
	else:
		rank_progress.present({"current": CultivationGrowth.cents(_status.cultivation_progress), "required": CultivationGrowth.cents(_status.cultivation_required), "thresholds": []})

func _refresh_roots() -> void:
	var owned: Array = _status.growth.get("roots", [])
	var regions := PackedVector4Array()
	for element: String in layout_reference.root_orbs:
		var missing := element not in owned
		root_orbs[element].material.set_shader_parameter("locked", missing)
		root_locks[element].visible = missing
		var spec: Dictionary = layout_reference.root_orbs[element]
		var center: Vector2 = Vector2(spec.center[0], spec.center[1]) - side_art.right.position
		regions.append(Vector4(center.x, center.y, float(spec.diameter) * 0.48, 1.0 if missing else 0.0))
	side_art.right.material.set_shader_parameter("locked_regions", regions)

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
	art_canvas.position = text_canvas.position
	art_canvas.size = text_canvas.size
	art_canvas.scale = text_canvas.scale
	if art_canvas.scale.y > 0:
		for element: String in root_locks:
			var orb_spec: Dictionary = layout_reference.root_orbs[element]
			root_locks[element].position.y = float(orb_spec.center[1]) + float(orb_spec.diameter) * 0.5 + float(layout_reference.root_lock.center_offset_y) - float(layout_reference.root_lock.diameter) * 0.5 - 5.0 / art_canvas.scale.y
	_align_description()
	# Extend to the viewport edges, keeping the archived inner edges as fade endpoints.
	var left_end := clampf(reference_rect("left_mask").end.x, 0.0, size.x)
	var right_start := clampf(reference_rect("right_mask").position.x, 0.0, size.x)
	side_masks.left_mask.position = Vector2.ZERO
	side_masks.left_mask.size = Vector2(left_end, size.y)
	side_masks.right_mask.position = Vector2(right_start, 0)
	side_masks.right_mask.size = Vector2(size.x - right_start, size.y)

func reference_rect(id: String) -> Rect2:
	var values: Array = layout_reference.regions[id]
	var source_rect := Rect2(values[0], values[1], values[2], values[3])
	var source_size: Array = layout_reference.source_size
	var factor := background_art.size.x / float(source_size[0])
	return Rect2(background_art.position + source_rect.position * factor, source_rect.size * factor)
