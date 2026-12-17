extends Node2D
## A short, deterministic layer behind the contact and the damage labels.
## The seven supported effects and their confirmed sources are independent.
## Do not infer a weapon's affinity from an attached damage packet.
static var _sources: Dictionary
static var _palettes: Dictionary
var element: String
var _paired := false

static func supports(element_id: String) -> bool:
	if _sources.is_empty():
		_sources = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/element_impact_sources.json"))
	return element_id.begins_with("base.element.") and _sources.has(element_id)

static func for_item(item: ItemData) -> String:
	if item == null or item.category == "spell" or not supports(item.element): return ""
	return item.element if item.id in _sources[item.element] else ""

static func water_fire_slash(item: ItemData, hit: Dictionary, events: Array[Dictionary]) -> bool:
	if item == null or item.category != "weapon" or not supports(item.element) or item.id not in _sources.water_fire_slash:
		return false
	# Require both primary components of this contact, even if an attachment arrived first.
	var water := false
	var fire := false
	for part in events:
		if part.kind != "damage" or not part.get("primary", false) or part.get("damage_type") != "斩击": continue
		if part.get("item_id") != item.id or part.get("instance_id") != hit.get("instance_id"): continue
		if part.get("owner_id") != hit.get("owner_id") or part.get("target_id") != hit.target_id: continue
		if part.get("at_usec") != hit.get("at_usec") or part.get("record_action_id") != hit.get("record_action_id"): continue
		if part.get("element") == "base.element.water": water = true
		if part.get("element") == "base.element.fire": fire = true
	return water and fire

# Offsets in the impact's local coordinates. x travels along the strike.
# [start, travel, radius, delay (frames), duration (frames), bend]
const FIRE_MOTES := [
	[Vector2(-24,-5),Vector2(60,-34),4.8,0,8.6,-5.0],
	[Vector2(-15,5),Vector2(51,20),3.4,0,6.3,6.0],
	[Vector2(5,3),Vector2(71,15),4.4,0.6,7.5,5.0],
	[Vector2(13,-5),Vector2(58,-22),2.7,0,6.2,-6.0],
	[Vector2(-34,2),Vector2(35,-16),2.9,1.6,5.7,-2.0],
	[Vector2(8,8),Vector2(36,24),2.3,1.1,5.0,4.0],
	[Vector2(-2,1),Vector2(20,-34),5.8,0,6.0,6.0],
	[Vector2(-9,2),Vector2(-14,-42),3.5,0.2,7.5,-6.0],
	[Vector2(2,-2),Vector2(39,-7),3.8,1.6,6.0,3.0]
]
var auxiliary: bool
var clock := 0.0
var core: Color
var body: Color
var edge: Color

func setup(element_id: String, kind: String, direction: Vector2, width: float) -> void:
	if _palettes.is_empty():
		for category in JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/technique_categories.json")):
			_palettes[category.element_id] = category.spell_slot
	element = element_id
	var palette: Dictionary = _palettes[element]
	auxiliary = not kind.is_empty()
	core = Color(palette.core)
	body = Color(palette.glow)
	edge = Color(palette.edge)
	scale = Vector2.ONE * (width / 272.0)
	# Keep gravity upright when the attacker is on the right.
	if direction.x < 0: scale.x *= -1
	match kind:
		"穿刺": rotation = Vector2(absf(direction.x), direction.y).angle() * signf(scale.x)
		"斩击":
			scale.x *= -1
			rotation = 0.73 * signf(scale.x)
		"钝击": rotation = 0.85 * signf(scale.x)
		_: rotation = -0.23

func place_on_split_slash(direction: Vector2, width: float) -> void:
	_paired = true
	var facing := -1.0 if direction.x < 0 else 1.0
	var unit := width / 272.0
	if element == "base.element.water":
		position += Vector2(-9 * facing, 13) * unit
		rotation = -0.87 * facing
		scale *= 1.12
	else:
		position += Vector2(9 * facing, -11) * unit
		scale.x *= -1
		rotation = -0.58 * facing

