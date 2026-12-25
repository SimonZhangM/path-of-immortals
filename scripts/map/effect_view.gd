extends RefCounted
## Test against the clipped map, not the whole window (including the header).
## The local rectangle also works in isolated layout previews and SubViewports.
static func local_rect(layer: Node2D) -> Rect2:
	var rect := layer.get_viewport_rect()
	var ancestor := layer.get_parent()
	while ancestor != null and not ancestor is Viewport:
		if ancestor is Control and ancestor.clip_contents:
			rect = rect.intersection(ancestor.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, ancestor.size))
			break
		ancestor = ancestor.get_parent()
	return layer.get_global_transform_with_canvas().affine_inverse() * rect

## Hiding clears old commands from view. On re-entry draw the current phase.
static func redraw_if_visible(layer: Node2D, on_screen: bool) -> void:
	if layer.visible != on_screen: layer.visible = on_screen
	if on_screen: layer.queue_redraw()
