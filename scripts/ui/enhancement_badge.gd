extends RefCounted

static func add_to(parent: Control, level: int, edge := 20.0) -> void:
	if level not in [1, 2]: return
	var badge := TextureRect.new()
	badge.name = "EnhancementBadge"
	badge.texture = load("res://assets/ui-item-upgrade-level%d.webp" % level)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.z_index = 3
	# A plain wrapper avoids Container resizing the corner mark.
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(badge)
	badge.position = Vector2(1, 3)
	badge.size = Vector2.ONE * edge