func sample(seconds: float) -> void:
	if not visible: return
	clock = seconds * 30.0
	visible = clock < 8.6
	queue_redraw()

func _fire_path(p: Array, t: float) -> Vector2:
	var offset: Vector2 = p[0]
	var travel: Vector2 = p[1]
	if not auxiliary:
		offset *= 0.48
		travel = Vector2(travel.x * 0.95 - 6.0, travel.y * 0.78 - 14.0)
	var drift := 1.0 - pow(1.0 - t, 1.65)
	return offset + travel * drift + Vector2(sin(TAU*t)*p[5]*0.35, sin(t*PI)*p[5] - 19.0*t*t)

func _draw() -> void:
	var t := clampf(clock / 8.6, 0, 1)
	match element:
		"base.element.fire": _fire()
		"base.element.metal": _metal(t)
		"base.element.wood": _wood(t)
		"base.element.water": _water(t)
		"base.element.earth": _earth(t)
		"base.element.wind": _wind(t)
		"base.element.thunder": _thunder(t)

func _fire() -> void:
	for k in (4 if _paired else (6 if auxiliary else FIRE_MOTES.size())):
		var p: Array = FIRE_MOTES[k]
		var t: float = (clock-p[3])/p[4]
		if t < 0.0 or t >= 1.0: continue
		var at := _fire_path(p,t)
		var w: float = p[2] * (1.0 if auxiliary else 1.24) * (0.72+0.28*smoothstep(0.0,0.2,t)) * (1.0-0.85*smoothstep(0.29,1.0,t))
		var opacity := 1.0 - smoothstep(0.52,1.0,t)
		var back := _fire_path(p,maxf(0.0,t-0.2))
		var axis := (_fire_path(p,minf(1.0,t+0.035))-back).normalized()
		var side := axis.orthogonal()
		var length := maxf(w*3.4,at.distance_to(back)*1.22+w*1.6)
		var bend := w*(0.58 if k%2 == 0 else -0.52)
		var heat := Color(body.lerp(core,0.38),opacity)
		var tip := Color(body,opacity*0.89)
		var pale := Color(core.lightened(0.46),opacity)
		var red := Color(edge.lerp(body,0.16),opacity*0.94)
		# A pointed, curling tongue with an incandescent centre, no halo.
		var rear := at-axis*length*0.76
		var front := at+axis*length*0.43+side*bend
		var mid := at-axis*length*0.36+side*bend
		draw_polygon(PackedVector2Array([front,at+side*w*0.87,mid+side*w*0.46,rear,mid-side*w*0.53,at-side*w*0.94]),
				PackedColorArray([tip,red,red,Color(edge,0.0),red,red]))
		draw_polygon(PackedVector2Array([front.lerp(at,0.21),at+side*w*0.72,mid+side*w*0.21,mid.lerp(rear,0.62),mid-side*w*0.39,at-side*w*0.64]),
				PackedColorArray([heat,heat,tip,Color(body,0.0),tip,heat]))
		draw_polygon(PackedVector2Array([front.lerp(at,0.35),at+side*w*0.38,mid,at-side*w*0.4]),
				PackedColorArray([heat,pale,Color(body,0.6*opacity),pale]))
		if k%3==0 and t>0.1 and t<0.77:
			var speck := mid+side*(w*1.5+1.5)
			draw_line(speck,speck+axis*w*0.67,Color(core,opacity*0.95),maxf(0.7,w*0.36),true)


