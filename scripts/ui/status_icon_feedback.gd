extends Node2D
## Only the painted icon moves. The slot, hit area, frame material and badge stay intact.
const MINT := Color("7cfbcd")
const CORAL := Color("ff795f")
const ICE := Color("9defff")
const GOLD := Color("ffd18c")
var grid: BattleStatusIcons
var _revision := -1
var _shown := {}
var _removed := {}
var runs: Array[Dictionary] = []

func attach(target: BattleStatusIcons) -> void:
	grid = target
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sync_slots(false)
	grid.manager.presentation_events.connect(_remember_removals)

func _center(slot: Control) -> Vector2:
	return to_local(slot.get_global_transform() * (slot.size * .5))

func _remember_removals(events: Array[Dictionary]) -> void:
	if not is_inside_tree() or grid.member == null: return
	for event in events:
		if event.kind != "status_removed" or event.get("target_id","") != grid.member.id: continue
		if event.get("removal","") not in ["驱散","净化"]: continue
		var word: String = event.status
		if word == "toxin_immunity": word = "免疫"
		elif word.begins_with("base.map_item."):
			var item := grid.manager.registry.get_item(word)
			if item != null: word = item.display_name
		if _shown.has(word):
			_removed[word] = {"kind":event.removal, "pos":_center(grid.slots[word])}

func _sync_slots(animate: bool) -> void:
	_revision = grid.visibility_revision
	var additions := []
	var previous := _shown
	_shown = {}
	for word: String in grid.slots:
		var slot: Control = grid.slots[word]
		if not slot.visible: continue
		_shown[word] = slot
	if not animate: return
	for word: String in _removed:
		if _shown.has(word): continue
		var leave: Dictionary = _removed[word]
		additions.append({"entry":false, "pos":leave.pos, "word":word, "kind":leave.kind, "texture":grid.icon_texture(word)})
	for word: String in _shown:
		if previous.has(word): continue
		var slot = _shown[word]
		var icon: TextureRect = slot.get_node("Icon")
		icon.pivot_offset = icon.size * .5
		additions.append({"entry":true,"word":word,"kind":"增益" if slot.is_buff else "减益","icon":icon,"origin":icon.position})
	var crowded := runs.size()+additions.size()>1
	for run: Dictionary in additions:
		run.age = 0.0
		run.duration = .36 if run.kind in ["增益","净化"] else .30
		run.quiet = crowded
		runs.append(run)
	if crowded:
		for run in runs: run.quiet = true

func advance(dt: float) -> void:
	var sim := grid.manager.simulation
	var active := is_visible_in_tree() and not grid.show_all_for_testing and sim != null and sim.state.phase == GameState.Phase.BATTLE and not grid.manager.adjustment_open
	var dirty := not runs.is_empty()
	for i in range(runs.size()-1,-1,-1):
		var run := runs[i]
		if active and not sim.clock.paused: run.age += dt
		if not active or run.age >= run.duration - .00001 or grid.slots[run.word].visible != run.entry:
			if run.entry:
				run.icon.scale = Vector2.ONE
				run.icon.position = run.origin
				run.icon.self_modulate = Color.WHITE
			runs.remove_at(i)
	if _revision != grid.visibility_revision: _sync_slots(active)
	_removed.clear()
	if dirty or not runs.is_empty(): queue_redraw()
	for run in runs:
		if not run.entry: continue
		var icon: TextureRect = run.icon
		icon.position = run.origin
		icon.scale = Vector2.ONE
		var t: float = run.age / run.duration
		var weight := .55 if run.quiet else 1.0
		if run.kind=="增益":
			var peak := sin(PI*.5*minf(1,t/.24)) * (1.0-smoothstep(.24,1.0,t))
			icon.scale *= 1.0+.15*peak*weight
			icon.self_modulate = Color.WHITE.lerp(Color(1.12,1.38,1.20),peak*weight)
		else:
			icon.position.x += sin(t*TAU*2.1)*2.15*pow(1-t,1.6)*weight
			icon.self_modulate = Color.WHITE.lerp(Color(1.36,.65,.59),weight*(1-smoothstep(.12,.85,t)))

