extends RefCounted

const METRICS := preload("res://scripts/map/map_texture_metrics.gd")
const RACE_ICONS := {"鬼":"ghost", "鬼物":"ghost", "ghost":"ghost", "魔":"demon", "魔族":"demon", "demon":"demon"}

# Shared normalized artwork geometry. The existing portrait rect is authoritative;
# only the independent overlay grows, so a frame never resizes the monster itself.
static var geometry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/enemy_portrait_geometry.json"))
static var realms: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/enemy_portrait_frames.json"))

static func canvas_scale() -> float:
	var portrait_radius_uv: float = geometry.portrait_radius / geometry.portrait_canvas_size
	var covered_radius_uv: float = (geometry.frame_inner_radius + geometry.frame_inner_overlap) / geometry.frame_canvas_size
	return portrait_radius_uv / covered_radius_uv

static func create_overlay(portrait: TextureRect) -> TextureRect:
	var frame := TextureRect.new()
	frame.name = "EnemyPortraitFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.add_child(frame)
	portrait.resized.connect(_layout.bind(portrait, frame))
	_layout(portrait, frame)
	frame.hide()
	return frame

static func show_definition(frame: TextureRect, definition: Dictionary) -> void:
	show_rim(frame, definition, definition.get("cultivation_rank", ""), false)
	show_attribute(frame, definition)

# The encounter and the battle share the ring. Only the main enemy in combat
# (including replay) can wear a crest. Minor stages never select a texture.
static func show_rim(frame: TextureRect, definition: Dictionary, rank_id: String, in_battle: bool) -> void:
	var realm: Dictionary = realms.get(rank_id, {})
	var element: String = definition.get("element", "base.element.none")
	var path: String = realm.get(element, realm.get("base.element.none", definition.get("portrait_frame", "")))
	frame.texture = load(path) as Texture2D if not path.is_empty() else null
	frame.visible = frame.texture != null
	var boss: bool = in_battle and definition.get("battle_role") == "boss"
	var crest := frame.get_node_or_null("BossCrest") as TextureRect
	if boss and realm.has("boss_crest"):
		if crest == null:
			crest = _create_crest(frame)
		crest.texture = load(realm.boss_crest)
		crest.show()
	elif crest != null:
		crest.hide()
		crest.texture = null
	var mark := frame.get_node_or_null("EnemyAttribute") as TextureRect
	if mark != null and mark.visible:
		_place_attribute(frame, mark, false)

static func _create_crest(frame: TextureRect) -> TextureRect:
	var crest := TextureRect.new()
	crest.name = "BossCrest"
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Approved transparent 60 px slot on a 240 px ring, centered 6 px below its apex.
	var diameter: float = 2.0 * geometry.frame_outer_radius / geometry.frame_canvas_size
	var center_y := 0.5 - diameter * 114.0 / 240.0
	var half_side := diameter * 30.0 / 240.0
	crest.set_anchor(SIDE_RIGHT, 0.5 + half_side, true)
	crest.set_anchor(SIDE_LEFT, 0.5 - half_side, true)
	crest.set_anchor(SIDE_BOTTOM, center_y + half_side, true)
	crest.set_anchor(SIDE_TOP, center_y - half_side, true)
	frame.add_child(crest)
	return crest

# A single slot belongs to the body element. Only an explicit race can fill
# an otherwise empty slot. Attacks, species names and ranks are not elements.
static func show_attribute(frame: TextureRect, definition: Dictionary, compact := false) -> void:
	var key: String = definition.get("element", "base.element.none")
	if key in ["", "base.element.none"]:
		key = RACE_ICONS.get(definition.get("race", ""), "")
	var path: String = geometry.attribute_icons.get(key, "")
	var mark := frame.get_node_or_null("EnemyAttribute") as TextureRect
	if path.is_empty():
		if mark != null:
			mark.texture = null
			mark.hide()
		return
	if mark == null:
		mark = TextureRect.new()
		mark.name = "EnemyAttribute"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mark.z_index = 2
		frame.add_child(mark)
		frame.resized.connect(_place_attribute.bind(frame, mark, compact))
	mark.texture = load(path) as Texture2D
	_place_attribute(frame, mark, compact)

static func _place_attribute(frame: TextureRect, mark: TextureRect, compact: bool) -> void:
	if mark.texture == null: return
	# Use the ring, excluding realm ornaments. Log thumbnails use a different rim.
	var diameter: float = frame.size.x * 2.0 * geometry.frame_outer_radius / geometry.frame_canvas_size
	var top := (frame.size - Vector2(0, diameter)) * 0.5
	if compact:
		var bounds := METRICS.solid_rect(frame.texture)
		var factor := frame.size / frame.texture.get_size()
		diameter = bounds.size.x * factor.x
		top = Vector2(bounds.get_center().x, bounds.position.y) * factor
	var ink := METRICS.solid_rect(mark.texture)
	mark.visible = diameter > 0 and ink.has_area()
	if not mark.visible: return
	var scale_factor: float = diameter * geometry.attribute_marker_ratio / maxf(ink.size.x, ink.size.y)
	mark.size = mark.texture.get_size() * scale_factor
	var crest := frame.get_node_or_null("BossCrest") as TextureRect
	if crest != null and crest.visible:
		# A race-only icon on an elemental-neutral boss must clear the top ornament.
		top = frame.size * 0.5 + diameter * Vector2(0.37, 0.312)
	else:
		top.y += float(geometry.attribute_marker_offset_y)
	mark.position = top - ink.get_center() * scale_factor

static func _layout(portrait: TextureRect, frame: TextureRect) -> void:
	frame.size = Vector2.ONE * minf(portrait.size.x, portrait.size.y) * canvas_scale()
	frame.position = (portrait.size - frame.size) * 0.5
