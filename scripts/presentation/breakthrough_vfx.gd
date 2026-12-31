extends Control
## All motion here is driven by the page's presentation clock, never by TIME.
const CONFIG_PATH = "res://data/ui/breakthrough_vfx.json"
const Rim = preload("res://scripts/ui/battle_board_rim.gd")
const Brush = preload("res://scripts/presentation/breakthrough_vfx/light.gd")
var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
var session: RefCounted
var visual_time := 0.0
var dragons: Array[TextureRect] = []
var pair: Array = []
var lights := Brush.new()
var rim: Rim
var action := Brush.new()
var lotus := preload("res://scripts/presentation/breakthrough_vfx/lotus.gd").new()
var last_phase := ""
var progress: Control
var rotation_slot: Control

func _init() -> void:
	name = "BreakthroughVFX"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1600,900)
	scale = Vector2.ONE*1.6
	lights.name = "CelestialOrbits"
	add_child(lights)
	for side in ["current","next"]:
		var dragon := TextureRect.new()
		dragon.name = side.capitalize()+"Dragon"
		dragon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dragon.position = Vector2(384 if side=="current" else 960,104)
		dragon.size = Vector2(256,448)
		dragon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dragon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://scripts/presentation/breakthrough_vfx/dragon.gdshader")
		paint.set_shader_parameter("mirrored",side=="next")
		paint.set_shader_parameter("velocity",load("res://assets/breakthrough/%s-velocity.png"%side))
		dragon.material = paint
		add_child(dragon)
		dragons.append(dragon)
	visibility_changed.connect(_sync_textures)

func mount(stage: Control, slot: Control, bar: Control) -> void:
	rotation_slot = slot
	progress = bar
	action.name = "CirculationTraces"
	action.action_only = true
	action.scale = scale
	stage.add_child(action)
	lotus.name = "SuccessLotus"
	lotus.position = Vector2(2377.5,720.5)
	stage.add_child(lotus)

func present_pair(realms: Array, index: int) -> void:
	if realms == pair: return
	pair = realms
	for dragon: TextureRect in dragons:
		dragon.material.set_shader_parameter("pair_index",index)
	_sync_textures()

func _sync_textures() -> void:
	# Keep only the two atlases of the visible pair resident.
	for i in dragons.size():
		var side := "current" if i==0 else "next"
		dragons[i].texture = load("res://assets/breakthrough/%s-%s.webp"%[side,pair[i]]) if is_visible_in_tree() and not pair.is_empty() else null
	if not is_visible_in_tree():
		lotus.finish()
		if progress != null: progress.settle()

func fit(art: TextureRect, layout: BoardLayout, roots: Array) -> void:
	lights.set_roots(roots)
	var tier := int(Rim.TIERS.get(layout.id,0))
	if is_instance_valid(rim) and (rim.tier!=tier or rim.get_parent()!=art):
		rim.hide()
		rim.queue_free()
		rim = null
	if tier == 0: return
	if not is_instance_valid(rim):
		rim = Rim.new(tier)
		art.add_child(rim)
		rim.t = visual_time
	rim.fit(art.size,layout.source_size)
	_sync_rim()

func _sync_rim() -> void:
	if not is_instance_valid(rim): return
	if last_phase not in ["running","paused"]:
		rim.reset()
		rim.t = 0.0
	elif visible and rim.t>0.0:
		rim.advance(0.0)
	else:
		rim.hide()

func set_effects(enabled: bool) -> void:
	visible = enabled
	progress.set_effects(enabled)
	lotus.visible = enabled
	_sync_rim()
	_update_frame()

func sync_phase() -> void:
	if session.phase == last_phase: return
	if session.phase == "ready":
		visual_time = 0.0
		lotus.finish()
	if session.phase == "succeeded" and last_phase == "running" and is_visible_in_tree():
		lotus.bloom()
	last_phase = session.phase
	_sync_rim()
	_update_frame()

func visual_rate(speed: float) -> float:
	return float(config.visual_speed.get(String.num(speed,1).trim_suffix(".0"),1.0))

func advance_visual(delta: float) -> void:
	if not is_visible_in_tree() or session==null or delta<=0.0: return
	if session.phase=="running":
		var step := delta*visual_rate(session.speed)
		visual_time += step
		if is_instance_valid(rim): rim.advance(step)
		_update_frame()
		progress.advance(step,visual_time)
	elif session.phase=="succeeded":
		# Let the last payment and the single bloom finish without ticking the board.
		lotus.advance_bloom(delta)
		progress.advance(delta,visual_time)

func _update_frame() -> void:
	action.visible = visible and last_phase in ["running","paused"]
	if not visible: return
	for dragon: TextureRect in dragons:
		dragon.material.set_shader_parameter("seconds",fposmod(visual_time,9.6))
	lights.paint(visual_time)
	if action.visible:
		action.dial = rotation_slot.rotation
		action.paint(visual_time)
	lotus.t = visual_time
	lotus.queue_redraw()
