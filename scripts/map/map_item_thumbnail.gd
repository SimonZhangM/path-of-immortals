class_name MapItemThumbnail
extends RefCounted

static func create(parent: Node, record: Dictionary, edge: float, height: float = -1, artwork_scale: float = 1.0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(edge,height if height > 0 else edge)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inset := StyleBoxEmpty.new()
	inset.set_content_margin_all(4)
	panel.add_theme_stylebox_override("panel",inset)
	parent.add_child(panel)
	if height<=0 or is_equal_approx(edge,height):
		preload("res://scripts/map/map_item_small_background.gd").create(panel,record,
			Color.from_string(record.get("card_border_color",""),MapItemQuality.color(record.get("quality","下品"))))
	else:
		_rectangular_background(panel,record)
	var art := MapItemArtwork.new()
	art.configure(record)
	if is_equal_approx(artwork_scale,1.0):
		panel.add_child(art)
	else:
		# Inset only the item body; the quality backing and its border stay fixed.
		var area := Control.new()
		area.name = "ItemBodyArea"
		area.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(area)
		area.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var inset_ratio := (1.0-artwork_scale)*0.5
		art.anchor_left = inset_ratio
		art.anchor_top = inset_ratio
		art.anchor_right = 1.0-inset_ratio
		art.anchor_bottom = 1.0-inset_ratio
	preload("res://scripts/ui/enhancement_badge.gd").add_to(panel, int(record.get("enhancement_level", 0)), edge * 0.22)
	return panel

static func _rectangular_background(panel: PanelContainer, record: Dictionary) -> void:
	# Rectangular previews retain their previous tall-card artwork and crop.
	var layer := Node2D.new()
	panel.add_child(layer)
	var backing := TextureRect.new()
	backing.name = "QualityBackground"
	backing.texture = load(MapItemQuality.background_path(record.get("quality","下品")))
	backing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backing.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/map/map_item_card_background.gdshader")
	paint.set_shader_parameter("corner_radius",4.0)
	paint.set_shader_parameter("line_width",1.0)
	paint.set_shader_parameter("line_color",Color.from_string(record.get("card_border_color",""),MapItemQuality.color(record.get("quality","下品"))))
	backing.material = paint
	layer.add_child(backing)
	var panel_ref: WeakRef = weakref(panel)
	var backing_ref: WeakRef = weakref(backing)
	var layout_backing := func():
		var target_panel: PanelContainer = panel_ref.get_ref()
		var target_backing: TextureRect = backing_ref.get_ref()
		if target_panel == null or target_backing == null or target_backing.texture == null: return
		target_backing.size = target_panel.size
		var region := MapInventoryItemCard.BACKGROUND_INTERIOR
		var aspect := target_panel.size.x / maxf(target_panel.size.y,1)
		var covered := Vector2(region.size.x,minf(region.size.y,region.size.x / aspect))
		covered.x = covered.y * aspect
		region.position += (region.size-covered)*0.5
		region.size = covered
		paint.set_shader_parameter("panel_size",target_panel.size)
		paint.set_shader_parameter("source_region",Vector4(region.position.x/target_backing.texture.get_width(),region.position.y/target_backing.texture.get_height(),region.size.x/target_backing.texture.get_width(),region.size.y/target_backing.texture.get_height()))
	panel.resized.connect(layout_backing)
	layout_backing.call_deferred()
