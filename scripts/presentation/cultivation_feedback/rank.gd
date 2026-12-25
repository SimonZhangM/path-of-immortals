extends Node2D
## Temporary label copies carry the previous appearance. The real header always
## owns the current rank, so an interrupted animation can just remove the copies.
const MASK = preload("rank.gdshader")
const Portraits = preload("res://scripts/presentation/player_portrait_frames.gd")
var t = -1.
var original
var ghost
var old_face
var old_frame
var whole = false
var previous_material
var center
var x0
var boundary
var old_radius
var radius
var lift
var pulse
var rngs = []
var light
var glows
var warm = Color("ffcd64")

func mask(node,old,axis,r):
	var m = ShaderMaterial.new()
	m.shader=MASK
	node.material=m
	m.set_shader_parameter("whole",whole)
	m.set_shader_parameter("before",old)
	m.set_shader_parameter("span",r)
	m.set_shader_parameter("axis",axis)
	m.set_shader_parameter("boundary",boundary)

var _particles := true

func setup(header: MapStatusHeader, old_text: String, old_id: String, great: bool, tex: Texture2D):
	whole=great
	light=tex
	glows=Node2D.new()
	add_child(glows)
	glows.draw.connect(aura)
	var mat = CanvasItemMaterial.new()
	mat.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	glows.material=mat
	original=header.hero_rank
	previous_material=original.material
	ghost=original.duplicate()
	ghost.text=old_text
	original.get_parent().add_child(ghost)
	var font = original.get_theme_font("font")
	var size = original.get_theme_font_size("font_size")
	var start = header.rank_container.position.x
	var left = font.get_string_size(original.text.left(-1),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var west = font.get_string_size(old_text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var east = font.get_string_size(original.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	if whole:
		old_face=header.portrait.duplicate()
		old_frame=header.portrait_frame.duplicate()
		old_face.texture=Portraits.portrait_for(old_id,header.state.gender)
		old_frame.texture=old_frame.texture.duplicate()
		old_frame.texture.atlas=load(Portraits.path_for(old_id))
		header.portrait.get_parent().add_child(old_face)
		header.portrait_frame.get_parent().add_child(old_frame)
	boundary=start+left
	x0=start+west*.5 if whole else boundary+(west-left)*.5
	center=Vector2(start+east*.5 if whole else x0,header.rank_container.get_rect().get_center().y)
	radius=east*.5 if whole else (west-left)*.5
	old_radius=west*.5 if whole else radius
	mask(ghost,true,x0,old_radius)
	mask(original,false,center.x,radius)
	var rng = RandomNumberGenerator.new()
	rng.seed=69145
	for i in 256:rngs.append(rng.randf())

func set_particles(enabled: bool) -> void:
	_particles = enabled
	glows.visible = enabled
	queue_redraw()

func animate(clock, zoom):
	ghost.material.set_shader_parameter("unit_scale",zoom)
	original.material.set_shader_parameter("unit_scale",zoom)
	t=clock
	var dissolve = smoothstep(.18 if whole else .27,.82 if whole else .72,t)
	lift=smoothstep(.62 if whole else .59,1.32 if whole else 1.01,t)
	pulse=smoothstep(.66 if whole else .72,1.31 if whole else 1.04,t)*(1.-smoothstep(1.39 if whole else 1.12,1.94 if whole else 1.56,t))
	ghost.material.set_shader_parameter("u",dissolve)
	original.material.set_shader_parameter("u",lift)
	original.material.set_shader_parameter("shine",pulse)
	if whole:
		old_frame.modulate.a=1.-smoothstep(.56,1.21,t)
		old_face.modulate.a=old_frame.modulate.a
	if _particles:
		glows.queue_redraw()
		queue_redraw()

func fog(pos,sz,c,a):
	glows.draw_texture_rect(light,Rect2(pos-sz*.5,sz),false,Color(c,a))

func aura():
	if not _particles: return
	if t<.16 or t>2.: return
	var s = smoothstep(.4,.82,t)*(1.-smoothstep(1.02,1.51,t))
	fog(center,Vector2(2.9*radius+26.,53.),warm,.28*pulse)
	fog(center,Vector2(radius*4.6,5.),warm,.32*pulse)
	var pt = center+Vector2(0,16.)
	for side in [-1,1]:
		var tail = pt+Vector2(side*(radius+5.)*lift,0)
		glows.draw_line(pt,tail,Color(warm,pulse*.69),1.2,true)
		fog(tail,Vector2(21,12),warm,pulse*.86)
		fog(center+Vector2(side*radius*lift,0),Vector2(13.,38.),warm,s*.26)
	for j in 14:
		var u = (t-.63-rngs[j+155]*.55)/.66
		if u<0. or u>1.:continue
		var pt2=pt+Vector2((rngs[j+172]-.5)*(radius*2.+14.),-u*(26.+rngs[217+j]*17.))
		fog(pt2,Vector2(8.,8.),warm,sin(PI*u)*.78)
		glows.draw_circle(pt2,.93,Color(warm,sin(PI*u)),true,-1.,true)

func _draw():
	if not _particles: return
	if t<.13 or t>1.95:return
	for i in (17 if whole else 7):
		var seed = rngs[i]
		var delay = (.19+.43*seed) if whole else (.31+.24*seed)
		var u = (t-delay)/((.70+rngs[i+40]*.31) if whole else .62)
		if u<=0. or u>=1.:continue
		var phase = rngs[i+70]*TAU
		var pos = Vector2(x0+(seed-.5)*old_radius*1.8,center.y+(rngs[i+100]-.5)*19.)
		pos+=Vector2(u*(25.+rngs[i+130]*27.)+sin(phase+u*6.)*u*21.,(56.*u*u+15.*u-2.*sin(PI*u))*(1. if whole else .65))
		var a = smoothstep(0.,.17,u)*(1.-smoothstep(.49,1.,u))
		var r = (3.5+3.8*rngs[i+90])*(1. if whole else .56)
		var axis = Vector2.from_angle(phase+u*3.3+.7*sin(phase+u*8.))*r
		var normal = axis.orthogonal()*(.18+.36*abs(sin(phase+u*7.2)))
		var c = Color("ed9029").lerp(Color("fff0a5"),rngs[i+44])
		var points = PackedVector2Array([pos-axis,pos+normal-axis*.25,pos+normal*.71+axis*.47,pos+axis,pos+axis*.19-normal*.92,pos-axis*.51-normal*.59])
		draw_colored_polygon(points,Color(c,a))
		draw_line(pos-axis*1.19,pos+axis*.74,Color("ffefa7",a*.8),.75,true)

func release():
	original.material=previous_material
	ghost.hide()
	ghost.queue_free()
	if whole:
		old_face.hide()
		old_frame.hide()
		old_face.queue_free()
		old_frame.queue_free()
	queue_free()
