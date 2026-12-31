extends Node2D
const EffectView := preload("res://scripts/map/effect_view.gd")
const ParticleDot := preload("res://scripts/presentation/particle_dot.gd")
## Tree tips and flowers share the gusts that drive the foreground masks.
## Coordinates traced at 1:1.75 on the current PNG.
const ART_SIZE := Vector2(2765, 1580)
const ART_SCALE := 1.75
const PERIOD := 16.0
const STEP := 4
# Ellipses describe leaf masses, not tree bounds. Their union tapers to zero
# around the branches, fields and roof edges. The fifth value controls flex.
const LEAVES := [
	# Old tree by the drying rack, split into outer boughs.
	[911,261,54,30,1.0], [886,281,56,29,.85], [950,282,47,32,.91],
	[815,313,45,24,.94], [851,309,43,34,.92], [897,311,37,34,.78],
	[940,299,27,27,.68], [981,307,50,30,.97], [993,335,42,24,.83],
	[1022,346,27,26,1.0], [859,336,28,17,.57],
	# Garden grove, lane and yard.
	[619,270,44,33,.96], [588,296,51,32,.84], [649,293,51,33,.88],
	[560,327,46,26,.83], [604,344,39,27,.72], [642,323,46,23,.76], [682,318,38,27,.88],
	[482,206,48,31,.85], [444,238,42,26,.81], [514,229,47,29,.82],
	[1085,345,47,28,.93], [1058,368,39,24,.78], [1125,362,45,28,.79],
	[533,550,43,35,.88], [497,578,51,35,.79], [564,571,45,32,.80],
	[678,556,44,32,.76], [997,505,54,31,.73],
	# Western bend and farmhouse.
	[63,98,54,33,.85], [32,121,42,29,.77], [106,110,37,28,.77],
	[158,220,53,35,.86], [112,244,46,31,.90], [192,236,47,27,.71],
	[184,433,44,35,.84], [139,453,49,29,.80], [221,451,47,27,.94],
	[101,560,51,39,.91], [65,579,39,27,.73], [140,584,42,26,.86],
	[329,773,48,38,.85], [302,798,41,25,.78], [367,799,38,25,.84],
	# Far tree line and eastern homesteads.
	[323,67,62,36,.68], [632,51,60,37,.74], [772,62,62,39,.72],
	[745,84,44,23,.65], [815,80,38,25,.65],
	[932,143,52,34,.69], [894,168,42,25,.68], [962,165,48,27,.77],
	[1161,145,48,34,.68], [1131,166,37,25,.71], [1186,167,34,27,.75],
	[1299,72,65,38,.73], [1493,102,55,35,.71],
	[1540,242,60,39,.79], [1512,264,43,23,.74],
	[1358,467,55,35,.89], [1324,487,44,26,.79], [1397,482,39,26,.84],
	[1466,536,47,33,.88], [1435,559,51,28,.75], [1497,553,38,28,.85],
	[1206,612,55,37,.78], [1176,633,39,24,.88], [1238,625,36,28,.79],
	[867,756,51,34,.91], [826,779,45,28,.79], [904,776,52,30,.90],
	[1045,783,42,34,.86], [1090,807,41,28,.75], [1347,790,55,35,.88],
]
# Blossom heads: x, y, spread, travel across, drop, cream, gust count.
const FLOWERS := [
	[978,440,16,45,31,false,5], [1006,424,17,40,32,false,4],
	[715,354,19,29,33,false,4], [761,329,16,26,22,false,3],
	[683,451,13,40,29,true,3], [741,558,19,45,36,false,4],
	[509,299,12,32,24,false,2], [1037,213,17,39,30,false,3],
	[262,282,20,43,31,false,3], [145,519,15,31,27,true,3],
	[185,717,25,49,39,false,4], [447,71,17,35,25,false,2],
	[402,56,11,37,24,true,2], [1238,171,16,40,29,false,3],
	[1516,360,18,33,31,false,3], [1286,562,21,35,24,true,3],
	[1162,667,15,47,35,false,3], [1132,856,26,43,33,false,4],
]

const RATE := 0.5
const RELEASES := 30
# Flower heads grouped by bed. Stop at the eaves, fences and base of the stems.
const BLOSSOMS := [
	[977,441,25,17,.63], [1005,424,33,19,.71],
	[711,358,29,20,.63], [731,346,29,17,.71], [764,328,39,22,.68],
	[684,451,23,16,.58], [733,558,29,21,.69], [752,567,25,18,.61],
	[507,298,23,14,.61], [1036,213,36,19,.70], [1003,207,20,12,.55],
	[260,282,36,21,.68], [308,296,24,16,.55], [146,519,34,22,.65],
	[167,703,29,21,.65], [201,727,41,23,.71],
	[446,72,28,15,.56], [405,55,34,19,.63],
	[1233,174,27,17,.65], [1266,166,22,14,.56],
	[1517,360,34,19,.67], [1286,563,40,21,.66], [1160,667,24,15,.64],
	[1116,853,36,22,.71], [1154,872,34,22,.65],
]

