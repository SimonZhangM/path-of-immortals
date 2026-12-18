extends "res://scripts/presentation/cultivation_feedback/effects.gd"
## A single feedback layer on the inventory / techniques design canvas.
## The caller only starts this after successful ledger publication.
enum Kind { BOOK, SPELL, BRANCH }
var cover:Vector2
var tab:Vector2
var small_icon:Vector2
var origin_ring:Vector2
var marker_at:Vector2
var label_at:Vector2
var detail_icon:Control
var scroll:ScrollContainer
var marker:Control
var radius:float
var icon_radius:float
var held_rank:int
var held_book:String
var target_visible := true
var guard:Control
const SPAN=[2.5,1.5,1.0]
const HIT=[.61,.445,.285]
var kind:int
var storm:bool
var accent:Color
var pale:Color
var leaf:Sprite2D
var size_factor:float
var focus_time:float
var subtitle:String
var duration:float
var glyphs:String
const SCHOOLS={
	"metal":["ffae32","fff3b6","庚金锋锐剑玄罡"],
	"wood":["4bd447","c9ff87","万木生青藤灵芽"],
	"water":["149aff","78efff","寒水凝冰霜月清"],
	"fire":["ff420b","ffac4a","赤阳焰炎真火灼"],
	"earth":["e17e2f","ffd184","撼岳岩罡重地山"],
	"wind":["19d6bf","adfff0","青冥风羽流云空"],
	"thunder":["9e51ff","e7bdff","雷霆镇罡御玄霄"]
}
var element:String
var water_or_thunder:bool
static func center(host:Control,control:Control) -> Vector2:
	return host.get_global_transform().affine_inverse()*control.get_global_rect().get_center()

static func stop_on(host:Control) -> void:
	var old=host.get_node_or_null("InsightFeedback")
	if old!=null:
		old.hide()
		host.remove_child(old)
		old.queue_free()

func begin(host:Control,book_data:Dictionary,index:int,text:String,art:Texture2D=null) -> void:
	held_book=book_data.id
	name="InsightFeedback"
	z_index=9
	stop_on(host)
	host.add_child(self)
	setup(index,book_data.element,text,art)
	preload("res://scripts/settings/game_settings.gd").ensure_audio_buses()
	chime=AudioStreamPlayer.new()
	add_child(chime)
	chime.bus="Effects"
	var path="res://assets/sfx-insight-%s-%s.ogg" % [element,["book","spell","branch"][kind]]
	chime.stream=load(path)
	chime.play()
	timeline=create_tween().set_ignore_time_scale(true)
	timeline.tween_method(_step,0.,duration,duration)
	timeline.tween_interval(maxf(0.,chime.stream.get_length()-duration))
	timeline.tween_callback(queue_free)
	_step(0.)

func admitted(bag:Control,book_data:Dictionary,source:Vector2) -> void:
	var books=JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/technique_overviews.json"))
	if not books.has(book_data.id) or not SCHOOLS.has(book_data.element):
		queue_free()
		return
	cover=source
	tab=center(bag.stage,bag._collections.cultivation)
	var box=bag.stage.get_global_transform().affine_inverse()*bag.grid.get_parent().get_global_rect()
	p=Vector2(box.get_center().x,677.)
	if bag.grid.get_child_count()>bag.grid.columns or cover.y>510.:
		p=Vector2(683.,565.)
	label_at=p+Vector2(0,225)
	begin(bag.stage,book_data,Kind.BOOK,"《%s》" % book_data.name,load(books[book_data.id].book))

func learned(screen:Control,rank:int,card:Control) -> void:
	guard=screen
	held_rank=rank
	var book_data:Dictionary=screen.practice_view.library.books[screen.selected_book_id]
	if not SCHOOLS.has(book_data.element):
		queue_free()
		return
	var host:Control=screen.stage
	var branch=card!=null
	var detail=screen.enhancement_detail if branch else screen.spell_detail
	var option=detail.cards.find(card) if branch else -1
	var icon=screen.progress_art.icon_at(rank,option)
	if not is_instance_valid(icon):
		queue_free()
		return
	small_icon=center(host,icon)
	icon_radius=icon.get_global_rect().size.x/host.get_global_transform().get_scale().x*.56
	origin_ring=center(host,screen.progress_art.rank_selection.rank_buttons[rank-1])
	detail_icon=card.icon if branch else detail.spell_icon
	if branch:
		marker=card.marker
		scroll=detail.options_scroll
		scroll.scroll_vertical=roundi(card.position.y)
	var text=card.record.name if branch else detail.labels.SpellName.text
	begin(host,book_data,Kind.BRANCH if branch else Kind.SPELL,text)
	if branch and not detail.has_prerequisite:caption="功法强化"

