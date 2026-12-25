extends "res://scripts/entry/root_particles/brush.gd"
## Shared courtyard and page feedback, in the illustration and panel's local coordinates.
const SCENE_SHADER := preload("shrine.gdshader")
const PAPER := Color("ffdc8a")
const FIRE := Color("ff8031")
const SUN := Color("ffbf45")
const RED := Color("ff682c")
const INCENSE_TIPS := [Vector2(385.7,522.5), Vector2(399.6,520.), Vector2(413.5,520.)]
const BLESSING_STARS := [Vector2(672,600), Vector2(784,604), Vector2(729,583)]
enum Cue { PAGE, GIFT, INCENSE, WISH, MEMORY }

var panel: Control
var art: TextureRect
var scene_material := ShaderMaterial.new()
var _page := ""
var _cue := Cue.PAGE
var _at := 0.0
var _entered := 0.0
var _gift_index := -1
var _gift_edges: Array[Curve2D] = []
var _previous_entry := -1
var _fading := false
var _offering_at := -10.0
var _offering_count := 0
var warmth := 0.0

func attach(source: Control, illustration: TextureRect) -> void:
	name = "TudimiaoEffects"
	panel = source
	art = illustration
	z_index = 2
	scene_material.shader = SCENE_SHADER
	art.material = scene_material
	panel.category_selected.connect(_page_selected)
	visibility_changed.connect(_sync_visibility)
	panel.canvas.add_child(self)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _toggle_particles)

func _toggle_particles(enabled: bool) -> void:
	art.material = scene_material if enabled else null
	visible = enabled
	_sync_visibility()

func _sync_visibility() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree():
		_page_selected(panel.selected_category)
	else:
		_finish_fade()
		_page = ""
		_gift_index = -1
		_offering_at = -10.0
		warmth = 0.0
		scene_material.set_shader_parameter(&"warmth", 0.0)

func _page_selected(category: String) -> void:
	if not is_visible_in_tree() or category == _page:
		return
	_finish_fade()
	_page = category
	_entered = t
	_play(Cue.PAGE)
	if category == "memories":
		entry_changed(-1)

func _play(cue: Cue) -> void:
	_cue = cue
	_at = t
	queue_redraw()

# The controller also rebuilds the cards on inventory notifications and receipt replay.
# Keep only the live choice and the edge paths, never a reference to a replaced card.
func show_choice(index: int) -> void:
	if not visible: return
	if index == _gift_index:
		return
	_gift_index = index
	if _page != "mutual_aid":
		return
	if index < 0 or index >= panel.reward_buttons.size():
		if _cue == Cue.GIFT:
			_play(Cue.PAGE)
		return
	var rect: Rect2 = panel.reward_buttons[index].get_rect()
	_gift_edges = [_edge(rect, -1.), _edge(rect, 1.)]
	_play(Cue.GIFT)

func incense_changed(count: int) -> void:
	if not visible: return
	if _page == "prayer":
		_offering_at = t
		_offering_count = count
		_play(Cue.INCENSE)

func wish_changed() -> void:
	if not visible: return
	if _page == "prayer":
		_play(Cue.WISH)

func entry_changed(previous: int) -> void:
	if not visible: return
	if _page != "memories":
		return
	_finish_fade()
	var page = panel.chronicle_page
	_previous_entry = previous if previous >= 0 else page.selected_index
	_play(Cue.MEMORY)
	if page.selected_index >= 0:
		_fading = true
		_fade_detail(0.)

func _fade_detail(dt: float) -> void:
	var page = panel.chronicle_page
	page.detail_art.modulate.a = .12 + .88 * smoothstep(.03, .52, dt)
	for label in [page.title_label, page.summary_label, page.phase_label, page.memo_label]:
		label.modulate.a = .45 + .55 * smoothstep(0., .34, dt)
	_fading = dt < .52

func _finish_fade() -> void:
	if _fading and is_instance_valid(panel) and is_instance_valid(panel.chronicle_page):
		_fade_detail(.52)