const CYCLE := PERIOD / RATE
const Masks := preload("masks.gd")
const SECTIONS := ["r31", "r19", "r06", "r07", "r10", "r20", "r28", "r25", "r13", "r15", "r16"]

const Options := preload("res://scripts/settings/game_settings.gd")
var _water: Material
var _wind_enabled := true
var _petals_enabled := true
var _last_walker := Transform2D.IDENTITY
var _events: Array[Dictionary] = []
var _time := 0.0
var _petal_time := 0.0
var _surface := ShaderMaterial.new()
var _path_mask := ShaderMaterial.new()
var _actor_mask := ShaderMaterial.new()
var _branches := ShaderMaterial.new()
var _walker: MapPlayer
@onready var _background := get_parent() as Sprite2D

func _ready() -> void:
	if _background.texture.get_size() != ART_SIZE or _background.centered:
		push_warning("Qingheyuan foliage skipped: check the new background coordinates.")
		set_process(false)
		return
	# Sample the player's current position and animation scale after MapScreen.
	process_priority = 1
	scale = Vector2.ONE * ART_SCALE
	var weights := Image.create(398, 229, false, Image.FORMAT_R8)
	_surface.shader = preload("foliage.gdshader")
	var foliage := MeshInstance2D.new()
	foliage.name = "LeafClusters"
	foliage.mesh = _crowns(weights)
	foliage.material = _surface
	foliage.texture = _background.texture
	foliage.show_behind_parent = true
	add_child(foliage)
	_schedule()

	var layout := _background.get_parent()
	var strength := ImageTexture.create_from_image(weights)
	var masks := Masks.new()
	var covers := masks.bake()
	for mat: ShaderMaterial in [_path_mask, _actor_mask]:
		mat.shader = preload("under.gdshader")
		mat.set_shader_parameter(&"slots", covers[0])
		mat.set_shader_parameter(&"atlas", covers[1])
		mat.set_shader_parameter(&"flexibility", strength)
		mat.set_shader_parameter(&"pixel_ratio", Vector2.ONE / _background.scale)
	_actor_mask.set_shader_parameter(&"actor", true)
	_actor_mask.set_shader_parameter(&"shade_marker", layout.get_node("Points/N08").position / _background.scale)
	for route: MapRoute in layout.get_node("Routes").get_children():
		if route.route_id.get_extension() in SECTIONS:
			route.material = _path_mask
	# Both immediate and staged map loads create the player after this layout.
	layout.child_entered_tree.connect(_on_child_entered)

	# Only these two boughs cover marker art. Higher-level nameplates remain readable.
	_branches.shader = preload("branch.gdshader")
	_branches.set_shader_parameter(&"detail", masks.silhouettes())
	_branches.set_shader_parameter(&"flexibility", strength)
	var front := MeshInstance2D.new()
	front.name = "NearBranches"
	front.mesh = _branch_mesh()
	front.texture = _background.texture
	front.scale = Vector2.ONE / ART_SCALE
	front.z_index = 4
	front.material = _branches
	add_child(front)
	_update_wind()

func _on_child_entered(child: Node) -> void:
	if child is MapPlayer and child.name == &"MapPlayer":
		_walker = child
		_last_walker = _walker.transform
		_sync_processing()
		_walker.material = _actor_mask
		_update_actor()

func _update_actor() -> void:
	_actor_mask.set_shader_parameter(&"anchor", _walker.position / _background.scale)
	_actor_mask.set_shader_parameter(&"pixel_ratio", _walker.scale / _background.scale)

# Called once after the whole layout (including any foreground lights) is ready.
func bind_map_effects() -> void:
	_water = _background.material
	Options.watch_effect(self, "map_environment", _set_environment)
	Options.watch_effect(self, "map_particles", _set_particles)

func _set_environment(enabled: bool) -> void:
	_wind_enabled = enabled
	_background.material = _water if enabled else null
	for layer in _background.get_children():
		if layer.name in [&"GrainWind", &"Fields", &"Furnace"]:
			layer.visible = enabled
			if layer.name == &"Furnace": layer.set_process(enabled)
	for layer in get_children():
		if layer.name in [&"LeafClusters", &"TreeTips", &"Blossoms", &"Foliage", &"Lanterns", &"Banners"] or layer is Sprite2D:
			layer.visible = enabled
		elif layer is MeshInstance2D and layer.material is ShaderMaterial:
			# Keep the near pass including its alpha mask, at the painted position.
			layer.material.set_shader_parameter(&"foliage_motion", enabled)
	for mask in [_path_mask, _actor_mask]:
		if mask.shader != null: mask.set_shader_parameter(&"foliage_motion", enabled)
	_sync_processing()

