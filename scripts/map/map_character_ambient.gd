extends "res://scripts/entry/root_particles/brush.gd"
## The cloud stroke and mountain were traced on the 2560-wide character view.
const RootLight := preload("map_character_root_particles.gd")
const GARDEN := "res://assets/ui-mianban-character-male1-lianqi.webp"
const PERIOD := 12.0
const SUMMIT := Vector2(215, 729)
const SUN := Color("ffe499")
const AMBER := Color("ff9821")
var roots := RootLight.new()
var scenery := preload("map_character_scenery.gd").new()
var garden_visible := false
var _garden_origin := Vector2.ZERO
var cloud := Curve2D.new()

func _init() -> void:
	# Follow one existing stroke below the three fields. Last point is a tapered exit.
	cloud.add_point(Vector2(216,576), Vector2.ZERO, Vector2(112,-6))
	cloud.add_point(Vector2(496,577), Vector2(-112,11), Vector2(35,-4))
	cloud.add_point(Vector2(604,554), Vector2(-48,0), Vector2(57,0))
	cloud.add_point(Vector2(668,565), Vector2(0,-8), Vector2(0,10))
	cloud.add_point(Vector2(637,582), Vector2(0,-10), Vector2(0,12))
	cloud.add_point(Vector2(789,607), Vector2(-51,-20))

func configure(panel: Control) -> void:
	name = "CharacterAmbience"
	panel.background_art.add_child(scenery)
	scale = Vector2.ONE * (float(panel.layout_reference.source_size[0]) / (2560.0 * panel.ART_SCALE))
	position = -panel.CONTENT_OFFSET * scale
	panel.art_canvas.add_child(self)
	roots.configure(panel.root_orbs, panel.root_locks)
	panel.art_canvas.add_child(roots)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _toggle_particles)

func _toggle_particles(enabled: bool) -> void:
	visible = enabled
	roots.visible = enabled
	scenery.set_particles(enabled)

func _ready() -> void:
	super._ready()
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()

func _sync_visibility() -> void:
	set_process(is_visible_in_tree())

func fit_background(art: TextureRect) -> void:
	# The illustration scales with the viewport, the sidebar offset stays at 50 px.
	scenery.fit_background(art)
	garden_visible = art.texture.resource_path == GARDEN
	if garden_visible:
		_garden_origin = to_local(art.global_position)
	queue_redraw()

func _process(delta: float) -> void:
	t = fposmod(t + delta, PERIOD)
	roots.advance(delta)
	scenery.advance(delta)
	queue_redraw()

func _draw() -> void:
	if garden_visible:
		draw_set_transform(_garden_origin)
		_garden()
		draw_set_transform(Vector2.ZERO)
	_mountain()
	_cloud_light()

func _mountain() -> void:
	var u := clampf((t - 4.45) / 1.93, 0.0, 1.0)
	var fold := bell(t - 4.76, 0.43)
	var peak := bell(t - 6.38, 0.36)
	star(Vector2(215,810), 30, GOLD, fold, 0.0, 0.63)
	glow(Vector2(215,807), 80.0, AMBER, fold * 0.50)
	for side: float in [-1.0, 1.0]:
		var base_point := Vector2(215.0 + 39.0 * side, 792)
		var slope := Vector2(215.0 + 20.0 * side, 780)
		var pts := PackedVector2Array()
		for i in 18:
			var f := maxf(0.0, u - 0.036 * (17 - i))
			pts.append(base_point.bezier_interpolate(slope, SUMMIT + Vector2(13 * side,28), SUMMIT, f))
		var power := sin(PI * u)
		silk(pts, GOLD, power, 1.62, true)
		star(pts[-1], 12.0, GOLD, power * 0.89)
	star(SUMMIT, 27, GOLD, peak, 0.0, 1.31)
	for i in 15:
		var k := clampf((t - 4.68 - 1.45 * fposmod(i * 0.618, 1.0)) / 1.59, 0.0, 1.0)
		var p := Vector2(215 + 50 * sin(i * 4.53) * (1.0 - 0.33*k) + 4 * sin(i + k*5.0),
			804 - (53.0 + 34.0 * absf(sin(i * 2.4))) * k)
		mote(p, 1.55 + 0.61 * absf(sin(i)), GOLD, 0.84 * sin(PI * k))