func _process(delta: float) -> void:
	t += delta
	scene_material.set_shader_parameter(&"seconds", t)
	# The brass bowl's short glint can finish even if the player switches pages.
	var elapsed := t - _offering_at
	if elapsed < 2. or warmth > 0.:
		var peak := .97 if _offering_count == 3 else .45
		warmth = peak * bell(elapsed - .56, .40) * smoothstep(0., .19, elapsed) if elapsed < 2. else 0.
		scene_material.set_shader_parameter(&"warmth", warmth)
	if _fading:
		_fade_detail(t - _at)
	queue_redraw()

func _draw() -> void:
	if _page.is_empty():
		return
	var dt := t - _at
	draw_set_transform(art.position, 0., art.size / art.texture.get_size())
	_courtyard()
	draw_set_transform(Vector2.ZERO)
	if t - _entered < .87:
		var tab: Rect2 = panel.tabs[_page].get_rect()
		_gleam(tab.get_center() + Vector2(0., tab.size.y*.5-1.), tab.size.x*.49, t-_entered, .73)
	match _page:
		"mutual_aid":
			if _cue == Cue.GIFT and dt < 1.6 and _gift_index >= 0 and _gift_index < panel.reward_buttons.size():
				_gift(panel.reward_buttons[_gift_index].get_rect(), dt)
		"prayer":
			_prayer(dt)
		"memories":
			if dt < 2.1 and panel.chronicle_page.selected_index >= 0:
				_memory(dt)

# Fixed seed per mote, so idle motion is independent of the camera and page changes.
func _seq(i: int, k: float = 0.) -> float:
	return fposmod(sin(i*56.478+19.041*k+7.24)*19045.315, 1.)

func _courtyard() -> void:
	for i in 38:
		var q := fposmod(t/(4.6+3.2*_seq(i, 1))+_seq(i), 1.)
		var p := Vector2(79.+_seq(i, 2)*519., 207.+_seq(i, 3)*744.)
		p += Vector2(38.*(q-.5)+sin(t*.98+9.*_seq(i))*8., -q*74.+6.*sin(5.*q+9.*_seq(i, 1)))
		var a := sin(PI*q)*(.38+.52*_seq(i, 6))*(.76+.24*sin(t*2.4+12.*_seq(i)))
		a *= smoothstep(49., 55., p.distance_to(Vector2(435, 426)))
		mote(p, 1.1+1.47*_seq(i, 4), PAPER, a)
	for i in INCENSE_TIPS.size():
		var c: Vector2 = INCENSE_TIPS[i]
		var flame := .65+.15*sin(t*3.4+i*4.)+.1*sin(t*7.+i*1.79)
		glow(c, 13.+warmth*6., RED, .62*flame+.26*warmth)
		mote(c, 1.37+.4*flame, FIRE, flame+.19*warmth)
	glow(Vector2(399, 558), 84., FIRE, .045+.23*warmth)
	glow(Vector2(434, 474), 44., SUN, .08+.046*sin(t*1.83)+.28*warmth)
	star(Vector2(432, 471), 11.+6.*warmth, SUN, .58*bell(fposmod(t+1.7, 6.4)-3.2, .6)+.77*warmth, .18+t*.044)
	if t - _offering_at < 1.65:
		# Brief warm eddies when changing the offering. No completion or reward flare.
		for i in 11:
			var q := clampf((t-_offering_at-_seq(i)*.4)/1.24, 0., 1.)
			var p := Vector2(379.+42.*_seq(i, 1), 558.)
			p += Vector2(-22.*q+sin(q*6.+_seq(i, 2)*6.)*q*21., -q*(55.+76.*_seq(i, 3)))
			mote(p, 1.1+_seq(i, 4), SUN, sin(q*PI)*(.93 if _offering_count == 3 else .62))

# One pass over a straight rule. The tail disappears at the end.
func _gleam(c: Vector2, radius: float, dt: float, strength: float) -> void:
	var v := clampf(dt/.87, 0., 1.)
	if v<=0. or v>=1.: return
	var pts := PackedVector2Array()
	var head := lerpf(-radius, radius, 1.-pow(1.-v, 1.65))
	for j in 16:
		pts.append(c+Vector2(lerpf(maxf(-radius, head-radius*.8), head, j/15.), 0.))
	var a := strength*sin(PI*v)
	silk(pts, SUN, a, .91, true)
	star(pts[-1], 9., SUN, a, .09, .67)
	glow(pts[-1], 24., SUN, a*.43)