func _set_particles(enabled: bool) -> void:
	_petals_enabled = enabled
	queue_redraw()
	_sync_processing()

func _sync_processing() -> void:
	# Feet still determine the drawing order when both decorative layers are off.
	set_process(_wind_enabled or (_petals_enabled and not _events.is_empty()) or is_instance_valid(_walker))

func _advance_petals(_delta: float) -> void:
	pass

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if is_instance_valid(_walker) and _last_walker != _walker.transform:
		_last_walker = _walker.transform
		_update_actor()
	if _petals_enabled and not _events.is_empty():
		_advance_petals(delta)
		_petal_time = fposmod(_petal_time + delta, CYCLE)
		queue_redraw()
	if _wind_enabled:
		_time = fposmod(_time + delta, CYCLE)
		_update_wind()

func _update_wind() -> void:
	var phase := _time / CYCLE
	_surface.set_shader_parameter(&"phase", phase)
	_path_mask.set_shader_parameter(&"phase", phase)
	_actor_mask.set_shader_parameter(&"phase", phase)
	_branches.set_shader_parameter(&"phase", phase)

func _branch_mesh() -> ArrayMesh:
	var verts := PackedVector2Array()
	var uv := PackedVector2Array()
	var faces := PackedInt32Array()
	var n := int(Masks.SPAN / (STEP*ART_SCALE))
	for index in Masks.BASES.size():
		for y in n+1:
			for x in n+1:
				var k := verts.size()
				verts.append(Masks.BASES[index]+Vector2(x,y)*STEP*ART_SCALE)
				uv.append(Vector2((float(x)/n + index)*.5,float(y)/n))
				if x==n or y==n: continue
				faces.append_array([k,k+1,k+n+2, k,k+n+2,k+n+1])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func _crowns(flex: Image) -> ArrayMesh:
	return _build_leaf_mesh(flex, LEAVES + BLOSSOMS, Vector2.ONE / STEP, ART_SIZE)

func _build_leaf_mesh(flex: Image, masses: Array, grid: Vector2, art_size: Vector2) -> ArrayMesh:
	# Combine overlapping marks once. One surface, no stack of transparent patches.
	var weights := {}
	for part: Array in masses:
		var center := Vector2(part[0], part[1]) * grid
		var r := Vector2(part[2], part[3]) * grid
		for y in range(floori(center.y - r.y), ceili(center.y + r.y) + 1):
			for x in range(floori(center.x - r.x), ceili(center.x + r.x) + 1):
				var pos := Vector2i(x,y)
				var d := ((Vector2(pos) - center) / r).length()
				if d >= 1.0: continue
				var w := (1.0 - smoothstep(.48, 1., d)) * float(part[4])
				weights[pos] = maxf(w, weights.get(pos, 0.0))
	# Rasterize the same grid for the path, branch and character shaders.
	var bounds := Rect2i(Vector2i.ZERO, flex.get_size())
	for p: Vector2i in weights:
		if bounds.has_point(p):
			flex.set_pixelv(p, Color(weights[p], 0., 0.))
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var coords := PackedVector2Array()
	var indices := PackedInt32Array()
	var cells := {}
	for p: Vector2i in weights:
		for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]:
			cells[p - corner] = true
	var ids := {}
	for cell: Vector2i in cells:
		for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.ZERO, Vector2i.ONE, Vector2i.DOWN]:
			var p := cell + corner
			if not ids.has(p):
				ids[p] = vertices.size()
				var xy := Vector2(p * STEP)
				vertices.append(xy)
				coords.append(xy * ART_SCALE / art_size)
				colors.append(Color(weights.get(p, 0.), 0., 0.))
			indices.append(ids[p])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV] = coords
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh

func _candidates() -> Array[Dictionary]:
	return _flower_candidates(FLOWERS)

func _flower_candidates(flowers: Array) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	# Local random stream keeps the breeze repeatable without touching game RNG.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5831
	for bed: Array in flowers:
		var center := Vector2(bed[0], bed[1])
		var groups: int = bed[6]
		var shift := rng.randf() * PERIOD / groups
		for j in groups:
			var start := shift + (j + rng.randf_range(-.28, .28)) * PERIOD / groups
			var phase := TAU * 3. * start / PERIOD - .0084 * (center.x + .26 * center.y)
			var gust := .5 + .5 * sin(phase)
			var extras := 1 if rng.randf() < .34 + .44 * gust else 0
			if gust > .78 and rng.randf() < .48: extras += 1
			var whole := rng.randf() < .26
			for k in 1 + extras:
				var p := center + Vector2(rng.randf_range(-bed[2], bed[2]), rng.randf_range(-6., 4.))
				pool.append({
					"t": start + k * rng.randf_range(.24, .46),
					"life": rng.randf_range(2.05, 3.35),
					"origin": p, "white": bed[5], "flower": whole and k == 0,
					"travel": Vector2(bed[3] * rng.randf_range(.53, 1.08) * (.84 + .32 * gust),
							bed[4] * rng.randf_range(.72, 1.23)),
					"lift": rng.randf_range(11., 20.) + 6. * gust,
					"drift": rng.randf_range(4.5, 10.), "angle": rng.randf_range(0., TAU),
					"turn": rng.randf_range(1.1, 1.95) * TAU,
					"size": rng.randf_range(2.55, 3.66) * (.9 if bed[5] else 1.),
				})
	return pool

