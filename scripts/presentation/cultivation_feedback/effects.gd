extends Node2D
## Transient presentation only. Numbers come from the committed growth snapshot.
## No animation writes back to the player model or advances the simulation.
signal completed
const Rank = preload("rank.gd")
const SHADERS = {
	"gilt":preload("gilt.gdshader"), "wash":preload("wash.gdshader"),
	"halo":preload("halo.gdshader"), "rim":preload("rim.gdshader")
}
const CHIMES = [
	preload("res://assets/sfx-cultivation-gather.ogg"), preload("res://assets/sfx-cultivation-spiral.ogg"),
	preload("res://assets/sfx-cultivation-bloom.ogg"), preload("res://assets/sfx-cultivation-realm.ogg")
]
const SPEED = [1.15, 1.0, 0.89, 0.83]
const REALM = 3
var timeline: Tween
var map
var original_material: Material
var unit_scale := 1.0
var viewport_extent := Vector2.ZERO
var chime: AudioStreamPlayer
var text_only := false
var major := false
static var _glow_textures: Dictionary = {}

const GOLD = Color(1.,.57,.07)
const LIGHT = Color(1.,.92,.58)
const BLUE = Color(.08,.81,1.)
const AQUA = Color(.58,1.,1.)
var t = 0.
var board: bool
var p: Vector2
var foot: Vector2
var bar: Rect2
var portrait: Rect2
var title: Node2D
var behind: Node2D
var front: Node2D
var glow: Texture2D
var star: Texture2D
var emblem: Node2D
var letters: Array[Node2D] = []
var line: Node2D
var ink: ColorRect
var halo: ColorRect
var actor: ShaderMaterial
var target: MapPlayer
var additive: CanvasItemMaterial
var shade: Sprite2D
var fonts: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()
var bold = FontVariation.new()
var base: Node2D
var random: Array[float] = []
var tier: int
var old_actor: ShaderMaterial
var old_player: MapPlayer
var cutting = 0.
var height: float
var rank: Rank
var stage_from: String
var stage_to: String
var reward_text: String
var caption: String

func material_for(shader_name):
	var m = ShaderMaterial.new()
	m.shader=SHADERS[shader_name]
	return m

func quad(parent,sz,point,shader_name):
	var q = ColorRect.new()
	q.size=sz
	q.position=point-sz*.5
	q.material=material_for(shader_name)
	q.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(q)
	return q