func _sparks(c: Vector2, dt: float, count: int, spread: Vector2, power: float, seed: int = 1) -> void:
	for j in count:
		var i := j+seed
		var q := clampf((dt-.18*_seq(i))/(.62+.48*_seq(i, 1)), 0., 1.)
		if q<=0. or q>=1.: continue
		var dir := radial(TAU*(j+_seq(i, 2)*.73)/count)
		var p := c+dir*spread*(.44+.56*_seq(i, 3))*(1.-pow(1.-q, 1.8))+Vector2(2., -9.)*q
		var a := sin(PI*pow(q, .69))*power
		if j%5 == 0: star(p, 4.7, SUN, a, .21+q*.53)
		else: mote(p, .9+_seq(i, 4), SUN, a)

func _edge(rect: Rect2, side: float) -> Curve2D:
	var r := rect.grow(-2.)
	var y := r.get_center().y
	var dx := side * (r.size.y*.5 - 13.)
	var outer := y + dx + side*13.
	var curve := Curve2D.new()
	for pt in [Vector2(r.position.x, y), Vector2(r.position.x, y+dx), Vector2(r.position.x+13., outer),
			Vector2(r.end.x-13., outer), Vector2(r.end.x, y+dx), Vector2(r.end.x, y)]:
		curve.add_point(pt)
	return curve

func _gift(r: Rect2, dt: float) -> void:
	r = r.grow(-2.)
	var right := r.end.x
	var y := r.get_center().y
	var icon := Vector2(r.position.x+81., y)
	glow(icon, 91., SUN, .26*bell(dt-.31, .24))
	_sparks(icon, dt, 13, Vector2(74., 58.), .86, 17*_gift_index)
	for side in [-1., 1.]:
		var dx: float = side*(r.size.y*.5-13.)
		var curve := _gift_edges[0 if side < 0. else 1]
		var length := curve.get_baked_length()
		var q := clampf((dt-(.065 if side>0. else 0.))/.96, 0., 1.)
		if q>0. and q<1.:
			var pts := PackedVector2Array()
			var head := length*(1.-pow(1.-q, 1.32))
			for j in 31:
				pts.append(curve.sample_baked(lerpf(maxf(0., head-125.), head, j/30.)))
			var a := smoothstep(0., .105, q)*(1.-smoothstep(.8, 1., q))
			silk(pts, SUN, a, 1.23, true)
			star(pts[-1], 12., PAPER, a, .23, .78)
			glow(pts[-1], 31., SUN, .48*a)
		_sparks(Vector2(right-14., y+dx+side*9.), dt-.62, 6, Vector2(34., 23.), .92, 37+int(side*6))
	star(Vector2(right, y), 12., SUN, .95*bell(dt-.94, .13), .16, 1.5)

