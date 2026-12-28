extends "light.gd"
const ORIGIN:=Vector2(1080,0)
# Each path follows one visible green channel. The dark woody crossings
# break the light into separate strips. Local coordinates relative to ORIGIN.
const CHANNELS:=[
	[.00,.48,1.,17.,[278,614,277,589,269,560,263,526,262,491,268,454,280,417,312,354,342,316,372,298,391,270]],
	[.56,.66,.90,12.,[267,567,251,532,227,503,206,478,199,455,199,432]],
	[.35,.16,.83,10.,[244,522,238,498,234,464,229,445,232,418]],
	[.78,.42,.78,10.,[257,506,256,480,245,459,237,440,239,419,249,392]],
	[.81,.31,1.,14.,[276,426,271,401,257,381,245,355]],
	[.53,.65,1.,15.,[280,420,300,397,325,384,356,371,376,353,390,325,394,293,393,270]],
	[.44,.79,.93,10.,[294,389,311,355,330,331,352,304]],
	[.94,.88,.94,14.,[278,611,284,576,295,552,312,535,345,510,377,486,396,461,403,432]],
	[.78,.36,.82,10.,[325,525,348,494,355,465,361,439]],
	[.25,.57,.98,14.,[269,546,274,501,295,465,321,431,347,410,371,374,391,331,396,301]],
	[.31,.30,.89,12.,[348,409,368,385,405,363,432,344,440,323,436,299,416,260,411,224,417,190,426,160,446,139,472,121]],
	[.53,.69,.80,11.,[427,347,433,323,426,300,414,275,413,240,422,199,439,165,457,146]],
	[.18,.48,1.,13.,[210,290,237,270,272,255,305,231,325,202,346,164,374,144,402,126,428,105,454,90]],
	[.29,.73,.81,11.,[335,189,345,158,349,121,361,87]],
	[.31,.14,.95,10.,[286,242,300,216,307,183,314,142,326,110,343,89]],
	[.88,.43,.82,9.,[136,380,131,351,144,315,164,291]],
	[.11,.61,.78,8.,[90,446,86,401,95,366,118,331]]
]
var flow:=ShaderMaterial.new()
var body:=ShaderMaterial.new()
var emissions:Array[Dictionary]=[]
var particles := true

func _sample(points:Array) -> PackedVector2Array:
	var p:=PackedVector2Array()
	for i in range(0,points.size(),2):p.append(Vector2(points[i],points[i+1]))
	var smooth:=PackedVector2Array()
	for j in range(p.size()-1):
		var count:=ceili(p[j].distance_to(p[j+1])/2.7)
		for k in count:
			smooth.append(p[j].cubic_interpolate(p[j+1],p[maxi(j-1,0)],p[mini(j+2,p.size()-1)],float(k)/count))
	smooth.append(p[-1])
	return smooth

func mount(art:Texture2D) -> void:
	position=ORIGIN
	var lumen:=Sprite2D.new()
	lumen.texture=art
	lumen.centered=false
	lumen.region_enabled=true
	lumen.region_rect=Rect2(1159,57,425,562)
	lumen.position=lumen.region_rect.position-ORIGIN
	body.shader=preload("heart.gdshader")
	lumen.material=body
	lumen.show_behind_parent=true
	add_child(lumen)
	var mesh_node:=MeshInstance2D.new()
	var vertices:=PackedVector2Array()
	var coords:=PackedVector2Array()
	var tint:=PackedColorArray()
	var indices:=PackedInt32Array()
	var rng:=RandomNumberGenerator.new()
	rng.seed=6396
	for ch:Array in CHANNELS:
		var path:=_sample(ch[4])
		var at:=0.
		for i in path.size():
			if i>0:at+=path[i].distance_to(path[i-1])
			var across:Vector2=(path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized().orthogonal()*ch[3]
			var idx:=vertices.size()
			var a:=smoothstep(0.,5.,float(mini(i,path.size()-1-i)))
			for side in [-1.,1.]:
				vertices.append(path[i]+across*side)
				coords.append(Vector2(at,side))
				tint.append(Color(ch[0],ch[1],ch[2],a))
			if i>0:indices.append_array([idx-2,idx-1,idx,idx,idx-1,idx+1])
		# Outgoing fireflies leave a real illuminated seam, never a random rectangle.
		for j in (3 if path.size()>70 else 2):
			var p:=path[rng.randi_range(6,path.size()-7)]
			var dir:float=signf(p.x-287.)
			if absf(p.x-287.)<47.:dir=(-1. if j==0 else 1.)
			emissions.append({"p":p,"start":rng.randf(),"period":rng.randf_range(6.6,11.4),
				"span":rng.randf_range(3.2,5.25),"hue":JADE.lerp(LEAF,rng.randf()*.94),
				"seed":rng.randf()*TAU,"drift":Vector2(dir*rng.randf_range(47.,137.),rng.randf_range(-113.,19.)),
				"r":rng.randf_range(1.26,2.91),"wink":rng.randf()<.16})
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=coords
	arrays[Mesh.ARRAY_COLOR]=tint
	arrays[Mesh.ARRAY_INDEX]=indices
	var strips:=ArrayMesh.new()
	strips.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh_node.mesh=strips
	mesh_node.texture=art
	flow.shader=preload("flow.gdshader")
	mesh_node.material=flow
	mesh_node.show_behind_parent=true
	add_child(mesh_node)

func configure(environment: bool, sparks: bool) -> void:
	particles = sparks
	for layer in get_children():
		layer.visible = environment
	queue_redraw()

func seek(seconds: float, environment: bool) -> void:
	t = seconds
	if environment:
		body.set_shader_parameter("age", t)
		flow.set_shader_parameter("age", t)
	if particles: queue_redraw()

func _draw() -> void:
	if not particles: return
	var pulse:=.5+.5*sin(t*1.85)
	glow(Vector2(278,601),49.,JADE,.16+.19*pulse)
	glow(Vector2(279,616),72.,ICE,.17+.17*pulse,.196)
	glow(Vector2(277,650),47.,JADE,.086+.087*pulse,.45)
	for e in emissions:
		var cycle:float=t/e.period+e.start
		var u:float=fposmod(cycle,1.)*e.period/e.span
		if u>1.:continue
		var h:float=e.seed+floor(cycle)*2.39996
		var fade:=smoothstep(0.,.13,u)*(1.-smoothstep(.62,1.,u))
		var p:Vector2=e.p+e.drift.rotated(.27*sin(h))*u
		p+=Vector2(8.*sin(6.3*u+h),9.*cos(5.9*u+h))*sin(PI*u)
		var a:=fade*(.77+.16*sin(8.8*u+h)+.07*cos(18.*u+h))
		glow(p,e.r*8.,JADE,.31*a)
		dot(p,e.r*(.85+.24*sin(5.*u+h)),e.hue,a)
		if e.wink:star(p,e.r*3.65,PALE,.72*a*bell(u-.54,.097),h)