func _draw() -> void:
	for run in runs:
		var t: float = run.age / run.duration
		var c: Color = {"增益":MINT,"减益":CORAL,"净化":ICE,"驱散":GOLD}[run.kind]
		draw_set_transform(_center(_shown[run.word]) if run.entry else run.pos)
		if run.entry:
			entry_edge(run.kind=="增益",t,c,.60 if run.quiet else 1.0)
		elif _occupied(run.pos):
			# A surviving icon has moved in. Only touch the top rim.
			draw_line(Vector2(-16,-17),Vector2(16,-17),Color(c,1-t),1.4,true)
			draw_line(Vector2(-13+26*t,-17),Vector2(-8+23*t,-17),Color(Color.WHITE,1-t),1.6,true)
		elif run.kind=="净化":
			wash(run.texture,t,c)
		else:
			split(run.texture,t,c)
	draw_set_transform(Vector2.ZERO)

func _occupied(pos: Vector2) -> bool:
	for slot: Control in _shown.values():
		if _center(slot).distance_squared_to(pos)<34*34: return true
	return false

func entry_edge(positive: bool,t: float,c: Color,strength: float) -> void:
	var alpha := (1.0-smoothstep(.18,1,t))*strength
	draw_rect(Rect2(-16.5,-16.5,33,33),Color(c,.82*alpha),false,1.25,true)
	for side: float in [-1.0,1.0]:
		if positive:
			var head := 16.0-40.0*(1.0-pow(1-t,2.0))
			draw_line(Vector2(side*16.4,clampf(head+12,-16,16)),Vector2(side*16.4,maxf(head,-16)),Color(Color("eaffef"),alpha),1.4,true)
			var reach := 16.0*smoothstep(.42,.87,t)
			draw_line(Vector2(side*16,-16.4),Vector2(side*(16-reach),-16.4),Color(Color("eaffef"),alpha),1.4,true)
		else:
			var n := 12.0*(1-t)+2
			draw_polyline(PackedVector2Array([Vector2(side*(16-n),-16),Vector2(side*16,-16),Vector2(side*16,-16+n)]),Color(Color("ffbe92"),alpha),1.8,true)

func wash(tex: AtlasTexture,t: float,c: Color) -> void:
	var size := tex.get_size() * (30.0/maxf(tex.get_width(),tex.get_height()))
	var rise := 1.0-pow(1-t,1.65)
	var h := 1.0-rise
	var w := size.x*(1.0-.22*t)
	var y := -size.y*.5-5*rise
	draw_texture_rect_region(tex,Rect2(-w*.5,y,w,size.y*h),Rect2(Vector2.ZERO,tex.get_size()*Vector2(1,h)),Color(.84,1.15,1.28,.86*h))
	var crest := y+size.y*h
	var points := PackedVector2Array()
	for i in 17:
		var x := (i-8)/8.0
		points.append(Vector2(x*(16-7*rise),crest-(3-2*rise)*x*x))
	draw_polyline(points,Color(c,.94*(1-t)),2,true)
	draw_polyline(points,Color(Color.WHITE,1-t),.8,true)

func split(tex: AtlasTexture,t: float,c: Color) -> void:
	var size := tex.get_size() * (30.0/maxf(tex.get_width(),tex.get_height()))
	var a := 1.0-smoothstep(0,.89,t)
	for s: float in [-1.0,1.0]:
		var pts := PackedVector2Array()
		var uv := PackedVector2Array()
		for p in [Vector2(-.5,-.5),Vector2(.36,-.5),Vector2(-.36,.5),Vector2(-.5,.5)]:
			pts.append(p*size*s*(1-.19*t)-Vector2(9,4)*s*(1.0-pow(1-t,2.0)))
			uv.append((tex.region.position+(p*s+Vector2(.5,.5))*tex.region.size)/tex.atlas.get_size())
		draw_polygon(pts,PackedColorArray([Color(1.18,1.06,.87,.83*a)]),uv,tex.atlas)
		draw_line(pts[1],pts[2],Color(c,a),1.1,true)
	var cut := Vector2(-12,16)
	draw_line(cut*minf(1.0,3*t-1),cut*minf(1.0,4*t+.16),Color(Color("fff5cf"),1-t),1.3,true)
