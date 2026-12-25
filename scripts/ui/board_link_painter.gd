extends Control
## Grid-space geometry is mapped through the equipped board's calibrated lines.
const Links = preload("res://scripts/simulation/board_links.gd")
const Hints = preload("res://scripts/presentation/board_link_hints.gd")
const GOLD := Color("ffe19a")
const DARK := Color("492b11")
const DIRECTIONS := {"up":Vector2.UP, "right":Vector2.RIGHT, "down":Vector2.DOWN, "left":Vector2.LEFT}

var layout: BoardLayout
var snapshot := {}
var related := []
var spaces := []
var focus := ""
var message := ""
var invalid := false
var elapsed := 0.0
var flash := false
var _scale := 1.0
var art_bottom := 0.0
var rim_candidates := false
var empty_edges := {}
var _caption_style := StyleBoxFlat.new()

func _rect(area: Rect2i) -> Rect2:
	return layout.footprint_rect(area.position, area.size, size)

func _draw() -> void:
	if snapshot.is_empty() or layout == null or size.x <= 0 or size.y <= 0: return
	var grid := _rect(Rect2i(Vector2i.ZERO, snapshot.grid))
	_scale = clampf(grid.size.x / snapshot.grid.x / 105.0, 0.74, 1.35)
	var occupied := {}
	for cell: Rect2i in spaces:
		if snapshot.rows.has(focus) and snapshot.rows[focus].rect == cell: continue
		if rim_candidates:
			for side: String in Links.edges(cell, snapshot.grid):
				var vertical := side in ["left", "right"]
				for i in range(cell.size.y if vertical else cell.size.x):
					var offset := Vector2i(cell.size.x - 1 if side == "right" else 0, i) if vertical else Vector2i(i, cell.size.y - 1 if side == "down" else 0)
					var unit := Rect2i(cell.position + offset, Vector2i.ONE)
					var key := str(unit.position) + side
					if not occupied.has(key): _seam(_rect(unit), side, Rect2(), true)
					occupied[key] = true
			continue
		var r := _rect(cell).grow(-7 * _scale)
		_frame(r, GOLD, true)
		_stone(r.get_center(), 8, true)
	for row: Dictionary in related:
		_relation(row)
	if not message.is_empty(): _caption(grid)

func _frame(rect: Rect2, color: Color, dashed := false) -> void:
	draw_rect(rect, Color(color, 0.08))
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i+1)%4]
		if dashed:
			draw_dashed_line(a,b,DARK,3.3*_scale,6*_scale)
			draw_dashed_line(a,b,color,1.7*_scale,6*_scale)
		else:
			draw_line(a,b,Color(DARK,0.85),3.4*_scale,true)
			draw_line(a,b,color,1.65*_scale,true)

func _relation(row: Dictionary) -> void:
	var rect := _rect(row.rect)
	if not flash: _frame(rect.grow(-4*_scale), Color("b9ffec") if row.id == focus else GOLD)
	if row.kind in ["edge", "corner"]:
		if row.active:
			for side: String in row.edges: _seam(rect, side)
		return
	if not row.direction.is_empty() and row.targets.is_empty():
		_seam(rect, row.direction, Rect2(), true, true)
	for edge: Dictionary in empty_edges.get(row.id, []):
		_seam(_rect(Rect2i(edge.cell, Vector2i.ONE)), edge.side, Rect2(), true)
	for id: String in row.targets:
		var other: Dictionary = snapshot.rows[id]
		var target := _rect(other.rect)
		if not flash: _frame(target.grow(-4*_scale), GOLD)
		if row.kind == "pair":
			_join(rect, target)
		else:
			_seam(rect, EquipmentMechanics.contact_side(row.rect, other.rect), target, false, not row.direction.is_empty())