func _cloud_light() -> void:
	var u := (t - 7.85) / 3.74
	if u <= 0.0 or u >= 1.0:
		return
	var v := smoothstep(0, 0.14, u) * (1.0 - smoothstep(0.83, 1.0, u))
	var distance := cloud.get_baked_length() * u
	var line := PackedVector2Array()
	for i in 36:
		line.append(cloud.sample_baked(maxf(0.0, distance - (35 - i) * 2.7)))
	silk(line, GOLD, v * 0.96, 1.8, true)
	star(line[-1], 18 + 3.0 * cos(17 * u), GOLD, v, -0.1)
	for i in 8:
		var q := fposmod(t * 1.2 + i * 0.618, 1.0)
		var p := cloud.sample_baked(maxf(0.0, distance - 92 * q))
		p.y -= (6 + 15 * absf(sin(i * 3.78))) * q
		mote(p, 1.76, SUN, v * sin(PI * q))

func _garden() -> void:
	# Restrict sunlit dust to the gaps beside the shoulders and above the path.
	for i in 50:
		var u := fposmod(t * (2 + i % 2) / PERIOD + 0.618034 * i, 1.0)
		var seed_x := fposmod(i * 0.75487 + 0.52, 1.0)
		var seed_y := fposmod(i * 0.36789 + 0.37, 1.0)
		var p := Vector2(1418 + seed_x * 211, 572 + seed_y * 612)
		if i % 3 == 0:
			p = Vector2(825 + seed_x * 117, 484 + seed_y * 537)
		elif i % 3 == 1:
			p = Vector2(939 + seed_x * 641, 1286 + seed_y * 134)
			if p.x > 1025 and p.x < 1372: p.x -= 360.0
		p += Vector2(16.0 * sin(i + 5.3*u) - 48*u, -(39 + 53 * seed_x) * u)
		var light := sin(PI * u) * (0.47 + 0.42 * pow(cos(u * 7.7 + i), 6))
		var r := 1.46 + seed_y * 1.32
		mote(p, r, SUN, light)
		if i % 6 == 0: glow(p, 17, GOLD, 0.43 * light)
	# One falling bamboo leaf in the foreground, another in softer light further back.
	_leaf(fposmod(t + 0.7, PERIOD) / 7.8, Vector2(963,173), Vector2(-132,467), 1.0)
	_leaf(fposmod(t - 5.5, PERIOD) / 6.8, Vector2(930,419), Vector2(-128,448), 0.69)

func _leaf(u: float, start: Vector2, travel: Vector2, k: float) -> void:
	if u < 0.0 or u > 1.0:
		return
	var alpha := smoothstep(0, 0.12, u) * (1 - smoothstep(0.74, 1.0, u))
	var swing := u * TAU * 2.3 + k
	var p := start + u * travel + Vector2(44 * sin(swing), 16 * sin(2.0*swing + 1.5)) * k
	var axis := radial(0.17 + 0.81 * cos(swing) + 0.22 * sin(2.0*swing))
	var side := axis.orthogonal()
	var width := k * (1.1 + 3.0 * absf(cos(1.8*swing)))
	var gold := 0.5 + 0.5 * sin(1.9*swing)
	var back := Color(Color("738234").lerp(Color("b8a833"), gold), alpha*0.96)
	var front := Color(Color("b3bc48").lerp(Color("ffe285"), gold), alpha)
	var tip := p + axis * 19 * k - side * (3.8 * k)
	var stem := p - axis * 15 * k
	var a := p - axis * 3 * k
	var b := p + axis * 7 * k - side * (0.8 * k)
	draw_polygon([stem, a - side * width, b - side * width * 0.67, tip,
		b + side * width * 0.69, a + side * width], [back, front, front, front, back, back])
	draw_line(stem, a, Color(IVORY, 0.59 * alpha), 0.86, true)
	draw_polyline([a, b, tip], Color(IVORY, 0.59 * alpha), 0.86, true)