static func glow_texture(glint: bool) -> Texture2D:
	if _glow_textures.has(glint): return _glow_textures[glint]
	var im = Image.create(128,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var v = (Vector2(x,y)-Vector2(63.5,63.5))/63.5
			var d = v.length()
			var a = exp(-d*d*6.)*.69+exp(-d*d*22.)*.31
			if glint:
				a=.33*exp(-16.*d*d)+exp(-abs(v.x*v.y)*94.)*pow(maxf(0.,1.-d),2.18)*1.52
			im.set_pixel(x,y,Color(1.,1.,1.,clampf(a,0.,1.)))
	im.generate_mipmaps()
	_glow_textures[glint] = ImageTexture.create_from_image(im)
	return _glow_textures[glint]

func prepare(host: Control, old_realm: int, from_layer: int, on_board: bool) -> void:
	map = host
	target = map.player
	var growth: Dictionary = map.loadout.growth
	var realm := int(growth.realm)
	var current := int(growth.layer)
	major = realm > old_realm
	board = on_board and not major
	# The disc has its own animation. Map tiers use the last crossed boundary.
	tier = REALM if major else (1 if board else CultivationGrowth.phase_index(current - 1))
	var old_id := CultivationGrowth.rank_id({"realm": old_realm})
	var old_name: String = map.loadout.registry.get_cultivation(old_id).name
	var new_name: String = map.loadout.registry.get_cultivation(CultivationGrowth.rank_id(growth)).name
	stage_from = old_name if old_realm == 0 else old_name + WorldCalendar.chinese_number(from_layer) + "层"
	stage_to = new_name + WorldCalendar.chinese_number(current) + "层"
	caption = "境界突破" if major else "修为精进"
	var rule: Dictionary = CultivationGrowth.rules().realms[realm]
	var reward := int(rule.get("entry_experience", 0)) if major else (current-from_layer)*int(rule.get("layer_experience", 0))
	reward_text = "历练 +%d" % reward if reward > 0 else ""
	z_index = 48 if board else 34
	_layout_effect()
	var rng = RandomNumberGenerator.new()
	rng.seed=3269
	for j in 1120: random.append(rng.randf())
	glow=glow_texture(false)
	star=glow_texture(true)
	bold.base_font=fonts
	bold.variation_embolden=.63
	additive=CanvasItemMaterial.new()
	additive.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	behind=Node2D.new()
	if board:
		add_child(behind)
	else:
		target.get_parent().add_child(behind)
		behind.set_as_top_level(true)
		behind.z_index=target.z_index-1
		actor=material_for("rim")
		original_material=target.material
		target.material=actor
	shade=Sprite2D.new()
	shade.texture=glow
	shade.position=p
	shade.scale=Vector2(4.75,4.65) if board else Vector2(7.7,6.4) if tier==3 else Vector2(6.25,5.6)
	behind.add_child(shade)
	halo=quad(behind,Vector2(640,640),foot,"halo")
	halo.material.set_shader_parameter("board",board)
	halo.material.set_shader_parameter("tier",tier)
	if major and target.presentation_level != MapPlayer._available_level(target._definition,target.presentation_gender,old_realm+1):
		old_player = MapPlayer.new()
		if old_player.configure(target._definition,target.presentation_gender,old_realm+1).is_empty():
			target.get_parent().add_child(old_player)
			old_player.position = target.position
			old_player.flip_h = target.flip_h
			old_actor = material_for("rim")
			old_player.material = old_actor
			old_actor.set_shader_parameter("part",1)
			actor.set_shader_parameter("part",2)
		else:
			old_player.free()
			old_player = null
	base=layer(behind)
	front=layer(self)
	title=Node2D.new()
	add_child(title)
	ink=quad(title,Vector2(576,184),Vector2(0,4),"wash")
	line=Node2D.new()
	title.add_child(line)
	line.draw.connect(detail)
	for i in 4:
		var piece = Node2D.new()
		piece.material=material_for("gilt")
		piece.draw.connect(write_glyph.bind(piece,i))
		title.add_child(piece)
		letters.append(piece)
	emblem=layer(title)
	if major or CultivationGrowth.phase_index(from_layer) != CultivationGrowth.phase_index(current):
		rank = Rank.new()
		add_child(rank)
		var old_text := MapStatusHeader.rank_caption(old_name,old_id,from_layer)
		rank.setup(map.status_header,old_text,old_id,major,glow)
	_watch_particles()
	animate(-0.01)

func play() -> void:
	if timeline != null: return
	preload("res://scripts/settings/game_settings.gd").ensure_audio_buses()
	timeline = create_tween().set_ignore_time_scale(true)
	if major:
		# Wait until the success screen has faded, then allow one beat to see the old form.
		chime = AudioStreamPlayer.new()
		add_child(chime)
		chime.stream = CHIMES[tier]
		chime.bus = "Effects"
		timeline.tween_interval(0.45)
		timeline.tween_callback(chime.play)
	else:
		timeline.tween_callback(map.play_layer_chime.bind(CHIMES[tier]))
	var end := 4.18 if major else 3.46
	timeline.tween_method(animate,0.0,end,end/SPEED[tier])
	timeline.tween_callback(release)

func _layout_effect() -> void:
	unit_scale = maxf(map.size.x/1920.0,0.001)
	scale = Vector2.ONE*unit_scale
	viewport_extent = map.size/unit_scale
	var header: MapStatusHeader = map.status_header
	var dialog = map.cultivation_progress_dialog
	if board:
		p = dialog.technique_slot.get_global_rect().get_center()/unit_scale
		foot = p
	else:
		var pose: Transform2D = target.get_global_transform()
		foot = pose.origin/unit_scale
		p = pose*target.offset/unit_scale
		height = (foot.y-p.y)*2.0
	portrait = header.portrait.get_global_rect()
	portrait.position /= unit_scale
	portrait.size /= unit_scale
	bar = (dialog.cultivation_bar if board else header.bars.cultivation).get_global_rect()
	bar.position /= unit_scale
	bar.size /= unit_scale
	if behind != null:
		if not board: behind.global_transform = global_transform
		shade.position = p
		halo.position = foot - halo.size*0.5

func _update_surface() -> void:
	# Closing the training page should leave the result readable without replaying it.
	if board and not map.cultivation_progress_dialog.visible:
		text_only = true
		behind.hide()
		front.hide()
	visible = not (map.is_inventory_open() or map.is_system_menu_open() or map.is_save_browser_open()
		or map.is_character_open() or map.is_companion_open() or map.is_technique_open() or map.is_world_map_open() or map.is_task_open())
	if not board: behind.visible = visible
	_layout_effect()
	if text_only: p = Vector2(viewport_extent.x*0.5,viewport_extent.y*0.5)

var particles_enabled := true

func _watch_particles() -> void:
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _sync_particles)