func _schedule() -> void:
	var pool := _candidates()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1837
	var slots := PackedFloat64Array()
	var step := CYCLE / RELEASES
	for i in RELEASES:
		slots.append((i + .5 + rng.randf_range(-.105, .105)) * step)
	# Include the first three releases after the loop seam.
	for i in 3:
		slots.append(slots[i] + CYCLE)
	for i in RELEASES:
		# A petal overlaps the next two arrivals, including their fade-in,
		# but must have landed before the third. Never clip one mid-flight.
		var earliest_end := (slots[i+2] - slots[i] + .14) / .88
		var latest_end := slots[i+3] - slots[i] - .02
		var best := -1
		var score := INF
		for j in pool.size():
			var candidate: Dictionary = pool[j]
			if candidate.life < earliest_end or candidate.life > latest_end: continue
			var cost := absf(wrapf(candidate.t - slots[i] * RATE, -PERIOD * .5, PERIOD * .5))
			if candidate.flower: cost -= .38
			for prev in _events:
				if prev.origin.distance_to(candidate.origin) < 70.:
					cost += 1.6
			if cost < score:
				best = j
				score = cost
		assert(best >= 0)
		var chosen: Dictionary = pool.pop_at(best)
		chosen.t = slots[i]
		_events.append(chosen)

func _draw() -> void:
	if not _petals_enabled or _events.is_empty(): return
	var bounds := EffectView.local_rect(self).grow(10.0)
	for e in _events:
		var age := fposmod(_petal_time - e.t, CYCLE)
		if age > e.life: continue
		var t: float = age / e.life
		var u := minf(1., t / .90)
		var side := sin(PI * u)
		var h: float = e.turn * u + e.angle
		var airborne := 1. - smoothstep(.77, 1., u)
		var p: Vector2 = e.origin + e.travel * Vector2(1. - pow(1. - u, 1.45), u * (.57 + .43 * u))
		p += side * Vector2(e.drift * sin(h), -e.lift * (1. - u) * 1.7 + 2.3 * sin(1.7 * h))
		if not bounds.has_point(p): continue
		var alpha := smoothstep(.0, .08, t) * (1. - smoothstep(.77, 1., t))
		var angle: float = .5 * e.angle + .45 * h + .86 * sin(h)
		var roll := lerpf(.39, .23 + .50 * absf(cos(1.52 * h)), airborne)
		var size: float = e.size
		var pink: bool = not e.white
		var shade := Color("7d2b48" if pink else "705627", .32 * alpha)
		var base := Color("d83665" if pink else "e0a145", alpha)
		var middle := Color("ff88ae" if pink else "ffefd4", alpha)
		var edge := Color("fff0e8" if pink else "fffffc", alpha)
		if e.flower:
			# Small five-lobed corollas occasionally fall along with loose petals.
			var r := size * 1.38
			ParticleDot.draw(self, p + Vector2(.58, .85), r * .87, shade)
			for i in 5:
				var dir := Vector2.from_angle(angle + TAU * i / 5.)
				dir.y *= .55 + .60 * roll
				var petal := p + r * .59 * dir
				ParticleDot.draw(self, petal, r * .46, middle)
				ParticleDot.draw(self, petal + r * .18 * dir, r * .28, edge)
			ParticleDot.draw(self, p, r * .32, base)
			ParticleDot.draw(self, p, r * .21, Color("ffce56",alpha))
		else:
			var d := Vector2.from_angle(lerpf(.12, angle, airborne)) * size
			var n := d.orthogonal() * roll
			draw_line(p - .65 * d + Vector2(.5,.9), p + .68 * d + Vector2(.5,.9), shade, size * roll * 1.55, true)
			draw_polygon([p-d, p-.54*d-.65*n, p+.21*d-n, p+.86*d-.64*n, p+.74*d, p+d+.39*n,
					p+.54*d+.94*n, p-.23*d+.72*n], [base,base,middle,edge,middle,edge,middle,middle])
			draw_line(p-.52*d, p+.63*d, Color(edge, .64 * alpha), .53, true)
