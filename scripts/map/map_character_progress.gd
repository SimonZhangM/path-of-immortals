extends ResourceBar
## Realm-wide cultivation track, with earned-level marks and a current-position pointer.
var thresholds: Array = []
var marker_overlay: Control
var _header_scale := 1.0

func match_header_scale(value: float) -> void:
	_header_scale = value
	if _paint != null: _refresh()
	_redraw_markers()

func _refresh() -> void:
	super._refresh()
	# Match the header's physical rim and gloss despite the character canvas scale.
	_paint.set_shader_parameter("bar_size", size * get_global_transform_with_canvas().get_scale() / _header_scale)

func _ready() -> void:
	super._ready()
	mouse_filter = Control.MOUSE_FILTER_PASS
	marker_overlay = Control.new()
	marker_overlay.name = "LayerMarkers"
	marker_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(marker_overlay)
	marker_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marker_overlay.draw.connect(_draw_markers)
	resized.connect(_redraw_markers)
	value_changed.connect(func(_value): _redraw_markers())

func present(summary: Dictionary) -> void:
	thresholds = summary.thresholds.duplicate()
	step = 0.0
	max_value = maxi(1, int(summary.required))
	value = int(summary.current)
	_redraw_markers()

func _redraw_markers() -> void:
	if marker_overlay != null: marker_overlay.queue_redraw()

func _draw_markers() -> void:
	var display_scale := get_global_transform_with_canvas().get_scale()
	var inset := 2.0 * _header_scale / display_scale.x
	var track_width := maxf(0, size.x - inset * 2)
	for threshold: int in thresholds:
		var x := inset + track_width * float(threshold) / max_value
		# Inset another 2px at the top and 1px at the bottom, in screen pixels.
		marker_overlay.draw_line(Vector2(x, 2.0 + 2.0 / display_scale.y), Vector2(x, 18.0 - 2.0 / display_scale.y), Color("d8c18b"), 1.5, true)
	var point := Vector2(inset + track_width * ratio, size.y)
	var triangle := PackedVector2Array([point, point + Vector2(-7, 11), point + Vector2(7, 11)])
	marker_overlay.draw_colored_polygon(triangle, Color("f1dc9c"))
