extends Control
## The value is authoritative. Only the visible tip interpolates between payments.
const Brush = preload("res://scripts/entry/root_particles/brush.gd")
const RECEIPT := 0.88
var artwork: TextureRect
var value := 0.0
var source_scale := 1.0
var source_endpoints := Vector2.ZERO
var source_center_y := 0.0
var reveal_material := ShaderMaterial.new()
var sparks := Brush.new()
var shown := 0.0
var origin := 0.0
var age := RECEIPT
var previous_phase := ""

func configure(config: Dictionary) -> void:
	name="ActualCultivationFill"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var empty: Texture2D=load(String(config.texture))
	var bounds := Rect2(preload("res://scripts/map/map_texture_metrics.gd").inspect(empty).visible_rect)
	var area := Rect2(config.reference_rect[0],config.reference_rect[1],config.reference_rect[2],config.reference_rect[3])
	source_scale=area.size.x/bounds.size.x
	size=empty.get_size()*source_scale
	position=area.get_center()-bounds.get_center()*source_scale
	source_endpoints=Vector2(config.source_endpoints[0],config.source_endpoints[1])
	source_center_y=float(config.source_center_y)
	artwork=TextureRect.new()
	artwork.name="CultivationProgressArtwork"
	artwork.texture=empty
	artwork.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	artwork.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	artwork.mouse_filter=Control.MOUSE_FILTER_IGNORE
	artwork.size=size
	add_child(artwork)
	reveal_material.shader=preload("res://scripts/map/map_breakthrough_progress.gdshader")
	reveal_material.set_shader_parameter("endpoints",source_endpoints)
	reveal_material.set_shader_parameter("axis",source_center_y)
	artwork.material=reveal_material
	add_child(sparks)
	sparks.draw.connect(_draw_receipt)

func set_effects(enabled: bool) -> void:
	sparks.visible=enabled
	reveal_material.set_shader_parameter("animated",enabled)
	settle()

func settle() -> void:
	age=RECEIPT
	_render(value*.01,0.0)

func present(ratio: float, started: bool, phase: String) -> void:
	ratio=clampf(ratio,0.0,1.0) if started and is_finite(ratio) else 0.0
	var gain := ratio > value*.01+0.0000001 and previous_phase=="running" and phase in ["running","succeeded"]
	previous_phase=phase
	if is_equal_approx(value,ratio*100.0): return
	value=ratio*100.0
	if gain and sparks.is_visible_in_tree():
		origin=shown
		age=0.0
	else:
		settle()

func advance(step: float, seconds: float) -> void:
	if value<=0.0 or (age>=RECEIPT and previous_phase=="succeeded"): return
	age=minf(age+step,RECEIPT)
	var x := lerpf(origin,value*.01,smoothstep(0.0,.24,age))
	_render(x,seconds)

func _render(x: float, seconds: float) -> void:
	shown=x
	reveal_material.set_shader_parameter("progress",x)
	reveal_material.set_shader_parameter("seconds",seconds)
	sparks.position=Vector2(lerpf(source_endpoints.x,source_endpoints.y,x),source_center_y)*source_scale
	sparks.queue_redraw()

func _draw_receipt() -> void:
	if shown<=0.0: return
	var life := age/RECEIPT
	var flash := sin(PI*pow(life,.6))
	var flicker := .5+.5*cos(float(reveal_material.get_shader_parameter("seconds"))*3.1)
	sparks.glow(Vector2.ZERO,33.0+14*flash,Brush.GOLD,.27+.3*flash)
	sparks.star(Vector2.ZERO,10+4*flicker+11*flash,Brush.IVORY,.84,.05,1.5)
	if age>=RECEIPT: return
	for i in 19:
		var ray := Vector2.from_angle(2.4*i)
		var p := ray*(10.0+5*(i%6))*(1.0-pow(1.0-life,2.5))
		p.y-=life*6
		sparks.mote(p,1.7-life,Brush.GOLD,flash*(.65+.32*sin(i+life*5)))