func _sync_particles(enabled: bool) -> void:
	if is_queued_for_deletion(): return
	particles_enabled = enabled
	base.visible = enabled and not text_only
	front.visible = enabled and not text_only
	emblem.visible = enabled
	if halo != null: halo.visible = enabled
	if rank != null: rank.set_particles(enabled)

func layer(host):
	var n = Node2D.new()
	host.add_child(n)
	n.material=additive
	n.draw.connect(draw_effect.bind(n))
	return n

func release():
	if is_queued_for_deletion(): return
	if timeline and timeline.is_valid(): timeline.kill()
	if rank: rank.release()
	if actor and target.material==actor: target.material=original_material
	if is_instance_valid(old_player):
		old_player.hide()
		old_player.queue_free()
	if not board:
		behind.hide()
		behind.queue_free()
	hide()
	queue_free()
	completed.emit()

func envelope(a,b,c,d):
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func animate(clock):
	_update_surface()
	t=clock
	var rise = envelope(.02,.34,1.82,3.06)
	var flash = envelope(.48,.73,.76,1.08)
	shade.modulate=Color(.005,.045,.081,rise*[.46,.47,.58,.78][tier])
	halo.material.set_shader_parameter("t",t)
	if actor:
		actor.set_shader_parameter("unit_scale",unit_scale)
		actor.set_shader_parameter("pulse",envelope(.02,.43,1.16,2.22)*.61+.89*flash)
		actor.set_shader_parameter("gold",smoothstep(.46,.75,t))
	if rank: rank.animate(t,unit_scale)
	if major: cutting=foot.y+26.-(height+52.)*smoothstep(.34,1.46,t)
	if old_actor:
		old_actor.set_shader_parameter("unit_scale",unit_scale)
		old_actor.set_shader_parameter("cut",cutting)
		old_actor.set_shader_parameter("pulse",rise*.46)
		old_actor.set_shader_parameter("gold",smoothstep(.13,.71,t))
		actor.set_shader_parameter("cut",cutting)
		actor.set_shader_parameter("pulse",envelope(.39,.7,1.45,2.51)*.55)
	if major: t-=.46
	var fade = envelope(.66,.93,2.79,3.41)
	title.position=p+Vector2(0,-220. if board else -205.)+Vector2(0,14.*(1.-smoothstep(.64,1.01,t))-16.*smoothstep(2.55,3.46,t))
	if not board and p.y<341.0: title.position.y+=350.
	title.position.x=clampf(title.position.x,290.,viewport_extent.x-290.)
	title.position.y=clampf(title.position.y,218.,maxf(218.,viewport_extent.y-98.))
	title.position=title.position.round()
	title.modulate.a=fade
	title.visible=fade>.001
	ink.material.set_shader_parameter("phase",-0.1+1.29*smoothstep(.61,1.08,t))
	line.modulate.a=smoothstep(.91,1.23,t)
	for i in 4:
		var item = letters[i]
		var a = smoothstep(.72+.064*i,1.+.064*i,t)
		item.position=Vector2((i-1.5)*62.,-14.+(1.-a)*12.)
		item.scale=Vector2.ONE*(1.+.26*(1.-a))
		item.modulate.a=a
		item.material.set_shader_parameter("unit_scale",unit_scale)
		item.material.set_shader_parameter("mid",title.position.y+item.position.y)
		item.material.set_shader_parameter("axis",title.position.x)
		item.material.set_shader_parameter("clock",t-1.22)
	t=clock
	if particles_enabled:
		for node in [base,front,emblem]: node.queue_redraw()

