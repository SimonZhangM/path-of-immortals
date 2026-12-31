extends "res://scripts/map/biluolingyuan/spirit/light.gd"
## A three-second response from the empty dais, with no transfer or actor.
const Gate = preload("res://scripts/map/biluolingyuan/spirit/gate.gd")
const DURATION := 3.0
var disc := ShaderMaterial.new()
var motes: Array[Dictionary] = []

func _ready() -> void:
	position = Gate.CENTER
	z_index = 2
	var plane := ColorRect.new()
	plane.position = Vector2(-151,-75)
	plane.size = Vector2(302,150)
	plane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plane.show_behind_parent = true
	disc.shader = preload("res://scripts/map/biluolingyuan/spirit/disc.gdshader")
	plane.material = disc
	add_child(plane)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3506
	for i in 66:
		motes.append({"phase":rng.randf_range(0.,TAU), "start":rng.randf(),
			"life":rng.randf_range(.85,1.54), "leaf":i<8,
			"rise":rng.randf_range(36.,117.), "radius":rng.randf_range(37.,89.),
			"speed":rng.randf_range(.75,2.1), "radius_px":rng.randf_range(1.03,2.17)})
	seek(0.)

func seek(seconds: float) -> void:
	t = seconds
	visible = t > 0. and t < DURATION
	if not visible: return
	disc.set_shader_parameter("seconds",t)
	# Shared envelope for the inlaid rings, halo, leaves and motes.
	self_modulate.a = smoothstep(0.,1.,t)*(1.-smoothstep(2.,DURATION,t))
	disc.set_shader_parameter("arrival",1.)
	disc.set_shader_parameter("charge",.67)
	disc.set_shader_parameter("leave",1.-self_modulate.a)
	queue_redraw()

func _draw() -> void:
	glow(Vector2.ZERO,173.,JADE,.38,.47)
	glow(Vector2(0,-22),94.,LEAF,.17,.88)
	for e in motes:
		var u: float = fposmod(t/e.life+e.start,1.)
		var fade := smoothstep(0.,.16,u)*(1.-smoothstep(.47,1.,u))
		var angle: float = e.phase + e.speed*u
		var r: float = e.radius*(1.-.33*u)
		var h := sin(angle)*.421*r
		var p := Vector2(cos(angle)*r-.196*h,h-e.rise*pow(u,1.34))
		if e.leaf:
			leaf(p,-1.5+cos(angle),angle+u*6.,4.6,fade)
		else:
			dot(p,e.radius_px,JADE.lerp(LEAF,.5+.5*cos(angle)),fade)
	for i in 4:
		var a := TAU*i/4. + .52 + t*.68
		var h := sin(a)*37.5
		star(Vector2(89.*cos(a)-.196*h,h),9.,ICE,bell(t-.72-i*.45,.26),.3)
