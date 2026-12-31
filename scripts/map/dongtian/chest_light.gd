extends Node2D
## The mirror glows in map pixels from the first line through the last green corner.
const Settings = preload("res://scripts/settings/game_settings.gd")
var _content: Node2D
var _anchor: Vector2
var _settings: Node
var wave_progress := 0.0
var clock := 0.0
var release := 0.0
var strength := 0.0
var air := ShaderMaterial.new()
var glow := GradientTexture2D.new()

func begin(map: Control) -> void:
	name = "MirrorBreath"
	_content = map.content
	_settings = map.get_node("/root/GameSettings")
	# Arrival can run before the player's last step has been presented.
	map.player.present(map.travel)
	_anchor = map.player.position + Vector2(-4.0 if map.player.flip_h else 4.0,-41.0)
	# Keep the small motes sharp above the defocused landscape, beneath the
	# painted memory and the text. Both the dialogue and map use one canvas.
	map.dialogue.add_child(self)
	map.dialogue.move_child(self,map.dialogue.picture.get_index())
	global_transform = _content.global_transform.translated_local(_anchor)
	Settings.watch_effect(self,"map_particles",_particles_changed)

func follow_wave(player: Node2D) -> void:
	# The dialogue is hidden for the wide shot. Preserve the same running clock.
	reparent(_content,false)
	z_index = player.z_index+1
	transform = Transform2D(0.0,_anchor)

func _particles_changed(enabled: bool) -> void:
	visible = enabled
	set_process(enabled)
	if enabled: _illuminate(maxf(clock,1.0/30.0),wave_progress)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if get_parent()!=_content:
		global_transform = _content.global_transform.translated_local(_anchor)
		_settings.request_smooth_frames()
	_illuminate(clock+minf(delta,0.075),wave_progress)

func _ready() -> void:
	var veil := ColorRect.new()
	veil.name = "WoodBreath"
	veil.position = Vector2(-160,-156)
	veil.size = Vector2(320,260)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.show_behind_parent = true
	air.shader = preload("res://scripts/map/dongtian/wood_breath.gdshader")
	veil.material = air
	add_child(veil)
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = blend
	glow.width = 128
	glow.height = 128
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5,0.5)
	glow.fill_to = Vector2(1.0,0.5)
	var curve := Gradient.new()
	curve.offsets = PackedFloat32Array([0.0,0.13,0.28,0.5,0.72,1.0])
	curve.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.88),Color(1,1,1,0.62),
			Color(1,1,1,0.27),Color(1,1,1,0.07),Color(1,1,1,0)])
	glow.gradient = curve
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func _illuminate(seconds: float, progress: float) -> void:
	clock = seconds
	release = smoothstep(0.0,0.17,progress) * (1.0-smoothstep(0.42,1.0,progress))
	strength = smoothstep(0.0,0.48,seconds) * (1.0-smoothstep(0.915,1.0,progress))
	air.set_shader_parameter("elapsed",clock)
	air.set_shader_parameter("strength",strength)
	air.set_shader_parameter("release",release)
	queue_redraw()

func soft(point: Vector2, size: Vector2, color: Color, alpha: float) -> void:
	draw_texture_rect(glow,Rect2(point-size,size*2.0),false,Color(color,strength*alpha))

func _draw() -> void:
	var breath := 0.94 + 0.085*sin(3.3*clock-0.75) + 0.025*sin(5.7*clock)
	var reach := breath + 0.23*release
	var mint := Color(0.23,1.0,0.50)
	var green := Color(0.08,0.96,0.38)
	var light := Color(0.87,1.0,0.63)
	soft(Vector2(0,3),Vector2(44,34)*reach,green,0.26*reach)
	soft(Vector2.ZERO,Vector2(18,15)*reach,mint,0.56*reach)
	soft(Vector2.ZERO,Vector2(6,5)*breath,light,0.84*breath)
	# Outward motion slows at the edge. Most sparks catch an updraft, while
	# the low current carries a few flecks of light out along the stone steps.
	for i in 53:
		var seed := float(i)*2.399963
		var period := 2.32+0.75*sin(seed*3.8)
		var age := fmod(clock/period+i*0.618034,1.0)
		var edge := age*(1.45-0.45*age)
		var fade := smoothstep(0.02,0.22,age)*(1.0-smoothstep(0.56,1.0,age))
		var side := -1.0 if i%2==0 else 1.0
		var radius := 67.0+31.0*cos(seed*2.83)
		var lateral := 1.0+0.25*release
		var x := side*(3.0+edge*radius+age*9.0*sin(6.0*age+seed))*lateral
		var drift := (29.0+16.0*cos(seed)) if i%5<2 else -(28.0+25.0*cos(seed*1.5))
		var y := edge*drift+age*9.0*sin(seed+age*7.0) - 20.0*age*age*(0.72+sin(seed*6.1))
		var pos := Vector2(x,y*lateral)
		var gate := 1.0-smoothstep(clock*66.0,clock*66.0+18.0,pos.length())
		var flicker := 0.83+0.17*sin(clock*5.2+seed)
		var k := fade*flicker*gate
		if k<0.002: continue
		var r := (1.72+0.61*sin(seed))*sqrt(k)
		var tint := light.lerp(mint,0.36+sin(seed*3.1)*0.30)
		soft(pos,Vector2.ONE*3.25*r,green,k*0.37)
		soft(pos,Vector2(r,r*1.22),tint,k*1.10)