func write_glyph(node,i):
	var ch = caption[i]
	var anchor = Vector2(-28,18)
	node.draw_string_outline(bold,anchor+Vector2(0,2),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,56,6,Color("070e19"))
	node.draw_string_outline(bold,anchor,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,56,2,Color("915407"))
	node.draw_string(bold,anchor,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,56,Color.WHITE)

func mark(node,pos,s,c):
	node.draw_colored_polygon(PackedVector2Array([pos+Vector2(-s,0),pos+Vector2(0,-s*.65),pos+Vector2(s,0),pos+Vector2(0,s*.65)]),c)

func detail():
	var bright = Color("ffe8a7")
	var brass = Color("e9b458")
	var bottom = Vector2(0,43)
	for text in [[stage_from,-80-23*stage_from.length(),Color("f0e9d0")],[stage_to,-30,bright],[reward_text,95,brass]]:
		if text[0].is_empty(): continue
		line.draw_string_outline(bold,bottom+Vector2(text[1],0),text[0],HORIZONTAL_ALIGNMENT_LEFT,-1,23,3,Color("06161c"))
		line.draw_string(bold,bottom+Vector2(text[1],0),text[0],HORIZONTAL_ALIGNMENT_LEFT,-1,23,text[2])
	if not reward_text.is_empty(): line.draw_line(Vector2(80,24),Vector2(80,47),Color("ab8948"),1.1,true)
	line.draw_line(Vector2(-74,35),Vector2(-42,35),brass,1.4,true)
	line.draw_polyline(PackedVector2Array([Vector2(-51,30),Vector2(-42,35),Vector2(-51,40)]),bright,1.7,true)
	for side in [-1.,1.]:
		var off = Vector2(133*side,-12)
		mark(line,off,6.,bright)
		for row in [1,3,4,4][tier]:
			var points = PackedVector2Array()
			var colors = PackedColorArray()
			for k in 48:
				var f = k/47.
				var u = 5.+f*([67.,93.,107.,115.][tier]-row*12.)
				var v = -3.*row+(8.+row*3.)*sin(f*TAU-.5*row)*f
				points.append(off+Vector2(u*side,v))
				colors.append(Color(brass,(1.-f*f)*(.88-.17*row)))
			line.draw_polyline_colors(points,colors,1.4,true)
		for which in [1,2,3,3][tier]:
			var pts = PackedVector2Array()
			for k in 46:
				var f = k/45.
				var angle = 1.42-TAU*f*1.18
				var r = (10.-which*3.)*(1.-f*.83)
				pts.append(off+Vector2((39.+which*21.+cos(angle)*r)*side,-9.+which*3.+sin(angle)*r))
			line.draw_polyline(pts,Color(brass,.86),1.4,true)

func bloom(n,x,sz,c,a):
	if a<=.001:return
	n.draw_texture_rect(glow,Rect2(x-sz*.5,sz),false,Color(c,a))

func glint(n,x,r,c,a):
	if a<=.001:return
	bloom(n,x,Vector2.ONE*r*1.7,c,a*.4)
	n.draw_texture_rect(star,Rect2(x-Vector2(r*.77,r),Vector2(1.54*r,2.*r)),false,Color(c,a))
	n.draw_circle(x,minf(2.,r*.13),Color(LIGHT,a),true,-1.,true)

