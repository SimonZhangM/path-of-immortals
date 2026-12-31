extends Node2D
const Garden := preload("garden.gd")
const Canopy := preload("canopy.gd")
const Options := preload("res://scripts/settings/game_settings.gd")
const View := preload("res://scripts/map/effect_view.gd")
const WIND := preload("wind.gdshader")
const WOOD := "res://assets/map-quyu-dongtian-muling.png"
const PERIOD := 32.
const LIMIT := 2
# Back, midtone and reflected edge in the same order as Garden.BEDS.
const COLORS := [
	[Color("c54f78"),Color("ff97bc"),Color("ffe4e7")],
	[Color("c89e60"),Color("fff4d9"),Color("fffffa")],
	[Color("7254bc"),Color("b899fa"),Color("f2dcff")],
	[Color("d68220"),Color("ffcf39"),Color("fff4a2")],
]

var _ground: Sprite2D
var _leaves: MeshInstance2D
var _material := ShaderMaterial.new()
var _foreground := ShaderMaterial.new()
var _front: Array[Polygon2D] = []
var _wood := false
var _wind := true
var _flowers := true
var _phase := 0.
var _rise := 0.
var _rng := RandomNumberGenerator.new()
var _available: Array[int] = []
var _active: Array[Dictionary] = []
var _wait := .36

func _ready() -> void:
	_ground = get_parent()
	_ground.texture_changed.connect(_stage)
	_stage()

func bind_map_effects() -> void:
	Options.watch_effect(self,"map_environment",_environment)
	Options.watch_effect(self,"map_particles",_particles)

func _stage() -> void:
	_wood = _ground.texture != null and _ground.texture.resource_path == WOOD
	if _wood and (_ground.centered or _ground.texture.get_size() != Vector2(Canopy.SIZE)):
		push_warning("Check the wind anchors against the new garden painting.")
		_wood = false
	_active.clear()
	_wait = .36
	_phase = 0.
	_rise = 0.
	_sync()

func _build() -> void:
	var canopy := Canopy.new()
	_leaves = canopy.build()
	var field := ImageTexture.create_from_image(canopy.field)
	for pass_material: ShaderMaterial in [_material,_foreground]:
		pass_material.shader = WIND
		pass_material.set_shader_parameter(&"bends",field)
	_foreground.set_shader_parameter(&"foreground",true)
	_leaves.material = _material
	_leaves.texture = _ground.texture
	_leaves.show_behind_parent = true
	add_child(_leaves)
	# The parapets already trace the tree and one low flower bed. Keep their
	# original depth, geometry and cutouts. Do not apply wind to the bridge.
	var parapets := _ground.get_node_or_null("../Parapets")
	if parapets:
		for part in parapets.get_children():
			if part is Polygon2D: _front.append(part)

func _environment(enabled: bool) -> void:
	_wind = enabled
	_sync()

func _particles(enabled: bool) -> void:
	_flowers = enabled
	if not enabled: _active.clear()
	_sync()

func _sync() -> void:
	var moving := _wood and _wind
	if moving and _leaves == null: _build()
	if _leaves != null:
		_leaves.visible = moving
		for part in _front:
			if moving: part.material = _foreground
			elif part.material == _foreground: part.material = null
		if moving: _set_phase()
	visible = _wood and (_wind or _flowers)
	set_process(visible)
	queue_redraw()

func _set_phase() -> void:
	_material.set_shader_parameter(&"phase",_phase)
	_foreground.set_shader_parameter(&"phase",_phase)
	_material.set_shader_parameter(&"rise",smoothstep(0.,1.2,_rise))
	_foreground.set_shader_parameter(&"rise",smoothstep(0.,1.2,_rise))

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if _wind:
		_rise = minf(_rise+delta,1.2)
		_phase = fposmod(_phase+delta/PERIOD,1.)
		_set_phase()
	if not _flowers: return
	for i in range(_active.size()-1,-1,-1):
		var petal := _active[i]
		petal.age += delta
		if petal.age >= petal.life: _active.remove_at(i)
	_wait -= delta
	if _wait <= 0. and _active.size() < LIMIT:
		_release()
		_wait = _rng.randf_range(1.54,2.08)
	queue_redraw()

func _release() -> void:
	# One clock for the entire painting. Draw without replacement, preferring
	# widely separated beds while a previous petal is still settling.
	if _available.is_empty():
		for i in Garden.BEDS.size(): _available.append(i)
	var slot := 0
	for attempt in 6:
		slot = _rng.randi_range(0,_available.size()-1)
		var candidate: Array = Garden.BEDS[_available[slot]]
		if _active.is_empty() or _active[0].origin.distance_to(Vector2(candidate[0],candidate[1])*2.) > 315.: break
	var bed: Array = Garden.BEDS[_available.pop_at(slot)]
	var p := Vector2(bed[0],bed[1])*2.
	p += Vector2(_rng.randf_range(-3.,3.),_rng.randf_range(-2.,2.))
	_active.append({
		"origin":p, "color":bed[4], "age":0., "life":_rng.randf_range(2.48,2.94),
		"travel":Vector2(bed[5],bed[6])*_rng.randf_range(1.65,2.13),
		"lift":_rng.randf_range(17.,28.), "wobble":_rng.randf_range(7.,13.),
		"angle":_rng.randf_range(0.,TAU), "turn":_rng.randf_range(1.12,1.71)*TAU,
		"radius":_rng.randf_range(4.5,6.2)
	})

func _draw() -> void:
	if not _wood or not _flowers: return
	var view := View.local_rect(self).grow(12.)
	for e in _active:
		var t: float = e.age/e.life
		var u := minf(t/.91,1.)
		var h: float = e.angle+u*e.turn
		var side := sin(PI*u)
		var p: Vector2 = e.origin+e.travel*Vector2(1.-pow(1.-u,1.45),u*(.57+.43*u))
		p += side*Vector2(e.wobble*sin(h),-e.lift*(1.-u)*1.7+3.*sin(1.7*h))
		if not view.has_point(p): continue
		var alpha := .94*smoothstep(0.,.09,t)*(1.-smoothstep(.76,1.,t))
		var airborne := 1.-smoothstep(.75,1.,u)
		var angle := lerpf(.08,.5*e.angle+.45*h+.86*sin(h),airborne)
		var d := Vector2.from_angle(angle)*float(e.radius)
		var n := d.orthogonal()*lerpf(.32,.23+.53*absf(cos(1.52*h)),airborne)
		var paint: Array = COLORS[e.color]
		var base := Color(paint[0],alpha)
		var mid := Color(paint[1],alpha)
		var edge := Color(paint[2],alpha)
		var offset := Vector2(.65,1.35)
		draw_line(p-.65*d+offset,p+.68*d+offset,Color("462134",.22*alpha),n.length()*1.5,true)
		draw_polygon([p-d,p-.52*d-.65*n,p+.2*d-n,p+.86*d-.64*n,p+.74*d,p+d+.39*n,
			p+.54*d+.94*n,p-.23*d+.72*n],[base,base,mid,edge,mid,edge,mid,mid])
		draw_line(p-.52*d,p+.63*d,Color(edge,.62*alpha),.83,true)