func _seam(rect: Rect2, side: String, other := Rect2(), weak := false, directed := false) -> void:
	var normal: Vector2 = DIRECTIONS[side]
	var vertical := normal.x != 0
	var axis := Vector2.DOWN if vertical else Vector2.RIGHT
	var start := rect.position.dot(axis)
	var end := rect.end.dot(axis)
	if other.has_area():
		start = maxf(start, other.position.dot(axis))
		end = minf(end, other.end.dot(axis))
	var mid := rect.get_center() + normal * rect.size * 0.5
	mid += axis * ((start + end) * 0.5 - mid.dot(axis))
	var span := axis * ((end - start) * (0.34 if weak else 0.4))
	if weak:
		var inset := axis * (17.0 * _scale if directed else 0.0)
		for signum: float in [-1.0, 1.0]:
			var a := mid + signum*inset
			var b := mid + signum*span
			draw_dashed_line(a,b,DARK,4*_scale,5*_scale)
			draw_dashed_line(a,b,GOLD,2.3*_scale,5*_scale)
		if directed:
			_chevron(mid, normal, 14)
			_chevron(mid - normal*_scale, normal, 6)
		return
	var a := mid - span
	var b := mid + span
	var glow := 0.38 + 0.13 * sin(elapsed * 5)
	draw_line(a,b,Color("ffc33f", glow),13*_scale,true)
	draw_line(a,b,DARK,7*_scale,true)
	draw_line(a,b,Color("ffd465"),4.8*_scale,true)
	draw_line(a,b,Color("fffad0"),1.8*_scale,true)
	_stone(mid, 10)
	if directed: _chevron(mid + normal * 9 * _scale, normal, 7)

func _chevron(center: Vector2, normal: Vector2, radius: float) -> void:
	var offset := normal * radius * _scale
	var points := PackedVector2Array([center - offset.orthogonal(), center + offset, center + offset.orthogonal()])
	draw_polyline(points, DARK, 4.8*_scale, true)
	draw_polyline(points, GOLD, 2.2*_scale, true)

func _stone(c: Vector2, radius: float, hollow := false) -> void:
	var x := Vector2.RIGHT * radius * _scale
	var y := Vector2.DOWN * radius * _scale
	var rim := PackedVector2Array([c-y,c+x,c+y,c-x,c-y])
	if not hollow:
		draw_colored_polygon([c-y,c+x,c+y,c-x],Color("0a635c"))
		draw_colored_polygon([c-y,c,c-x],Color("e2fff0"))
		draw_colored_polygon([c-y,c+x,c],Color("72ebcc"))
		draw_colored_polygon([c-x,c,c+y],Color("30bfa7"))
		draw_colored_polygon([c-y*0.32,c+x*0.32,c+y*0.32,c-x*0.32],Color("e6ffed"))
	draw_polyline(rim,DARK,4.5*_scale,true)
	draw_polyline(rim,GOLD,2.2*_scale,true)

func _join(rect: Rect2, target: Rect2) -> void:
	var v := target.get_center() - rect.get_center()
	var a := rect.get_center() + v * 0.18
	var b := target.get_center() - v * 0.18
	var control := a.lerp(b, 0.5) + v.orthogonal() * 0.24
	var points := PackedVector2Array()
	for i in 33:
		var t := i/32.0
		points.append(a.lerp(control,t).lerp(control.lerp(b,t),t))
	draw_polyline(points,Color(DARK,0.72),4*_scale,true)
	draw_polyline(points,Color("ffce60"),2.4*_scale,true)
	draw_polyline(points,Color("fff5c2"),0.9*_scale,true)
	var u := fmod(elapsed*0.8, 1.0)
	draw_circle(a.lerp(control,u).lerp(control.lerp(b,u),u),2.6*_scale,Color("fff8e5"),true,-1,true)
	_stone(a, 6.8)
	_stone(b, 6.8)

func _caption(grid: Rect2) -> void:
	var font := preload("res://scripts/ui/ui_fonts.gd").sans()
	var font_size := 19
	var panel := get_parent_control().get_parent_control()
	var max_width := maxf(grid.size.x, minf(538.0, panel.size.x - 32.0)) if panel != null else grid.size.x
	var width := minf(max_width, font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x + 32.0)
	var measure := font.get_multiline_string_size(message, HORIZONTAL_ALIGNMENT_CENTER, width-24, font_size)
	var bottom := layout.source_to_view(Vector2(0, art_bottom), size).y
	var screen_end := (get_global_transform_with_canvas().affine_inverse() * get_viewport_rect().end).y
	var top := maxf(grid.end.y + 5, minf(bottom + 12, screen_end - measure.y - 22))
	var rect := Rect2(Vector2(grid.get_center().x-width*0.5, top), Vector2(width,measure.y+12))
	draw_style_box(_caption_style, rect)
	draw_multiline_string(font,rect.position+Vector2(12,6+font.get_ascent(font_size)),message,HORIZONTAL_ALIGNMENT_CENTER,width-24,font_size,-1,Color("ffb29c") if invalid else Color("ffe6aa"))