func fleck(n,pos,c,a,r,phi,shimmer):
	if a<=.009:return
	bloom(n,pos,Vector2.ONE*(r*8.+3.),c,a*.67)
	if shimmer:glint(n,pos,r*5.8,c,a)
	else:
		var unit = Vector2.from_angle(phi)*r
		n.draw_line(pos-unit,pos+unit,Color(c.lerp(Color.WHITE,.35),a),r*.63,true)
		n.draw_circle(pos,r*.54,Color(c.lerp(Color.WHITE,.5),a),true,-1.,true)

func ribbon(n,ps,c,strength,breadth):
	if ps.size()<2 or strength<.006:return
	for w in [5.,2.15,.47]:
		var cs = PackedColorArray()
		for j in ps.size():
			var f = j/float(ps.size()-1)
			var amp = pow(maxf(.0,sin(f*PI)),1.13)*strength
			if n==front and not board:amp*=smoothstep(17.,38.,ps[j].distance_to(p+Vector2(0,-26)))
			var a = (.079 if w>3. else (.15 if w>1. else .58))
			cs.append(Color(c.lerp(Color.WHITE,.32 if w<1. else 0.),a*amp))
		n.draw_polyline_colors(ps,cs,breadth*w,true)

func draw_effect(node):
	if t<0. or t>3.92:return
	if node==emblem:
		var pulse = envelope(1.55,1.86,2.61,3.26) if tier==3 else envelope(1.05,1.37,2.15,2.8)
		for side in [-1.,1.]:
			glint(node,Vector2(side*133,-12),12.,LIGHT,pulse*.76)
		for j in 19:
			var u = (t-(1.23 if tier==3 else .77)-.75*random[j])/1.46
			if u<0. or u>1.:continue
			var pt = Vector2((1 if j%2 else -1)*(147.+random[j+42]*58.+28.*u),4.-random[j+80]*22.-u*47.)
			fleck(node,pt,GOLD,sin(PI*u)*.87,1.2+random[405+j],-1.37,j%5==0)
		return
	if node==front:
		accents(node)
		if board:disc(node)
		elif tier==1:spiral(node)
		if tier==3:change(node)
	if tier>=2 and node==base:corona(node)
	if not board:inflow(node)
	if node==front or not board:ascending(node)

func accents(n):
	var u = smoothstep(.69,1.48,t)
	var amp = envelope(.65,.78,1.19,1.52)
	if amp>0.:
		var pos = bar.position+bar.size*Vector2(u,.5)
		bloom(n,pos,Vector2(115,34),GOLD,amp*.94)
		bloom(n,pos,Vector2(68,9),LIGHT,amp)
		glint(n,pos,15.,LIGHT,amp*.86)
		bloom(n,bar.get_center(),bar.size*Vector2(1.72,1.92),GOLD,amp*.31)
		for j in 30:
			var f = u-random[500+j]*.29
			if f<0.:continue
			fleck(n,bar.position+bar.size*Vector2(f,.54)+Vector2(0,(random[590+j]-.55)*29.),GOLD,amp*.77,1.+random[j+550],-.8,false)
	if board:return
	var a = envelope(.47,.88,1.19,1.87)
	if a<.001:return
	var center = portrait.get_center()
	for j in 2:
		var phase = (smoothstep(.46,1.83,t)*TAU*.92+PI*j)-1.9
		for k in 42:
			var f = k/42.
			var pt = center+Vector2.from_angle(phase-f*2.88)*53.
			bloom(n,pt,Vector2(15,15),GOLD,a*.32*(1.-f))
			if k==0:glint(n,pt,15.,LIGHT,a)

