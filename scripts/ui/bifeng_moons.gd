extends Node2D
## Two UV windows onto the actual talisman. Inherit the miss label's travel and alpha.
const PAPER := preload("res://assets/item-talisman-lp-bifengfu.webp")
# Each row is y, outer and inner edge, in original texture pixels.
const LEFT := [
	[220.5,282,282],[223,244,271],[226,231,263],[232,213,250],
	[238,202,241],[244,194,235],[250,188,231],[256,185,228],
	[262,183.5,227],[268,184,227],[274,186,229],[280,191,233],
	[286,199,238],[292,209,245],[298,225,255],[304,249,267],[308,277,277]]
const RIGHT := [
	[221,339,339],[223,377,350],[226,391,360],[232,408,373],
	[238,420,381],[244,428,388],[250,433,392],[256,436,395],
	[262,437,396],[268,436,395],[274,433,394],[280,428,390],
	[286,420,385],[292,410,379],[298,396,370],[304,378,358],[309.5,345,345]]
const MIN_SPACING := 128.0 # Two simultaneous guards must leave room for the tips.

func _init(label_size: Vector2) -> void:
	position = label_size * 0.5
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _draw() -> void:
	_draw_moon(LEFT,-1)
	_draw_moon(RIGHT,1)

func _draw_moon(rows: Array, side: int) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var tex := PAPER.get_size()
	var ridge := PackedVector2Array()
	var x0: float = rows[0][1]
	var y0: float = rows[0][0]+44
	for j in range(2*rows.size()-2):
		var i := j if j < rows.size() else 2*rows.size()-2-j
		var x: float = rows[i][1 if j<rows.size() else 2]
		var y: float = rows[i][0]
		var offset := Vector2((x-x0)*0.30,(y-y0)*0.435)
		var p := Vector2((position.x-6)*side,0)+offset
		points.append(p)
		uv.append(Vector2(x,y)/tex)
		if j<rows.size():
			var inset: float = 0.38*(rows[i][2]-rows[i][1])
			ridge.append(p+Vector2(inset*0.30,0))
	draw_polygon(points,[Color(1.22,1.32,1.43)],uv,PAPER)
	points.append(points[0])
	draw_polyline(points,Color("1c2330"),1.7,true)
	draw_polyline(ridge.slice(2,ridge.size()-2),Color("edfbff"),0.78,true)
