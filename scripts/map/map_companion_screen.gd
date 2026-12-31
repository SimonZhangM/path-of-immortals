extends Control
## The map owns the header, shortcut state and pausing. This page shows the
## companion's current form without changing the battle formation.
signal close_requested

const PROFILES := "res://data/ui/companion_profiles.json"
const Growth = preload("res://scripts/core/companion_growth.gd")
const CANVAS := Vector2(1920, 1080)
const HUMAN_FIGURE_SCALE := 0.94
const GOLD := Color("f0cb82")
const WARM := Color("ffedbf")
const WHITE := Color("fff9eb")
const MINT := Color("85f8d4")
const BLUE := Color("bfcfe2")
const DURATION := 16
const MIST_PERIOD := 12
const TITLE := Rect2(635,838,612,190)
const TITLE_FACE := Rect2(8,26,593,144) # Opaque nameplate inside the atlas slice.
const SpellDetail := preload("res://scripts/map/map_technique_spell_detail.gd")
const ALI_TALENT := Rect2(112,50,428,554)
const ALI_VEIL := Rect2(14,36,1236,481)
const ROSTER_SILK := Rect2(58,558,1184,282)
const STATUS_BRUSH := Rect2(60,888,1000,294)
const Silk := preload("res://scripts/map/companion/silk.gdshader")
const SkillSelection := preload("res://scripts/map/companion/skill_selection.gd")
# Shared skill slots and highlight geometry.
const SLASH := Rect2(681,47,520,520)
const UNKNOWN := Rect2(54,675,520,520)
const Fonts := preload("res://scripts/ui/ui_fonts.gd")
const Mask := preload("res://scripts/ui/portrait_mask.gdshader")
var profile: Dictionary
var member_id: String
var _show_second_slot: bool
var return_button := BattleActionButton.new()
var progress := ResourceBar.new()
var stage := Control.new()
var front := Control.new()
var ink := Control.new()
var selection: SkillSelection
var ambient := Control.new()
var sheet: Texture2D
var sky := ShaderMaterial.new()
var cloud: ShaderMaterial
var clock := 0.0
var tip := Panel.new()
var talent: TextureRect
var focus_amount := 0.0
var focus_tween: Tween

var human_form := false
var growth: Dictionary
var skill: Dictionary

func _init(id: String, registry: ContentRegistry, record: Dictionary, roster_size := 1, human := false) -> void:
	growth = record.duplicate()
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PROFILES))
	profile = profiles[id]
	skill = registry.get_trait(profile.skill.id, growth.layer)
	if human:
		for field in ["name","portrait","background"]: profile[field] = profile.human[field]
		skill.description = profile.human.skill_description
	human_form = human
	name = "MapCompanionScreen"
	z_index = 25
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	hide()
	set_process(false)
	member_id = id
	_show_second_slot = roster_size > 1

func _ready() -> void:
	# Measure the nameplate and the locked glyphs with the live scene's font.
	sheet = load(profile.atlas)
	var backing := ColorRect.new()
	backing.color = Color("0a1521")
	_layer(self, backing)
	add_child(stage)
	stage.size = CANVAS
	stage.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := _art(stage,load(profile.background),Rect2(0,24,1920,1081))
	if human_form:
		# The ears start at the top of the shared story illustration.
		background.position.y = MapStatusHeader.height_for_width(CANVAS.x)
		background.size.y *= HUMAN_FIGURE_SCALE
		sky.shader = preload("res://scripts/map/companion/human_framing.gdshader")
		sky.set_shader_parameter("figure_scale", HUMAN_FIGURE_SCALE)
	else:
		sky.shader = preload("res://scripts/map/companion/moonlight.gdshader")
	background.material = sky
	_layer(stage, ambient)
	ambient.draw.connect(_motes)
	_layer(stage, front)
	_mask(0,456,false,0.67)
	_mask(1150,770,true,0.38)
	_backdrops()
	_layer(front, ink)
	ink.draw.connect(_details)
	_roster()
	_identity()
	_abilities()
	_nav()
	_example()
	resized.connect(_layout)
	visibility_changed.connect(_sync_animation)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self,"ui_particles",_toggle_particles)

func _layout() -> void:
	stage.scale = Vector2.ONE * minf(size.x/CANVAS.x, size.y/CANVAS.y)
	stage.position = (size - CANVAS * stage.scale) * 0.5

func _toggle_particles(enabled: bool) -> void:
	ambient.visible = enabled
	selection.animated = enabled
	_sync_animation()