func _step(now:float) -> void:
	var host:Control=get_parent()
	if not host.is_visible_in_tree():
		queue_free()
		return
	if kind!=Kind.BOOK:
		if guard.selected_book_id!=held_book or guard.progress_art.rank_selection.selected_rank!=held_rank or not is_instance_valid(detail_icon) or not detail_icon.is_visible_in_tree():
			hide()
			queue_free()
			return
		p=center(host,detail_icon)
		radius=detail_icon.get_global_rect().size.x/host.get_global_transform().get_scale().x*.5+(6. if kind==Kind.BRANCH else 9.)
		if scroll:
			marker_at=center(host,marker)
			# During a scroll the panel can briefly clip the card. Keep the
			# tree and title active, never draw on another branch or the footer.
			target_visible=scroll.get_global_rect().has_point(detail_icon.get_global_rect().get_center())
		var x=center(host,guard.right_panel).x
		label_at=Vector2(x-399.,clampf(p.y-37.,495.,612.)) if scroll else Vector2(x-426.,560.)
	unit_scale=host.get_global_transform().get_scale().x
	tick(now)

func setup(index,school,text,art=null):
	kind=index
	element=school
	storm=element=="thunder"
	water_or_thunder=storm or element=="water"
	subtitle=text
	tier=2-kind
	board=true
	duration=SPAN[kind]
	focus_time=HIT[kind]
	var style=SCHOOLS[element]
	accent=Color(style[0])
	pale=Color(style[1])
	glyphs=style[2]
	caption=["功法入门","心有所悟","法术强化"][kind]
	var rng=RandomNumberGenerator.new()
	rng.seed=2703
	for j in 1120: random.append(rng.randf())
	glow=glow_texture(false)
	star=glow_texture(true)
	fonts.font_names=PackedStringArray(["KaiTi","楷体","serif"])
	bold.base_font=fonts
	bold.variation_embolden=.63
	additive=CanvasItemMaterial.new()
	additive.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	shade=Sprite2D.new()
	shade.texture=glow
	shade.scale=Vector2(10,8) if kind==0 else Vector2(8,4)
	add_child(shade)
	base=layer(self)
	if kind==0:
		leaf=Sprite2D.new()
		var visible_box=preload("res://scripts/map/map_texture_metrics.gd").inspect(art).visible_rect
		leaf.texture=art
		leaf.region_enabled=true
		leaf.region_rect=visible_box
		leaf.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		size_factor=237./maxf(visible_box.size.x,visible_box.size.y)
		leaf.material=ShaderMaterial.new()
		leaf.material.shader=preload("book.gdshader")
		leaf.material.set_shader_parameter("tint",Vector3(pale.r,pale.g,pale.b))
		add_child(leaf)
	front=layer(self)
	title=Node2D.new()
	add_child(title)
	title.scale=Vector2.ONE*[1.,.87,.73][kind]
	ink=quad(title,Vector2(576,184),Vector2(0,4),"wash")
	line=Node2D.new()
	title.add_child(line)
	line.draw.connect(detail)
	for i in 4:
		var piece=Node2D.new()
		piece.material=material_for("gilt")
		piece.draw.connect(write_glyph.bind(piece,i))
		title.add_child(piece)
		letters.append(piece)
	emblem=layer(title)

