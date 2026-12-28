extends "light.gd"
const ORIGIN:=Vector2(396.7,212.)
var glass:=ShaderMaterial.new()
var sparks:Array[Dictionary]=[]

func mount(art:Texture2D) -> void:
	position=ORIGIN
	var facet:=Sprite2D.new()
	facet.texture=art
	facet.centered=false
	facet.region_enabled=true
	facet.region_rect=Rect2(380,185,34,53)
	facet.position=facet.region_rect.position-ORIGIN
	glass.shader=preload("gem.gdshader")
	facet.material=glass
	facet.show_behind_parent=true
	add_child(facet)
	var rng:=RandomNumberGenerator.new()
	rng.seed=35091
	for i in 11:
		sparks.append({"phase":rng.randf(),"life":rng.randf_range(2.3,4.35),
			"side":(-1. if i%2==0 else 1.),"radius":rng.randf_range(14.,34.),
			"height":rng.randf_range(24.,54.),"r":rng.randf_range(.46,1.35),
			"angle":rng.randf()*TAU,"hue":LEAF.lerp(ICE,rng.randf())})

func seek(seconds:float) -> void:
	t=seconds
	glass.set_shader_parameter("age",t)
	queue_redraw()

func _draw() -> void:
	var a:=.5+.5*cos(2.14*t+.2)
	glow(Vector2(0,4),53.,JADE,.079+.116*a,1.19)
	glow(Vector2(0,12),29.,Color("32efc3"),.18-.09*a,.86)
	for e in sparks:
		var u:=fposmod(t/e.life+e.phase,1.)
		var p:=Vector2(e.side*(11.+(e.radius-11.)*sin(u*2.23)+3.2*cos(5.*u+e.angle)),
			17.-u*e.height+2.*sin(t+e.angle))
		var alpha:=pow(sin(PI*u),1.15)*(.64+.29*cos(t*3.1+e.angle))
		dot(p,e.r,e.hue,alpha)
	# The highlight migrates between cuts; each wink has its own attack.
	for info:Array in [[.94,-8.8,-2.3,10.6,.27],[1.54,6.,-2.,21.,.38],
		[2.06,3.,18.6,8.7,.31],[3.44,-10.7,9.,13.6,.42],
		[4.47,1.,-19.6,10.,.29],[5.35,10.8,8.5,16.,.36],[6.13,-4.,17.,9.3,.39]]:
		var delay:=wrapf(t-info[0],-3.6,3.6)
		var intensity:=bell(delay,info[4])
		star(Vector2(info[1],info[2]),info[3]*(.55+.45*intensity),ICE,intensity,.15+.36*delay)