func _sync_animation() -> void:
	set_process(is_visible_in_tree() and ambient.visible)
	if not is_visible_in_tree():
		if focus_tween: focus_tween.kill()
		_apply_focus(0.0)
		return
	clock = 0.0
	_process(0.0)

func _process(delta: float) -> void:
	clock += delta
	if not human_form: sky.set_shader_parameter("age", clock)
	ambient.queue_redraw()
	selection.sample_time(clock)
	_cloud_time(clock)

func _focus_talent(amount: float) -> void:
	if focus_tween: focus_tween.kill()
	if not is_visible_in_tree(): return
	focus_tween = create_tween()
	focus_tween.tween_method(_apply_focus,focus_amount,amount,0.2 * absf(amount-focus_amount))

func _apply_focus(amount: float) -> void:
	focus_amount = amount
	tip.visible = focus_amount > 0
	tip.modulate.a = focus_amount
	tip.position = Vector2(965 - 7.0 * (1.0-focus_amount),178)
	talent.scale = Vector2.ONE * (1.0 + 0.04 * focus_amount)

func _layer(parent: Control, item: Control) -> void:
	parent.add_child(item)
	item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _mask(x: int, w: int, right: bool, alpha: float) -> void:
	var mask := ColorRect.new()
	mask.position = Vector2(x,0)
	mask.size = Vector2(w,1080)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/map/map_character_mask.gdshader")
	mat.set_shader_parameter("opacity", alpha)
	mat.set_shader_parameter("fade_power", 2.6 if right else 3.1)
	mat.set_shader_parameter("from_right", right)
	mask.material = mat
	front.add_child(mask)

func _art(parent: Control, tex: Texture2D, box: Rect2) -> TextureRect:
	var art := TextureRect.new()
	art.texture = tex
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.position = box.position
	art.size = box.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art

func _piece(region: Rect2, mid: Vector2, width: float, height := 0.0) -> TextureRect:
	var s := Vector2(width, height if height > 0 else width * region.size.y / region.size.x)
	return _slice(sheet, region, Rect2(mid - s * 0.5,s))

func _slice(atlas: Texture2D, region: Rect2, box: Rect2) -> TextureRect:
	var tex := AtlasTexture.new()
	tex.atlas = atlas
	tex.region = region
	tex.filter_clip = true
	return _art(front,tex,box)

func _mist_volume() -> ImageTexture3D:
	# One tileable volume per panel. The shader varies its sample coordinates.
	const N := 64
	var noise := FastNoiseLite.new()
	noise.seed = 7382
	noise.frequency = 0.0625
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.48
	var slices := noise.get_seamless_image_3d(N, N, N, false, 0.25)
	var volume := ImageTexture3D.new()
	var result := volume.create(slices[0].get_format(), N, N, N, false, slices)
	assert(result == OK)
	return volume

func _cloud_time(seconds: float) -> void:
	cloud.set_shader_parameter("cycle", fposmod(seconds, MIST_PERIOD) / MIST_PERIOD)

func _backdrops() -> void:
	var silk := load(profile.silk) as Texture2D
	var roster := _slice(silk, ROSTER_SILK, Rect2(14,494,380,126))
	var edging := ShaderMaterial.new()
	edging.shader = Silk
	roster.material = edging
	_slice(silk, STATUS_BRUSH, Rect2(152,554,117,47))
	var box := Rect2(1226,166,680,272)
	var cloud_layer := _slice(silk, ALI_VEIL, box)
	cloud = ShaderMaterial.new()
	cloud.shader = Silk
	cloud.set_shader_parameter("talent", true)
	cloud.set_shader_parameter("field", _mist_volume())
	cloud_layer.material = cloud

func _text(t: String, x: float, y: float, width: float, px: int, col := WHITE, align := HORIZONTAL_ALIGNMENT_CENTER, bold := false, parent := front) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", Fonts.bold(Fonts.kaiti(), 0.72) if bold else Fonts.kaiti())
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",col)
	l.add_theme_color_override("font_shadow_color",Color("030b18ed"))
	l.add_theme_constant_override("shadow_offset_x",1)
	l.add_theme_constant_override("shadow_offset_y",2)
	l.add_theme_constant_override("shadow_outline_size",3)
	var h := px + 18
	l.position = Vector2(x, y - h / 2.0)
	l.size = Vector2(width,h)
	parent.add_child(l)
	if l.get_combined_minimum_size().x > width + 1:
		push_warning("Text overflow: " + t + " " + str(l.get_combined_minimum_size()))
	return l