func inflow(n):
	var amp = envelope(.0,.20,.58,.91)
	if amp<.001:return
	for j in 5:
		var pts = PackedVector2Array()
		for k in 43:
			var f = k/42.
			var q = (t-.09*j*.32)*1.24-.6*f
			if q<0. or q>1.:continue
			var a = j*TAU/5.+q*2.41
			var rad = (1.-q)*171.+13.
			pts.append(p+Vector2(cos(a)*rad,sin(a)*rad*.48+24.*(1.-q)))
		if n==base:ribbon(n,pts,BLUE,amp*.94,3.7)
	for i in [54,90,96,90][tier]:
		var q = (t-random[80+i]*.31)/(.36+random[i]*.39)
		if q<0. or q>=1.:continue
		var a = i*2.4+q*1.63
		if n==front and sin(a)<.4:continue
		var rad = (1.-q)*lerpf(107.,210.,random[i+230])+10.
		var pt = p+Vector2(cos(a)*rad,sin(a)*.56*rad+(random[i+180]-.38)*64.)
		if n==front and abs(pt.x-p.x)<29.:continue
		fleck(n,pt,BLUE.lerp(AQUA,random[i]),amp*sin(q*PI),1.+random[750+i]*2.55,a-1.,i%7==0)

func disc(n):
	var gather = envelope(.02,.28,.64,.97)
	var strike = envelope(.47,.71,.76,1.15)
	for j in 4:
		var origin = p+[Vector2(-164,0),Vector2(0.,-104.),Vector2(169.,0),Vector2(0,110.)][j]
		var hue = [Color(.18,1.,.55),BLUE,GOLD,Color(.63,.32,1.)][j]
		var q = clampf((t-j*.043)/.556,0.,1.)
		var a = sin(q*PI)
		bloom(n,origin,Vector2(153,99),hue,(a*.55+.16*gather))
		glint(n,origin,17.,LIGHT,a)
		for k in 2:
			var pts = PackedVector2Array()
			for i in 32:
				var f = i/31.
				var u = clampf(q*1.60-f*.79,0.,1.)
				var pt = origin.lerp(p,u)+Vector2.from_angle((origin-p).angle()+PI*.5)*sin(PI*u)*(17. if k==0 else -12.)
				pts.append(pt)
			ribbon(n,pts,hue.lerp(LIGHT,.25),a,3.1)
			glint(n,pts[0],19.,hue,a)
		for k in 18:
			var i = j*18+k
			var f = clampf((t-.22*random[i]-.035*j)/.53,0.,1.)
			var pt = origin.lerp(p,f)+Vector2.from_angle(i*2.41+f*3.1)*random[i+164]*34.*(1.-f)
			fleck(n,pt,hue.lerp(AQUA,.31),sin(PI*f),random[i+40]*1.8+1.,(origin-p).angle(),k%5==0)
	bloom(n,p,Vector2(210,146),GOLD,.65*strike)
	glint(n,p,64.,LIGHT,.88*strike)
	for j in 2:
		var a = j*PI+t*4.1
		var pos = p+Vector2(cos(a),sin(a)*.65)*54.
		glint(n,pos,17.,LIGHT,envelope(.36,.74,1.05,2.14))

func spiral(n):
	for j in 2:
		var u = (t-.56-j*.14)/1.7
		if u<0. or u>1.0:continue
		var pts = PackedVector2Array()
		for i in 68:
			var f = i/67.
			var v = clampf(u*1.49-.56*f,.0,1.)
			var a = 8.4*v+PI*j
			var r = 67.+sin(PI*v)*25.-12.*v
			pts.append(foot+Vector2(cos(a)*r,sin(a)*r*.32-176.*v))
		ribbon(n,pts,GOLD if j==0 else Color(.31,.82,.94),.71*sin(PI*u),3.1)
		glint(n,pts[0],14.,LIGHT,sin(PI*u))