# Metal flashes as narrow facets skimming in parallel with the blade.
func _metal(t: float) -> void:
	for i in 5:
		var delay: float = [0.0,0.09,0.15,0.0,0.24][i]
		var u := (t - delay) / 0.74
		if u < 0 or u >= 0.985: continue
		var y: float = [-17,12,-10,24,-27][i]
		var start: float = [-36,-25,0,6,-24][i]
		var x := start + (1.0-pow(1.0-u,2.1))*(94-i*6)
		var lift := y*(0.45+u)
		var w := (1.0-smoothstep(0.48,1.0,u))*(1.0 if i<3 else 0.64)
		draw_set_transform(Vector2(x,lift),signf(y)*0.085)
		var l := (14+sin(PI*u)*12)*w
		draw_polygon([Vector2(-l,0),Vector2(0,-2.5*w),Vector2(l*0.6,0),Vector2(0,2.5*w)],
				[Color(edge,0.1),body,core,edge])
		draw_line(Vector2(-l*0.66,0),Vector2(l*0.5,0),Color(core,w),1.15,true)
		if i<2:
			var h := 7.5*w*pow(sin(PI*u),3.0)
			if h < 0.08: continue
			draw_colored_polygon([Vector2(-2*w,0),Vector2(0,-h),Vector2(2*w,0),Vector2(0,h)],core)

# Leaf backs catch the light as the leaves turn over on separate paths.
func _wood(t: float) -> void:
	for i in 4:
		var u := clampf((t-0.05*i)/(1.0-0.06*i),0,1)
		if u >= 0.985: continue
		var d := 1.0-pow(1.0-u,1.58)
		var side := -1.0 if i%2==0 else 1.0
		var origin: Vector2 = [Vector2(-26,-6),Vector2(-9,6),Vector2(9,-4),Vector2(15,4)][i]
		var at := origin + Vector2((46+2*i)*d + sin(TAU*u+i)*7,side*(32+i*3)*sin(u*2.35)+u*u*9)
		var roll := cos(PI*(1.53*u+0.21*i))
		var w := (1.0-smoothstep(0.6,1.0,u))*(0.52+0.48*smoothstep(0,0.17,u))*(1.0-0.095*i)
		draw_set_transform(at,side*(0.75-2.5*u)+i*0.19,Vector2(w,w*maxf(0.13,absf(roll))))
		var leaf := core if roll<0 else body
		draw_polygon([Vector2(-10,1),Vector2(-6,-4),Vector2(1,-6),Vector2(12,-3),Vector2(5,3),Vector2(0,5),Vector2(-6,4)],
			[edge,body,leaf,core,leaf,edge,edge])
		draw_polyline([Vector2(-13,2),Vector2(-1,0),Vector2(9,-2)],core,1.1,true)

# Ice grows from a fixed root. Its base dissolves first, leaving the tips.
func _water(t: float) -> void:
	for i in 5:
		if _paired and i not in [0, 1, 3]: continue
		var pos: Vector2 = [Vector2(-19,-4),Vector2(-14,-6),Vector2(1,4),Vector2(7,5),Vector2(13,-5)][i]
		var angle: float = [-1.22,-0.62,1.16,0.56,-0.47][i]
		var size_px: float = [24,41,23,36,26][i]
		var u := clampf(t*1.25-i*0.053,0,1)
		if u>=0.965: continue
		var grow := 0.16+0.84*(1.0-pow(1.0-minf(1.0,u*2.6),2.0))
		var melt := smoothstep(0.38,1.0,u)
		var foot := (size_px+7.0)*melt
		var tip := size_px*grow + 7.0*melt
		var w := size_px*0.14*(1.0-melt)*sqrt(grow)
		draw_set_transform(pos,angle)
		var b := Vector2(foot,0)
		var peak := Vector2(tip,0)
		var ridge := Vector2(lerpf(foot,tip,0.36),-0.22*w)
		var left := ridge+Vector2(-1,-1)*w
		var right := ridge+Vector2(0.6,1.24)*w
		draw_polygon([b,left,peak,ridge],[edge,body,core,core])
		draw_polygon([b,ridge,peak,right],[body,core,body,edge])
		draw_line(ridge,peak,Color(core,1.0-melt),1.15,true)