func _prayer(dt: float) -> void:
	var page = panel.prayer_page
	var moon := Vector2(696, 633)
	var arrival := t - _entered
	# Miniature temple and baked stars on the blessing card.
	var a := .12+.044*sin(2.46*arrival)+.26*warmth
	glow(moon, 81., SUN, a)
	for i in BLESSING_STARS.size():
		var pt: Vector2 = BLESSING_STARS[i]
		star(pt, 9.+i*2., PAPER, .72*bell(fposmod(arrival+.93*i, 3.8)-1.45, .51)+.23*warmth, .21)
	for i in 9:
		var q := fposmod(arrival/(2.3+_seq(i))+.113*i, 1.)
		var p := moon+Vector2(76.*sin(i*7.8+.36*q), 33.-q*89.)
		mote(p, 1.15+_seq(i, 1)*.7, SUN, (.61+.32*warmth)*sin(PI*q))
	var icon: Vector2 = page.image_slots.incense_image.get_rect().get_center()
	var count: int = page.incense_count
	for j in count:
		var tip := icon+Vector2(19.+(j-(count-1)*.5)*10., -33.+j*4.)
		var light := .58+.28*sin(t*4.3+2.*j)
		glow(tip, 15., FIRE, light*.7)
		mote(tip, 1.57, SUN, light)
	if _cue != Cue.WISH and dt < 1.6:
		var amount: Vector2 = page.quantity_label.get_rect().get_center()
		var days: Vector2 = page.duration_value.get_rect().get_center()
		var title: Vector2 = page.blessing_title.get_rect().get_center()
		glow(icon+Vector2(16., -14.), 67., SUN, .34*bell(dt-.16, .16))
		_sparks(icon+Vector2(21., -25.), dt, 9, Vector2(38., 28.), .94, count*8)
		glow(amount, 45., SUN, .27*bell(dt-.17, .15))
		_gleam(days+Vector2(0., 21.), 45., dt-.045, 1.)
		glow(days, 54., SUN, .21*bell(dt-.28, .22))
		_gleam(title+Vector2(0., 22.), 100., dt-.21, 1.)
		for side in [-1., 1.]:
			var c := title+Vector2(108.*side, .5)
			star(c, 13., PAPER, bell(dt-.57, .24), .2, .89)
			_sparks(c, dt-.31, 6, Vector2(27., 25.), .80, 23+int(side*11))
	if _cue == Cue.WISH and dt < 1.5:
		var name_pos: Vector2 = page.wish_title.get_rect().get_center()
		_gleam(name_pos+Vector2(0., 23.), 147., dt, 1.)
		for side in [-1., 1.]:
			var crest := name_pos+Vector2(146.*side, 0.)
			star(crest, 12., SUN, bell(dt-.24, .2), .12, .85)
			_sparks(crest, dt, 6, Vector2(40., 23.), .85, int(side*8)+13)
		for key in ["effect_icon", "description_icon"]:
			var c: Vector2 = page.image_slots[key].get_parent().position
			glow(c, 46., SUN, .39*bell(dt-.43, .19))
			_sparks(c, dt-.18, 8, Vector2(37., 25.), .83)

func _memory(dt: float) -> void:
	var page = panel.chronicle_page
	var dest: int = page.selected_index-page.first_visible
	var row: Rect2 = page.row_buttons[dest].get_rect()
	row.position += page.list_input.position
	var end := Vector2(float(page.layout.timeline_x) - page.FRAME.position.x, row.get_center().y)
	var old_row: int = clampi(_previous_entry - page.first_visible, 0, page.visible_count()-1)
	var start := Vector2(end.x, page.list_input.position.y+page.row_buttons[old_row].get_rect().get_center().y)
	var lag := 0.
	if start != end:
		lag = .46
		var q := smoothstep(0., .5, dt)
		if q>0. and q<1.:
			var pts := PackedVector2Array()
			for j in 23:
				pts.append(start.lerp(end, lerpf(maxf(0., q-.56), q, j/22.)))
			silk(pts, SUN, .94, 1.31, true)
			star(pts[-1], 13., PAPER, .97, .06, 1.35)
	var u := dt-lag
	var a := bell(u-.18, .22)
	glow(end, 39., SUN, .62*a)
	star(end, 17., PAPER, a, .21+.19*u)
	_sparks(end, u, 12, Vector2(32., 34.), .93, 27*dest)
	_gleam(row.get_center()+Vector2(0., row.size.y*.5-1.), row.size.x*.47, u, .87)
	# Follow the plum blossom ornament at the top-right of the paper.
	for i in 4:
		var q := clampf((dt-.2-.16*i)/1.36, 0., 1.)
		var p := Vector2(1334.+32.*sin(4.6*i)-48.*q+10.*sin(6.*q+i), 417.+q*64.+9.*cos(i))
		var rot := q*4.+i*2.3
		var tint := Color("faab7e") if i%2 else Color("fff7cd")
		var v := radial(rot)
		var n := v.orthogonal()
		var w := sin(PI*q)*(.6+.4*absf(cos(rot)))
		if w>.01:
			draw_colored_polygon([p-4.*v, p-n*2.5*w, p+2.7*v-2.*n*w, p+4.4*v, p+2.1*v+1.7*n*w, p+2.3*n*w], Color(tint, .94*w))
			glow(p, 9., SUN, .24*w)