func tick(now):
	t=now
	visible=t>=0 and t<duration
	if not visible:return
	var enter=smoothstep(0.,focus_time,t)
	var remain=1.-smoothstep(duration*.78,duration,t)
	shade.position=p if kind==Kind.BOOK else label_at
	shade.modulate=Color(Color("04081b"),enter*remain*.78)
	if leaf:
		var a=smoothstep(.13,.68,t)
		leaf.position=cover.lerp(p,a)+Vector2(-72.*sin(PI*a),sin(PI*a)*18.-8.*sin((t-.6)*2.5)+12.*(1.-remain))
		leaf.scale=Vector2.ONE*size_factor*(.24+.76*a+.065*sin(PI*smoothstep(.36,.98,t)))
		leaf.rotation=-.11*(1.-a)
		leaf.modulate.a=envelope(.13,.395,1.79,2.21)
		leaf.material.set_shader_parameter("center",get_global_transform()*p)
		leaf.material.set_shader_parameter("unit_scale",unit_scale)
		leaf.material.set_shader_parameter("sweep",lerpf(-200,200,smoothstep(.56,1.42,t)))
	var start=focus_time*[.72,.64,.56][kind]
	var appear=smoothstep(start,focus_time*1.38,t)
	title.position=label_at+Vector2(0,14.*(1.-appear)-8.*(1.-remain))
	title.modulate.a=appear*remain
	ink.material.set_shader_parameter("phase",-.08+1.3*appear)
	line.modulate.a=smoothstep(.35,1.,appear)
	for i in 4:
		var piece=letters[i]
		var a=smoothstep(start+.074*i*focus_time,focus_time*(1.22+.083*i),t)
		piece.position=Vector2((i-1.5)*62.,-14.+(1.-a)*12.)
		piece.scale=Vector2.ONE*(1.+.24*(1.-a))
		piece.modulate.a=a
		piece.material.set_shader_parameter("unit_scale",unit_scale)
		piece.material.set_shader_parameter("mid",title.position.y+piece.position.y*title.scale.y)
		piece.material.set_shader_parameter("axis",title.position.x)
		piece.material.set_shader_parameter("clock",smoothstep(focus_time*1.38,duration*.8,t)*.91)
	for n in [base,front,emblem]:n.queue_redraw()