# The stone fragments inherit the thrust, then fall in screen space.
func _earth(t: float) -> void:
	var gravity := Vector2.DOWN.rotated(-rotation) * Vector2(signf(scale.x),1.0)
	for i in 6:
		var v: Vector2 = [Vector2(-17,-39),Vector2(8,21),Vector2(42,-34),Vector2(42,26),Vector2(-36,-24),Vector2(49,7)][i]
		var r: float = [7.6,6.4,5.4,4.8,3,2.6][i]
		var d := 1.0-pow(1.0-t,1.7)
		var at := v*(0.28+0.8*d)+gravity*(62*t*t-22*t)
		var w := r*(0.55+0.45*smoothstep(0.0,0.19,t))*(1.0-smoothstep(0.53,0.99,t))
		if w<0.2: continue
		draw_set_transform(at,i+signf(v.x)*t*2.8,Vector2.ONE*w)
		var dark := edge.darkened(0.55)
		draw_polygon([Vector2(-1,0.55),Vector2(-0.8,-0.72),Vector2(0.37,-1),Vector2(1,-0.12),Vector2(0.63,0.93),Vector2(-0.21,1)],
			[dark,core,body,edge,dark,edge])
		draw_polygon([Vector2(-0.8,-0.72),Vector2(0.37,-1),Vector2(0.57,-0.27),Vector2(-0.36,0.15)],[core,core,body,body])
		draw_colored_polygon([Vector2(-0.36,0.15),Vector2(0.57,-0.27),Vector2(0.63,0.93)],edge)

# Narrow air currents sweep around the shaft; the rear catches up to the tip.
func _wind(t: float) -> void:
	for i in 3:
		var u := clampf(t*1.17-i*0.083,0,1)
		if u>=0.98: continue
		var end := 0.25+0.75*(1.0-pow(1.0-u,2.8))
		var start := pow(u,1.65)
		var side := 1.0 if i==1 else -1.0
		var w := (2.65 if i<2 else 1.0)*(1.0-smoothstep(0.56,1.0,u))
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		for j in 32:
			var f := (j+0.5)/32.0
			var a := lerpf(start,end,f)
			var arc := sin(PI*a)
			var offset := Vector2(-49+120*a-9*i,side*(4+(17+i*4)*arc+sin(a*TAU+u*3)*4))
			var band := Vector2(0,w*sin(PI*f))
			points.append(offset-band)
			points.insert(0,offset+band)
			var opacity := sin(PI*f)*0.92
			colors.append(Color(core,opacity))
			colors.insert(0,Color(body,opacity))
		draw_polygon(points,colors)

# Two short forked discharges. Keep the elbows fixed between pulses.
func _thunder(t: float) -> void:
	var pulse := t>=0.33
	var fade := (1.0-smoothstep(0.52,0.94,t))*(0.95 if pulse else 1.0-0.7*smoothstep(0.14,0.33,t))
	if fade < 0.02: return
	var y := 1.0 if pulse else -1.0
	draw_set_transform(Vector2.ZERO,0,Vector2(1,y))
	var strokes := [
		[Vector2(-43,7),Vector2(-31,12),Vector2(-21,8),Vector2(-24,17),Vector2(-8,14),Vector2(-3,5),Vector2(6,11),Vector2(22,4),Vector2(18,16),Vector2(31,9),Vector2(40,12),Vector2(58,6)],
		[Vector2(-33,-5),Vector2(-17,-8),Vector2(-8,-19),Vector2(-5,-15),Vector2(1,-10),Vector2(17,-22),Vector2(16,-13),Vector2(27,-15),Vector2(40,-24)],
		[Vector2(18,16),Vector2(33,21),Vector2(31,26),Vector2(38,26),Vector2(47,34)],
		[Vector2(-8,-19),Vector2(-20,-25),Vector2(-18,-31),Vector2(-28,-32)]
	]
	for i in strokes.size():
		var pts := PackedVector2Array(strokes[i])
		var w := (1.0 if i==0 else 0.77 if i==1 else 0.43)*fade
		var colors := PackedColorArray()
		for j in pts.size():
			var tip := j==0 or j==pts.size()-1
			colors.append(Color(body,0.0) if tip else Color(body,fade))
		draw_polyline_colors(pts,colors,3.65*w,true)
		for j in range(1,pts.size()-1): colors[j] = Color(core.lightened(0.32),fade)
		draw_polyline_colors(pts,colors,1.52*w,true)