func ascending(n):
	for i in (155 if board else [64,126,115,96][tier]):
		var u = (t-.56-pow(random[i+22],2.)*.95)/(.68+1.29*random[i+470])
		if u<0. or u>=1.:continue
		var a = i*2.4+.81*u+random[i+80]*.57
		var r = lerpf(18.,138. if board else [70.,84.,122.,132.][tier],random[i+245])+u*40.
		var offset = Vector2(r*cos(a)+8.*sin(6.*u+i),sin(a)*r*(.51 if board else .32))
		var h = (64.+random[i+660]*(134. if board else 189.))*(1.29*u-.29*u*u)
		var pos = foot+offset+Vector2(0,-h)
		if not board:
			if (sin(a)<.19 or (abs(pos.x-p.x)<26. and pos.y<p.y+15.))!=(n==base):continue
		var amp = pow(sin(PI*u),.64)*(.64+.36*pow(sin(t*6.+i*31.),2.))*envelope(.45,.77,2.46,3.14)
		if pos.y<title.position.y+70.:amp*=.26
		var c = GOLD.lerp(LIGHT,random[i+720]*.83)
		if tier==0 and i%2==0:c=AQUA
		if tier==3:amp*=.71
		if i%6==0:c=AQUA
		fleck(n,pos,c,amp,1.32+random[i+900]*1.82,-1.55+sin(i+u*4.)*.52,i%7==0)

func change(n):
	var pt = Vector2(foot.x,cutting)
	var a = envelope(.43,.62,.89,1.26)
	bloom(n,pt,Vector2(117,34),GOLD,a*.23)
	bloom(n,pt,Vector2(114,4),LIGHT,a*.54)
	for side in [-1,1]:
		var z = pt+Vector2(side*(32.+sin(11.*t)*6.),0.)
		glint(n,z,21.,LIGHT,a)
		for j in 14:
			var r = random[392+side*20+j]
			var v = fmod(r*11.+t*2.6,1.)
			var pos = z+Vector2(side*(v*19.+8.*r),v*22.-11*r)
			fleck(n,pos,LIGHT,a*sin(PI*v),1.4,1.6,j%6==0)

func corona(n):
	var u = smoothstep(.68,1.44 if tier==3 else 1.27,t)
	var a = envelope(.74,1.42 if tier==3 else 1.19,1.72,2.72)
	var great = tier==3
	if a<.003:return
	var count = 12 if great else 10
	var rad = lerpf(28.,180. if great else 157.,u)
	for j in count:
		var theta = TAU*j/count-(t-.68)*.23
		var ray = Vector2.from_angle(theta)
		var lat = ray.orthogonal()
		var apex = foot+ray*Vector2(1.,.29)*rad*1.12
		glint(n,apex,16. if great else 11.,LIGHT,a*.85)
		for side in [-1,1]:
			var sweep = PackedVector2Array()
			for k in 60:
				var f = k/59.
				var angle = -1.36+TAU*1.17*f
				var r = (1.-f*.78)*rad*.104
				var dx = rad*1.245+r*sin(angle)
				var dy = rad*.119+r*cos(angle)
				sweep.append(foot+(ray*dx+lat*side*dy)*Vector2(1.,.29))
			ribbon(n,sweep,GOLD.lerp(LIGHT,.5),a*.92,3.42)
	for i in (69 if great else 52):
		var v = (t-.60-random[224+i]*.30)/(1.05+random[359+i]*.72)
		if v<0. or v>1.:continue
		var ang = i*2.4+.43*v
		var pos = foot+Vector2(cos(ang),sin(ang)*.34)*(60.+random[152+i]*160.)*(1.-pow(1.-v,4.))
		pos.y-=(15.+random[i+418]*169.)*v
		fleck(n,pos,LIGHT if i%4 else AQUA,sin(PI*v),1.37+1.6*random[439+i],ang+1.2,i%5==0)
	if not great:return
	var q = envelope(.98,1.63,1.9,2.97)
	for side in [-1,1]:
		for j in 4:
			for bend in [-1.,1.]:
				var petal = PackedVector2Array()
				for k in 55:
					var f = k/54.
					var w = f*(188.-39.*j)+bend*sin(f*PI)*(11.+j*2.)
					var h = f*(58.+j*40.)-sin(f*PI)*25.-bend*sin(f*PI)*20.
					petal.append(foot+Vector2(w*side,-h)*(.52+.58*u))
				ribbon(n,petal,LIGHT if j%2==0 else AQUA,q*.83,3.5)
				if bend==1.:glint(n,petal[54],16.,LIGHT,q)