func _frame_text(frame: TextureRect, text: String, px: int, col: Color) -> void:
	var label := _text(text,0,0,frame.size.x,px,col,HORIZONTAL_ALIGNMENT_CENTER,true,frame)
	label.size = frame.size
	# The KaiTi full-width question mark has asymmetric side bearings.
	var font := label.get_theme_font("font")
	var x := SpellDetail.text_ink_x(label)
	var y := CooldownRing.ink_vertical_bounds(font,text,px)
	var advance := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var shift := Vector2(advance-x.x-x.y, font.get_descent(px)-font.get_ascent(px)-y.x-y.y)*0.5
	if frame.texture.region == TITLE:
		shift += (TITLE_FACE.get_center()/TITLE.size - Vector2(0.5,0.5)) * frame.size
		shift.y -= 0.5 # The 32 px name baseline snaps down.
	# Align the visible strokes of bold KaiTi after the label snaps to pixels.
	label.position = shift + Vector2.RIGHT

func _portrait(c: Vector2, r: float) -> void:
	var tex: Texture2D = load(profile.portrait)
	var img := _art(front, tex, Rect2(c-Vector2.ONE*r,Vector2.ONE*r*2))
	var mat := ShaderMaterial.new()
	mat.shader = Mask
	mat.set_shader_parameter("portrait_size",img.size)
	img.material = mat

