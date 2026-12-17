extends RefCounted

const BOARD_INSET := Vector2(8, 5)
const STORAGE_CARD_INSET := Vector2(6, 8)
const STORAGE_CARD_EDGE := 31.68

static func create(level: int, edge: float) -> TextureRect:
	if level not in [1, 2] or edge <= 0.0: return null
	var path := "res://assets/ui-item-upgrade-level%d.webp" % level
	if not ResourceLoader.exists(path): return null
	var badge := TextureRect.new()
	badge.name = "EnhancementBadge"
	badge.texture = load(path) as Texture2D
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.z_index = 3
	badge.size = Vector2.ONE * edge
	return badge

static func add_to(parent: Control, level: int, edge := 20.0, inset := Vector2(1, 3)) -> void:
	if parent == null: return
	var badge := create(level, edge)
	if badge == null: return
	# A plain wrapper avoids Container resizing the corner mark.
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(badge)
	badge.position = inset