func detail():
	for side in [-1.,1.]:
		var start=Vector2(side*133.,-11)
		mark(line,start,5.5,LIGHT)
		for j in 3:
			var wave=PackedVector2Array()
			var colors=PackedColorArray()
			for i in 57:
				var u=i/56.
				wave.append(start+Vector2(side*(6.+u*(90.-j*9.)),(8.+2.*j)*sin(u*TAU-.36*j)*u-j*3.))
				colors.append(Color(Color("efb65d"),.9*(1.-u*u)))
			line.draw_polyline_colors(wave,colors,1.4,true)
		for j in 2:
			var curl=PackedVector2Array()
			for k in 42:
				var u=k/41.
				curl.append(start+Vector2(side*(40.+j*22.+cos(1.45-u*TAU*1.22)*8.*(1.-u*.85)),-9.+sin(1.45-u*TAU*1.22)*8.*(1.-u*.85)))
			line.draw_polyline(curl,Color("e7b15d"),1.35,true)
	var s=30 if kind else 27
	var x=bold.get_string_size(subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x*.5
	var pos=Vector2(-x,46)
	line.draw_string_outline(bold,pos,subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,s,4,Color("071523"))
	line.draw_string(bold,pos,subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,s,Color("fff0c6"))
	for side in [-1.,1.]:
		var v=Vector2((x+16.)*side,36)
		mark(line,v,4.,pale)
		line.draw_line(v+Vector2(side*7.,0),v+Vector2(side*34.,0),Color("d4ad66"),1.,true)

func pulse(n,v,r,a):
	bloom(n,v,Vector2.ONE*r*2.5,accent,a*.42)
	bloom(n,v,Vector2(r*2.7,r*.13),pale,a*.68)
	glint(n,v,r*.53,pale,a)

func bolt(n,start,end,bend,width,a,seed,branch=true):
	if a<.01:return
	var ps=PackedVector2Array()
	var vec=end-start
	var perp=vec.orthogonal().normalized()
	for i in 19:
		var u=i/18.
		var jitter=(random[(seed+i)%1100]-.5)*.19+(random[(seed+72+i/4)%1100]-.5)*.21
		ps.append(start+vec*u+perp*sin(u*PI)*(bend+jitter*vec.length()+3.*sin(t*29.+i)))
	for w in [8.,3.1,1.28,.55]:
		var c=accent if w>2 else (pale if w>1 else Color.WHITE)
		n.draw_polyline(ps,Color(c,a*(.074 if w>4 else .26 if w>2 else .82)),w*width,true)
	if branch:
		for j in [6,11]:
			var b=ps[j]+vec*.26+perp*(.24 if j==6 else -.21)*vec.length()
			bolt(n,ps[j],b,bend*.21,width*.55,a*.76,seed*3+j,false)
			fleck(n,b,pale,a*.76,1.45,vec.angle(),false)

func pearl(n,v,r,a):
	bloom(n,v,Vector2.ONE*9.*r,accent,a*.55)
	n.draw_circle(v,r,Color(accent,a*.4),true,-1,true)
	n.draw_arc(v,r,-.5,3.,12,Color(pale,a),.83,true)
	n.draw_circle(v-Vector2(.23,.45)*r,.35*r,Color(Color.WHITE,a),true,-1,true)

func current(n,center,radius,flat,phase,arc,a,width,wave=.044):
	if a<.005:return
	var ps=PackedVector2Array()
	for i in 47:
		var f=i/46.
		var u=phase+f*arc
		var dist=radius*(1.+wave*sin(3.*u+t*4.))
		ps.append(center+Vector2(cos(u),sin(u)*flat)*dist)
	ribbon(n,ps,accent,a*1.33,width*1.58)
	ribbon(n,ps,pale,a*1.87,width*.43)
	pearl(n,ps[39],width*.68,a*.91)

# The same 72 cells for all schools. Only the independent light strand ripples.
static func ring_width(r):
	return maxf(4.0,r*.052)

func sigil(n,center,r,a,turn):
	if a<.01:return
	var outer=r+ring_width(r)
	var middle=(r+outer)*.5
	for radius in [r,outer]:
		n.draw_arc(center,radius,0.,TAU,289,Color(pale,a*.72),1.,true)
	for i in 72:
		var phi=turn+TAU*i/72.
		var ray=Vector2.from_angle(phi)
		var major_tick=i%9==0
		n.draw_line(center+ray*r,center+ray*outer,Color(LIGHT if major_tick else pale,a*(.9 if major_tick else .67)),1.35 if major_tick else .86,true)
		if major_tick:
			n.draw_arc(center,middle,phi-.032,phi+.032,6,Color(LIGHT,a*.83),outer-r-.85,true)
			if i%18==0:glint(n,center+ray*middle,r*.085,pale,a*.83)

func book(n):
	var arrival=smoothstep(.17,.74,t)
	var a=envelope(.29,.68,1.7,2.21)
	var c=p+Vector2(0,12.*(1.-arrival))
	if n==base:
		var src=envelope(.0,.125,.41,.84)
		pulse(n,cover,72.,src*.84)
		for i in 2:
			current(n,cover,23.+i*15.+12.*smoothstep(0.,.64,t),1.,t*7.+PI*i,4.,src,2.4)
		var r=(148. if water_or_thunder else 134.)*(.33+.67*arrival)
		bloom(n,c,Vector2(658,556),accent,a*.7)
		for j in (3 if water_or_thunder else 0):
			var u=(t-.395-j*.32)/1.04
			if u>0. and u<1.:
				var rad=(1.-pow(1.-u,2.))*256.
				var v=c+Vector2(0,106)
				if not storm:
					current(n,v,rad*.8,.23,t*2.4+j*1.9,3.,sin(PI*u)*a*.65,1.7)
				current(n,v,rad,.162,-t*2.+j*2.,4.7,sin(PI*u)*a,2.4)
		if not water_or_thunder:element_motion(n,c,r,a,arrival)
		for i in (7 if water_or_thunder else 0):
			var angle=i*TAU/7.+t*.33
			var out=c+Vector2.from_angle(angle)*r
			if storm:
				var f=fposmod(t*2.3+i*.391,1.)
				var tip=out+Vector2.from_angle(angle+.31)*(34.+i%4*14.)*Vector2(1.,.51)
				bolt(n,c.lerp(out,.51),tip,33.,1.52,a*sin(PI*f),i*89+int((t*2.3+i*.391))*179)
				glint(n,tip,13.,pale,a*sin(PI*f))
			elif i<4:
				current(n,c,r+ring_width(r)+13.+i*6.,1.,t*2.92+i*1.57,2.21,a,4.2-i*.42,.023)
		sigil(n,c,r,a*.95,t*(.27 if storm else -.36))
		for j in 12:
			var u=(t-.39-j*.094)/.84
			if u<=0. or u>=1.:continue
			var v=c+Vector2((1. if j%2 else -1.)*(185.+104.*u+18.*sin(j)),98.-187.*u+18.*sin(j*1.3))
			n.draw_string(fonts,v,glyphs[j%7],HORIZONTAL_ALIGNMENT_CENTER,24,17+j%6,Color(LIGHT,sin(PI*u)*a*.78))
	else:
		for j in (115 if water_or_thunder else 52):
			var f=(t-.31-random[190+j]*1.19)/.89
			if f<=0. or f>=1.:continue
			var phi=random[j]*TAU+f*(.26 if storm else .95)
			var vec=Vector2.from_angle(phi)*Vector2(1.,.71)
			var v=c+vec*(83.+f*(90.+114.*random[502+j]))
			var alpha=sin(f*PI)*a
			if element=="water" and j%4==0:pearl(n,v,2.+2.*random[j+698],alpha)
			else:fleck(n,v,LIGHT if j%3==0 else pale,alpha,1.2+2.4*random[320+j],phi,j%6==0)
		var seal=c+Vector2(28,-8)
		pulse(n,seal,65,envelope(.43,.65,.68,.98)*.72)
		var launch=envelope(1.51,1.72,2.045,2.28)
		if launch>.0:
			var q=smoothstep(1.56,2.145,t)
			var path=PackedVector2Array()
			for i in 49:
				var u=maxf(0.,q-.47*(1.-i/48.))
				var v=seal.bezier_interpolate(seal+Vector2(-329,-73),tab+Vector2(430,13),tab,u)
				path.append(v)
			if path[0].distance_to(path[-1])>1.:
				ribbon(n,path,accent,launch*1.4,9.)
				ribbon(n,path,LIGHT,launch*1.66,2.2)
				if storm:bolt(n,path[17],path[-1],13.,1.12,launch,397)
				for i in 34:
					fleck(n,path[i+13]+Vector2.from_angle(i*6.87)*random[542+i]*19.,LIGHT if i%2 else pale,launch*.88,1.4,-1.,i%8==0)
			pulse(n,path[-1],39,launch)
		pulse(n,tab,55,envelope(2.054,2.15,2.2,2.49)*.77)

func insight(n):
	var small=kind==2
	var reach=38. if small else 103.
	var u=t/focus_time
	var hit=envelope(focus_time*.78,focus_time,focus_time*1.05,focus_time*1.79)
	var sustain=envelope(0.,focus_time*.51,focus_time*1.54,duration*.92)
	var r=radius
	if n==base:
		if target_visible:bloom(n,p,Vector2.ONE*r*4.2,accent,sustain*.54)
		if target_visible and not water_or_thunder:
			gather(n,r,reach,u)
		for i in (5 if target_visible and water_or_thunder else 0):
			var phi=i*TAU/5.+.06
			var q=smoothstep(.053*i,1.02+.053*i,u)
			var fade=smoothstep(0.,.34,u)*(1.-smoothstep(.71,1.31+.043*i,u))
			if storm:
				var start=p+Vector2.from_angle(phi)*(r+reach*(1.-q*.42))
				var end=p+Vector2.from_angle(phi+.32)*r*(1.53-q)
				bolt(n,start,end,-12. if small else -21.,1.46,fade*.79,47*i+int(t*6.)*279,not small)
				glint(n,end,19.,pale,fade)
			else:
				current(n,p,r+11.+reach*(1.-q)*(.74+.26*cos(phi)),1.,phi+q*2.8,1.53,fade*.79,3.3 if small else 4.,.018)
		for j in ((63 if water_or_thunder else 23) if target_visible else 0):
			var f=(u-.39*random[j])/.92
			if f<0. or f>1.:continue
			var phi=random[j+91]*TAU+(0. if storm else f*1.91)
			var v=p+Vector2.from_angle(phi)*(r*.6+reach*(1.-f*f)*(.53+random[202+j]*.47))
			fleck(n,v,pale if j%4 else GOLD,sin(PI*f),random[j+311]*2.+1.,phi,j%5==0)
		var v=small_icon
		var node_r=icon_radius
		var trail=origin_ring
		var a=smoothstep(.04,.95,u)
		var tip=trail.lerp(v,a)
		if a>0. and a<1.:
			ribbon(n,PackedVector2Array([trail,trail.lerp(tip,.5),tip]),accent,1.45,6.)
			glint(n,tip,17,pale,sustain)
		bloom(n,v,Vector2.ONE*132.,accent,hit*.6)
		for k in 2:
			current(n,v,node_r,1.,k*PI+t*4.2,3.22,sustain*a,2.9)
		pulse(n,v,33,hit*.78)
	else:
		if not target_visible:return
		var a=envelope(focus_time*.52,focus_time,focus_time*1.69,duration*.95)
		pulse(n,p,66. if small else 75.,hit*.69)
		if not water_or_thunder:element_motion(n,p,r,a,smoothstep(.56,1.36,u))
		for i in (3 if water_or_thunder else 0):
			var phi=TAU/3.*i+t*3.
			if storm:
				bolt(n,p+Vector2.from_angle(phi)*r,p+Vector2.from_angle(phi+1.)*r,-20.,1.28,a*.87,135*i+int(t*5.)*71,false)
			else:current(n,p,r+ring_width(r)+6.5,1.,phi,2.5,a,2.25,.019)
		sigil(n,p,r,a,-.7*t)
		for i in (38 if water_or_thunder else 16):
			var f=(t-focus_time-.14*random[i])/(duration*.48)
			if f<0. or f>1.:continue
			var phi=random[104+i]*TAU
			var pos=p+Vector2.from_angle(phi)*(r+f*reach*.63)-Vector2(0,28.*f)
			fleck(n,pos,LIGHT if i%2 else pale,sin(PI*f)*a,1.+random[i+52]*1.36,phi,i%6==0)
		if small:
			var tick_pos=marker_at
			var q=smoothstep(.26,.64,t)
			var pos=p.bezier_interpolate(p+Vector2(82,-77),tick_pos-Vector2(78,6),tick_pos,q)
			if q>0. and q<1.:glint(n,pos,17.,LIGHT,sin(q*PI))
			pulse(n,tick_pos,34.,envelope(.55,.66,.71,.974))

# Shapes are drawn in the icon's local polar frame. The tick ring is a separate pass.
func blade(n,tip,dir,length,width,a):
	if a<.015:return
	var h=dir.orthogonal()*width
	var base_pt=tip-dir*length
	var root_pt=base_pt+dir*length*.19
	bloom(n,root_pt,Vector2.ONE*width*9.,accent,a*.35)
	n.draw_colored_polygon([base_pt,root_pt+h,tip,root_pt-h],Color(accent,a*.75))
	n.draw_colored_polygon([base_pt,root_pt+h,tip],Color(pale,a*.9))
	n.draw_line(base_pt,tip,Color(Color.WHITE,a*.92),1.1,true)
	n.draw_line(root_pt-h*1.7,root_pt+h*1.7,Color(LIGHT,a*.94),1.15,true)
	ribbon(n,PackedVector2Array([base_pt-dir*length*.62,base_pt,tip]),accent,a,width*.95)
	glint(n,tip,width*1.6,pale,a*.81)

func bud(n,start,angle,length,a):
	if a<.01 or length<1.:return
	var axis=Vector2.from_angle(angle)*length
	var normal=axis.orthogonal()*.235
	var h1=start+axis*.37+normal
	var h2=start+axis*.73+normal*.6
	var end=start+axis
	n.draw_colored_polygon([start,h1,h2,end,start+axis*.6-normal*.73,start+axis*.29-normal*.54],Color(accent,a*.74))
	n.draw_colored_polygon([start,h1,h2,end],Color(pale,a*.72))
	n.draw_line(start,start+axis*.87,Color(LIGHT,a*.83),.86,true)
	bloom(n,start+axis*.49,Vector2.ONE*length*2.,accent,a*.28)

func shard(n,v,r,phi,a):
	if a<.01:return
	var x=Vector2.from_angle(phi)*r
	var y=x.orthogonal()
	var pts=PackedVector2Array([v-x,v-x*.6+y*.64,v+x*.31+y*.93,v+x,v+x*.42-y*.53,v-x*.59-y*.68])
	n.draw_colored_polygon(pts,Color(Color("c16827"),a*.67))
	n.draw_colored_polygon([pts[1],pts[2],pts[3],v],Color(pale,a*.61))
	n.draw_polyline(pts.slice(0,4),Color(LIGHT,a*.81),1.,true)
	bloom(n,v,Vector2.ONE*r*5.,accent,a*.28)

func ember(n,v,phi,length,a):
	if a<.015:return
	var dir=Vector2.from_angle(phi)
	var ps=PackedVector2Array()
	for j in 12:
		var q=j/11.
		ps.append(v+length*(dir*q+dir.orthogonal()*(.12*sin(5.4*q+t*11.+phi*7.)*q)))
	ribbon(n,ps,accent,a*1.42,length*.22)
	ribbon(n,ps.slice(0,8),pale,a*1.83,length*.076)
	bloom(n,v,Vector2.ONE*length*.96,accent,.38*a)

func breeze(n,center,r,phi,span,a,width):
	var ps=PackedVector2Array()
	for j in 53:
		var f=j/52.
		var angle=phi+span*f
		var d=r*(1.+.115*(1.-f)*(1.-f)+.023*sin(3.*angle-2.*t))
		ps.append(center+Vector2.from_angle(angle)*d)
	ribbon(n,ps,accent,a*1.08,width)
	ribbon(n,ps,pale,a*1.32,width*.21)
	var head=ps[-1]
	var axis=(head-ps[-2]).normalized()
	var normal=axis.orthogonal()
	var rad=width*.96
	var curl=PackedVector2Array()
	for i in 31:
		var q=i/30.
		curl.append(head+normal*rad+(axis*sin(q*7.1)-normal*cos(q*7.1))*rad*(1.-.89*q))
	ribbon(n,curl,pale,a*1.28,width*.18)
	glint(n,head+normal*rad,width*.85,pale,a*.7)

func gather(n,r,reach,u):
	var k=1. if kind==1 else .72
	if u>1.5:return
	for j in (8 if element=="metal" else 14):
		var f=(u-random[j]*.34)/1.08
		if f<=0. or f>=1.:continue
		var q=smoothstep(.05,1.,f)
		var a=sin(PI*f)
		var phi=TAU*j/(8. if element=="metal" else 14.)+.28
		var radius=r*.68+(reach+r*.31)*(1.-q)
		var dir=Vector2.from_angle(phi)
		var v=p+dir*radius
		match element:
			"metal":
				blade(n,v,-dir,38.*k,3.2*k,a)
			"wood":
				var angle=phi+q*1.38
				var x=p+Vector2.from_angle(angle)*radius
				bud(n,x,angle+2.44,18.*k,a)
				ribbon(n,PackedVector2Array([x+Vector2.from_angle(angle-.93)*38.*k,x+Vector2.from_angle(angle-.78)*16.*k,x]),accent,a*.89,1.6)
			"fire":
				v.y+=25.*k*(1.-q)
				ember(n,v,phi,36.*k,a)
			"earth":
				v.y-=48.*k*(1.-q)
				shard(n,v,(3.+random[j+20]*5.)*k,phi+q*1.97,a)
				fleck(n,v-Vector2(2,11),pale,a,1.7,PI*.5,false)
			"wind":
				if j%3==0:breeze(n,p,radius+8.,phi+q*3.,1.86,a,5.8*k)

func element_motion(n,c,r,a,grow):
	if a<.01:return
	var large=kind==0
	var k=r/148.*(1. if large else .75)
	var outer=r+ring_width(r)+8.*k+2.
	var clock=t if large else t*1.38
	match element:
		"metal":
			# Two counter-sweeps leave a crown of fine gilded sword points.
			for j in 12:
				var phi=TAU*j/12.+.28*clock
				var dir=Vector2.from_angle(phi)
				var wave=.5+.5*cos(3.*phi-clock*7.)
				var length=k*(26.+wave*34.)*(1. if j%2==0 else .69)*(1.-.47*absf(dir.y))
				var tip=c+dir*(outer+length*grow)
				blade(n,tip,dir,length*.91,5.1*k,a*(.6+.39*wave))
			for side in [-1.,1.]:
				var q=fposmod(clock*1.06+(0. if side>0 else .54),1.)
				var axis=Vector2(.89,side*.46)
				var v=c+axis.orthogonal()*r*(.53-q*1.06)
				var tip=v+axis*r*(q*3.14-1.57)
				ribbon(n,PackedVector2Array([tip-axis*r*1.32,tip-axis*r*.53,tip]),pale,sin(PI*q)*a*(1.48 if large else .63),6.*k)
				glint(n,tip,18.*k,pale,a*sin(PI*q))
		"wood":
			# Two shoots unfold from below. Each leaf grows only after the stem reaches it.
			for side in [-1.,1.]:
				var path=PackedVector2Array()
				var g=smoothstep(.33,1.18,t) if large else smoothstep(.49,1.94,t/focus_time)
				for j in 74:
					var q=j/73.*g
					var phi=PI*.5+side*(.17+q*2.68)
					var axis=Vector2.from_angle(phi)
					var v=c+axis*(outer+k*(10.+7.*sin(q*14.+clock*2.6)))
					path.append(v)
				if g>.02:
					n.draw_polyline(path,Color(pale,a*.79),2.2*k+.5,true)
					ribbon(n,path,accent,a*1.55,6.*k)
					glint(n,path[-1],17.*k,pale,a)
				for j in 13:
					var q=(j+.35)/13.
					var f=smoothstep(q-.01,q+.105,g)
					if f<=0.:continue
					var phi=PI*.5+side*(.17+q*2.68)
					var v=c+Vector2.from_angle(phi)*(outer+k*(10.+7.*sin(q*14.+clock*2.6)))
					var lean=.57 if j%2==0 else 1.39
					bud(n,v,phi+side*(lean+.15*sin(clock*4.+j)),k*(39.+9.*sin(j*1.6))*f,a*.86)
					if j%4==1:glint(n,v,8.*k,LIGHT,a*f)
		"fire":
			# Separate hot roots and rising sparks, with independent lifetimes.
			for j in (48 if large else 27):
				var phi=TAU*j/(48. if large else 27.)+.21*clock
				var axis=Vector2.from_angle(phi)
				var f=fposmod(clock*(1.42+random[j]*.8)+random[j+70],1.)
				var v=c+axis*(outer+k*(2.+15.*f))
				var dir=(axis*1.17+Vector2(0,-.83)).angle()
				ember(n,v,dir,k*(29.+49.*random[80+j])*(.53+.59*f)*(1.-.57*maxf(0.,-axis.y)),a*sin(PI*f)*1.23)
			for j in (57 if large else 21):
				var f=fposmod(clock*(.71+random[j]*.71)+random[j+127],1.)
				var v=c+Vector2.from_angle(TAU*random[j+5])*outer
				v+=Vector2(17.*sin(j+6.*f),-f*minf(100.,maxf(14.,160.+v.y-c.y)))*k
				fleck(n,v,pale,a*sin(PI*f),k*3.2+.6,-1.48,j%9==0)
		"earth":
			# The facets settle in tiers. Dust sinks under them instead of orbiting.
			for j in 16:
				var phi=TAU*j/16.+PI/16.
				var dir=Vector2.from_angle(phi)
				var b=dir.orthogonal()
				var q=smoothstep(.03*float(j%5),1.,grow)
				var lift=(1.-q)*42.+2.8*sin(clock*2.6+j)
				var v=c+dir*(outer+k*lift)
				var top=v+dir*k*(8.+random[j+93]*17.)
				var edge=b*k*24.
				var ridge=PackedVector2Array([v-edge,top-edge*.22,top+edge*.42-dir*4.*k,v+edge])
				n.draw_colored_polygon(ridge,Color(Color("b25820"),a*.33))
				n.draw_colored_polygon([v-edge,top-edge*.22,top+edge*.42-dir*4.*k,v],Color(accent,a*.28))
				n.draw_polyline(ridge,Color(pale,a*.84),1.08*k+.5,true)
				bloom(n,v,Vector2.ONE*49.*k,accent,a*.42)
				for z in 3:
					var grain=v+edge*(z*.58-.62)+dir*k*(3.+random[310+j*3+z]*8.)
					fleck(n,grain,pale,a*.85,1.45*k+.42,phi,false)
				if j%4==1:glint(n,top,13.*k,pale,a)
			for j in 39:
				var f=fposmod(clock*.84+random[300+j],1.)
				var v=c+Vector2.from_angle(random[j+408]*TAU)*(outer+k*(24.+random[j]*34.))
				v.y+=k*(f*f-.35)*52.
				shard(n,v,k*(3.+7.*random[100+j]),j+f*.61,a*sin(PI*f))
		"wind":
			for j in 3:
				var phi=j*TAU/3.+clock*3.64
				breeze(n,c,outer+7.*k,phi,2.56,a,12.6*k)
				breeze(n,c,outer+19.*k,phi+.19,1.97,a*.71,4.4*k)
			for j in 17:
				var phi=j*TAU/17.+clock*(2.+random[j])
				var v=c+Vector2.from_angle(phi)*(outer+k*(27.+25.*random[j+89]))
				fleck(n,v,pale,a*(.52+.34*sin(j+clock*4.)),5.6*k,phi+PI*.5,false)

func draw_effect(n):
	if n==emblem:
		for side in [-1,1]:glint(n,Vector2(133*side,-12),14.,LIGHT,.8)
		return
	if kind==0:book(n)
	else:insight(n)