func _roster() -> void:
	_text("同 伴",35,191,330,37,WARM,HORIZONTAL_ALIGNMENT_CENTER,true)
	_text("随行",66,262,72,28,WARM,HORIZONTAL_ALIGNMENT_LEFT,true)
	if _show_second_slot:
		_text("1/2",144,262,58,26,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		_text("＋",194,351,98,46,Color("dccdb7"))
	_portrait(Vector2(104,351),48)
	_text("名册",66,466,78,28,WARM,HORIZONTAL_ALIGNMENT_LEFT,true)
	_portrait(Vector2(98,555),43)
	_text(profile.name,166,535,165,28,WARM,HORIZONTAL_ALIGNMENT_LEFT,true)
	_text("随行",158,577,82,21,Color("30261b"),HORIZONTAL_ALIGNMENT_CENTER,true).add_theme_color_override("font_shadow_color",Color.TRANSPARENT)

func _identity() -> void:
	var plate := _piece(TITLE,Vector2(746,886),272,69)
	_frame_text(plate,profile.name,32,WARM)
	var layer := int(growth.layer)
	var phase: String = ["初期","中期","后期","圆满"][CultivationGrowth.phase_index(layer)]
	var rank := "炼气%s · %s层" % [phase,WorldCalendar.chinese_number(layer)]
	_text(rank,570,950,352,28,WHITE,HORIZONTAL_ALIGNMENT_CENTER,true)
	_text("修为",486,1003,84,24,WARM)
	progress.tint = Color("51dabe")
	progress.position = Vector2(575,995)
	progress.size = Vector2(335,16)
	var required := Growth.target(growth)
	progress.max_value = maxi(1, required)
	progress.value = growth.progress if required > 0 else progress.max_value
	front.add_child(progress)
	var percent := "%d%%" % floori(100 * progress.ratio)
	if growth.progress > 0 and progress.ratio < 0.01: percent = "<1%"
	_text(percent,917,1003,81,23,WHITE)
	if required > 0:
		_text("%s / %s" % [Growth.display(growth.progress), Growth.display(required)],575,1038,335,22,WHITE)

func _abilities() -> void:
	_text("天 赋",1280,164,580,36,WARM,HORIZONTAL_ALIGNMENT_CENTER,true)
	talent = _piece(ALI_TALENT,Vector2(1365,308),157)
	talent.pivot_offset = Vector2(talent.size.x/2, talent.size.y*0.39)
	talent.mouse_filter = Control.MOUSE_FILTER_STOP
	talent.mouse_entered.connect(_focus_talent.bind(1.0))
	talent.mouse_exited.connect(_focus_talent.bind(0.0))
	_text(profile.talent.name,1479,245,370,31,Color("ffe19b"),HORIZONTAL_ALIGNMENT_LEFT,true)
	_text(profile.talent.lines[0],1479,304,390,23,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	_text(profile.talent.lines[1],1479,341,407,23,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	_text("技 能",1280,432,580,36,WARM,HORIZONTAL_ALIGNMENT_CENTER,true)
	_skill_slots(560,163,666)
	var layer := int(growth.layer)
	var damage := int(skill.value)
	_text(skill.name,1312,729,400,34,Color("ffe2a0"),HORIZONTAL_ALIGNMENT_LEFT,true)
	_text(skill.description,1312,794,555,25,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	_text("每 %d 秒出手一次，造成 %d 点斩击伤害。" % [skill.cooldown,damage],1312,837,555,25,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	if layer == Growth.MAX_LAYER:
		_text("炼气圆满 · 当前上限",1312,906,512,26,WARM)
		return
	var upgrade := "%s层升至%s层" % [WorldCalendar.chinese_number(layer),WorldCalendar.chinese_number(layer+1)]
	_text(upgrade,1338,906,185,26,WARM)
	_text("伤害",1525,906,96,25,WHITE)
	_text(str(damage),1623,905,45,32,WHITE,HORIZONTAL_ALIGNMENT_CENTER,true)
	_text(str(ContentRegistry.trait_value(skill, layer+1)),1724,905,47,32,MINT,HORIZONTAL_ALIGNMENT_CENTER,true)
	_text("筑基可强化",1370,973,400,23,Color("f3debb"))

func _skill_slots(y: float, side: float, legend: float) -> void:
	# Only the learned, currently displayed skill owns an effect.
	var selected := _piece(SLASH,Vector2(1370,y),side)
	selection = SkillSelection.new()
	_layer(selected, selection)
	selection.show_behind_parent = true
	var unlock_realms := ["炼气","结丹","化神"]
	for n in unlock_realms.size():
		var x := 1370 + 200 * n
		_text(unlock_realms[n],x-78,legend,156,23,BLUE)
		if n == 0: continue
		var tile := _piece(UNKNOWN,Vector2(x,y),side*0.93)
		tile.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		tile.self_modulate = Color(0.64,0.72,0.84,0.81)
		_frame_text(tile,"？",50,Color("d2dce6"))

func _example() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("091b2af8")
	box.border_color = Color("cbac6c")
	box.set_border_width_all(1)
	box.set_corner_radius_all(9)
	box.shadow_size = 12
	box.shadow_color = Color("0007139f")
	tip.add_theme_stylebox_override("panel",box)
	tip.size = Vector2(305,236)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.hide()
	stage.add_child(tip)
	_text("沾灵示例",0,32,305,25,WARM,HORIZONTAL_ALIGNMENT_CENTER,true,tip)
	_art(tip,load("res://assets/item-faqi-fp-qingmuling.webp"),Rect2(21,58,60,60))
	_art(tip,load("res://assets/item-weapon-fp-chiyandao.webp"),Rect2(23,122,56,56))
	_text("青木铃",90,87,92,23,WHITE,HORIZONTAL_ALIGNMENT_LEFT,false,tip)
	_text("借出木灵",179,87,113,22,MINT,HORIZONTAL_ALIGNMENT_CENTER,false,tip)
	_text("赤焰刀",90,149,92,23,WHITE,HORIZONTAL_ALIGNMENT_LEFT,false,tip)
	_text("火",177,149,36,23,Color("ffae79"),HORIZONTAL_ALIGNMENT_CENTER,true,tip)
	_text("→",211,149,40,23,GOLD,HORIZONTAL_ALIGNMENT_CENTER,false,tip)
	_text("木",249,149,36,23,MINT,HORIZONTAL_ALIGNMENT_CENTER,true,tip)
	_text("战前将刀与铃相邻摆放。",0,207,305,20,WARM,HORIZONTAL_ALIGNMENT_CENTER,false,tip)

func _nav() -> void:
	return_button.name = "ReturnToMap"
	return_button.configure("res://assets/UI-chuwudai-button-return.webp",Vector2(0,56))
	return_button.size = Vector2(236.16,67.2)
	return_button.position = Vector2(127-return_button.size.x/2.0,1055-return_button.size.y*285.0/324.0)
	return_button.pressed.connect(func(): close_requested.emit())
	front.add_child(return_button)

func _ramp(a: Vector2,b: Vector2,c1: Color,c2: Color,w := 1.3) -> void:
	var dy := (b-a).orthogonal().normalized() * w * 0.5
	ink.draw_polygon(PackedVector2Array([a+dy,b+dy,b-dy,a-dy]),PackedColorArray([c1,c2,c2,c1]))

func _gem(c: Vector2, r := 6.0) -> void:
	var a := Vector2(r,0)
	var b := Vector2(0,r)
	ink.draw_polyline(PackedVector2Array([c-a,c-b,c+a,c+b,c-a]),WARM,1.55,true)
	ink.draw_circle(c,r*0.29,GOLD,true,-1,true)

func _heading(x: float,y: float,extent: float,space: float) -> void:
	for d: float in [-1.0,1.0]:
		var p := Vector2(x+d*space,y)
		_gem(p)
		_ramp(p+Vector2(d*6,0), Vector2(x+d*extent,y), GOLD, Color(GOLD,0),1.45)

func _divider(x: float,y: float,w: float) -> void:
	for d: float in [-1.0,1.0]:
		_ramp(Vector2(x,y),Vector2(x+d*w/2,y),Color(GOLD,0.72),Color(GOLD,0),1.2)

func _halo(parent: Control, c: Vector2, radius: float, col: Color) -> void:
	for j in 17:
		parent.draw_circle(c, radius * (j+1)/17.0,Color(col,col.a*0.12*(1.0-j/18.0)),true,-1,true)

func _ring(p: Vector2, r: float,active: bool) -> void:
	if active:
		for j in 10:
			ink.draw_arc(p,r+2+j*0.85,0,TAU,100,Color("ffb443",0.32*exp(-j*0.33)),3,true)
	ink.draw_arc(p,r+2,0,TAU,120,Color("ffdd8c") if active else Color("c8ae87"),2,true)
	ink.draw_arc(p,r+4,0,TAU,120,Color("dbb775a1"),1,true)

func _details() -> void:
	_heading(200,191,177,84)
	_heading(1570,164,295,81)
	_heading(1570,432,295,81)
	_heading(746,950,262,141)
	for pos in [Vector2(45,262),Vector2(45,466)]: _gem(pos,5.0)
	_ramp(Vector2(200 if _show_second_slot else 144,262),Vector2(363,262),GOLD,Color(GOLD,0))
	_gem(Vector2(155,466),5.0)
	_ramp(Vector2(160,466),Vector2(360,466),GOLD,Color(GOLD,0))
	_ring(Vector2(104,351),48,true)
	if _show_second_slot:
		_ring(Vector2(243,351),47,false)
	_ring(Vector2(98,555),43,true)
	_divider(1644,274,372)
	_divider(1568,761,562)
	_divider(1568,871,564)
	_divider(1568,941,564)
	if growth.layer == Growth.MAX_LAYER: return
	_ramp(Vector2(1670,905),Vector2(1718,905),Color(GOLD,0.1),GOLD,2.8)
	ink.draw_colored_polygon(PackedVector2Array([Vector2(1704,898),Vector2(1722,905),Vector2(1704,912),Vector2(1708,905)]),GOLD)

func _motes() -> void:
	# Fireflies near the shore, rising from the tail and water.
	for i in 28:
		var life := fposmod(clock*(1+i%2)/DURATION + i*0.754,1.0)
		var x := (272 if i%2 else 967) + sin(i*7.2)*155 + sin(life*TAU + i)*14
		var y := (667 if i%2 else 720) - 164*life + 75*cos(i*5.5)
		var pos := Vector2(x,y)
		var a := sin(life*PI)*0.77
		var col := Color("97ffe5") if i%3==0 else Color("ffdb89")
		_halo(ambient,pos,7.0+i%4,Color(col,a*0.48))
		ambient.draw_circle(pos,1.25+i%2*0.45,Color(col,a),true,-1,true)
	# Falling blossom petals follow curved paths, with alternating face and edge.
	for i in 9:
		var life := fposmod(clock / DURATION + i * 0.173, 1.0)
		var x := 570.0 + 570.0*fposmod(i*0.38,1.0) - 90.0*life + 56.0*sin(life*TAU+i)
		var y := 72 + life*704.0
		var phase := life*TAU*2.0+i
		var a := sin(PI*life) * (0.36 if x < 945 and y > 245 else 0.78)
		var axis := Vector2.from_angle(phase * 0.65) * (4.0 + i%4)
		var cross := axis.orthogonal() * (0.38+0.22*cos(phase*1.8))
		var p := Vector2(x,y)
		ambient.draw_colored_polygon(PackedVector2Array([p-axis,p-cross,p+axis*0.78-cross*0.6,p+axis,p+axis*0.7+cross,p+cross]),Color("ffe0dc",a))
