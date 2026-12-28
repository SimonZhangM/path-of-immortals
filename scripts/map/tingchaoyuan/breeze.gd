extends "res://scripts/map/qingheyuan/breeze.gd"
## The sea and the leaf mesh use the environment switch. The shared
## Qingheyuan particle clock drives petals and brief splashes on the rocks.
const PNG := Vector2(2912,1638)
const REFERENCE_SIZE := PNG * .5
const ChestFlowers := preload("near_flowers.gd")
@export var canopy: ArrayMesh
var _chest_flowers: ChestFlowers

const BEDS := [
	[175,168,20,13,false],[237,143,10,12,false],[261,186,9,15,false],
	[299,222,25,15,false],[375,172,22,13,true],[175,284,24,15,false],
	[207,296,22,14,true],[395,377,24,12,false],[411,367,17,11,false],
	[492,228,24,15,false],[526,226,23,16,true],[564,157,23,15,false],
	[584,170,22,17,false],[575,269,26,14,true],[744,339,16,11,true],
	[869,44,25,14,false],[677,443,22,11,false],[636,552,22,13,true],
	[890,513,28,16,true],[938,503,26,16,false],[94,474,23,16,true],
	[144,670,23,17,false],[172,685,22,16,false],[201,703,20,12,true],
	[1221,499,19,14,false],[1314,563,25,14,false],[1340,537,25,17,false],
]

func _ready() -> void:
	if _background.texture.get_size() != PNG or _background.centered or canopy == null:
		push_warning("Tingchaoyuan: check the artwork and rebuild the coast and canopy.")
		_background.material = null
		return
	scale = Vector2.ONE * ART_SCALE
	_surface.shader = preload("res://scripts/map/qingheyuan/foliage.gdshader")
	var foliage := MeshInstance2D.new()
	foliage.name = "LeafClusters"
	foliage.mesh = canopy
	foliage.material = _surface
	foliage.texture = _background.texture
	foliage.show_behind_parent = true
	add_child(foliage)
	_schedule()
	var front := get_node("NearBranches") as MeshInstance2D
	front.scale = Vector2.ONE / ART_SCALE
	_branches = front.material as ShaderMaterial
	_chest_flowers = ChestFlowers.new()
	_chest_flowers.attach(self)
	_update_wind()

func _set_particles(enabled: bool) -> void:
	super._set_particles(enabled)
	if _chest_flowers: _chest_flowers.sync(_petal_time,enabled)

func _advance_petals(delta: float) -> void:
	if _chest_flowers: _chest_flowers.sync(_petal_time+delta,true)

func _update_wind() -> void:
	_surface.set_shader_parameter(&"phase", _time / CYCLE)
	if _branches.shader: _branches.set_shader_parameter(&"phase", _time / CYCLE)
	if _background.material is ShaderMaterial:
		_background.material.set_shader_parameter(&"phase", fposmod(_time / PERIOD,1.))

func _candidates() -> Array[Dictionary]:
	var flowers := []
	for bed: Array in BEDS:
		var center := Vector2(bed[0], bed[1]) * PNG / REFERENCE_SIZE / ART_SCALE
		flowers.append([center.x, center.y, bed[2] * .6, 42., 33., bed[4], 7])
	return _flower_candidates(flowers)

# Cover each bed at least once without adding more petals to the loop.
func _schedule() -> void:
	super._schedule()
	var remaining := BEDS.duplicate()
	var repeats: Array[Dictionary] = []
	for e in _events:
		var at: Vector2 = e.origin * ART_SCALE * REFERENCE_SIZE / PNG
		var index := remaining.find_custom(func(b: Array) -> bool:
			return b[4] == e.white and absf(at.x - b[0]) <= b[2] and absf(at.y - b[1]) <= b[3])
		if index < 0:
			repeats.append(e)
		else:
			remaining.remove_at(index)
	for e in repeats:
		if remaining.is_empty():
			break
		var index := remaining.find_custom(func(b: Array) -> bool: return b[4] == e.white)
		var bed: Array = remaining.pop_at(maxi(index, 0))
		e.origin = Vector2(bed[0], bed[1]) * PNG / REFERENCE_SIZE / ART_SCALE
		e.white = bed[4]

# Only the wave-facing ends of exposed rocks shed a few droplets. Launch
# from a narrow band of foam with short ballistic arcs back into the sea.
const IMPACTS := [
	[2429,113,1.],[2654,210,1.],[2466,246,-1.],[2742,388,-1.],
	[929,1554,1.],[1668,1407,1.],[1814,1518,1.],[2188,1459,1.],
	[2342,1521,-1.],[2552,1577,-1.],[2737,1615,-1.],
]

func _draw() -> void:
	super._draw()
	if not _petals_enabled: return
	var bounds := EffectView.local_rect(self).grow(17.)
	for i in IMPACTS.size():
		var rock: Array = IMPACTS[i]
		var start := Vector2(rock[0],rock[1]) / ART_SCALE
		if not bounds.has_point(start): continue
		var stamp := fposmod(_petal_time - i*1.719 - 1.38,CYCLE)
		var crest := floori(stamp/4.)
		var seed_angle := float(i*29+crest*67)
		var age := fposmod(stamp,4.)-.51-.43*sin(seed_angle)
		if age<0. or age>.81: continue
		for j in 6:
			var h := seed_angle + 2.4*j
			var u := (age-.037*j)/(.49+.12*cos(h))
			if u<0. or u>1.: continue
			var fade := smoothstep(0.,.15,u)*(1.-smoothstep(.53,1.,u))
			var dx: float = rock[2]*(u*(11.+7.*cos(h)) + 3.*sin(2.78*h))
			var dy := -4.*u*(1.-u)*(6.8+4.2*cos(h)) + 2.*u
			var point := start+Vector2(dx,dy)/ART_SCALE
			ParticleDot.draw(self,point,(1.12+.32*sin(h))/ART_SCALE,Color(.87,.99,1.,fade*.87))
